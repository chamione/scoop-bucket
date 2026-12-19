#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/lib/release.sh"

begin_release melos Yourkaikai/Melos
update_asset "Melos-$tag-win-x64.zip" '[]'
finish_release bin
