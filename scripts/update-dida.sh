#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/lib/virustotal.sh"

cd "$(dirname "$0")/.."
manifest=bucket/dida.json
user_agent='Scoop/1.0 (+http://scoop.sh/)'

redirect_target() {
  curl --fail --silent --show-error --location --range 0-0 --user-agent "$user_agent" \
    --output /dev/null --write-out '%{url_effective}' \
    "https://dida365.com/static/getApp/download?type=$1"
}

x64_url=$(redirect_target win64)
x86_url=$(redirect_target win)
[[ $x64_url =~ ^https://cdn\.dida365\.cn/download/win64/dida_win_setup_release_x64_([0-9]+)\.exe$ ]] ||
  { echo "Unexpected 64-bit download URL: $x64_url" >&2; exit 1; }
build=${BASH_REMATCH[1]}
[[ $x86_url == "https://cdn.dida365.cn/download/win/dida_win_setup_release_x86_${build}.exe" ]] ||
  { echo "Unexpected 32-bit download URL: $x86_url" >&2; exit 1; }

metadata=$(curl --fail --silent --show-error --user-agent "$user_agent" \
  "https://pull.dida365.com/windows/release_note.json")
version=$(jq -er '.version | select(test("^[0-9]+(\\.[0-9]+)+$"))' <<< "$metadata")
[[ ${version//./} == "$build" ]] ||
  { echo "Release version $version does not match installer build $build" >&2; exit 1; }

download_hash() {
  curl --fail --silent --show-error --location --user-agent "$user_agent" "$1" |
    sha256sum | cut -d ' ' -f 1
}

hash64=$(download_hash "$x64_url")
hash86=$(download_hash "$x86_url")
for hash in "$hash64" "$hash86"; do
  [[ $hash =~ ^[0-9a-f]{64}$ ]] || { echo "Invalid SHA-256: $hash" >&2; exit 1; }
done

if jq -e --arg v "$version" \
  --arg url64 "$x64_url" --arg hash64 "$hash64" \
  --arg url86 "$x86_url" --arg hash86 "$hash86" '
  .version == $v
  and .architecture["64bit"] == {url: $url64, hash: $hash64}
  and .architecture["32bit"] == {url: $url86, hash: $hash86}
' "$manifest" >/dev/null; then
  if [[ -n ${GITHUB_OUTPUT:-} ]]; then
    printf 'updated=false\nversion=%s\n' "$version" >> "$GITHUB_OUTPUT"
  fi
  exit 0
fi

virustotal_check "$hash64" "$manifest"
virustotal_check "$hash86" "$manifest"

tmp=$(mktemp "$manifest.XXXXXX")
trap 'rm -f "$tmp"' EXIT
jq --arg v "$version" \
  --arg url64 "$x64_url" --arg hash64 "$hash64" \
  --arg url86 "$x86_url" --arg hash86 "$hash86" '
  .version = $v
  | .architecture["64bit"] = {url: $url64, hash: $hash64}
  | .architecture["32bit"] = {url: $url86, hash: $hash86}
' "$manifest" > "$tmp"
mv "$tmp" "$manifest"
if [[ -n ${GITHUB_OUTPUT:-} ]]; then
  printf 'updated=true\nversion=%s\n' "$version" >> "$GITHUB_OUTPUT"
fi
