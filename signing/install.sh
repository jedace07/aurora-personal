#!/usr/bin/bash
# Merge the personal image rules with the active policy, leaving other scopes intact.
set -euo pipefail
images=(
    ghcr.io/jedace07/aurora-personal
    ghcr.io/jedace07/aurora-nvidia-personal
)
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

cp "$base" "$tmp/policy.json"
for image in "${images[@]}"; do
    jq -e --arg image "$image" --rawfile key "$here/aurora.pub" '
      if ($key | startswith("-----BEGIN PUBLIC KEY-----")) then . else error("Missing public key") end |
      [{type:"sigstoreSigned", keyData:($key | @base64), signedIdentity:{type:"matchRepository"}}] as $rule |
      if .transports.docker[$image] == null or .transports.docker[$image] == $rule
      then .transports.docker[$image] = $rule
      else error("A different signature policy already exists for " + $image) end
    ' "$tmp/policy.json" > "$tmp/policy.next.json"
    mv -T "$tmp/policy.next.json" "$tmp/policy.json"

    name=${image##*/}
    registry="$out/registries.d/jedace07-$name.yaml"
    printf 'docker:\n  %s:\n    use-sigstore-attachments: true\n' "$image" > "$tmp/$name.yaml"
    if [[ -e $registry ]] && ! cmp -s "$tmp/$name.yaml" "$registry"; then
        echo "Conflicting registry configuration at $registry" >&2
        exit 1
    fi
    chmod 0644 "$tmp/$name.yaml"
    mv -T "$tmp/$name.yaml" "$registry"
done

chmod 0644 "$tmp/policy.json"
mv -T "$tmp/policy.json" "$out/policy.json"
