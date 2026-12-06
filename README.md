# alex-wu.github.io

Source of <https://alex-wu.github.io>, the personal site of Alex Wu: projects, writing and CV.

Built with [Astro](https://astro.build) on the [AstroPaper](https://github.com/satnaing/astro-paper) theme (MIT licence, see `LICENSE`). The theme was imported as a snapshot, without its git history, and new AstroPaper releases are applied as diffs (`scripts/sync-upstream.sh`). Every commit here is Alex's.

## Develop locally (VS Code)

### Prerequisites

- Git, and Node 24 with pnpm 11.3.0. With [mise](https://mise.jdx.dev): `mise install` reads `mise.toml`. Without it: install Node 24, then `corepack enable && corepack prepare pnpm@11.3.0 --activate`.
- On Windows, run the scripts and hooks from Git Bash.

### One-time setup

```bash
git clone https://github.com/alex-wu/alex-wu.github.io.git
cd alex-wu.github.io
scripts/install-hooks.sh                  # identity, message and confidential-content checks
git config user.name  "Alex Wu"
git config user.email "3050328+alex-wu@users.noreply.github.com"
pnpm install --frozen-lockfile
```

**Sign your commits.** `main` only deploys commits that GitHub shows as Verified. With a GPG key:

```bash
git config user.signingkey <key-id>
git config commit.gpgsign true
```

Then add the public key on GitHub under Settings → SSH and GPG keys → New GPG key.

> [!IMPORTANT]
> The history was rewritten on 2026-12-06. A clone made before then cannot be pulled: clone again, or run `git fetch origin && git switch main && git reset --hard origin/main`.

### Day to day

```bash
git switch main && git pull
pnpm run dev            # http://localhost:4321, reloads as you edit
pnpm run build          # type check, site, generated images and search index into dist/
pnpm run preview        # serve dist/ at http://localhost:4321
pnpm run lint           # ESLint; pnpm run format:check for Prettier
```

In VS Code, accept the recommended extensions (Astro, Prettier, Tailwind CSS, ESLint) when prompted. Run and Debug → **Development server** starts `astro dev`.

Commit messages need a prefix such as `feat:`, `fix:`, `docs:`, `chore:` or `post:`, and no `Co-authored-by` lines. Never use `--no-verify`.

New post: add `src/content/posts/<slug>.md` with `title`, `description` and `pubDatetime`, plus optional `featured`, `tags` and `ogImage`. Put its images in `src/assets/images/posts/<slug>/`.

## Layout

- `src/content/posts/`: blog posts (Markdown or MDX)
- `src/content/pages/`: standalone pages such as About
- `astro-paper.config.ts`: site settings
- `scripts/sync-upstream.sh`: apply a new AstroPaper release as a diff
- `scripts/verify-features.sh`: check the theme features still work after a sync
- `scripts/check-confidential.sh`, `.githooks/`: checks that keep private material out of this public repository

## Publishing

`draft` is the staging branch (build check only). `main` deploys to GitHub Pages after the commit check (`.github/workflows/commit-policy.yml`) passes: every commit must be authored and committed by Alex and verified by GitHub.
