#!/usr/bin/env bash
set -euo pipefail

# Reset Harbor admin password by calling Harbor API in the core pod.
# Usage: ./infra/harbor/reset_admin.sh <old_password> <new_password> [namespace]
# Example: ./infra/harbor/reset_admin.sh 'Old#Pass' 'admin' harbor

OLD=${1:?old password required}
NEW=${2:?new password required}
NS=${3:-harbor}

say(){ echo "[harbor-reset] $*"; }

POD=$(kubectl -n "$NS" get pods -l app=harbor,component=core -o jsonpath='{.items[0].metadata.name}')
if [[ -z "${POD}" ]]; then
  say "harbor-core pod not found in namespace $NS" >&2
  exit 1
fi
say "core pod: $POD"

# Verify current credentials
CODE=$(kubectl -n "$NS" exec "$POD" -- sh -lc \
  "curl -sS -o /dev/null -w '%{http_code}' -u admin:'${OLD}' http://127.0.0.1:8080/api/v2.0/users/current")
if [[ "$CODE" != "200" ]]; then
  say "current admin password invalid (HTTP $CODE)" >&2
  exit 2
fi
say "current admin password verified"

# Loosen password policy to allow weak passwords (temporarily)
say "temporarily relaxing password policy"
kubectl -n "$NS" exec "$POD" -- sh -lc \
  "curl -sS -o /dev/null -w '%{http_code}\n' -u admin:'${OLD}' -X PUT -H 'Content-Type: application/json' \
     -d '{\"password_settings\":{\"require_number\":false,\"require_uppercase\":false,\"require_lowercase\":false,\"require_special_character\":false,\"min_len\":1}}' \
     http://127.0.0.1:8080/api/v2.0/configurations" | grep -E '^(200|201|204)$' >/dev/null || say "policy relax response non-2xx (ignored)"

# Change password
say "changing password"
kubectl -n "$NS" exec "$POD" -- sh -lc \
  "curl -sS -o /dev/null -w '%{http_code}\n' -u admin:'${OLD}' -X PUT -H 'Content-Type: application/json' \
     -d '{\"new_password\":\"'"${NEW}"'\",\"old_password\":\"'"${OLD}"'\"}' \
     http://127.0.0.1:8080/api/v2.0/users/1/password" | grep -E '^(200|201|204)$' >/dev/null && say "password changed" || { say "password change failed"; exit 3; }

# Verify new password
CODE=$(kubectl -n "$NS" exec "$POD" -- sh -lc \
  "curl -sS -o /dev/null -w '%{http_code}' -u admin:'${NEW}' http://127.0.0.1:8080/api/v2.0/users/current")
if [[ "$CODE" != "200" ]]; then
  say "new admin password verification failed (HTTP $CODE)" >&2
  exit 4
fi
say "new admin password verified"

# Restore stronger policy
say "restoring stronger password policy"
kubectl -n "$NS" exec "$POD" -- sh -lc \
  "curl -sS -o /dev/null -w '%{http_code}\n' -u admin:'${NEW}' -X PUT -H 'Content-Type: application/json' \
     -d '{\"password_settings\":{\"require_number\":true,\"require_uppercase\":true,\"require_lowercase\":true,\"require_special_character\":true,\"min_len\":8}}' \
     http://127.0.0.1:8080/api/v2.0/configurations" | grep -E '^(200|201|204)$' >/dev/null || say "policy restore response non-2xx (ignored)"

say "done"
