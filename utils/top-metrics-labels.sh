#!/usr/bin/env bash

# Exit immediately if a command exits with a non-zero status
set -eo pipefail

# Default Prometheus/VictoriaMetrics endpoint url (mock default)
DEFAULT_PROM_URL="http://localhost:8428"
DEFAULT_LIMIT=5

# Use the first positional argument if provided; otherwise, use the default
PROM_URL="${1:-$DEFAULT_PROM_URL}"
PROM_URL="${PROM_URL%/}"

# Use the second positional argument if provided for the top metrics limit; otherwise, default to 5
LIMIT="${2:-$DEFAULT_LIMIT}"

# Print help/usage if --help or -h is passed
if [[ "$1" == "-h" || "$1" == "--help" ]]; then
  echo "Usage: $0 [prometheus_url] [limit]"
  echo ""
  echo "Finds the top N highest-cardinality metrics in the last 2 minutes"
  echo "and retrieves the active label names for each of those metrics."
  echo ""
  echo "Arguments:"
  echo "  prometheus_url  Optional. The target base URL. Defaults to:"
  echo "                  $DEFAULT_PROM_URL"
  echo "  limit           Optional. Number of top high-cardinality metrics to analyze. Defaults to: $DEFAULT_LIMIT"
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

echo -e "\033[1;34m[*] Analyzing top $LIMIT high-cardinality metrics from:\033[0m $PROM_URL" >&2
echo -e "\033[1;30m[*] Range: last 2 minutes ($START_TIME to $END_TIME)\033[0m\n" >&2

# 1. Fetch TSDB status stats to identify the highest cardinality metrics
TSDB_RESPONSE=$(curl -s -f -G "$PROM_URL/api/v1/status/tsdb" \
  --data-urlencode "limit=$LIMIT" \
  --data-urlencode "start=$START_TIME" \
  --data-urlencode "end=$END_TIME" || true)

if [ -z "$TSDB_RESPONSE" ]; then
  echo "Error: Failed to fetch TSDB stats from $PROM_URL/api/v1/status/tsdb" >&2
  exit 1
fi

STATUS=$(echo "$TSDB_RESPONSE" | jq -r '.status')
if [ "$STATUS" != "success" ]; then
  echo "Error: API response status is not success" >&2
  exit 1
fi

# Extract metric names and values
# We store them in a temporary structure so we can process them
METRICS_DATA=$(echo "$TSDB_RESPONSE" | jq -c '.data.seriesCountByMetricName[]')

if [ -z "$METRICS_DATA" ]; then
  echo "No metrics data found in the specified range."
  exit 0
fi

# 2. For each top high-cardinality metric, retrieve its active label names
echo "$METRICS_DATA" | while read -r row; do
  METRIC_NAME=$(echo "$row" | jq -r '.name')
  CARDINALITY=$(echo "$row" | jq -r '.value')

  printf "\n\033[1;33m🔥 Metric: %s\033[0m (Cardinality: \033[1;31m%s\033[0m series)\n" "$METRIC_NAME" "$CARDINALITY"
  printf "   \033[1;30mActive Label Keys:\033[0m\n"

  # Query the active label keys for this specific metric
  LABEL_RESPONSE=$(curl -s -f -G "$PROM_URL/api/v1/labels" \
    --data-urlencode "match[]=$METRIC_NAME" \
    --data-urlencode "start=$START_TIME" \
    --data-urlencode "end=$END_TIME" || true)

  if [ -n "$LABEL_RESPONSE" ]; then
    # Extract label keys from the response
    LABELS=$(echo "$LABEL_RESPONSE" | jq -r 'if .status == "success" then .data[] else empty end')
    
    if [ -z "$LABELS" ]; then
      echo "   └── (No active labels found)"
    else
      # Loop through each label key and find its unique values count for this metric
      for label in $LABELS; do
        VAL_COUNT=$(curl -s -f -G "$PROM_URL/api/v1/label/$label/values" \
          --data-urlencode "match[]=$METRIC_NAME" \
          --data-urlencode "start=$START_TIME" \
          --data-urlencode "end=$END_TIME" | jq -r '.data | length' 2>/dev/null || echo "0")
        
        printf "   ├── %-30s (unique values: \033[1;32m%s\033[0m)\n" "$label" "$VAL_COUNT"
      done
    fi
  else
    echo "   └── (Error fetching labels)"
  fi
done
