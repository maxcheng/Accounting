#!/usr/bin/env bash
set -euo pipefail

NS=${1:-harbor}

say() { echo "[harbor-preflight] $*"; }

say "Kubernetes version:"
if kubectl version --short >/dev/null 2>&1; then
  kubectl version --short || true
else
  kubectl version --client --output=yaml 2>/dev/null || kubectl version || true
fi

say "Checking ingress controller..."
if kubectl get po -A | grep -qE 'traefik|ingress-nginx|haproxy'; then
  say "Ingress controller detected"
else
  say "No known ingress controller detected. Install Traefik or ingress-nginx first."
fi

say "Checking cert-manager (optional when Traefik handles ACME)..."
if kubectl get pods -A | grep -q cert-manager; then
  say "cert-manager detected"
else
  say "cert-manager not found. That's fine if Traefik issues TLS via ACME."
fi

say "Checking storage classes..."
kubectl get storageclass || true

say "Checking namespace $NS..."
kubectl get ns "$NS" >/dev/null 2>&1 || say "Namespace $NS will be created by installer"

say "If everything looks good, run: ./infra/harbor/install.sh $NS"
