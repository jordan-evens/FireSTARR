#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=cmake-artifacts.sh
source "$(dirname "$0")/cmake-artifacts.sh"

destination=$1
entries=$(jq -er '
  if type == "array" and length > 0 then
    .[] | [.artifact, .os] | @tsv
  else error("Invalid artifact list") end
' <<< "$ARTIFACTS")

while IFS=$'\t' read -r artifact os; do
  run=$(artifact_run "$artifact")
  if [[ -z $run ]]; then
    if [[ $os == macos ]]; then
      echo "Optional macOS artifact not available: $artifact"
      continue
    fi
    echo "Missing required artifact: $artifact" >&2
    exit 1
  fi
  gh run download "$run" --repo "$GITHUB_REPOSITORY" \
    --name "$artifact" --dir "$destination/$artifact"
done <<< "$entries"
