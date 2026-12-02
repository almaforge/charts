<!--
Copyright 2026 AlmaForge Project.
SPDX-License-Identifier: Apache-2.0
-->

# AlmaForge Agent Helm Chart

This chart installs the AlmaForge in-cluster agent (`almad`) to provide secure, identity-aware access to Kubernetes clusters, web applications, and databases.

The agent connects outbound to your AlmaForge cluster proxy over a single TLS connection, eliminating the need to expose inbound ports or manage public IPs for your internal workloads.

Coming from Teleport? See the [Teleport migration guide](https://almaforge.com/migrate/teleport/). AlmaForge is a self-hosted Teleport alternative with short-lived certificates, reverse tunnels, label-based RBAC, session replay, audit logs, OIDC SSO, and just-in-time access requests out of the box, with zero telemetry.

## Quick Start

### 1. In-Cluster Kubernetes Join (Recommended)

When connecting the same Kubernetes cluster where the agent runs, the agent can authenticate using Kubernetes Workload Identity without static credentials:

```bash
helm repo add almaforge https://get.almaforge.com/helm
helm repo update almaforge

helm upgrade --install almaforge-agent almaforge/almaforge-agent \
  --namespace almaforge --create-namespace \
  --set env.ALMA_PROXY=almaforge.example.com:443 \
  --set env.ALMA_JOIN_METHOD=kubernetes \
  --set env.ALMA_CLIENT_ID=prod-k8s \
  --set env.ALMA_MATCH_LABELS='cluster=prod' \
  --set clusterName=prod-cluster \
  --wait
```

The chart automatically registers the in-cluster Kubernetes target in AlmaForge using `clusterName` and applies `labels` for RBAC matching.

### 2. Static Join Token

To join using an invitation or bot token, keep the secret in a Kubernetes Secret:

```bash
kubectl create namespace almaforge

kubectl -n almaforge create secret generic almaforge-join \
  --from-literal=ALMA_CLIENT_ID=prod-agent \
  --from-literal=ALMA_CLIENT_SECRET=<join-token>

helm upgrade --install almaforge-agent almaforge/almaforge-agent \
  --namespace almaforge \
  --set env.ALMA_PROXY=almaforge.example.com:443 \
  --set 'envFrom[0].secretRef.name=almaforge-join' \
  --set env.ALMA_MATCH_LABELS='cluster=prod' \
  --wait
```

## Declarative Target Configuration

In addition to connecting the local Kubernetes API, the agent can discover and publish internal web apps and databases using drop-in resources under `configs`:

```yaml
# agent-targets.yaml
configs:
  k8s.yaml: |
    apiVersion: almaforge.com/v1
    kind: KubernetesTarget
    metadata:
      name: prod-k8s
    spec:
      labels:
        env: prod
  apps.yaml: |
    apiVersion: almaforge.com/v1
    kind: AppTarget
    metadata:
      name: grafana
    spec:
      uri: http://grafana.monitoring.svc.cluster.local:3000
      publicAddr: grafana.almaforge.example.com
```

Apply targets with:

```bash
helm upgrade --install almaforge-agent almaforge/almaforge-agent \
  --namespace almaforge --reuse-values \
  -f agent-targets.yaml
```

## Documentation & References

- [Kubernetes Access Guide](https://almaforge.com/access/kubernetes/): Step-by-step tutorial for in-cluster and remote agents.
- [Helm Values Reference](https://almaforge.com/reference/helm/#agent-chart): Complete values specification for the agent chart.
- [Declarative Configuration](https://almaforge.com/reference/configuration/): Schema reference for `KubernetesTarget`, `AppTarget`, and `DatabaseTarget`.
- [Reference Values File](https://almaforge.com/examples/kubernetes/in-cluster-agent/agent-values.yaml): Downloadable values file for the in-cluster agent.
