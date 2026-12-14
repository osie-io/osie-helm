{{/*
What osie-api's StatefulSet and its upgrade Job share: the container's environment, its mounts and the volumes behind them.
*/}}
{{- define "osie.api.env" -}}
- name: SPRING_RABBITMQ_USERNAME
  {{ include "osie.rabbitmq.usernameEnv" . | nindent 2 }}
- name: SPRING_RABBITMQ_PASSWORD
  valueFrom:
    secretKeyRef:
      name: {{ include "osie.rabbitmq.secretName" . }}
      key: {{ include "osie.rabbitmq.secretPasswordKey" . }}
{{- if (eq .Values.encryption.provider "bcrypt") }}
- name: OSIE_ENCRYPTION_DEFAULT_KEY
  valueFrom:
    secretKeyRef:
      name: {{ include "osie.bcrypt.secretName" . }}
      key: {{ include "osie.bcrypt.secretKey" . }}
{{- end }}
- name: MONGODB_HOSTS
  value: {{ include "osie.mongodb.hosts" . | quote }}
- name: MONGODB_USER
  {{ include "osie.mongodb.usernameEnv" . | nindent 2 }}
- name: MONGODB_DATABASE
  value: {{ .Values.externalMongodb.database | quote }}
- name: MONGODB_PASSWORD
  valueFrom:
    secretKeyRef:
      name: {{ include "osie.mongodb.secretName" . }}
      key: {{ include "osie.mongodb.secretKey" .}}
- name: SPRING_DATA_MONGODB_URI
  value: "mongodb://$(MONGODB_USER):$(MONGODB_PASSWORD)@$(MONGODB_HOSTS)/$(MONGODB_DATABASE){{ with include "osie.mongodb.queryParams" . }}?{{ . }}{{ end }}"
- name: SPRING_DATA_MONGODB_DATABASE
  value: "$(MONGODB_DATABASE)"
{{- if .extraEnvVars }}
{{ include "common.tplvalues.render" (dict "value" .extraEnvVars "context" .) }}
{{- end }}
{{- end -}}

{{- define "osie.api.volumeMounts" -}}
- name: osie-api-config
  mountPath: /opt/osie/api/application.yml
  subPath: application.yml
{{- with (include "osie.externalTls.volumeMounts" . | trim) }}
{{ . }}
{{- end }}
{{- if .extraVolumeMounts }}
{{ include "common.tplvalues.render" (dict "value" .extraVolumeMounts "context" .) }}
{{- end }}
{{- end -}}

{{/*
Takes (dict "context" $apiContext "configMap" <name of the ConfigMap holding application.yml>).
*/}}
{{- define "osie.api.volumes" -}}
- name: osie-api-config
  configMap:
    name: {{ .configMap }}
{{- with (include "osie.externalTls.volumes" .context | trim) }}
{{ . }}
{{- end }}
{{- if .context.extraVolumes }}
{{ include "common.tplvalues.render" (dict "value" .context.extraVolumes "context" .context) }}
{{- end }}
{{- end -}}
