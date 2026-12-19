# Check new release hashes on VirusTotal before they are written to a manifest.
# Only the SHA-256 is sent to the API; files are never uploaded.
# A file with malicious or suspicious detections blocks the update. A file that
# VirusTotal has not seen yet (HTTP 404) is allowed with a warning.
# Each hash is looked up at most once per script run.

declare -A virustotal_results=()

virustotal_check() {
  local hash label body status attempt stats malicious suspicious harmless undetected
  hash=${1,,}
  label=$2
  [[ $hash =~ ^[0-9a-f]{64}$ ]] || { echo "Invalid SHA-256 for $label: $hash" >&2; return 1; }
  [[ -z ${virustotal_results[$hash]:-} ]] || return 0
  if [[ -z ${VT_API_KEY:-} ]]; then
    echo "VT_API_KEY is not set; cannot check $label on VirusTotal" >&2
    return 1
  fi

  body=$(mktemp)
  status=000
  for attempt in 1 2 3; do
    status=$(curl --silent --show-error --max-time 60 \
      --header "x-apikey: $VT_API_KEY" \
      --output "$body" --write-out '%{http_code}' \
      "https://www.virustotal.com/api/v3/files/$hash") || status=000
    [[ $status == 429 || $status == 000 ]] || break
    if (( attempt < 3 )); then
      sleep "${VIRUSTOTAL_RETRY_DELAY:-20}"
    fi
  done

  case $status in
    200)
      stats=$(jq -er '.data.attributes.last_analysis_stats
        | select(.malicious != null and .suspicious != null)
        | "\(.malicious) \(.suspicious) \(.harmless // 0) \(.undetected // 0)"' "$body") || {
          echo "Unexpected VirusTotal response for $label" >&2
          rm -f "$body"
          return 1
        }
      rm -f "$body"
      read -r malicious suspicious harmless undetected <<< "$stats"
      if (( malicious + suspicious > 0 )); then
        echo "VirusTotal flagged $label ($hash): $malicious malicious, $suspicious suspicious. Review https://www.virustotal.com/gui/file/$hash/detection" >&2
        return 1
      fi
      echo "VirusTotal: $label ($hash) passed with $malicious malicious and $suspicious suspicious detections"
      virustotal_results[$hash]=clean
      ;;
    404)
      rm -f "$body"
      echo "VirusTotal: $label ($hash) is not yet known to VirusTotal; continuing without a verdict" >&2
      virustotal_results[$hash]=unknown
      ;;
    401|403)
      rm -f "$body"
      echo "VirusTotal rejected VT_API_KEY (HTTP $status)" >&2
      return 1
      ;;
    *)
      rm -f "$body"
      echo "VirusTotal lookup failed for $label (HTTP $status)" >&2
      return 1
      ;;
  esac
}
