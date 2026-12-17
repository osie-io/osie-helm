{{/*
osie-api's application.yml: the API's ConfigMap and the upgrade Job's hook ConfigMap both render it.
*/}}
{{- define "osie.api.applicationYml" -}}
{{- $uiContext := (merge dict . .Values.ui) -}}
{{- $adminContext := (merge dict . .Values.admin) -}}
{{- $adminApiContext := (merge dict . .Values.adminApi) -}}
{{- $uiIssuerUri := include "osie.ui.oauth2IssuerUri" . | trim -}}
{{- $adminIssuerUri := include "osie.admin.oauth2IssuerUri" . | trim -}}
{{- $adminApiIssuerUri := include "osie.adminApi.oauth2IssuerUri" . | trim -}}
{{- $adminApiIssuers := list -}}
{{- with .Values.adminApi.oauth2 }}{{ $adminApiIssuers = .issuers | default list }}{{ end -}}
logging:
  level:
    root: {{ .Values.api.logLevel }}
osie:
  license:
    key: {{ .Values.license.key }}
  self:
    {{- if .Values.global.baseUrl }}
    base-url: {{ .Values.global.baseUrl }}
    {{- with .Values.api.baseUrl }}
    api-base-url: {{ . }}
    {{- end }}
    {{- with .Values.ui.baseUrl }}
    ui-base-url: {{ . }}
    {{- end }}
    {{- with .Values.admin.baseUrl }}
    admin-base-url: {{ . }}
    {{- end }}
    {{- else }}
    api-base-url: {{ include "osie.apiBaseUrl" . }}
    ui-base-url: {{ include "osie.uiUrl" . }}
    admin-base-url: {{ include "osie.adminUrl" . }}
    {{- end }}
    {{- if ne (include "osie.admin.path" .) "/osie_admin" }}
    admin-path: {{ include "osie.admin.path" . | quote }}
    {{- end }}
spring:
  rabbitmq:
    host: {{ include "osie.rabbitmq.host" . }}
    port: {{ include "osie.rabbitmq.port" . }}
    virtual-host: {{ include "osie.rabbitmq.vhost" . | quote }}
    {{- if include "osie.rabbitmq.tls" . }}
    ssl:
      enabled: true
      {{- if include "osie.rabbitmq.tlsCa" . }}
      bundle: rabbitmq
      {{- end }}
    {{- end }}
  {{- if include "osie.mongodb.tls" . }}
  data:
    mongodb:
      ssl:
        enabled: true
        {{- if include "osie.mongodb.tlsCa" . }}
        bundle: mongodb
        {{- end }}
  {{- end }}
  {{- if or (include "osie.mongodb.tlsCa" .) (include "osie.rabbitmq.tlsCa" .) }}
  ssl:
    bundle:
      pem:
        {{- if include "osie.mongodb.tlsCa" . }}
        mongodb:
          truststore:
            certificate: {{ printf "file:%s" (include "osie.mongodb.caFile" .) }}
        {{- end }}
        {{- if include "osie.rabbitmq.tlsCa" . }}
        rabbitmq:
          truststore:
            certificate: {{ printf "file:%s" (include "osie.rabbitmq.caFile" .) }}
        {{- end }}
  {{- end }}
auth:
  main:
    {{- if $uiIssuerUri }}
    oauth2:
      issuer-uri: {{ $uiIssuerUri }}
      client-id: {{ include "osie.oauth2ClientId" $uiContext | trim }}
    {{- else }} {}
    {{- end }}
  admin:
    {{- if $adminIssuerUri }}
    oauth2:
      issuer-uri: {{ $adminIssuerUri }}
      client-id: {{ include "osie.oauth2ClientId" $adminContext | trim }}
      {{- with .Values.admin.oauth2.rolesClaim }}
      roles-claim: {{ . }}
      {{- end }}
      {{- with .Values.admin.oauth2.roleMappings }}
      role-mappings:
        {{- toYaml . | nindent 8 }}
      {{- end }}
    {{- else }} {}
    {{- end }}
  admin-api:
    {{- if or $adminApiIssuerUri $adminApiIssuers }}
    oauth2:
      {{- if $adminApiIssuerUri }}
      issuer-uri: {{ $adminApiIssuerUri }}
      client-id: {{ include "osie.oauth2ClientId" $adminApiContext | trim }}
      {{- end }}
      {{- with $adminApiIssuers }}
      issuers:
        {{- range $i, $issuer := . }}
        - issuer-uri: {{ required (printf "adminApi.oauth2.issuers[%d].issuerUri is required" $i) $issuer.issuerUri | quote }}
          clients:
            {{- if not $issuer.clients }}
            {{- fail (printf "adminApi.oauth2.issuers[%d].clients must list at least one client" $i) }}
            {{- end }}
            {{- range $j, $client := $issuer.clients }}
            - client-id: {{ required (printf "adminApi.oauth2.issuers[%d].clients[%d].clientId is required" $i $j) $client.clientId | quote }}
              audience: {{ required (printf "adminApi.oauth2.issuers[%d].clients[%d].audience is required" $i $j) $client.audience | quote }}
              {{- with $client.permissions }}
              permissions:
                {{- toYaml . | nindent 16 }}
              {{- end }}
            {{- end }}
        {{- end }}
      {{- end }}
    {{- else }} {}
    {{- end }}
{{- if .Values.sentry.dsn }}
sentry:
  traces-sample-rate: 1.0
  dsn: {{ .Values.sentry.dsn }}
{{- end }}
{{- if .Values.smtp.enabled }}
smtp:
  host: {{ required ".Values.smtp.host is required" .Values.smtp.host }}
  port: {{ required ".Values.smtp.port is required" .Values.smtp.port }}
  displayName: {{ .Values.smtp.fromDisplayName }}
  email: {{ required ".Values.smtp.from  is required" .Values.smtp.from }}
{{- if .Values.smtp.auth }}
  username: {{ required ".Values.smtp.user is required" .Values.smtp.user }}
  password: {{ required ".Values.smtp.password is required" .Values.smtp.password }}
{{- end }}
{{- end }}
management:
  health:
    readinessstate:
      enabled: true
    livenessstate:
      enabled: true
  endpoint:
    health:
      show-components: always
      show-details: always
  endpoints:
    web:
      exposure:
        include: "*"
  server:
    port: 8081
server:
  port: 8080
{{- end -}}
