{{/*
Sidecar container helpers
*/}}

{{/*
Kafka port-forward sidecar - forwards localhost:9092 to external Kafka
Makes external Kafka accessible at localhost:9092 within the pod
*/}}
{{- define "posthog.sidecar.kafkaPortForward" -}}
{{- if and .Values.external.kafka.enabled (not .Values.kafka.enabled) }}
{{- $kafkaHosts := .Values.external.kafka.hosts | trim }}
{{- $firstBroker := index (splitList "," $kafkaHosts) 0 }}
{{- $kafkaHost := index (splitList ":" $firstBroker) 0 }}
{{- $kafkaPort := index (splitList ":" $firstBroker) 1 | default "9092" }}
- name: kafka-proxy
  image: alpine/socat:1.8.0.0
  args:
    - "TCP-LISTEN:9092,fork,reuseaddr"
    - "TCP:{{ $kafkaHost }}:{{ $kafkaPort }}"
  ports:
    - containerPort: 9092
      name: kafka-proxy
{{- end }}
{{- end }}
