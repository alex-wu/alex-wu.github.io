# alex-wu.github.io

Source of <https://alex-wu.github.io>, the personal site of Alex Wu: projects, writing and CV.

Built with [Astro](https://astro.build) on the [AstroPaper](https://github.com/satnaing/astro-paper) theme (MIT licence, see `LICENSE`). AstroPaper releases are merged into this repository; site content and customisations sit on top.

## Develop

```bash
pnpm install --frozen-lockfile
pnpm run dev            # http://localhost:4321
pnpm run build          # type check, build and search index into dist/
pnpm run preview        # serve dist/ locally
```

Node and pnpm versions are pinned in `mise.toml`.

## Layout

- `src/content/posts/`: blog posts (Markdown or MDX)
- `src/content/pages/`: standalone pages such as About
- `astro-paper.config.ts`: site settings
- `scripts/sync-upstream.sh`: merge a new AstroPaper release
- `scripts/check-confidential.sh`, `.githooks/`: checks that keep private material out of this public repository

## Publishing

`draft` is the staging branch (build check only). `main` deploys to GitHub Pages.
