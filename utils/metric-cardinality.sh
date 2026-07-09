#!/usr/bin/env bash

# Exit immediately if a command exits with a non-zero status
set -eo pipefail

# Default Prometheus/VictoriaMetrics endpoint url
DEFAULT_PROM_URL="https://vmselect-merchant-journey.vtex.systems/select/0/prometheus"

# Use the first positional argument if provided; otherwise, use the default
PROM_URL="${1:-$DEFAULT_PROM_URL}"

# Remove trailing slash if present
PROM_URL="${PROM_URL%/}"

# Print help/usage if --help or -h is passed
if [[ "$1" == "-h" || "$1" == "--help" ]]; then
  echo "Usage: $0 [prometheus_url]"
  echo ""
  echo "Lists the cardinality for all metrics from a Prometheus/VictoriaMetrics TSDB"
  echo "active in the last 2 minutes, ordered from highest to lowest cardinality."
  echo ""
  echo "Arguments:"
  echo "  prometheus_url  Optional. The target base URL. Defaults to:"
  echo "                  $DEFAULT_PROM_URL"
  exit 0
fi

# Ensure jq is installed
if ! command -v jq &>/dev/null; then
  echo "Error: 'jq' command-line JSON processor is required but not installed." >&2
  exit 1
fi

# Ensure curl is installed
if ! command -v curl &>/dev/null; then
  echo "Error: 'curl' is required but not installed." >&2
  exit 1
fi

# Calculate time range for the last 2 minutes
END_TIME=$(date +%s)
START_TIME=$((END_TIME - 120))

echo -e "\033[1;34m[*] Fetching TSDB status stats from:\033[0m $PROM_URL" >&2
echo -e "\033[1;30m[*] Range: last 2 minutes ($START_TIME to $END_TIME)\033[0m\n" >&2

# Fetch, parse, sort, and display cardinality
# We use a high limit parameter to capture as many metrics as possible
RESPONSE=$(curl -s -f -G "$PROM_URL/api/v1/status/tsdb" \
  --data-urlencode "limit=100000" \
  --data-urlencode "start=$START_TIME" \
  --data-urlencode "end=$END_TIME" || true)

if [ -z "$RESPONSE" ]; then
  echo "Error: Failed to fetch data from $PROM_URL/api/v1/status/tsdb" >&2
  exit 1
fi

# Format header
printf "\033[1;30mCARDINALITY\tMETRIC NAME\033[0m\n"
printf "\033[1;30m-----------\t-----------\033[0m\n"

# Process the JSON, extract series counts, sort numerically descending, and align columns
echo "$RESPONSE" | jq -r '
  if .status == "success" then
    .data.seriesCountByMetricName[] | "\(.value)\t\(.name)"
  else
    empty
  end
' | sort -rn | column -t -s $'\t'

