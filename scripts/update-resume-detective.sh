#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/lib/release.sh"

begin_release resume-detective Suryxin-xx/ResumeDetective
update_asset ResumeDetective-windows-x64.zip '["architecture","64bit"]'
finish_release persist
