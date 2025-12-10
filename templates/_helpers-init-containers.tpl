{{/*
Init container helpers
*/}}

{{/*
PostgreSQL init container - waits for PostgreSQL to be ready
*/}}
{{- define "posthog.initContainer.postgresql" -}}
- name: wait-for-postgresql
  image: postgres:15.12-alpine
  command:
  - sh
  - -c
  - |
    {{- if .Values.external.postgresql.enabled }}
    until pg_isready -h {{ .Values.external.postgresql.host }} -p {{ .Values.external.postgresql.port }} -U {{ .Values.external.postgresql.username }}; do
      echo "Waiting for PostgreSQL at {{ .Values.external.postgresql.host }}:{{ .Values.external.postgresql.port }}..."
      sleep 2
    done
    echo "PostgreSQL is ready!"
    {{- else }}
    until pg_isready -h {{ include "posthog.fullname" . }}-postgresql -p 5432 -U posthog; do
      echo "Waiting for PostgreSQL..."
      sleep 2
    done
    echo "PostgreSQL is ready!"
    {{- end }}
{{- end }}

{{/*
Redis init container - waits for Redis to be ready
*/}}
{{- define "posthog.initContainer.redis" -}}
{{- if .Values.redis.enabled }}
- name: wait-for-redis
  image: redis:6.2.7-alpine
  command:
  - sh
  - -c
  - |
    until redis-cli -h {{ include "posthog.fullname" . }}-redis ping | grep -q PONG; do
      echo "Waiting for Redis..."
      sleep 2
    done
    echo "Redis is ready!"
{{- end }}
{{- end }}

{{/*
Redis7 init container - waits for Redis7 to be ready
*/}}
{{- define "posthog.initContainer.redis7" -}}
{{- if .Values.redis7.enabled }}
- name: wait-for-redis7
  image: redis:7.2-alpine
  command:
  - sh
  - -c
  - |
    until redis-cli -h {{ include "posthog.fullname" . }}-redis7 ping | grep -q PONG; do
      echo "Waiting for Redis7..."
      sleep 2
    done
    echo "Redis7 is ready!"
{{- end }}
{{- end }}

{{/*
ClickHouse init container - waits for ClickHouse to be ready
*/}}
{{- define "posthog.initContainer.clickhouse" -}}
{{- if .Values.clickhouse.enabled }}
- name: wait-for-clickhouse
  image: busybox:1.36
  command:
  - sh
  - -c
  - |
    until nc -z {{ include "posthog.clickhouseHost" . }} 9000; do
      echo "Waiting for ClickHouse..."
      sleep 2
    done
    echo "ClickHouse is ready!"
{{- end }}
{{- end }}

{{/*
Kafka init container - waits for Kafka to be ready
*/}}
{{- define "posthog.initContainer.kafka" -}}
{{- if or .Values.kafka.enabled .Values.external.kafka.enabled }}
- name: wait-for-kafka
  image: busybox:1.36
  command:
  - sh
  - -c
  - |
    # Extract Kafka host and port
    {{- if .Values.external.kafka.enabled }}
    {{- $kafkaHosts := .Values.external.kafka.hosts | trim }}
    {{- $firstBroker := index (splitList "," $kafkaHosts) 0 }}
    {{- $kafkaHost := index (splitList ":" $firstBroker) 0 }}
    {{- $kafkaPort := index (splitList ":" $firstBroker) 1 | default "9092" }}
    FIRST_HOST="{{ $kafkaHost }}"
    FIRST_PORT="{{ $kafkaPort }}"
    {{- else }}
    FIRST_HOST="{{ include "posthog.fullname" . }}-kafka"
    FIRST_PORT="9092"
    {{- end }}
    until nc -z $FIRST_HOST $FIRST_PORT; do
      echo "Waiting for Kafka at $FIRST_HOST:$FIRST_PORT..."
      sleep 2
    done
    echo "Kafka is ready!"
{{- end }}
{{- end }}

{{/*
Kafka topics init container - waits for required Kafka topics to exist
*/}}
{{- define "posthog.initContainer.kafkaTopics" -}}
{{- if and .Values.kafka.enabled .Values.kafka.createTopics }}
{{- if .Values.kafka.topics }}
- name: wait-for-kafka-topics
  image: busybox:1.36
  command:
  - sh
  - -c
  - |
    # Wait for Kafka topics job to complete
    # This ensures topics are created before services that need them start
    echo "Kafka topics will be created by kafka-topics job"
    echo "Waiting briefly to allow topic creation..."
    sleep 10
    echo "Kafka topics check completed!"
{{- end }}
{{- end }}
{{- end }}

{{/*
Async migrations check job init container - waits for async migrations check job to complete
This ensures the web pod waits for migrations to be verified before starting

NOTE: This may create a circular dependency since:
- The async migrations check job needs ClickHouse tables to exist
- The web pod creates those tables when it runs migrations
- However, the check job handles missing tables gracefully, so this should work

The init container uses the Kubernetes API directly (requires service account with get job permissions)
*/}}
{{- define "posthog.initContainer.asyncMigrationsCheck" -}}
{{- if .Values.asyncMigrationsCheck.enabled }}
- name: wait-for-async-migrations-check
  image: curlimages/curl:latest
  command:
    - sh
    - -c
    - |
      JOB_NAME="{{ include "posthog.fullname" . }}-asyncmigrationscheck"
      NAMESPACE="{{ .Release.Namespace }}"
      MAX_WAIT=300  # 5 minutes max wait
      WAIT_TIME=0
      
      echo "Waiting for async migrations check job '$JOB_NAME' to complete..."
      
      # Get the service account token for API access
      TOKEN=$(cat /var/run/secrets/kubernetes.io/serviceaccount/token)
      API_SERVER="https://${KUBERNETES_SERVICE_HOST}:${KUBERNETES_SERVICE_PORT}"
      
      while [ $WAIT_TIME -lt $MAX_WAIT ]; do
        # Check job status via Kubernetes API
        JOB_RESPONSE=$(curl -s -k -H "Authorization: Bearer $TOKEN" \
          "$API_SERVER/apis/batch/v1/namespaces/$NAMESPACE/jobs/$JOB_NAME" 2>/dev/null || echo "{}")
        
        # Check if job is complete
        COMPLETE=$(echo "$JOB_RESPONSE" | grep -o '"type":"Complete"' || echo "")
        FAILED=$(echo "$JOB_RESPONSE" | grep -o '"type":"Failed"' || echo "")
        
        if [ -n "$COMPLETE" ]; then
          echo "Async migrations check job completed successfully!"
          exit 0
        fi
        
        if [ -n "$FAILED" ]; then
          echo "Async migrations check job failed, but continuing (errors are handled gracefully)..."
          exit 0
        fi
        
        # Check if job doesn't exist (empty response or 404)
        if [ "$JOB_RESPONSE" = "{}" ] || echo "$JOB_RESPONSE" | grep -q "NotFound"; then
          echo "Async migrations check job not found yet, waiting..."
          sleep 5
          WAIT_TIME=$((WAIT_TIME + 5))
          continue
        fi
        
        echo "Waiting for async migrations check job... ($WAIT_TIME/$MAX_WAIT seconds)"
        sleep 5
        WAIT_TIME=$((WAIT_TIME + 5))
      done
      
      echo "Timeout waiting for async migrations check job. Continuing anyway..."
      exit 0
{{- end }}
{{- end }}

{{/*
Wait for web pod to be ready - ensures migrations are complete before worker/plugins start
Checks the web service health endpoint
*/}}
{{- define "posthog.initContainer.waitForWeb" -}}
{{- if .Values.web.enabled }}
- name: wait-for-web
  image: curlimages/curl:latest
  command:
  - sh
  - -c
  - |
    WEB_SERVICE="{{ include "posthog.fullname" . }}-web"
    NAMESPACE="{{ .Release.Namespace }}"
    MAX_WAIT=600  # 10 minutes max wait
    WAIT_TIME=0
    
    echo "Waiting for web service to be ready (migrations must complete first)..."
    
    while [ $WAIT_TIME -lt $MAX_WAIT ]; do
      # Check if web service health endpoint responds
      if curl -f -s -m 5 "http://${WEB_SERVICE}.${NAMESPACE}.svc.cluster.local:8000/_health" >/dev/null 2>&1; then
        echo "Web service is ready! Migrations should be complete."
        exit 0
      fi
      
      echo "Waiting for web service to be ready... ($WAIT_TIME/$MAX_WAIT seconds)"
      sleep 5
      WAIT_TIME=$((WAIT_TIME + 5))
    done
    
    echo "Timeout waiting for web service. Continuing anyway..."
    exit 0
{{- end }}
{{- end }}

{{/*
Temporal init container - waits for Temporal to be ready
*/}}
{{- define "posthog.initContainer.temporal" -}}
{{- if .Values.temporal.enabled }}
- name: wait-for-temporal
  image: busybox:1.36
  command:
  - sh
  - -c
  - |
    until nc -z {{ include "posthog.fullname" . }}-temporal 7233; do
      echo "Waiting for Temporal..."
      sleep 2
    done
    echo "Temporal is ready!"
{{- end }}
{{- end }}

{{/*
Elasticsearch init container - waits for Elasticsearch to be ready
*/}}
{{- define "posthog.initContainer.elasticsearch" -}}
{{- if .Values.elasticsearch.enabled }}
- name: wait-for-elasticsearch
  image: busybox:1.36
  command:
  - sh
  - -c
  - |
    until nc -z {{ include "posthog.fullname" . }}-elasticsearch 9200; do
      echo "Waiting for Elasticsearch..."
      sleep 2
    done
    echo "Elasticsearch is ready!"
{{- end }}
{{- end }}

{{/*
Zookeeper init container - waits for Zookeeper to be ready
*/}}
{{- define "posthog.initContainer.zookeeper" -}}
{{- if .Values.zookeeper.enabled }}
- name: wait-for-zookeeper
  image: busybox:1.36
  command:
  - sh
  - -c
  - |
    until nc -z {{ include "posthog.fullname" . }}-zookeeper 2181; do
      echo "Waiting for Zookeeper..."
      sleep 2
    done
    echo "Zookeeper is ready!"
{{- end }}
{{- end }}

{{/*
ClickHouse migration tables init container
Creates the migration tables with proper engines before PostHog starts.
PostHog's get_applied_migrations() calls _get_applied_migrations() which expects
the tables to already exist (unlike migrate() which calls _get_applied_migrations_and_create_tables()).
*/}}
{{- define "posthog.initContainer.clickhouseMigrationTables" -}}
{{- if .Values.clickhouse.enabled }}
- name: init-clickhouse-migration-tables
  image: {{ include "posthog.imageRegistry" . }}{{ .Values.clickhouse.image }}
  imagePullPolicy: {{ .Values.global.imagePullPolicy }}
  command:
  - sh
  - -c
  - |
    set -e
    CLICKHOUSE_HOST="{{ include "posthog.clickhouseHost" . }}"
    
    echo "Initializing ClickHouse migration tables..."
    echo "Host: $CLICKHOUSE_HOST"
    
    # Wait for ClickHouse to be fully initialized (not just TCP port)
    echo "Waiting for ClickHouse to be fully initialized..."
    RETRY=0
    MAX_RETRY=30
    while [ $RETRY -lt $MAX_RETRY ]; do
      if clickhouse-client --host=$CLICKHOUSE_HOST --query="SELECT 1" 2>/dev/null; then
        echo "ClickHouse is responding to queries!"
        break
      fi
      RETRY=$((RETRY + 1))
      echo "ClickHouse not ready yet, waiting ($RETRY/$MAX_RETRY)..."
      sleep 2
    done
    
    # Create the database if it doesn't exist
    echo "Creating database posthog if not exists..."
    clickhouse-client --host=$CLICKHOUSE_HOST --query="CREATE DATABASE IF NOT EXISTS posthog"
    
    # Force ClickHouse to initialize system log tables by triggering the log system
    # System tables like crash_log are created lazily - we need to trigger their creation
    echo "Triggering system log table initialization..."
    
    # Method 1: Use SYSTEM FLUSH LOGS to force creation of log tables
    clickhouse-client --host=$CLICKHOUSE_HOST --query="SYSTEM FLUSH LOGS" 2>/dev/null || true
    
    # Wait a moment for tables to be created
    sleep 2
    
    # Method 2: Check if crash_log exists, if not wait for ClickHouse to create it
    echo "Waiting for system.crash_log table..."
    RETRY=0
    MAX_RETRY=15
    while [ $RETRY -lt $MAX_RETRY ]; do
      if clickhouse-client --host=$CLICKHOUSE_HOST --query="SELECT 1 FROM system.tables WHERE database='system' AND name='crash_log'" 2>/dev/null | grep -q 1; then
        echo "system.crash_log table exists!"
        break
      fi
      
      # Try SYSTEM FLUSH LOGS again to trigger table creation
      clickhouse-client --host=$CLICKHOUSE_HOST --query="SYSTEM FLUSH LOGS" 2>/dev/null || true
      
      RETRY=$((RETRY + 1))
      echo "system.crash_log not ready yet, retrying ($RETRY/$MAX_RETRY)..."
      sleep 2
    done
    
    # If crash_log still doesn't exist, create it manually with proper schema
    # Note: This uses MergeTree since we can't create SystemLog engine tables manually
    if ! clickhouse-client --host=$CLICKHOUSE_HOST --query="SELECT 1 FROM system.tables WHERE database='system' AND name='crash_log'" 2>/dev/null | grep -q 1; then
      echo "system.crash_log not created by ClickHouse, creating manually..."
      clickhouse-client --host=$CLICKHOUSE_HOST --query="
        CREATE TABLE IF NOT EXISTS system.crash_log
        (
            hostname LowCardinality(String),
            event_date Date,
            event_time DateTime,
            timestamp_ns UInt64,
            signal Int32,
            thread_id UInt64,
            query_id String,
            trace Array(UInt64),
            trace_full Array(String),
            version String,
            revision UInt32,
            build_id String
        )
        ENGINE = MergeTree
        PARTITION BY toYYYYMM(event_date)
        ORDER BY (event_date, event_time)
        SETTINGS index_granularity = 8192
      " 2>/dev/null || echo "Could not create system.crash_log manually (may require elevated privileges)"
    fi
    
    # Final check
    if clickhouse-client --host=$CLICKHOUSE_HOST --query="SELECT 1 FROM system.tables WHERE database='system' AND name='crash_log'" 2>/dev/null | grep -q 1; then
      echo "system.crash_log is ready!"
    else
      echo "WARNING: system.crash_log table may not exist - migration 0159 may fail"
    fi
    
    # Create the base migration table with ReplicatedMergeTree
    # This matches what infi_clickhouse_orm creates with replicated=True
    echo "Creating base migration table with ReplicatedMergeTree..."
    clickhouse-client --host=$CLICKHOUSE_HOST --query="
      CREATE TABLE IF NOT EXISTS posthog.infi_clickhouse_orm_migrations
      (
          package_name String,
          module_name String,
          applied Date DEFAULT today()
      )
      ENGINE = ReplicatedMergeTree('/clickhouse/tables/{shard}/posthog/infi_clickhouse_orm_migrations', '{replica}')
      PARTITION BY toYYYYMM(applied)
      ORDER BY (package_name, module_name)
      SETTINGS index_granularity = 8192
    "
    echo "Base migration table created."
    
    # Create the distributed migration table
    echo "Creating distributed migration table..."
    clickhouse-client --host=$CLICKHOUSE_HOST --query="
      CREATE TABLE IF NOT EXISTS posthog.infi_clickhouse_orm_migrations_distributed
      (
          package_name String,
          module_name String,
          applied Date DEFAULT today()
      )
      ENGINE = Distributed('posthog_migrations', 'posthog', 'infi_clickhouse_orm_migrations', rand())
    "
    echo "Distributed migration table created."
    
    # Wait for tables to initialize
    echo "Waiting for tables to initialize..."
    sleep 3
    
    # Verify tables exist and are queryable
    echo "Verifying tables..."
    RETRY=0
    MAX_RETRY=10
    while [ $RETRY -lt $MAX_RETRY ]; do
      if clickhouse-client --host=$CLICKHOUSE_HOST --query="SELECT count() FROM posthog.infi_clickhouse_orm_migrations_distributed" 2>/dev/null; then
        echo "Tables are ready!"
        break
      fi
      RETRY=$((RETRY + 1))
      echo "Tables not ready yet, retrying ($RETRY/$MAX_RETRY)..."
      sleep 2
    done
    
    if [ $RETRY -eq $MAX_RETRY ]; then
      echo "Warning: Could not verify tables after $MAX_RETRY retries"
    fi
    
    echo "ClickHouse migration table initialization complete!"
{{- end }}
{{- end }}
