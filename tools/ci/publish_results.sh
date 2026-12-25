#!/usr/bin/env bash
# Force-pushes a folder as a single commit to ci-results/<source branch>.
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
if [ -n "${GH_TOKEN:-}" ]; then
  . "$here/git_auth.sh"
fi
: "${remote:?}" "${BRANCH:?}" "${SOURCE_SHA:?}"
cd "${1:?folder to publish}"

git init --quiet
git config core.autocrlf false
git config user.name "github-actions[bot]"
git config user.email "41898282+github-actions[bot]@users.noreply.github.com"
git checkout --quiet --orphan results
git add --all --force .
git commit --quiet -m "Results for $SOURCE_SHA"
git push --quiet --force "$remote" "HEAD:refs/heads/ci-results/$BRANCH"
echo "Results are on ci-results/$BRANCH"
