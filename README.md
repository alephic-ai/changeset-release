# changeset-release

A GitHub Action that releases a [changesets](https://github.com/changesets/changesets)
repository from its default branch in one job, with no release pull request:

1. Generates changesets with AI from the commits merged since the last release
   (`ax changeset generate`).
2. Runs `changeset version`, builds, and publishes.
3. Pushes the release commit and tags as alephic-bot.

The push comes last, so a failed publish leaves the branch as it was. If the
branch moves during the run, the job stops before publishing, and the run for
the newer push releases everything.

It works only in the `alephic-ai` organization: it needs the alephic-bot key, a
private `ax` binary and a Claude federation rule.

## Usage

```yaml
on:
  push:
    branches: [main]

jobs:
  release:
    # Keep pull requests, which run unreviewed code, away from the secrets.
    if: github.event_name == 'push' && github.ref == 'refs/heads/main'
    runs-on: ubuntu-latest
    concurrency: release-${{ github.ref }}
    permissions:
      contents: read
      id-token: write
    steps:
      - uses: alephic-ai/changeset-release@v1
        with:
          app-client-id: ${{ vars.ALEPHIC_BOT_CLIENT_ID }}
          app-private-key: ${{ secrets.ALEPHIC_BOT_SECRET }}
```

The action checks out the repository and installs Node.js, pnpm and the
dependencies.

To publish to GitHub Packages, add `packages: write` to `permissions`, set
`registry: github-packages`, and add this line to the repository's `.npmrc`:

```ini
@alephic-ai:registry=https://npm.pkg.github.com
```

## Inputs

| Input             | Default  | Description                                                                                                   |
| ----------------- | -------- | ------------------------------------------------------------------------------------------------------------- |
| `app-client-id`   | required | Client ID of the alephic-bot GitHub App                                                                       |
| `app-private-key` | required | Private key of the alephic-bot GitHub App                                                                     |
| `registry`        | `npm`    | `npm` (trusted publishing), `github-packages`, or `none` to only version, tag and push                        |
| `github-release`  | `false`  | `true` creates a GitHub release from `CHANGELOG.md`. Only for repositories with a single package, at the root |
| `ax-path`         | none     | Path to an `ax` executable in the repository, used in place of the latest released binary                     |

## Set up a repository

- **Claude:** add the repository to the `changeset-release` rule under
  [Workload identity](https://platform.claude.com/keys/workload-identity?tab=rules).
  The rule accepts pushes to `main` only.
- **npm:** set the package's trusted publisher to the workflow file that calls
  this action.
- **`.changeset/config.json`:** set `commit: true`. The next release starts from
  the `RELEASING:` commit this makes. To release packages marked
  `private`, also set `privatePackages` to `{ "tag": true, "version": true }`.
- **`package.json`:** set `packageManager` and `devEngines.runtime`, and add a
  `build` script unless `registry` is `none`.
- **Runner:** Linux x64.

Changesets are generated once there is a `RELEASING:` commit. For the first
release, write one by hand with `pnpm changeset`.

## Troubleshooting

If "Generate changesets" fails with a 401, open the
[authentication events](https://platform.claude.com/keys/workload-identity?tab=history)
in the Claude Console. They show which condition of the rule failed, often a
missing or renamed repository.

## Releasing this action

Merging to `main` releases it: `release.yml` runs the action from the merged
code, then moves the major tag (`v1`) to the new version. If a change needs a
release that the AI might skip, add a changeset with `pnpm changeset`.
