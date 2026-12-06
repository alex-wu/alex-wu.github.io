---
title: "Job Market Pulse: is AI really eating data jobs? I built a pipeline to check"
description: "A free, self-running data pipeline and dashboard that tracks 10,000+ data-analyst job postings across the UK and Spain every week: demand, salaries, remote work and skills."
pubDatetime: 2026-12-06T12:00:00Z
featured: true
draft: false
ogImage: ../../assets/images/posts/job-market-pulse/dashboard-overview.jpg
tags:
  - projects
  - data-engineering
  - data-analytics
  - python
  - github-actions
---

Every few weeks someone announces that AI has made data analysts obsolete. I wanted something better than vibes, so I built a pipeline that collects real job postings every Monday and a dashboard to show what the market is actually doing.

It has been running unattended since May 2026. It costs nothing to run and needs no server. If something breaks, it files a bug report about itself.

> [!WARNING] Numbers in this post are a snapshot from 30 November 2026
> The data refreshes every Monday, so the figures and screenshots here will drift from the live dashboard. For current numbers, [check the dashboard](https://alex-wu.github.io/jobmarket_analyzer/).

> [!NOTE] At a glance
>
> - **Live dashboard:** [alex-wu.github.io/jobmarket_analyzer](https://alex-wu.github.io/jobmarket_analyzer/)
> - **Source code:** [github.com/alex-wu/jobmarket_analyzer](https://github.com/alex-wu/jobmarket_analyzer) (Apache-2.0)
> - **What:** a weekly pipeline plus a 9-page interactive dashboard for data-analyst roles in the UK and Spain
> - **Scale:** 10,000+ postings in a rolling 6-month window, about 1,000 new each week
> - **Stack:** Python, DuckDB, Parquet, GitHub Actions, Observable Framework, SQLite in the browser (WebAssembly)
> - **Running cost:** €0

![Job Market Pulse overview page: market pulse cards showing weekly postings, median salary, salary disclosure rate and remote share](../../assets/images/posts/job-market-pulse/dashboard-overview.jpg)
_The overview page. Every number updates itself each Monday._

## Why I built it

The "AI is killing data jobs" story is everywhere, and it rarely comes with data. Most opinions rest on one viral chart, a few layoff headlines or a feeling. I work in data, so I wanted to answer it the way I'd answer a client's question: collect the evidence, clean it, and let people check it themselves.

The project has two goals:

1. **Answer a real question with real data.** Is demand for data roles falling? Are salaries moving? Is remote work disappearing? Which skills do employers actually ask for?
2. **Show production-grade work, not a notebook.** Plenty of portfolios stop at a chart in a Jupyter file. I wanted something that runs on its own week after week, survives failures and documents its decisions, like a system a client could depend on.

## What it does

In plain terms, every Monday morning:

1. **Collect:** fetch fresh data-analyst postings from the [Adzuna](https://www.adzuna.co.uk/) jobs API for the UK and Spain.
2. **Clean:** convert every salary to euros per year, map job titles to official occupation codes ([ISCO-08](https://esco.ec.europa.eu/en/classification/occupation_main)), pick out skills, and label each role as remote, hybrid or on-site.
3. **Archive:** save that week's data as a permanent snapshot that is never edited or deleted.
4. **Combine:** merge the last six months of snapshots into one dataset, noting when each posting first appeared and when it was last seen.
5. **Publish:** rebuild the dashboard and publish it to GitHub Pages.

Every posting on the dashboard links back to the original ad, so you can check any data point.

![Pipeline architecture: weekly cron, fetch, normalise and dated release in the Python pipeline; then accumulate, latest release, build and dashboard in delivery](../../assets/images/posts/job-market-pulse/pipeline-architecture.png)

## A tour of the dashboard

The dashboard has nine pages. Filters for country, work arrangement, occupation group, salary range and dates apply across the pages, and the URL keeps them, so you can share an exact view with a link.

### Salary distribution

Every dot is one posting. Blue dots are salaries the employer stated in the ad; yellow dots are Adzuna's estimates for ads that gave no salary. One click hides the estimates, because a guess is not an offer.

![Salary distribution chart: a density curve over a dot histogram of 7,688 postings, median €63k, with stated salaries in blue and Adzuna estimates in yellow](../../assets/images/posts/job-market-pulse/salary-distribution.jpg)

### Weekly trends

Posting volume and median salary per week, by country. Trends are where an archive pays off: a one-off scrape can't show you change over time.

![Weekly trend charts: postings per week by country, and median salary by country, January to November 2026](../../assets/images/posts/job-market-pulse/weekly-trends.jpg)

### Skills, roles and geography

The top job titles, the 25 most requested skills, an occupation mix, and a choropleth map of Europe that already has space for more countries.

![Skills and roles page: top 15 job titles led by Data Analyst, and top 25 skills including statistics, SQL, business intelligence and Python](../../assets/images/posts/job-market-pulse/skills-and-titles.jpg)

![Map of Europe shaded by posting volume, with the UK and Spain highlighted](../../assets/images/posts/job-market-pulse/geography-map.jpg)

## What the data says (as of 30 November 2026)

The short version: **data analysts are not extinct.** In the last complete week of November the pipeline found about 360 new data-analyst postings across just two countries, and roughly 1,000 to 1,300 new postings arrive each week overall.

A few other signals from the current snapshot:

- **"Data Analyst" is still the most common title**, with about 1,380 postings, well ahead of everything else.
- **Entry-level roles still exist.** "Data Analyst Trainee" is the third most common title. If AI were wiping out junior roles first, that one would be the canary.
- **Adjacent roles are growing in.** Analytics engineers, BI analysts and data engineers make up a meaningful share, which suggests the job is shifting rather than vanishing.
- **Pay is solid.** The median salary across 7,688 postings with pay data is about **€63k**, and the middle half earn between €49k and €79k.
- **Remote work is a minority.** About one in five roles that state an arrangement is fully remote. Hybrid is the norm.

> [!WARNING]- Read the small print before quoting me
> This covers two countries and six months, and the first weeks undercount because collection only started in May 2026. It is a thermometer, not a verdict. The dashboard's **Quality & Coverage** and **Methodology** pages spell out every known gap, because a dashboard that hides its weaknesses can't be trusted.

## Under the hood

This section is for the engineers. The interesting parts are the decisions, not the tools.

### An archive you can't break

Each weekly run writes an **immutable**, dated Parquet file to its own GitHub Release. The "latest" dataset is never edited in place. It is recomputed every run as a pure function of the archive: union the last 180 days, deduplicate by posting ID, and derive `first_seen_at` and `last_seen_at`.

The payoff: if a run goes wrong, I re-run it and get the same answer. Nothing drifts, and nothing silently corrupts the history.

### GitHub as free infrastructure

- **GitHub Actions** is the scheduler (weekly cron, with a manual trigger).
- **GitHub Releases** is the storage and the CDN.
- **GitHub Pages** is the web host.

No cloud account, no database server and no monthly bill. For a dataset of this size, a database server would only add cost.

### SQL in your browser

The dashboard has no backend. At build time, the Parquet file becomes a small SQLite database. In your browser, [sql.js](https://sql.js.org/) (SQLite compiled to WebAssembly) runs every filter and chart query locally.

The first version used DuckDB-WASM, which is excellent, but it failed intermittently in Chromium browsers on Windows. My only workaround was a "please use Firefox" banner, and that reads as "broken" to most visitors. Switching to SQLite shrank the in-browser engine from about 40 MB to under 1 MB and fixed the bug. A parity test runs the old and new SQL side by side so the numbers never drift.

### Taxonomies, not keyword counting

Job titles are fuzzy-matched (rapidfuzz) to the EU's **ESCO / ISCO-08** occupation codes. Skills are extracted with an **Aho-Corasick** scan against roughly 14,000 ESCO skill concepts. That puts the data on the same codes that official labour statistics use, instead of my own made-up categories.

### Built to run unattended

- **Schema contracts** (pandera) validate every row, and malformed rows are quarantined instead of crashing the run.
- **A quality gate** blocks a publish if the run looks wrong, for example if far fewer rows arrive than usual.
- **A failed run opens a GitHub issue automatically,** so silence means it worked.
- **Security:** API keys are scrubbed from logs and error messages, CodeQL scans the code, and OpenSSF Scorecard checks the repository's security practices.
- **Quality:** strict type checking, 360+ automated tests, and Dependabot keeping dependencies current.

> [!TIP]+ The decision log
> Every significant choice is written up as an Architecture Decision Record, 29 so far, reversals included: why Adzuna-only, why weekly, why SQLite replaced DuckDB in the browser. If you want to see how I think, [DECISIONS.md](https://github.com/alex-wu/jobmarket_analyzer/blob/main/DECISIONS.md) is the best place to start.

## Decisions and trade-offs

The most useful thing I did was **cut scope**. The first plan had four job-board sources (Greenhouse, Lever, Ashby, Personio) plus official salary benchmarks from Eurostat, the OECD and Ireland's CSO. I built most of them. Then I shelved them and shipped with one reliable source.

One working pipeline beats five half-working ones. The adapters are still in the codebase behind a config switch, ready to come back once the core has proven stable.

Other trade-offs:

- **Weekly, not daily.** Hiring trends move in weeks, not hours, and a weekly run uses a tiny fraction of the free API quota.
- **Two countries before seven.** Adding a country is one line of config, but I'd rather add countries to a stable pipeline than debug seven at once.
- **Honest limitations, shown on the dashboard.** Only about 55% of titles match an official occupation code. The dashboard says so instead of hiding it.

## What's next

- **More of Europe:** Germany, France, the Netherlands, Italy and Poland.
- **A findings page:** written conclusions with charts, so you don't have to read the charts yourself.
- **More roles:** a preset system already exists. Software developers are next, then a switcher on the dashboard.
- **Carefully placed AI:** an LLM to classify the titles the fuzzy matcher misses, always with a deterministic fallback.

## For clients: what this shows I can do

If you have data arriving from an API, files or a vendor and want it cleaned, tracked over time and turned into a dashboard people trust, this is that pattern at small scale:

- **Automated ingestion** from third-party APIs, with retries and alerting.
- **Data quality** built in: contracts, quarantines and a quality gate before anything is published.
- **Standardisation** onto recognised reference data: currencies, occupation codes, skills.
- **Low-cost delivery:** a fast, shareable dashboard without servers to maintain.

## Try it

- 📊 **Explore the live dashboard:** [alex-wu.github.io/jobmarket_analyzer](https://alex-wu.github.io/jobmarket_analyzer/)
- 💻 **Read the source code:** [github.com/alex-wu/jobmarket_analyzer](https://github.com/alex-wu/jobmarket_analyzer)
- 🧭 **Read the architecture decisions:** [DECISIONS.md](https://github.com/alex-wu/jobmarket_analyzer/blob/main/DECISIONS.md)

The repository includes a quick-start guide. Add your own free Adzuna API key and change one config file to track a different role or country.
