{{/*
Copyright 2026 AlmaForge Project.
SPDX-License-Identifier: Apache-2.0
*/}}

{{- define "almaforge-agent.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" -}}
{{- end }}

{{/* The metrics listener is on when something is set up to read it. */}}
{{- define "almaforge-agent.metricsEnabled" -}}
{{- if or .Values.integrations.prometheus.serviceMonitor.enabled .Values.integrations.prometheus.podAnnotations -}}
true
{{- end -}}
{{- end }}

{{- define "almaforge-agent.fullname" -}}
{{- if .Values.fullnameOverride -}}
{{- .Values.fullnameOverride | trunc 53 | trimSuffix "-" -}}
{{- else -}}
{{- $name := include "almaforge-agent.name" . -}}
{{- if contains $name .Release.Name -}}
{{- .Release.Name | trunc 53 | trimSuffix "-" -}}
{{- else -}}
{{- printf "%s-%s" .Release.Name $name | trunc 53 | trimSuffix "-" -}}
{{- end -}}
{{- end -}}
{{- end }}

{{/* Quoted because a legal release name such as true, false or null would
otherwise render as a YAML boolean or null, and a label value has to be a
string. These also round-trip through fromYaml in the labels helper. */}}
{{- define "almaforge-agent.selectorLabels" -}}
app.kubernetes.io/name: {{ include "almaforge-agent.name" . | quote }}
app.kubernetes.io/instance: {{ .Release.Name | quote }}
app.kubernetes.io/component: agent
{{- end }}

{{- define "almaforge-agent.labels" -}}
{{- $chart := dict
    "helm.sh/chart" (printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_")
    "app.kubernetes.io/version" (default .Chart.AppVersion .Values.image.tag)
    "app.kubernetes.io/part-of" "almaforge"
    "app.kubernetes.io/managed-by" .Release.Service -}}
{{- merge $chart (include "almaforge-agent.selectorLabels" . | fromYaml) .Values.commonLabels | toYaml -}}
{{- end }}

{{- define "almaforge-agent.podLabels" -}}
{{- merge (include "almaforge-agent.labels" . | fromYaml) .Values.podLabels | toYaml -}}
{{- end }}

{{- define "almaforge-agent.serviceAccountName" -}}
{{- if .Values.serviceAccount.create -}}
{{- default (include "almaforge-agent.fullname" .) .Values.serviceAccount.name -}}
{{- else -}}
{{- required "serviceAccount.name is required when serviceAccount.create is false" .Values.serviceAccount.name -}}
{{- end -}}
{{- end }}

{{- define "almaforge-agent.pdbEnabled" -}}
{{- if eq .Values.podDisruptionBudget.enabled nil -}}
{{- if gt (int .Values.replicaCount) 1 }}true{{ end -}}
{{- else if .Values.podDisruptionBudget.enabled -}}
true
{{- end -}}
{{- end }}

{{- define "almaforge-agent.clusterName" -}}
{{- default (include "almaforge-agent.fullname" .) .Values.clusterName -}}
{{- end }}

{{- define "almaforge-agent.kubeTargetEnabled" -}}
{{- if ne (toString (default "true" .Values.env.ALMA_KUBERNETES_SERVICE)) "false" -}}
true
{{- end -}}
{{- end }}

{{- define "almaforge-agent.hasConfig" -}}
{{- if or .Values.configs (include "almaforge-agent.kubeTargetEnabled" .) -}}
true
{{- end -}}
{{- end }}
