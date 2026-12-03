#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/lib/release.sh"

cd "$(dirname "$0")/.."
manifest=bucket/linear.json
source_path=manifests/l/LinearOrbit/Linear
versions=$(gh api "repos/microsoft/winget-pkgs/contents/$source_path" \
  --jq '.[] | select(.type == "dir") | .name')
version=$(printf '%s\n' "$versions" | sed -nE '/^[0-9]+\.[0-9]+\.[0-9]+$/p' | sort -V | tail -n 1)
[[ -n $version ]] || { echo 'No stable Linear version found' >&2; exit 1; }

original=$(jq -ce '.' "$manifest")
current=$(jq -er '.version' <<< "$original")
candidate=$original
if [[ $(printf '%s\n' "$current" "$version" | sort -V | tail -n 1) == "$version" ]]; then
  metadata=$(gh api "repos/microsoft/winget-pkgs/contents/$source_path/$version/LinearOrbit.Linear.installer.yaml" \
    --jq '.content' | base64 --decode | tr -d '\r')
  url="https://releases.linear.app/Linear%20Setup%20$version.exe"
  # The same official installer supports x64 and ARM64. Reject changes to this layout.
  urls=$(awk '$1 == "InstallerUrl:" {print $2}' <<< "$metadata" | sort -u)
  hash=$(awk '$1 == "InstallerSha256:" {print tolower($2)}' <<< "$metadata" | sort -u)
  architectures=$(awk '/- Architecture:/ {print $3}' <<< "$metadata" | sort -u)
  [[ $urls == "$url" && $hash =~ ^[[:xdigit:]]{64}$ && $architectures == $'arm64\nx64' ]] ||
    { echo 'Unexpected Linear installer metadata' >&2; exit 1; }
  candidate=$(jq -c --arg version "$version" --arg url "$url#/setup.exe" --arg hash "$hash" '
    .version = $version |
    .architecture |= map_values(.url = $url | .hash = $hash)
  ' <<< "$original")
else
  version=$current
fi
finish_release installer
