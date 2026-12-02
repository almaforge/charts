<!--
Copyright 2026 AlmaForge Project.
SPDX-License-Identifier: Apache-2.0
-->

<!-- cspell:ignore Versity -->

# AlmaForge Cluster Helm Chart

This chart installs the AlmaForge high-availability control plane cluster (Auth and Proxy services) behind a TCP LoadBalancer Service.

By default, it deploys a 3-replica HA cluster backed by an in-cluster bundled `etcd` StatefulSet for cluster state and a bundled S3-compatible shim (Versity Gateway) for session recordings. Operators can alternatively connect external enterprise storage backends (such as AWS DynamoDB / S3, GCP Firestore / Cloud Storage, or self-hosted etcd).

The cluster runs as UID 65532 and satisfies the Kubernetes `restricted` Pod Security Standard (PSS). It supports both `amd64` and `arm64` nodes.

Coming from Teleport? See the [Teleport migration guide](https://almaforge.com/migrate/teleport/). AlmaForge is a self-hosted Teleport alternative with short-lived certificates, reverse tunnels, label-based RBAC, session replay, audit logs, OIDC SSO, and just-in-time access requests out of the box, with zero telemetry.

## Quick Start

```sh
# 1. Add the AlmaForge Helm repository
helm repo add almaforge https://get.almaforge.com/helm
helm repo update almaforge

# 2. Download the reference values file
curl -fsSL -O https://almaforge.com/examples/kubernetes/cluster/cluster-values.yaml

# 3. Install the AlmaForge cluster
helm upgrade --install almaforge almaforge/almaforge \
  --namespace almaforge --create-namespace \
  -f cluster-values.yaml
```

See the [Kubernetes Deployment Guide](https://almaforge.com/deployment/kubernetes/) for end-to-end guidance on DNS, TLS certificates, IdP SSO integration, and disaster recovery.

## Configuration Model

The chart passes configuration to `almad` the same two canonical ways a Linux host does:

- **Environment variables (`env` / `envFrom`)**:
  - `env` accepts any variable documented in the [Environment Reference](https://almaforge.com/reference/environment/) (e.g. `ALMA_ADVERTISE: "almaforge.example.com:443"`). Values must be quoted strings.
  - `envFrom` loads credentials securely from existing Kubernetes Secrets or ConfigMaps without exposing secrets in Helm release history.
- **Resource drop-ins (`configs`)**:
  - Accepts declarative YAML manifests (e.g. `OIDCConnector`, `StorageConfig`, `Role`) keyed by filename.
  - Manifests mount into `/etc/almaforge/almad.d/` with mode `0440`.
  - Drop-ins support `${env:VARIABLE}` placeholders populated from `env` or `envFrom`. See [Declarative Configuration](https://almaforge.com/reference/configuration/) for resource schemas.

Every value accepted by this chart is documented in the [Helm Values Reference](https://almaforge.com/reference/helm/).

## Architecture & Storage

- **Local Scratch State**: Each cluster pod mounts an ephemeral `emptyDir` for scratch data.
- **Cluster State**: Handled by the bundled 3-member `etcd` StatefulSet, which runs mTLS once `integrations.certManager.internal.issuerName` names an issuer and plaintext inside the namespace until then, or by an external backend configured via `ALMA_STATE_URI` or `configs` (`StorageConfig` named `state`).
- **Session Recordings**: Handled by the bundled S3-compatible gateway (`versitygw`) on a PersistentVolume, or by an external S3-compatible bucket via `ALMA_RECORDINGS_URI` or `configs` (`StorageConfig` named `recordings`).
- **Pod Identity**: Pod rotation and node certificates are stored in a cluster-managed Secret named `<pod-name>-state`.

## TLS Certificates

Kubernetes deployments require a valid TLS certificate for the public endpoint. Choose one of:

1. **cert-manager (Recommended)**: Set `integrations.certManager.external.issuerName` to your ClusterIssuer.
2. **Existing Secret**: Set `tls.secretName` to a pre-created `kubernetes.io/tls` Secret.
3. **Values / Files**: Pass certificates directly via `--set-file tls.cert=tls.crt --set-file tls.key=tls.key`.

## Upgrades & Uninstallation

- Upgrades proceed without downtime using a rolling update strategy managed by a `PodDisruptionBudget`.
- `helm uninstall` retains persistent storage (the `etcd` PVCs, S3 shim PVC, and process identity Secrets). Reinstalling with the same release name and namespace re-attaches to existing state.
