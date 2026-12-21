# jeffsite

My personal site, sujeff.com: Next.js (pages router) as a static export, Tailwind, Markdown for writing.

`bash scripts/check.sh` decides when a change is done. It runs the unit tests, a fresh build, the typecheck and the acceptance tests on the built site. CI runs the same script on every PR. `npm run dev` serves the site on :3000, and the `verify` skill covers checking a change in a browser.

## What the code doesn't tell you

- Merging to `main` deploys. `deploy.yml` runs `scripts/check.sh`, then publishes `out/` to the `gh-pages` branch, which GitHub Pages serves, so anything on `main` is live within minutes. Work on a branch. When I ask you to ship it, push and merge it yourself, but only once `check.sh` passes, because a failing deploy leaves the live site on the previous version. Never push to `gh-pages` or force-push, since that skips the checks or rewrites what's live.
- Nothing runs on a server. `next.config.mjs` sets `output: 'export'` and Pages only serves files, so API routes, `getServerSideProps`, middleware and `next/image` optimization won't work. Content is read from files at build time in `getStaticProps`.
- The pieces in `writing/*.md` are mine and in my voice. The lowercase and loose punctuation are deliberate. Don't change the wording, including typos, unless I ask. Layout, components and frontmatter are fair game. Each piece needs a `title` and a `date` (`YYYY-MM-DD`). The acceptance tests check both.
- `/fantasy` only forwards links people already shared to ff.sujeff.com, keeping the query and hash. Keep it working. The app itself lives in the separate `fantasy` repo.
- `public/resume/page.svg` and `components/resume/resumeText.ts` are generated from the résumé PDF by `npm run resume`, which needs poppler. Regenerate them rather than editing them by hand, because the viewer's invisible text layer has to line up with the art. When the PDF's file name changes, update it in `package.json`.
- `case-studies/` is a 2024 placeholder. Nothing links to it and it doesn't use `Layout`, so ask before building on it.
- The footer's "Last updated" month is `LAST_UPDATED` in `lib/site.ts`, set by hand. Bump it when the content changes.

## UI work

Changes to how the site looks or moves go through the design skills in `.claude/skills/`: load the `better-*` skill that owns what you're changing, and use `better-interface` to review a whole screen or flow. `interface-review` covers a diff, but only I can start it, so ask me to run it. Colours come from the palette tokens in `styles/tokens.css`. `data-theme` on `<html>` picks the palette and the OS light or dark setting plays no part, so a new colour needs a value in all four palettes. Motion has to respect reduced motion; `styles/site.css` shows the pattern.

## Commits

Use a conventional prefix (`feat:`, `fix:`, `style:`, `chore:`) and make one change per commit, so the history reads as a changelog of the site.
