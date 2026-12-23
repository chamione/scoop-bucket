#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/lib/virustotal.sh"

cd "$(dirname "$0")/.."
manifest=bucket/gety.json

page=$(curl --fail --silent --show-error --location "https://gety.ai/zh/download")
version=$(grep -oE '>v[0-9]+(\.[0-9]+)+<' <<< "$page" | head -n 1 | tr -d '<>v' || true)
[[ $version =~ ^[0-9]+(\.[0-9]+)+$ ]] || { echo "No stable Gety version found" >&2; exit 1; }

url="https://dl.gety.ai/Gety-x64-$version-beta.exe"
hash=$(curl --fail --silent --show-error --location "$url" | sha256sum | cut -d ' ' -f 1)
[[ $hash =~ ^[0-9a-f]{64}$ ]] || { echo "Invalid SHA-256 for $url" >&2; exit 1; }

if jq -e --arg v "$version" --arg url "$url#/dl.7z" --arg hash "$hash" '
  .version == $v and .architecture["64bit"] == {url: $url, hash: $hash}
' "$manifest" >/dev/null; then
  if [[ -n ${GITHUB_OUTPUT:-} ]]; then
    printf 'updated=false\nversion=%s\n' "$version" >> "$GITHUB_OUTPUT"
  fi
  exit 0
fi

virustotal_check "$hash" "$manifest"
tmp=$(mktemp "$manifest.XXXXXX")
trap 'rm -f "$tmp"' EXIT
jq --arg v "$version" --arg url "$url#/dl.7z" --arg hash "$hash" '
  .version = $v | .architecture["64bit"] = {url: $url, hash: $hash}
' "$manifest" > "$tmp"
mv "$tmp" "$manifest"
if [[ -n ${GITHUB_OUTPUT:-} ]]; then
  printf 'updated=true\nversion=%s\n' "$version" >> "$GITHUB_OUTPUT"
fi
