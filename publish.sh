#!/usr/bin/env bash
# Versions, publishes and pushes the pending changesets. The push comes last, so
# the default branch only changes after a successful publish.
set -euo pipefail

# `changeset version` exits 1 when there are no changesets.
if [ -n "$(find .changeset -name '*.md' ! -name README.md)" ]; then
  pnpm changeset version
fi

# After the version bump, because a build can embed the package version.
if [ "$REGISTRY" != none ]; then
  pnpm build
fi

# Publishing can't be undone, and the push below is rejected if the branch moved.
git fetch origin "$GITHUB_REF_NAME"
if ! git merge-base --is-ancestor FETCH_HEAD HEAD; then
  echo "::notice::$GITHUB_REF_NAME moved past $GITHUB_SHA; the run for the newer push releases these commits"
  exit 0
fi

if [ "$REGISTRY" = github-packages ]; then
  # pnpm ignores env-expanded credentials in a project .npmrc.
  echo "//npm.pkg.github.com/:_authToken=$NODE_AUTH_TOKEN" >> ~/.npmrc
fi

if [ "$REGISTRY" = none ]; then
  pnpm changeset git-tag
else
  pnpm changeset publish
fi
git push --follow-tags

if [ "$GITHUB_RELEASE" = true ]; then
  version="$(node -p "require('./package.json').version")"
  if ! gh release view "v$version" > /dev/null 2>&1; then
    awk -v version="$version" '/^## /{ if (found) exit; found = ($2 == version); next } found' CHANGELOG.md |
      gh release create "v$version" --verify-tag --title "v$version" --notes-file -
  fi
fi
