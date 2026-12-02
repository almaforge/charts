<!--
Copyright 2026 AlmaForge Project.
SPDX-License-Identifier: Apache-2.0
-->

# AlmaForge Helm Charts

[AlmaForge](https://almaforge.com) is a self-hosted platform for secure
access to servers, databases, Kubernetes clusters, applications, and APIs.
Control who can connect, to what, and for how long. Review audit events and
replay recorded terminal sessions.

This repository holds the Helm charts that deploy AlmaForge on Kubernetes:

| Chart | Installs |
|---|---|
| [`almaforge`](almaforge/) | The high-availability control plane (Auth and Proxy) behind a LoadBalancer, with bundled etcd for cluster state and an S3-compatible gateway for session recordings |
| [`almaforge-agent`](almaforge-agent/) | An in-cluster agent that connects the cluster, its internal applications, and its databases to AlmaForge over one outbound TLS connection |

Both charts run on `amd64` and `arm64` nodes and satisfy the Kubernetes
`restricted` Pod Security Standard.

## Coming from Teleport?

Check out the [Teleport migration guide](https://almaforge.com/migrate/teleport/).
AlmaForge is a self-hosted Teleport alternative with short-lived
certificates, reverse tunnels, label-based RBAC, session replay, audit logs,
and familiar CLI workflows. Enterprise OIDC SSO and just-in-time access
requests ship out of the box, with zero telemetry and no SaaS dependency.
AlmaForge also ships APT and YUM repositories, Linux and macOS binaries,
Docker images, and a Terraform provider so you can run it anywhere in your
infrastructure.

## Install

```sh
helm repo add almaforge https://get.almaforge.com/helm
helm repo update almaforge

curl -fsSL -O https://almaforge.com/examples/kubernetes/cluster/cluster-values.yaml
helm upgrade --install almaforge almaforge/almaforge \
  --namespace almaforge --create-namespace \
  -f cluster-values.yaml
```

The [Kubernetes deployment guide](https://almaforge.com/deployment/kubernetes/)
covers DNS, TLS certificates, SSO, and disaster recovery. Every chart value
is documented in the [Helm values reference](https://almaforge.com/reference/helm/).

## Versions

This repository gets a new commit and a `vX.Y.Z` tag when an AlmaForge
release or chart update changes the charts. Each chart pins the AlmaForge
release it deploys in `appVersion`. Every release, including those that
leave the charts unchanged, is published to `https://get.almaforge.com/helm`.

## Contributing

CI updates this repository automatically, so we cannot take pull
requests here. Please report bugs and request features in
[GitHub Issues](https://github.com/almaforge/charts/issues). We respond to
every issue.

## License

The charts are licensed under the [Apache License 2.0](LICENSE). The
AlmaForge software they deploy is licensed separately. See
[almaforge.com/license](https://almaforge.com/license/).
