{{/*
Copyright 2026 AlmaForge Project.
SPDX-License-Identifier: Apache-2.0
*/}}

{{- define "almaforge.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" -}}
{{- end }}

{{/* Leave room for suffixes on Services, ConfigMaps, and pod names. */}}
{{- define "almaforge.fullname" -}}
{{- if .Values.fullnameOverride -}}
{{- .Values.fullnameOverride | trunc 53 | trimSuffix "-" -}}
{{- else -}}
{{- $name := include "almaforge.name" . -}}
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
{{- define "almaforge.selectorLabels" -}}
app.kubernetes.io/name: {{ include "almaforge.name" . | quote }}
app.kubernetes.io/instance: {{ .Release.Name | quote }}
{{- end }}

{{- define "almaforge.serverSelectorLabels" -}}
{{- include "almaforge.selectorLabels" . }}
app.kubernetes.io/component: server
{{- end }}

{{- define "almaforge.etcdSelectorLabels" -}}
{{- include "almaforge.selectorLabels" . }}
app.kubernetes.io/component: etcd
{{- end }}

{{- define "almaforge.serviceAccountName" -}}
{{- if .Values.serviceAccount.create -}}
{{- default (include "almaforge.fullname" .) .Values.serviceAccount.name -}}
{{- else -}}
{{- required "serviceAccount.name is required when serviceAccount.create is false" .Values.serviceAccount.name -}}
{{- end -}}
{{- end }}

{{/* merge keeps the leftmost value of a shared key, so chart labels and
selectors win over commonLabels and upgrades keep selecting the server. */}}
{{- define "almaforge.labels" -}}
{{- $chart := dict
    "helm.sh/chart" (printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_")
    "app.kubernetes.io/version" (default .Chart.AppVersion .Values.image.tag)
    "app.kubernetes.io/component" "server"
    "app.kubernetes.io/part-of" (include "almaforge.name" .)
    "app.kubernetes.io/managed-by" .Release.Service -}}
{{- merge $chart (include "almaforge.selectorLabels" . | fromYaml) .Values.commonLabels | toYaml -}}
{{- end }}

{{- define "almaforge.etcdLabels" -}}
{{- $etcd := dict "app.kubernetes.io/component" "etcd" -}}
{{- merge $etcd (include "almaforge.labels" . | fromYaml) | toYaml -}}
{{- end }}

{{- define "almaforge.podLabels" -}}
{{- merge (include "almaforge.labels" . | fromYaml) .Values.podLabels | toYaml -}}
{{- end }}

{{/* The metrics listener is on when something is set up to read it. */}}
{{- define "almaforge.metricsEnabled" -}}
{{- if or .Values.integrations.prometheus.serviceMonitor.enabled .Values.integrations.prometheus.podAnnotations -}}
true
{{- end -}}
{{- end }}

{{- define "almaforge.advertiseHost" -}}
{{- if .Values.env.ALMA_ADVERTISE -}}
{{- (splitList ":" .Values.env.ALMA_ADVERTISE) | first -}}
{{- end -}}
{{- end }}

{{- define "almaforge.replicaCount" -}}
{{- if ne .Values.replicaCount nil -}}
{{- .Values.replicaCount -}}
{{- else -}}
3
{{- end -}}
{{- end }}

{{/* Check if an operator supplied a ClusterName drop-in. */}}
{{- define "almaforge.hasClusterName" -}}
{{- range $name, $content := .Values.configs -}}
{{- range $doc := splitList "\n---" $content -}}
{{- $parsed := fromYaml $doc -}}
{{- if kindIs "map" $parsed -}}
{{- if eq (dig "kind" "" $parsed) "ClusterName" -}}
true
{{- end -}}
{{- end -}}
{{- end -}}
{{- end -}}
{{- end }}

{{/* Parse each drop-in instead of matching its text. Missing an
operator's state backend is not a silent downgrade: the chart would add
its own, and almad rejects two state instances and refuses to start. */}}
{{- define "almaforge.hasStateStorageConfig" -}}
{{- if .Values.env.ALMA_STATE_URI -}}
true
{{- else -}}
{{- range $name, $content := .Values.configs -}}
{{- range $doc := splitList "\n---" $content -}}
{{- $parsed := fromYaml $doc -}}
{{- if kindIs "map" $parsed -}}
{{- if and (eq (dig "kind" "" $parsed) "StorageConfig") (eq (dig "metadata" "name" "" $parsed) "state") -}}
true
{{- end -}}
{{- end -}}
{{- end -}}
{{- end -}}
{{- end -}}
{{- end }}

{{/* Both bundled backends are switches an operator sets, never a mode the
chart infers. A contradiction stops the install and names the key to
change, because quietly dropping either side would either strand a
cluster with no state backend or run a second one nobody asked for. */}}
{{- define "almaforge.etcdEnabled" -}}
{{- if .Values.integrations.etcd.enabled -}}
{{- if include "almaforge.hasStateStorageConfig" . -}}
{{- fail "integrations.etcd.enabled is true and you already supply a state backend through configs or ALMA_STATE_URI. almad accepts one state instance: set integrations.etcd.enabled=false to keep yours" -}}
{{- end -}}
true
{{- else if not (include "almaforge.hasStateStorageConfig" .) -}}
{{- fail "integrations.etcd.enabled is false and no state backend is configured. An HA cluster cannot share state without one: add a StorageConfig named state to configs, set ALMA_STATE_URI, or set integrations.etcd.enabled=true" -}}
{{- end -}}
{{- end }}

{{- define "almaforge.pdbEnabled" -}}
{{- if eq .Values.podDisruptionBudget.enabled nil -}}
{{- if gt (int (include "almaforge.replicaCount" .)) 1 }}true{{ end -}}
{{- else if .Values.podDisruptionBudget.enabled -}}
true
{{- end -}}
{{- end }}

{{/* The bundled object store's own names and material. One pod serves one
volume over the S3 API, so almad writes session recordings to a
PersistentVolume without an external bucket. */}}
{{- define "almaforge.s3shimName" -}}
{{- printf "%s-s3shim" (include "almaforge.fullname" .) -}}
{{- end }}

{{- define "almaforge.s3shimSelectorLabels" -}}
{{- include "almaforge.selectorLabels" . }}
app.kubernetes.io/component: s3shim
{{- end }}

{{- define "almaforge.s3shimLabels" -}}
{{- $gw := dict "app.kubernetes.io/component" "s3shim" -}}
{{- merge $gw (include "almaforge.labels" . | fromYaml) | toYaml -}}
{{- end }}

{{/* Same contract as hasStateStorageConfig: an operator's own recordings
backend is never silently replaced, and almad rejects two recordings
instances. ALMA_RECORDINGS_URI selects the same backend through the
environment, so it counts too. */}}
{{- define "almaforge.hasRecordingsStorageConfig" -}}
{{- if .Values.env.ALMA_RECORDINGS_URI -}}
true
{{- else -}}
{{- range $name, $content := .Values.configs -}}
{{- range $doc := splitList "\n---" $content -}}
{{- $parsed := fromYaml $doc -}}
{{- if kindIs "map" $parsed -}}
{{- if and (eq (dig "kind" "" $parsed) "StorageConfig") (eq (dig "metadata" "name" "" $parsed) "recordings") -}}
true
{{- end -}}
{{- end -}}
{{- end -}}
{{- end -}}
{{- end -}}
{{- end }}

{{- define "almaforge.hasAuditStorageConfig" -}}
{{- if .Values.env.ALMA_AUDIT_URI -}}
true
{{- else -}}
{{- range $name, $content := .Values.configs -}}
{{- range $doc := splitList "\n---" $content -}}
{{- $parsed := fromYaml $doc -}}
{{- if kindIs "map" $parsed -}}
{{- if and (eq (dig "kind" "" $parsed) "StorageConfig") (eq (dig "metadata" "name" "" $parsed) "audit") -}}
true
{{- end -}}
{{- end -}}
{{- end -}}
{{- end -}}
{{- end -}}
{{- end }}

{{/* HA pods mount emptyDir, where a restart loses every recording. The
bundled s3shim provides S3-compatible persistent storage.
Unlike state, recordings have a working fallback: almad keeps them in
local files. Disabling the shim with no recordings backend is therefore a
documented choice rather than a broken cluster, and is not an error. */}}
{{- define "almaforge.s3shimEnabled" -}}
{{- if .Values.integrations.s3shim.enabled -}}
{{- if include "almaforge.hasRecordingsStorageConfig" . -}}
{{- fail "integrations.s3shim.enabled is true and you already supply a recordings backend through configs or ALMA_RECORDINGS_URI. almad accepts one recordings instance: set integrations.s3shim.enabled=false to keep yours" -}}
{{- end -}}
true
{{- end -}}
{{- end }}

{{- define "almaforge.s3shimSecretName" -}}
{{- default (include "almaforge.s3shimName" .) .Values.integrations.s3shim.existingSecret -}}
{{- end }}

{{/* The gateway's root S3 credentials, base64 as a Secret stores them.
Cached and looked up for the same reason as the TLS material: a fresh
random key on every render would rotate the credential out from under the
running gateway. */}}
{{- define "almaforge.s3shimCredentials" -}}
{{- $cached := index .Values "almaforgeS3shimCredsCache" -}}
{{- if not $cached -}}
{{- $existing := lookup "v1" "Secret" .Release.Namespace (include "almaforge.s3shimName" .) -}}
{{- if and $existing $existing.data (hasKey $existing.data "accessKey") (hasKey $existing.data "secretKey") -}}
{{- $cached = dict
    "accessKey" (index $existing.data "accessKey")
    "secretKey" (index $existing.data "secretKey") -}}
{{- else -}}
{{- $cached = dict
    "accessKey" (randAlphaNum 20 | b64enc)
    "secretKey" (randAlphaNum 40 | b64enc) -}}
{{- end -}}
{{- $_ := set .Values "almaforgeS3shimCredsCache" $cached -}}
{{- end -}}
{{- toYaml $cached -}}
{{- end }}

{{- define "almaforge.s3shimClaimName" -}}
{{- default (printf "%s-data" (include "almaforge.s3shimName" .)) .Values.integrations.s3shim.persistence.existingClaim -}}
{{- end }}

{{- define "almaforge.etcdPdbEnabled" -}}
{{- if include "almaforge.etcdEnabled" . -}}
{{- if eq .Values.integrations.etcd.podDisruptionBudget.enabled nil -}}
{{- if gt (int .Values.integrations.etcd.replicaCount) 1 }}true{{ end -}}
{{- else if .Values.integrations.etcd.podDisruptionBudget.enabled -}}
true
{{- end -}}
{{- end -}}
{{- end }}

{{/* The bundled etcd client endpoints, in the form both the state
drop-in and the readiness wait need. */}}
{{- define "almaforge.etcdClientEndpoints" -}}
{{- $etcdName := printf "%s-etcd" (include "almaforge.fullname" .) -}}
{{- $scheme := ternary "https" "http" (eq (include "almaforge.etcdTLSEnabled" .) "true") -}}
{{- $peers := list -}}
{{- range $i := until (int .Values.integrations.etcd.replicaCount) -}}
{{- $peers = append $peers (printf "%s://%s-%d.%s:2379" $scheme $etcdName $i $etcdName) -}}
{{- end -}}
{{- join "," $peers -}}
{{- end }}

{{- define "almaforge.etcdTLSEnabled" -}}
{{- if or .Values.integrations.etcd.tls.existingSecret .Values.integrations.certManager.internal.issuerName -}}
true
{{- end -}}
{{- end }}

{{/* etcd writes its member peer URLs into its data directory at bootstrap,
and --initial-cluster only applies to a first start. Turning internal TLS
on or off later therefore leaves members listening on one scheme and
dialing each other on the other, which costs quorum rather than failing
visibly. Catch the switch while the install can still be stopped. */}}
{{/* etcd membership is set at bootstrap: --initial-cluster lists the peers
and --initial-cluster-state is new. Lowering the replica count later
deletes members without removing them from the cluster first, so the
survivors lose quorum and the access plane goes down with them. Growing
one needs the same member add. Catch either while the install can still
be stopped. */}}
{{- define "almaforge.etcdMembershipGuard" -}}
{{- if include "almaforge.etcdEnabled" . -}}
{{- $want := int .Values.integrations.etcd.replicaCount -}}
{{- if eq (mod $want 2) 0 -}}
{{- fail (printf "integrations.etcd.replicaCount is %d. An even number of members raises the quorum without tolerating another failure: use an odd count" $want) -}}
{{- end -}}
{{- $sts := lookup "apps/v1" "StatefulSet" .Release.Namespace (printf "%s-etcd" (include "almaforge.fullname" .)) -}}
{{- if and $sts $sts.spec $sts.spec.replicas -}}
{{- $have := int $sts.spec.replicas -}}
{{- if ne $have $want -}}
{{- fail (printf "the bundled etcd cluster is running %d members and integrations.etcd.replicaCount is %d. Members are fixed at bootstrap, so changing the count here removes or adds a member without reconfiguring the cluster and costs quorum. Keep %d, or back up cluster state and reinstall at the new size" $have $want $have) -}}
{{- end -}}
{{- end -}}
{{- end -}}
{{- end }}

{{- define "almaforge.etcdTLSModeGuard" -}}
{{- if include "almaforge.etcdEnabled" . -}}
{{- $sts := lookup "apps/v1" "StatefulSet" .Release.Namespace (printf "%s-etcd" (include "almaforge.fullname" .)) -}}
{{- if and $sts $sts.spec -}}
{{- $had := false -}}
{{- range $v := $sts.spec.template.spec.volumes -}}
{{- if eq $v.name "etcd-tls" -}}
{{- $had = true -}}
{{- end -}}
{{- end -}}
{{- $want := eq (include "almaforge.etcdTLSEnabled" .) "true" -}}
{{- if and $had (not $want) -}}
{{- fail "the bundled etcd cluster was bootstrapped with TLS, and its members persist https peer URLs. Removing integrations.certManager.internal.issuerName now would leave the cluster without quorum. Keep the issuer, or back up cluster state, delete the etcd PVCs, and reinstall" -}}
{{- end -}}
{{- if and $want (not $had) -}}
{{- fail "the bundled etcd cluster was bootstrapped without TLS, and its members persist http peer URLs. Setting integrations.certManager.internal.issuerName now would leave the cluster without quorum. Back up cluster state, delete the etcd PVCs, and reinstall to adopt TLS" -}}
{{- end -}}
{{- end -}}
{{- end -}}
{{- end }}

{{- define "almaforge.etcdTLSSecretName" -}}
{{- .Values.integrations.etcd.tls.existingSecret | default (printf "%s-etcd-tls" (include "almaforge.fullname" .)) -}}
{{- end }}

{{- define "almaforge.s3shimTLSEnabled" -}}
{{- if or .Values.integrations.s3shim.tls.existingSecret .Values.integrations.certManager.internal.issuerName -}}
true
{{- end -}}
{{- end }}

{{- define "almaforge.s3shimTLSSecretName" -}}
{{- .Values.integrations.s3shim.tls.existingSecret | default (printf "%s-tls" (include "almaforge.s3shimName" .)) -}}
{{- end }}
