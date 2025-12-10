{{/*
Environment variable helpers
*/}}

{{/*
PostHog common environment variables
*/}}
{{- define "posthog.commonEnv" -}}
- name: SITE_URL
  value: {{ .Values.global.siteUrl | quote }}
- name: SECRET_KEY
  valueFrom:
    secretKeyRef:
      name: {{ include "posthog.fullname" . }}-secrets
      key: secret-key
- name: ENCRYPTION_SALT_KEYS
  valueFrom:
    secretKeyRef:
      name: {{ include "posthog.fullname" . }}-secrets
      key: encryption-salt-keys
# Proxy settings - critical to prevent redirect loops when behind TLS-terminating ingress
- name: IS_BEHIND_PROXY
  value: "true"
- name: DISABLE_SECURE_SSL_REDIRECT
  value: "true"
# Trust all proxies in Kubernetes cluster (ingress controllers, load balancers)
# This allows PostHog to correctly read client IPs from X-Forwarded-For headers
- name: TRUSTED_PROXIES
  value: "*"
# Allow all hosts - required when running behind ingress/load balancer
- name: ALLOWED_HOSTS
  value: "*"
# Tell Django to trust X-Forwarded-Proto header for HTTPS detection
- name: SECURE_PROXY_SSL_HEADER
  value: "X-Forwarded-Proto,https"
# Use the X-Forwarded-Host header for determining the host
- name: USE_X_FORWARDED_HOST
  value: "true"
# Disable CSRF cookie for same-site requests (helps with proxy issues)
- name: CSRF_COOKIE_SECURE
  value: "true"
- name: CSRF_COOKIE_SAMESITE
  value: "None"
# CSRF trusted origins - required for capture endpoints to accept events from external domains
# Django 4.0+ requires this for cross-origin POST requests
# Format: comma-separated list of origins
- name: CSRF_TRUSTED_ORIGINS
  value: {{ include "posthog.csrfTrustedOrigins" . | quote }}
- name: PRIMARY_DOMAIN
  value: "speakx.in"
{{- if .Values.external.objectStorage.enabled }}
{{- if and .Values.external.objectStorage.hmacSecret .Values.external.objectStorage.hmacSecret.name }}
- name: OBJECT_STORAGE_ACCESS_KEY_ID
  valueFrom:
    secretKeyRef:
      name: {{ .Values.external.objectStorage.hmacSecret.name }}
      key: {{ .Values.external.objectStorage.hmacSecret.accessKeyIdKey | default "access-key-id" }}
- name: OBJECT_STORAGE_SECRET_ACCESS_KEY
  valueFrom:
    secretKeyRef:
      name: {{ .Values.external.objectStorage.hmacSecret.name }}
      key: {{ .Values.external.objectStorage.hmacSecret.secretAccessKeyKey | default "secret-access-key" }}
{{- else if .Values.external.objectStorage.accessKeyId }}
- name: OBJECT_STORAGE_ACCESS_KEY_ID
  valueFrom:
    secretKeyRef:
      name: {{ include "posthog.fullname" . }}-external-objectstorage
      key: access-key-id
- name: OBJECT_STORAGE_SECRET_ACCESS_KEY
  valueFrom:
    secretKeyRef:
      name: {{ include "posthog.fullname" . }}-external-objectstorage
      key: secret-access-key
{{- end }}
{{- $endpoint := .Values.external.objectStorage.endpoint }}
{{- if eq $endpoint "" }}
  {{- if .Values.external.objectStorage.region }}
    {{- $endpoint = printf "https://s3.%s.amazonaws.com" .Values.external.objectStorage.region }}
  {{- end }}
{{- end }}
{{- if ne $endpoint "" }}
- name: OBJECT_STORAGE_ENDPOINT
  value: {{ $endpoint | quote }}
{{- end }}
- name: OBJECT_STORAGE_BUCKET
  value: {{ .Values.external.objectStorage.bucket | quote }}
{{- if .Values.external.objectStorage.pathPrefix }}
- name: OBJECT_STORAGE_PATH_PREFIX
  value: {{ .Values.external.objectStorage.pathPrefix | quote }}
{{- end }}
{{- if .Values.external.objectStorage.region }}
- name: OBJECT_STORAGE_REGION
  value: {{ .Values.external.objectStorage.region | quote }}
{{- end }}
{{- $sessionRecordingEndpoint := .Values.external.objectStorage.sessionRecording.endpoint }}
{{- if eq $sessionRecordingEndpoint "" }}
  {{- $sessionRecordingEndpoint = .Values.external.objectStorage.endpoint }}
{{- end }}
{{- if eq $sessionRecordingEndpoint "" }}
  {{- if .Values.external.objectStorage.region }}
    {{- $sessionRecordingEndpoint = printf "https://s3.%s.amazonaws.com" .Values.external.objectStorage.region }}
  {{- end }}
{{- end }}
{{- if eq $sessionRecordingEndpoint "" }}
  {{- $sessionRecordingEndpoint = printf "http://%s-seaweedfs:8333" (include "posthog.fullname" .) }}
{{- end }}
{{- $sessionRecordingBucket := .Values.external.objectStorage.sessionRecording.bucket | default .Values.external.objectStorage.bucket }}
{{- if ne $sessionRecordingEndpoint "" }}
- name: SESSION_RECORDING_V2_S3_ENDPOINT
  value: {{ $sessionRecordingEndpoint | quote }}
{{- end }}
- name: OPENAI_BASE_URL
  value: {{ .Values.ai.openai.baseUrl | quote }}
- name: OPENAI_API_KEY
  value: {{ .Values.ai.openai.apiKey | quote }}
{{- if .Values.ai.openai.modelName }}
- name: OPENAI_MODEL_NAME
  value: {{ .Values.ai.openai.modelName | quote }}
{{- end }}
{{- if .Values.ai.openai.embeddingModel }}
- name: OPENAI_EMBEDDING_MODEL
  value: {{ .Values.ai.openai.embeddingModel | quote }}
{{- end }}
- name: GEMINI_API_KEY
  value: {{ .Values.ai.gemini.apiKey | quote }}

{{- if .Values.ai.anthropic.apiKey }}
- name: ANTHROPIC_API_KEY
  value: {{ .Values.ai.anthropic.apiKey | quote }}
{{- end }}
{{- if .Values.ai.anthropic.baseUrl }}
- name: ANTHROPIC_BASE_URL
  value: {{ .Values.ai.anthropic.baseUrl | quote }}
{{- end }}
{{- if .Values.ai.anthropic.modelName }}
- name: ANTHROPIC_MODEL_NAME
  value: {{ .Values.ai.anthropic.modelName | quote }}
{{- end }}
- name: AI_COPILOT_ENABLED
  value: {{ .Values.ai.copilotEnabled | quote }}
- name: AI_DEFAULT_PROVIDER
  value: {{ .Values.ai.defaultProvider | quote }}
- name: SESSION_RECORDING_V2_S3_BUCKET
  value: {{ $sessionRecordingBucket | quote }}
{{- if .Values.external.objectStorage.sessionRecording.pathPrefix }}
- name: SESSION_RECORDING_V2_S3_PATH_PREFIX
  value: {{ .Values.external.objectStorage.sessionRecording.pathPrefix | quote }}
{{- end }}
{{- if .Values.external.objectStorage.region }}
- name: SESSION_RECORDING_V2_S3_REGION
  value: {{ .Values.external.objectStorage.region | quote }}
{{- end }}
{{- if .Values.external.objectStorage.sessionRecording.accessKeyId }}
- name: SESSION_RECORDING_V2_S3_ACCESS_KEY_ID
  value: {{ .Values.external.objectStorage.sessionRecording.accessKeyId | quote }}
- name: SESSION_RECORDING_V2_S3_SECRET_ACCESS_KEY
  value: {{ .Values.external.objectStorage.sessionRecording.secretAccessKey | quote }}
{{- else if and .Values.external.objectStorage.hmacSecret .Values.external.objectStorage.hmacSecret.name }}
- name: SESSION_RECORDING_V2_S3_ACCESS_KEY_ID
  valueFrom:
    secretKeyRef:
      name: {{ .Values.external.objectStorage.hmacSecret.name }}
      key: {{ .Values.external.objectStorage.hmacSecret.accessKeyIdKey | default "access-key-id" }}
- name: SESSION_RECORDING_V2_S3_SECRET_ACCESS_KEY
  valueFrom:
    secretKeyRef:
      name: {{ .Values.external.objectStorage.hmacSecret.name }}
      key: {{ .Values.external.objectStorage.hmacSecret.secretAccessKeyKey | default "secret-access-key" }}
{{- else if .Values.external.objectStorage.accessKeyId }}
- name: SESSION_RECORDING_V2_S3_ACCESS_KEY_ID
  valueFrom:
    secretKeyRef:
      name: {{ include "posthog.fullname" . }}-external-objectstorage
      key: access-key-id
- name: SESSION_RECORDING_V2_S3_SECRET_ACCESS_KEY
  valueFrom:
    secretKeyRef:
      name: {{ include "posthog.fullname" . }}-external-objectstorage
      key: secret-access-key
{{- end }}
{{- else }}
- name: OBJECT_STORAGE_ACCESS_KEY_ID
  value: {{ .Values.objectstorage.accessKey | quote }}
- name: OBJECT_STORAGE_SECRET_ACCESS_KEY
  value: {{ .Values.objectstorage.secretKey | quote }}
- name: OBJECT_STORAGE_ENDPOINT
  value: "http://{{ include "posthog.fullname" . }}-objectstorage:19000"
- name: SESSION_RECORDING_V2_S3_ENDPOINT
  value: "http://{{ include "posthog.fullname" . }}-seaweedfs:8333"
- name: SESSION_RECORDING_V2_S3_ACCESS_KEY_ID
  value: "any"
- name: SESSION_RECORDING_V2_S3_SECRET_ACCESS_KEY
  value: "any"
{{- end }}
- name: OBJECT_STORAGE_ENABLED
  value: "true"
{{- end }}
