#!/usr/bin/env bash
set -euo pipefail

: "${GITHUB_REPOSITORY:?}" "${HEAD_SHA:?}"

prs=$(gh api --paginate --slurp "repos/$GITHUB_REPOSITORY/commits/$HEAD_SHA/pulls?per_page=100" |
  jq -c --arg repo "$GITHUB_REPOSITORY" --arg sha "$HEAD_SHA" '
    [ .[][] | select(.state == "open" and .user.login == "dependabot[bot]"
      and .head.repo.full_name == $repo and .base.repo.full_name == $repo
      and .head.sha == $sha) | .number ]')

if [[ $(jq 'length' <<<"$prs") != 1 ]]; then
  echo "No unique open Dependabot PR matches the tested commit; skipping approval."
  exit 0
fi

number=$(jq -r '.[0]' <<<"$prs")
pr=$(gh api "repos/$GITHUB_REPOSITORY/pulls/$number")
if ! jq -e --arg sha "$HEAD_SHA" --arg repo "$GITHUB_REPOSITORY" '
    .state == "open" and .user.login == "dependabot[bot]"
    and .head.sha == $sha and .head.repo.full_name == $repo
    and .base.repo.full_name == $repo and .commits > 0' <<<"$pr" >/dev/null; then
  echo "PR changed after the test run; skipping approval."
  exit 0
fi

commits=$(gh api --paginate --slurp "repos/$GITHUB_REPOSITORY/pulls/$number/commits?per_page=100")
count=$(jq -r '.commits' <<<"$pr")
if ! jq -e --argjson count "$count" --arg sha "$HEAD_SHA" '
    [ .[][] ] | length == $count and .[-1].sha == $sha
    and all(.[]; .author.login == "dependabot[bot]"
      and (.committer.login == "dependabot[bot]" or .committer.login == "web-flow")
      and .commit.verification.verified == true)' \
    <<<"$commits" >/dev/null; then
  echo "PR has unverified or non-Dependabot commits, or changed during validation; skipping approval."
  exit 0
fi

gh api --silent --method POST "repos/$GITHUB_REPOSITORY/pulls/$number/reviews" \
  -f event=APPROVE -f "commit_id=$HEAD_SHA"
gh pr merge "$number" --repo "$GITHUB_REPOSITORY" --auto --rebase --match-head-commit "$HEAD_SHA"
