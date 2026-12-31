#!/usr/bin/env bash

artifact_run() {
  local name=$1
  gh api --method GET --paginate --slurp \
    "repos/$GITHUB_REPOSITORY/actions/artifacts" \
    -f "name=$name" -f per_page=100 |
    jq -r --arg name "$name" --arg current "$GITHUB_RUN_ID" '
      [.[].artifacts[] | select(.name == $name and .expired == false)] |
      sort_by([((.workflow_run.id | tostring) == $current), (.created_at // "")]) |
      if length == 0 then empty
      elif .[-1].workflow_run.id == null then error("Artifact has no workflow run ID")
      else .[-1].workflow_run.id end
    '
}
