#!/usr/bin/env bash
set -euo pipefail

# Exclude the 3 Longhorn disks with the least free space from scheduling.
# It patches nodes.longhorn.io to set spec.disks[<uuid>].allowScheduling=false.
# Requirements: kubectl, jq
# Usage:
#   DRY_RUN=1 ./infra/longhorn/exclude_low_space_disks.sh         # preview changes
#   ./infra/longhorn/exclude_low_space_disks.sh                   # apply changes
#   COUNT=5 ./infra/longhorn/exclude_low_space_disks.sh           # exclude N disks (default 3)
#   NAMESPACE=longhorn-system COUNT=3 ./infra/longhorn/exclude_low_space_disks.sh

NAMESPACE=${NAMESPACE:-longhorn-system}
COUNT=${COUNT:-3}
DRY_RUN=${DRY_RUN:-0}

say() { echo "[longhorn-exclude] $*"; }

if ! command -v jq >/dev/null 2>&1; then
  say "jq is required. Install jq and retry." >&2
  exit 1
fi

say "Collecting Longhorn node disks from namespace $NAMESPACE ..."
JSON=$(kubectl -n "$NAMESPACE" get nodes.longhorn.io -o json)

# Build a list of disks across nodes with free space
# Output TSV: avail_bytes\tnode\tuuid\tpath\tmax_bytes
MAP=$(echo "$JSON" | jq -r '
  .items[] as $n |
  ($n.status.diskStatus // {}) | to_entries[] as $d |
  ($n.spec.disks[$d.key] // {}) as $sd |
  [ ($d.value.storageAvailable // 0), ($n.metadata.name), ($d.key), ($sd.path // "unknown"), ($d.value.storageMaximum // 0) ] | @tsv
')

if [[ -z "$MAP" ]]; then
  say "No disks found via nodes.longhorn.io; is Longhorn installed in $NAMESPACE?" >&2
  exit 2
fi

# Sort by available ascending and pick COUNT
SELECTED=$(echo "$MAP" | sort -n -k1,1 | head -n "$COUNT")

say "Selected disks to exclude (lowest free space first):"
printf "%s\n" "$SELECTED" | awk -F"\t" '{printf "- avail=%s bytes node=%s uuid=%s path=%s max=%s\n", $1,$2,$3,$4,$5}'

if [[ "$DRY_RUN" == "1" ]]; then
  say "DRY_RUN=1 set; no changes will be applied."
  exit 0
fi

apply_node_patch() {
  local node="$1"
  local uuids="$2"  # space-separated uuid list
  say "Patching node $node to disable scheduling on: $uuids"
  kubectl -n "$NAMESPACE" get nodes.longhorn.io "$node" -o json | \
    jq --arg uuids "$uuids" '
      .spec.disks |= (
        ( . // {} )
        | to_entries
        | map(
            .key as $k |
            if ( ($uuids | split(" ")) | index($k) ) then
              .value.allowScheduling = false | .
            else . end
          )
        | from_entries
      )
    ' | kubectl -n "$NAMESPACE" apply -f - >/dev/null
}

TMP=$(mktemp)
printf "%s\n" "$SELECTED" > "$TMP"

for NODE in $(awk -F"\t" '{print $2}' "$TMP" | sort -u); do
  UUIDS=$(awk -F"\t" -v n="$NODE" '$2==n {print $3}' "$TMP" | xargs)
  apply_node_patch "$NODE" "$UUIDS"
  say "Patched node $NODE"
done

rm -f "$TMP"
say "Done. New volumes/replicas will not schedule on those disks. Existing replicas remain until evicted."

say "Optional: To proactively move data away, use Longhorn UI (Disks -> Evict) on the same disks."
