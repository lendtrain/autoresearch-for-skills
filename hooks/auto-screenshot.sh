#!/bin/bash
# auto-screenshot.sh — PostToolUse hook for Write tool
# Automatically screenshots HTML files written to autoresearch runs/ directories.
# Only fires during active autoresearch runs (flag file check).
set -euo pipefail

input=$(cat)

# Extract file path from Write tool input
file_path=$(echo "$input" | jq -r '.tool_input.file_path // empty' 2>/dev/null)
if [[ -z "$file_path" ]]; then
  exit 0
fi

# Only process HTML files in runs/ directories
if [[ ! "$file_path" =~ .*/runs/.*\.html$ ]]; then
  exit 0
fi

# Only fire during active autoresearch runs (flag file in project dir)
cwd=$(echo "$input" | jq -r '.cwd // empty' 2>/dev/null)
if [[ -z "$cwd" ]]; then
  exit 0
fi

# Look for .autoresearch-active flag file in cwd or any parent autoresearch dir
flag_found=false
if [[ -f "$cwd/.autoresearch-active" ]]; then
  flag_found=true
fi
# Also check if any autoresearch-* directory contains the flag
for dir in "$cwd"/autoresearch-*/; do
  if [[ -f "${dir}.autoresearch-active" ]]; then
    flag_found=true
    break
  fi
done

if [[ "$flag_found" != "true" ]]; then
  exit 0
fi

# Normalize path for file:// URL (Windows: convert backslashes to forward slashes)
url_path=$(echo "$file_path" | sed 's|\\|/|g')
# Ensure absolute path starts with /
if [[ "$url_path" =~ ^[A-Za-z]: ]]; then
  url_path="/$url_path"
fi

# Derive screenshot path
png_path="${file_path%.html}.png"

# Find browse binary
browse_bin="$HOME/.claude/skills/gstack/browse/dist/browse.exe"
if [[ ! -f "$browse_bin" ]]; then
  browse_bin="$HOME/.claude/skills/gstack/browse/dist/browse"
fi
if [[ ! -f "$browse_bin" ]]; then
  # browse not available, skip screenshot
  echo '{"systemMessage": "auto-screenshot: browse binary not found, skipping screenshot"}'
  exit 0
fi

# Navigate to the HTML file and take screenshot
"$browse_bin" goto "file://$url_path" >/dev/null 2>&1 || true
sleep 1
"$browse_bin" screenshot "$png_path" >/dev/null 2>&1 || true

if [[ -f "$png_path" ]]; then
  echo "{\"systemMessage\": \"auto-screenshot: saved $png_path\"}"
else
  echo '{"systemMessage": "auto-screenshot: screenshot failed, check browse daemon"}'
fi

exit 0
