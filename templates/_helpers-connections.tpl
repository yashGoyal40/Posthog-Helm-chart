{{/*
Connection string helpers for databases and services
*/}}

{{/*
Database connection string
*/}}
{{- define "posthog.databaseUrl" -}}
{{- if .Values.external.postgresql.enabled }}
  {{- if .Values.external.postgresql.connectionString }}
{{ .Values.external.postgresql.connectionString }}
  {{- else }}
postgres://{{ .Values.external.postgresql.username }}:{{ .Values.external.postgresql.password }}@{{ .Values.external.postgresql.host }}:{{ .Values.external.postgresql.port }}/{{ .Values.external.postgresql.database }}
  {{- end }}
{{- else }}
postgres://posthog:posthog@{{ include "posthog.fullname" . }}-postgresql:5432/posthog
{{- end }}
{{- end }}

{{/*
Kafka hosts - uses localhost:9092 for pods with kafka-proxy sidecar when external Kafka is enabled
The sidecar listens on localhost:9092 and forwards to the external Kafka cluster
*/}}
{{- define "posthog.kafkaHosts" -}}
{{- if .Values.external.kafka.enabled -}}
localhost:9092
{{- else -}}
{{- include "posthog.fullname" . }}-kafka:9092
{{- end -}}
{{- end }}

{{/*
Kafka hosts DIRECT - for apps that can reach external Kafka directly
(capture, replay-capture, livestream, clickhouse, init containers, jobs)
*/}}
{{- define "posthog.kafkaHostsDirect" -}}
{{- if .Values.external.kafka.enabled -}}
{{- .Values.external.kafka.hosts | trim -}}
{{- else -}}
{{- include "posthog.fullname" . }}-kafka:9092
{{- end -}}
{{- end }}

{{/*
Redis URL for services (defaults to redis7 if enabled, otherwise redis)
*/}}
{{- define "posthog.redisUrl" -}}
{{- if .Values.redis7.enabled }}
{{- printf "redis://%s-redis7:6379" (include "posthog.fullname" .) }}
{{- else if .Values.redis.enabled }}
{{- printf "redis://%s-redis:6379" (include "posthog.fullname" .) }}
{{- else }}
{{- "redis://localhost:6379" }}
{{- end }}
{{- end }}

{{/*
ClickHouse host
*/}}
{{- define "posthog.clickhouseHost" -}}
{{- if and .Values.external.clickhouse .Values.external.clickhouse.enabled }}
{{- .Values.external.clickhouse.host }}
{{- else }}
{{- include "posthog.fullname" . }}-clickhouse
{{- end }}
{{- end }}

{{/*
Temporal address
*/}}
{{- define "posthog.temporalAddress" -}}
{{- printf "%s-temporal:7233" (include "posthog.fullname" .) }}
{{- end }}
