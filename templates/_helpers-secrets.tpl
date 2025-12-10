{{/*
Secret and encryption helpers
*/}}

{{/*
Generate secret key if not provided
Uses existing secret from cluster if available, otherwise generates new one
This ensures secrets are preserved across Helm upgrades
*/}}
{{- define "posthog.secretKey" -}}
{{- if .Values.global.secretKey }}
{{- .Values.global.secretKey }}
{{- else }}
{{- $existingSecret := lookup "v1" "Secret" .Release.Namespace (printf "%s-secrets" (include "posthog.fullname" .)) }}
{{- if and $existingSecret $existingSecret.data (hasKey $existingSecret.data "secret-key") }}
{{- index $existingSecret.data "secret-key" | b64dec }}
{{- else }}
{{- randAlphaNum 56 }}
{{- end }}
{{- end }}
{{- end }}

{{/*
Generate encryption salt keys if not provided
*/}}
{{- define "posthog.encryptionSaltKeys" -}}
{{- if .Values.global.encryptionSaltKeys }}
{{- .Values.global.encryptionSaltKeys }}
{{- else }}
{{- randAlphaNum 32 }}
{{- end }}
{{- end }}
