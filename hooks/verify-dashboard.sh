#!/bin/bash
# verify-dashboard.sh — Stop hook
# Prevents the agent from stopping if an autoresearch run is active
# but the dashboard hasn't been built with final results.
set -euo pipefail

input=$(cat)
cwd=$(echo "$input" | jq -r '.cwd // empty' 2>/dev/null)

if [[ -z "$cwd" ]]; then
  exit 0
fi

# Check if any autoresearch run is active
active_flag=""
for flag in "$cwd"/.autoresearch-active "$cwd"/autoresearch-*/.autoresearch-active; do
  if [[ -f "$flag" ]]; then
    active_flag="$flag"
    break
  fi
done

# No active run — allow stop
if [[ -z "$active_flag" ]]; then
  exit 0
fi

# Active run found — check for dashboard
active_dir=$(dirname "$active_flag")
if [[ "$active_dir" == "$cwd" ]]; then
  # Flag is in project root, find the autoresearch-* dir
  for dir in "$cwd"/autoresearch-*/; do
    if [[ -f "${dir}dashboard.html" && -f "${dir}results.json" ]]; then
      # Dashboard exists, check if status is "complete"
      status=$(jq -r '.status // empty' "${dir}results.json" 2>/dev/null)
      if [[ "$status" == "complete" ]]; then
        exit 0  # Dashboard built and complete, allow stop
      fi
    fi
  done
fi

if [[ -f "${active_dir}/dashboard.html" && -f "${active_dir}/results.json" ]]; then
  status=$(jq -r '.status // empty' "${active_dir}/results.json" 2>/dev/null)
  if [[ "$status" == "complete" ]]; then
    exit 0  # Allow stop
  fi
fi

# Active run without completed dashboard — block stop
echo '{"decision": "block", "reason": "Autoresearch run is still active. Set results.json status to \"complete\" and rebuild dashboard.html before stopping.", "systemMessage": "BLOCKED: Autoresearch run in progress. Finish the experiment loop, update results.json status to complete, rebuild the dashboard with final data, then remove .autoresearch-active flag."}' >&2
exit 2
