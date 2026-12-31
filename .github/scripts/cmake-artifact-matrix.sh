#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=cmake-artifacts.sh
source "$(dirname "$0")/cmake-artifacts.sh"

matrix=$(jq -cn --arg sha "$GITHUB_SHA" '
  [
    (["clang++", "g++"][] as $compiler |
     ["arm64", "x64"][] |
     {os: "ubuntu", "os-version": "24.04", platform: "linux",
      compiler: $compiler, "target-cpu": ., variant: "Release"}),
    {os: "windows", "os-version": "2025-vs2026", platform: "windows",
     compiler: "cl", "target-cpu": "x64", variant: "Release"},
    (["clang++", "g++"][] |
     {os: "macos", "os-version": "26", platform: "osx",
      compiler: ., "target-cpu": "arm64", variant: "Release"})
  ] | map(. + {
    artifact: ("firestarr-output-" + $sha + "-" + .os + "-" + .["target-cpu"] + "-" +
      (if .compiler == "clang++" then "clang"
       elif .compiler == "g++" then "gcc"
       else .compiler end) + "-" + .variant)
  })
')

available='[]'
while IFS= read -r name; do
  run=$(artifact_run "$name")
  if [[ -n $run ]]; then
    available=$(jq -cn --argjson available "$available" --arg name "$name" \
      '$available + [$name]')
  fi
done < <(jq -r '.[].artifact' <<< "$matrix")

result=$(jq -cn --argjson matrix "$matrix" --argjson available "$available" '
  [$matrix[] as $entry |
   $entry + {exists: ($available | index($entry.artifact) != null)}] |
  {
    build: {include: [ .[] | select(.exists | not) | select(.os != "macos") ]},
    macos: {include: [ .[] | select(.exists | not) | select(.os == "macos") ]},
    artifacts: [ .[] | {artifact, os} ]
  }
')

for group in build macos; do
  echo "$group=$(jq -c ".$group" <<< "$result")" >> "$GITHUB_OUTPUT"
  echo "has-$group=$(jq -r ".$group.include | length > 0" <<< "$result")" >> "$GITHUB_OUTPUT"
done
echo "artifacts=$(jq -c '.artifacts' <<< "$result")" >> "$GITHUB_OUTPUT"
echo "Artifact matrix: $result"
