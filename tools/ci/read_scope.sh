#!/usr/bin/env bash
# Prints CI_SCOPE=<days> when submit.sh sent a day scope for this exact commit.
# The scope is the message of a commit at refs/ci-scope/<branch>.
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
if [ -n "${GH_TOKEN:-}" ]; then
  . "$here/git_auth.sh"
fi
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
git init --quiet --bare "$work"

if ! git -C "$work" fetch --quiet --depth=1 "$remote" "refs/ci-scope/$BRANCH" 2>/dev/null; then
  echo "No day scope was sent." >&2
  exit 0
fi
message="$(git -C "$work" log -1 --format=%B FETCH_HEAD)"
sha="$(printf '%s\n' "$message" | sed -n 's/^commit: \([0-9a-f]\{40\}\)$/\1/p')"
days="$(printf '%s\n' "$message" | sed -n 's/^days: \([0-9a-z, -]\{1,80\}\)$/\1/p')"
if [ "$sha" = "$SOURCE_SHA" ] && [ -n "$days" ]; then
  echo "Day scope: $days" >&2
  echo "CI_SCOPE=$days"
else
  echo "The stored day scope belongs to another commit; ignored." >&2
fi
