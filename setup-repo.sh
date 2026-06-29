#!/usr/bin/env bash
#
# One-time GitHub configuration for a repo that uses this pipeline.
# Enables auto-merge (squash) and protects `master` so auto-merge WAITS for the
# CI gate to pass before merging.
#
# Prereqs: `gh auth login` done, with admin on the repo.
#
# Usage:
#   ./setup-repo.sh OWNER/REPO ["Required check name"] [branch]
#
# The check name defaults to "Quality gate / ci" (the caller job name in
# .github/workflows/ci.yml joined with the reusable job name in node-ci.yml).
# If you renamed the caller job, confirm the exact name from a PR's checks list
# (gh pr checks) and pass it as the 2nd argument.

set -euo pipefail

REPO="${1:?Usage: ./setup-repo.sh OWNER/REPO [check-name] [branch]}"
CHECK="${2:-Quality gate / ci}"
BRANCH="${3:-master}"

echo "==> Enabling auto-merge + squash on ${REPO}"
gh repo edit "${REPO}" --enable-auto-merge --enable-squash-merge

echo "==> Protecting ${BRANCH}: require status check \"${CHECK}\""
gh api --method PUT "repos/${REPO}/branches/${BRANCH}/protection" \
  --input - <<JSON
{
  "required_status_checks": { "strict": true, "contexts": ["${CHECK}"] },
  "enforce_admins": false,
  "required_pull_request_reviews": null,
  "restrictions": null,
  "allow_force_pushes": false,
  "allow_deletions": false
}
JSON

echo "==> Done. New PRs to ${BRANCH} auto-merge once \"${CHECK}\" is green."
echo "    Note: make the GHCR package public (Packages > package > settings)"
echo "    if you don't want to 'docker login ghcr.io' on the pull host."
