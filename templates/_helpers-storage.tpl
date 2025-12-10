{{/*
Object storage helpers
*/}}

{{/*
Get object storage secret name
*/}}
{{- define "posthog.objectStorageSecretName" -}}
{{- include "posthog.fullname" . }}-external-objectstorage
{{- end }}
