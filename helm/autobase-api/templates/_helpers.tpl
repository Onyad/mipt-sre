{{/*
============================================
HELPER FUNCTIONS FOR AUTOBASE API CHART
============================================
*/}}

{{/*
Chart name helper
Returns the name of the chart
*/}}
{{- define "autobase-api.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Full name helper
Creates a fully qualified app name
Example: autobase-api-autobase
*/}}
{{- define "autobase-api.fullname" -}}
    {{- if .Values.fullnameOverride }}
        {{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
    {{- else }}
        {{- $name := default .Chart.Name .Values.nameOverride }}
        {{- if contains $name .Release.Name }}
            {{- .Release.Name | trunc 63 | trimSuffix "-" }}
        {{- else }}
            {{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" }}
        {{- end }}
    {{- end }}
{{- end }}

{{/*
Chart label helper
Creates chart name and version label
Example: autobase-api-0.1.0
*/}}
{{- define "autobase-api.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels helper
Returns standard Kubernetes labels
*/}}
{{- define "autobase-api.labels" -}}
helm.sh/chart: {{ include "autobase-api.chart" . }}
{{ include "autobase-api.selectorLabels" . }}
    {{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
    {{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
    {{- with .Values.commonLabels }}
{{ toYaml . }}
    {{- end }}
{{- end }}

{{/*
Selector labels helper
Returns labels for pod selection
*/}}
{{- define "autobase-api.selectorLabels" -}}
app.kubernetes.io/name: {{ include "autobase-api.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Service account name helper
Returns the name of the service account to use
*/}}
{{- define "autobase-api.serviceAccountName" -}}
    {{- if .Values.serviceAccount.create }}
        {{- default (include "autobase-api.fullname" .) .Values.serviceAccount.name }}
    {{- else }}
        {{- default "default" .Values.serviceAccount.name }}
    {{- end }}
{{- end }}