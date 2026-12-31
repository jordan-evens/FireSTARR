#!/usr/bin/env bash
set -euo pipefail

script="$(dirname "$0")/../cmake-download-artifacts.sh"
log=$(mktemp)
trap 'rm -f -- "$log"' EXIT

export GITHUB_REPOSITORY=owner/repo GITHUB_RUN_ID=100 LOG="$log"

gh() {
  case "$1 $2" in
    "api --method")
      [[ $* == *"actions/artifacts"* && $* == *"-f name="* ]] || return 1
      [[ ${FAIL_API:-false} != true ]] || return 1
      printf '%s\n' "$FIXTURES"
      ;;
    "run download")
      printf '%s\n' "$*" >> "$LOG"
      [[ ${FAIL_DOWNLOAD:-false} != true ]]
      ;;
    *) echo "Unexpected command: $*" >&2; return 1 ;;
  esac
}
export -f gh

export FIXTURES='[{"artifacts":[
  {"name":"linux","expired":false,"created_at":"2026-01-01","workflow_run":{"id":100}},
  {"name":"linux","expired":false,"created_at":"2026-01-02","workflow_run":{"id":101}},
  {"name":"windows","expired":false,"created_at":"2026-01-01","workflow_run":{"id":98}},
  {"name":"windows","expired":false,"created_at":"2026-01-02","workflow_run":{"id":99}},
  {"name":"windows","expired":true,"created_at":"2026-01-03","workflow_run":{"id":102}}
]}]'
export ARTIFACTS='[
  {"artifact":"linux","os":"ubuntu"},
  {"artifact":"windows","os":"windows"},
  {"artifact":"mac","os":"macos"}
]'
bash "$script" /tmp/artifact-destination > /dev/null
[[ $(wc -l < "$log") == 2 ]]
grep -Fxq 'run download 100 --repo owner/repo --name linux --dir /tmp/artifact-destination/linux' "$log"
grep -Fxq 'run download 99 --repo owner/repo --name windows --dir /tmp/artifact-destination/windows' "$log"

export FIXTURES='[{"artifacts":[]}]'
if bash "$script" /tmp/artifact-destination > /dev/null 2>&1; then
  echo "Expected a missing required artifact to fail" >&2
  exit 1
fi

export FIXTURES='[{"artifacts":[{"name":"linux","expired":false,"workflow_run":{"id":100}}]}]'
export FAIL_DOWNLOAD=true
if bash "$script" /tmp/artifact-destination > /dev/null 2>&1; then
  echo "Expected a download failure" >&2
  exit 1
fi

unset FAIL_DOWNLOAD
export FAIL_API=true
if bash "$script" /tmp/artifact-destination > /dev/null 2>&1; then
  echo "Expected an API failure" >&2
  exit 1
fi

unset FAIL_API
export ARTIFACTS='invalid JSON'
if bash "$script" /tmp/artifact-destination > /dev/null 2>&1; then
  echo "Expected an invalid artifact list to fail" >&2
  exit 1
fi

echo "Artifact download tests passed"
