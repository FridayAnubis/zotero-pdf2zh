#!/usr/bin/env bash
set -euo pipefail

upstream_url=${UPSTREAM_URL:-https://github.com/guaguastandup/zotero-pdf2zh.git}
fork_ref=refs/heads/main
fork_head=$(git rev-parse "$fork_ref")

git fetch --no-tags "$upstream_url" refs/heads/main
upstream_head=$(git rev-parse FETCH_HEAD)
fork_commit=$(git rev-list --parents -n 1 "$fork_head")

revision=$fork_head
if [[ "$fork_head" != "$upstream_head" && "$fork_commit" != "$fork_head $upstream_head" ]]; then
  if ! merged_tree=$(git merge-tree --write-tree "$fork_head" "$upstream_head"); then
    printf '%s\n' "$merged_tree" >&2
    echo '::error::Resolve the upstream merge conflict before retrying the sync.' >&2
    exit 1
  fi

  upstream_tree=$(git rev-parse "$upstream_head^{tree}")
  revision=$upstream_head
  if [[ "$merged_tree" != "$upstream_tree" ]]; then
    revision=$(git -c user.name='github-actions[bot]' \
      -c user.email='41898282+github-actions[bot]@users.noreply.github.com' \
      commit-tree "$merged_tree" -p "$upstream_head" \
      -m 'ci: sync upstream and publish Docker image [skip ci]')
  fi
fi

if [[ "$revision" != "$fork_head" ]]; then
  if ! git push --no-follow-tags --force-with-lease="$fork_ref:$fork_head" origin "$revision:$fork_ref"; then
    echo '::error::Could not update main. Check for a concurrent push, fork branch rules or missing Workflows permission on the sync token.' >&2
    exit 1
  fi
fi

{
  printf 'revision=%s\n' "$revision"
  printf 'upstream=%s\n' "$upstream_head"
} >> "$GITHUB_OUTPUT"
