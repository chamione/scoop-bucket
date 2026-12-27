#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/lib/release.sh"

cd "$(dirname "$0")/.."
manifest=bucket/dida.json
source_path=manifests/a/Appest/Dida
versions=$(gh api "repos/microsoft/winget-pkgs/contents/$source_path" \
  --jq '.[] | select(.type == "dir") | .name')
version=$(printf '%s\n' "$versions" | sed -nE '/^[0-9]+(\.[0-9]+)+$/p' | sort -V | tail -n 1)
[[ -n $version ]] || { echo 'No stable Dida version found' >&2; exit 1; }

original=$(jq -ce '.' "$manifest")
current=$(jq -er '.version' <<< "$original")
candidate=$original
if [[ $(printf '%s\n' "$current" "$version" | sort -V | tail -n 1) == "$version" ]]; then
  metadata=$(gh api "repos/microsoft/winget-pkgs/contents/$source_path/$version/Appest.Dida.installer.yaml" \
    --jq '.content' | base64 --decode | tr -d '\r')
  build=${version//./}
  url64="https://cdn.dida365.cn/download/win64/dida_win_setup_release_x64_$build.exe"
  url86="https://cdn.dida365.cn/download/win/dida_win_setup_release_x86_$build.exe"
  pairs=$(awk '
    /^- Architecture:/ { arch = $3 }
    $1 == "InstallerUrl:" { url = $2 }
    $1 == "InstallerSha256:" { print arch, url, tolower($2) }
  ' <<< "$metadata")
  [[ $(wc -l <<< "$pairs") -eq 2 ]] || { echo 'Unexpected Dida installer metadata' >&2; exit 1; }
  hash64=$(awk -v arch=x64 -v url="$url64" '$1 == arch && $2 == url { print $3 }' <<< "$pairs")
  hash86=$(awk -v arch=x86 -v url="$url86" '$1 == arch && $2 == url { print $3 }' <<< "$pairs")
  [[ $hash64 =~ ^[[:xdigit:]]{64}$ && $hash86 =~ ^[[:xdigit:]]{64}$ ]] ||
    { echo 'Unexpected Dida installer metadata' >&2; exit 1; }
  candidate=$(jq -c --arg version "$version" \
    --arg url64 "$url64" --arg hash64 "$hash64" \
    --arg url86 "$url86" --arg hash86 "$hash86" '
    .version = $version |
    .architecture["64bit"] = {url: $url64, hash: $hash64} |
    .architecture["32bit"] = {url: $url86, hash: $hash86}
  ' <<< "$original")
else
  version=$current
fi
finish_release shortcuts
