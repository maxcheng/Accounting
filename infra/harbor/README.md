Harbor on Kubernetes (Helm)

This folder contains a ready-to-use values file and helper commands to deploy Harbor on your cluster.

Prerequisites
- Kubernetes cluster reachable via kubectl
- Ingress controller (Traefik or ingress-nginx). Example values are set for Traefik.
- DNS records for your Harbor domain pointing to your ingress (e.g., harbor.example.com)
- If using cert-manager: have a ClusterIssuer and adjust annotations/values accordingly
- A StorageClass (defaults assume `longhorn`)

Quick start (Traefik + ACME)
1) Ensure Traefik is configured with:
   - entrypoint: websecure
   - a certresolver named `letsencrypt` (or change annotations/values)
2) Edit values.yaml:
   - externalURL and expose.ingress.hosts.core
   - harborAdminPassword
   - storage class sizes if needed
3) Install:

```
helm repo add harbor https://helm.goharbor.io
helm repo update
kubectl create ns harbor || true
helm upgrade --install harbor harbor/harbor -n harbor -f infra/harbor/values.yaml
```

cert-manager users
- Use `values.example.yaml` as a base; set `expose.tls.certSource: secret` and add cert-manager annotations to the ingress block. Provide/let cert-manager create the TLS secret.

Uninstall
```
helm uninstall harbor -n harbor
# PVCs retained due to resourcePolicy: keep; delete manually to purge data.
```
