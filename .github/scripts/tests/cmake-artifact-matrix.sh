#!/usr/bin/env bash
set -euo pipefail

script="$(dirname "$0")/../cmake-artifact-matrix.sh"
output=$(mktemp)
trap 'rm -f -- "$output"' EXIT

export GITHUB_REPOSITORY=owner/repo GITHUB_SHA=abc GITHUB_RUN_ID=100
export GITHUB_OUTPUT="$output"

gh() {
  [[ $* == *"actions/artifacts"* && $* == *"name=firestarr-output-abc-"* && $* == *"--paginate"* ]] ||
    { echo "Unexpected API request: $*" >&2; return 1; }
  [[ ${FAIL_API:-false} != true ]] || return 1
  printf '%s\n' "$FIXTURES"
}
export -f gh

value() {
  sed -n "s/^$1=//p" "$output"
}

run_matrix() {
  : > "$output"
  bash "$script" > /dev/null
}

export FIXTURES='[{"artifacts":[]}]'
run_matrix
[[ $(value has-build) == true && $(value has-macos) == true ]]
[[ $(value build | jq '.include | length') == 5 ]]
[[ $(value macos | jq '.include | length') == 2 ]]
[[ $(value artifacts | jq '[.[] | select(.artifact | startswith("firestarr-output-abc-"))] | length') == 7 ]]

export FIXTURES='[{"artifacts":[
  {"name":"firestarr-output-abc-ubuntu-arm64-clang-Release","expired":false,"workflow_run":{"id":100}},
  {"name":"firestarr-output-abc-macos-arm64-clang-Release","expired":false,"workflow_run":{"id":99}}
]},{"artifacts":[
  {"name":"firestarr-output-abc-macos-arm64-gcc-Release","expired":true,"workflow_run":{"id":99}},
  {"name":"firestarr-output-other-macos-arm64-gcc-Release","expired":false,"workflow_run":{"id":99}}
]}]'
run_matrix
[[ $(value build | jq '.include | length') == 4 ]]
[[ $(value macos | jq -r '.include | map(.compiler) | join(",")') == 'g++' ]]

export FIXTURES='[{"artifacts":[
  {"name":"firestarr-output-abc-ubuntu-arm64-clang-Release","expired":false,"workflow_run":{"id":99}},
  {"name":"firestarr-output-abc-ubuntu-x64-clang-Release","expired":false,"workflow_run":{"id":99}},
  {"name":"firestarr-output-abc-ubuntu-arm64-gcc-Release","expired":false,"workflow_run":{"id":99}},
  {"name":"firestarr-output-abc-ubuntu-x64-gcc-Release","expired":false,"workflow_run":{"id":99}},
  {"name":"firestarr-output-abc-windows-x64-cl-Release","expired":false,"workflow_run":{"id":99}},
  {"name":"firestarr-output-abc-macos-arm64-clang-Release","expired":false,"workflow_run":{"id":99}},
  {"name":"firestarr-output-abc-macos-arm64-gcc-Release","expired":false,"workflow_run":{"id":99}}
]}]'
run_matrix
[[ $(value has-build) == false && $(value has-macos) == false ]]

export FIXTURES='invalid JSON'
if run_matrix 2>/dev/null; then
  echo "Expected an invalid API response to fail" >&2
  exit 1
fi

export FIXTURES='[{"artifacts":[{"name":"firestarr-output-abc-ubuntu-arm64-clang-Release","expired":false}]}]'
if run_matrix 2>/dev/null; then
  echo "Expected missing workflow run metadata to fail" >&2
  exit 1
fi

export FIXTURES='[{"artifacts":[]}]' FAIL_API=true
if run_matrix 2>/dev/null; then
  echo "Expected an API failure" >&2
  exit 1
fi

echo "Artifact matrix tests passed"
