#!/usr/bin/bash
# Merge the personal image rule with the active policy, leaving other scopes intact.
set -euo pipefail
image=ghcr.io/jedace07/aurora-personal
here=$(dirname "$(realpath "$0")")
base=/etc/containers/policy.json
if [[ ! -f $base ]]; then
    base=/usr/share/containers/policy.json
fi

# An optional empty output directory lets us test the policy before installing it.
out=${1:-/etc/containers}
mkdir -p "$out/registries.d"
tmp=$(mktemp -d "$out/.aurora-signing.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT

jq -e --arg image "$image" --rawfile key "$here/aurora.pub" '
  if ($key | startswith("-----BEGIN PUBLIC KEY-----")) then . else error("Missing public key") end |
  [{type:"sigstoreSigned", keyData:($key | @base64), signedIdentity:{type:"matchRepository"}}] as $rule |
  if .transports.docker[$image] == null or .transports.docker[$image] == $rule
  then .transports.docker[$image] = $rule
  else error("A different signature policy already exists for this image") end
' "$base" > "$tmp/policy.json"

printf 'docker:\n  %s:\n    use-sigstore-attachments: true\n' "$image" > "$tmp/registry.yaml"
registry="$out/registries.d/jedace07-aurora-personal.yaml"
if [[ -e $registry ]] && ! cmp -s "$tmp/registry.yaml" "$registry"; then
    echo "Conflicting registry configuration at $registry" >&2
    exit 1
fi
chmod 0644 "$tmp/registry.yaml" "$tmp/policy.json"
mv -T "$tmp/registry.yaml" "$registry"
mv -T "$tmp/policy.json" "$out/policy.json"
