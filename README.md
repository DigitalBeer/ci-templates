# ci-templates

Reusable GitHub Actions workflows for a hands-off delivery loop:

> code → push → PR → **quality gate** → **auto-merge on green** → **build & push image to GHCR** → server **pulls** (Watchtower)

Images are always built in GitHub Actions (the cloud) and only ever *pulled* on the
deploy host — nothing is built on the server.

## What's here

| File | Purpose |
| --- | --- |
| `.github/workflows/node-ci.yml` | Quality gate: install · lint · typecheck · test · build · (optional) no-push Docker build. Use on PRs. |
| `.github/workflows/docker-publish.yml` | Build & push a multi-arch image to `ghcr.io/<owner>/<image>` using the caller's `GITHUB_TOKEN`. Use on `master`. |
| `setup-repo.sh` | One-time per repo: enable auto-merge + protect `master` to require the gate. |

This repo is **public** so any of your repos can call its workflows via
`workflow_call` with no org configuration. It contains no secrets.

## Add the pipeline to a project (the recipe)

### 1. Caller workflow — `.github/workflows/ci.yml`

```yaml
name: CI
on:
  pull_request:
    branches: [master]
  push:
    branches: [master]
permissions:
  contents: read
  packages: write
jobs:
  quality:
    name: Quality gate
    uses: DigitalBeer/ci-templates/.github/workflows/node-ci.yml@master
    with:
      node-version: '24'
      dockerfile: Dockerfile        # or Dockerfile.slim
    secrets: inherit
  publish:
    name: Publish image
    needs: quality
    if: github.event_name == 'push' && github.ref == 'refs/heads/master'
    uses: DigitalBeer/ci-templates/.github/workflows/docker-publish.yml@master
    with:
      image-name: my-app            # → ghcr.io/<owner>/my-app
      dockerfile: Dockerfile
      platforms: linux/amd64
    secrets: inherit
```

The project's `package.json` needs the scripts the gate calls:
`lint`, `typecheck` (`tsc --noEmit`), `test`, and `build`. Disable any you
don't have via the workflow inputs (`run-lint`, `run-typecheck`, `run-tests`,
`docker-build-check`).

### 2. One-time repo config

```bash
gh auth login           # once per machine
./setup-repo.sh DigitalBeer/my-app
```

Then make the GHCR package **public** (repo → Packages → package → settings) so
the deploy host can pull without logging in. (Or keep it private and
`docker login ghcr.io` on the host with a PAT that has `read:packages`.)

### 3. Deploy host (Unraid) — once for ALL projects

Run a single Watchtower instance (see `docker-compose.watchtower.yaml` in a
project repo for a template). Then each app's compose just needs:

```yaml
services:
  my-app:
    image: ghcr.io/digitalbeer/my-app:latest
    labels:
      - com.centurylinklabs.watchtower.enable=true
    restart: unless-stopped
```

`docker compose up -d` once; Watchtower keeps it current by pulling new
`:latest` digests and recreating the container.

## The per-change loop

```bash
git switch -c my-change
# ...edit...
git commit -am "feat: my change"
git push -u origin my-change
gh pr create --base master --fill
gh pr merge --auto --squash      # merges itself when the gate is green
```

Merge to `master` triggers the image build/push; Watchtower deploys it.
