#!/usr/bin/env bash

# Exit immediately if a command exits with a non-zero status
set -eo pipefail

# Default configurations
DEFAULT_PROM_URL="http://localhost:8428"
DEFAULT_LIMIT=10
SHOW_VALUES=true

# Help message
show_help() {
  echo "Usage: $0 [options] [prometheus_url]"
  echo ""
  echo "Finds the top N highest-cardinality metrics in the last 2 minutes"
  echo "and retrieves active label names (and optionally unique value counts) for each."
  echo ""
  echo "Options:"
  echo "  -l, --limit <num>      Number of top high-cardinality metrics to analyze. (Default: $DEFAULT_LIMIT)"
  echo "  -n, --no-values        Disable querying unique value counts per label (much faster)."
  echo "  -h, --help             Show this help message."
  echo ""
  echo "Arguments:"
  echo "  prometheus_url         Optional. The target base URL. Defaults to: $DEFAULT_PROM_URL"
  exit 0
}

# Parse options
PROM_URL=""
LIMIT="$DEFAULT_LIMIT"

while [[ $# -gt 0 ]]; do
  case "$1" in
    -h|--help)
      show_help
      ;;
    -l|--limit)
      if [[ -n "$2" && "$2" =~ ^[0-9]+$ ]]; then
        LIMIT="$2"
        shift 2
      else
        echo "Error: --limit requires a numeric value." >&2
        exit 1
      fi
      ;;
    -n|--no-values)
      SHOW_VALUES=false
      shift
      ;;
    -*)
      echo "Error: Unknown option $1" >&2
      echo "Run '$0 --help' for usage." >&2
      exit 1
      ;;
    *)
      if [[ -z "$PROM_URL" ]]; then
        PROM_URL="$1"
        shift
      else
        echo "Error: Multiple URL arguments provided." >&2
        exit 1
      fi
      ;;
  esac
done

# Fallback to default URL if not specified
PROM_URL="${PROM_URL:-$DEFAULT_PROM_URL}"
PROM_URL="${PROM_URL%/}"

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
echo -e "\033[1;30m[*] Range: last 2 minutes ($START_TIME to $END_TIME)\033[0m" >&2
if [ "$SHOW_VALUES" = true ]; then
  echo -e "\033[1;30m[*] Unique value lookup: enabled (making inner queries)\033[0m\n" >&2
else
  echo -e "\033[1;30m[*] Unique value lookup: disabled (listing keys only)\033[0m\n" >&2
fi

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
        if [ "$SHOW_VALUES" = true ]; then
          VAL_COUNT=$(curl -s -f -G "$PROM_URL/api/v1/label/$label/values" \
            --data-urlencode "match[]=$METRIC_NAME" \
            --data-urlencode "start=$START_TIME" \
            --data-urlencode "end=$END_TIME" | jq -r '.data | length' 2>/dev/null || echo "0")
          
          printf "   ├── %-30s (unique values: \033[1;32m%s\033[0m)\n" "$label" "$VAL_COUNT"
        else
          printf "   ├── %s\n" "$label"
        fi
      done
    fi
  else
    echo "   └── (Error fetching labels)"
  fi
done
