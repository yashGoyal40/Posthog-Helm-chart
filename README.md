# PostHog Helm Chart

Complete Helm chart for deploying PostHog on Kubernetes. Migrates all 23 services from docker-compose.yml to Kubernetes with full taints/tolerations support.

## Quick Install

```bash
helm install posthog ./posthog-helm \
  --namespace posthog \
  --create-namespace \
  --set global.siteUrl=https://your-domain.com \
  --set ingress.hosts[0].host=your-domain.com
```

**Note:** The ingress routes traffic to the `web` service on port 8000. Make sure to:
- Set `global.siteUrl` to your actual domain
- Set `ingress.hosts[0].host` to your domain
- Configure TLS if needed via `ingress.tls`

## Configuration

### External Services

Use external PostgreSQL, Kafka, or S3 instead of built-in services:

```yaml
external:
  postgresql:
    enabled: true
    host: "postgres.example.com"
    port: 5432
    database: "posthog"
    username: "posthog"
    password: "your-password"
    # Or use connection string
    # connectionString: "postgres://user:pass@host:5432/dbname"
  
  kafka:
    enabled: true
    hosts: "kafka1:9092,kafka2:9092"
  
  objectStorage:
    enabled: true
    type: "s3"
    endpoint: "" # Leave empty for AWS S3, or specify custom S3-compatible endpoint
    bucket: "posthog-bucket"
    accessKeyId: "your-access-key"
    secretAccessKey: "your-secret-key"
    region: "us-east-1"
    # Option: Reference existing Kubernetes secret instead
    # hmacSecret:
    #   name: "s3-credentials-secret"
    #   accessKeyIdKey: "access-key-id"
    #   secretAccessKeyKey: "secret-access-key"
    sessionRecording:
      endpoint: "" # Optional separate endpoint (defaults to objectStorage.endpoint)
      bucket: "session-recordings"
      accessKeyId: "access-key"
      secretAccessKey: "secret-key"
```

When external services are enabled, internal services are automatically disabled.

**Note:** Zookeeper is only needed for internal Kafka. It's automatically disabled when using external Kafka.

### Basic Settings

```yaml
global:
  siteUrl: "https://posthog.example.com" # Must match ingress host
  secretKey: "" # Auto-generated if empty
  encryptionSaltKeys: "" # Auto-generated if empty

# Ingress - routes to web service on port 8000
ingress:
  enabled: true
  className: "nginx"
  hosts:
    - host: posthog.example.com
      paths:
        - path: /
          pathType: Prefix

# Scale services
web:
  replicas: 3
worker:
  replicas: 2
plugins:
  replicas: 2

# Storage
postgresql:
  storageSize: 50Gi
  storageClass: "fast-ssd"
clickhouse:
  storageSize: 200Gi
  storageClass: "fast-ssd"
```

### Taints and Tolerations

**Global (applies to all components):**
```yaml
nodeSelector:
  node-type: compute
tolerations:
  - key: "workload"
    operator: "Equal"
    value: "posthog"
    effect: "NoSchedule"
affinity: {}
```

**Per-component override:**
```yaml
postgresql:
  nodeSelector:
    node-type: database
  tolerations:
    - key: "database"
      operator: "Equal"
      value: "true"
      effect: "NoSchedule"

clickhouse:
  nodeSelector:
    node-type: analytics
  tolerations:
    - key: "analytics"
      operator: "Equal"
      value: "true"
      effect: "NoSchedule"
```

All 24 components support per-component `nodeSelector`, `tolerations`, and `affinity` overrides.

## Components

**Data Services:** postgresql, redis, redis7, clickhouse, zookeeper, kafka, elasticsearch  
**Storage:** objectstorage (MinIO), seaweedfs  
**PostHog:** web, worker, plugins, temporal-django-worker, capture, replay-capture, property-defs-rs, feature-flags, cyclotron-janitor, livestream  
**Infrastructure:** temporal, temporal-ui, temporal-admin-tools, proxy (Caddy)  
**Jobs:** asyncmigrationscheck

## Common Commands

```bash
# Install
helm install posthog ./posthog-helm -n posthog --create-namespace -f values.yaml

# Upgrade
helm upgrade posthog ./posthog-helm -n posthog -f values.yaml

# Uninstall
helm uninstall posthog -n posthog

# Check status
kubectl get pods -n posthog
kubectl logs -n posthog -l component=web -f

# Scale
kubectl scale deployment posthog-web -n posthog --replicas=3
```

## Migration from Docker Compose

1. **Export data:**
```bash
docker exec <postgres> pg_dump -U posthog posthog > postgres-backup.sql
docker exec <clickhouse> clickhouse-client --query "SELECT * FROM events FORMAT CSV" > events.csv
```

2. **Install chart:**
```bash
helm install posthog ./posthog-helm -n posthog --create-namespace
```

3. **Import data:**
```bash
kubectl exec -i -n posthog <postgres-pod> -- psql -U posthog posthog < postgres-backup.sql
kubectl exec -i -n posthog <clickhouse-pod> -- clickhouse-client --query "INSERT INTO events FORMAT CSV" < events.csv
```

## Validation

✅ All 23 docker-compose services migrated  
✅ All environment variables mapped  
✅ All volumes → PVCs  
✅ All images match exactly  
✅ All ports exposed via Services  
✅ Taints/tolerations on all 24 components

## Troubleshooting

```bash
# Pods not starting
kubectl describe pod <pod-name> -n posthog
kubectl get pvc -n posthog

# Database connection issues
kubectl exec -it -n posthog <postgres-pod> -- psql -U posthog -d posthog

# Check events
kubectl get events -n posthog --sort-by='.lastTimestamp'
```

## Production Tips

- Set resource limits for all components
- Use multiple replicas for web/worker/plugins
- Configure storage classes appropriately
- Set up monitoring (Prometheus/Grafana)
- Implement backup strategy
- Use network policies for security
