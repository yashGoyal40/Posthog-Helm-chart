{{/*
Image-related helpers
*/}}

{{/*
Get image registry prefix
*/}}
{{- define "posthog.imageRegistry" -}}
{{- if .Values.global.imageRegistry }}
{{- printf "%s/" .Values.global.imageRegistry }}
{{- else }}
{{- "" }}
{{- end }}
{{- end }}

{{/*
Get full image name
*/}}
{{- define "posthog.image" -}}
{{- printf "%s%s" (include "posthog.imageRegistry" .) .image }}
{{- end }}
