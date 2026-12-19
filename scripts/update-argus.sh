#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/lib/release.sh"

begin_release argus Ray-lea/Argus
update_asset "Argus_${version}_x64.exe" '["architecture","64bit"]' '#/argus.exe'
update_asset "Argus_${version}_arm64.exe" '["architecture","arm64"]' '#/argus.exe'
finish_release shortcuts
