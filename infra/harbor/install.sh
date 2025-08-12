#!/usr/bin/env bash
set -euo pipefail

# Simple installer for Harbor via Helm using the values in this repo.
# Usage: ./infra/harbor/install.sh [namespace]

NS=${1:-harbor}

if ! command -v helm >/dev/null 2>&1; then
  echo "helm not found; please install Helm." >&2
  exit 1
fi

if ! kubectl get ns "$NS" >/dev/null 2>&1; then
  kubectl create ns "$NS"
fi

helm repo add harbor https://helm.goharbor.io >/dev/null
helm repo update >/dev/null

VALUES_FILE="$(dirname "$0")/values.yaml"
if [[ ! -f "$VALUES_FILE" ]]; then
  echo "Expected $VALUES_FILE. Copy values.example.yaml to values.yaml and customize it." >&2
  exit 1
fi

RELEASE=${RELEASE:-harbor}

set -x
helm upgrade --install "$RELEASE" harbor/harbor -n "$NS" -f "$VALUES_FILE"
set +x

echo "Waiting for Harbor pods to be ready..."
kubectl rollout status deploy "$RELEASE"-core -n "$NS" --timeout=10m || true

echo "Done. Verify Ingress and DNS, then open your externalURL."
