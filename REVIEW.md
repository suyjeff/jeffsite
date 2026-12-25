# Review guide

sujeff.com is a static personal site, and a merge to `main` publishes it. A change fails review if it would:

- break a page, or a link people have already shared (`/fantasy`, `/writing/<slug>`, the résumé PDF);
- need a server: API routes, `getServerSideProps`, middleware or image optimization can't run in the static export;
- change the wording of anything in `writing/*.md` that the PR doesn't say it changes;
- add a colour token without a value in every palette (`styles/tokens.css`), or motion that ignores reduced motion;
- change what decides a pass (`scripts/check.sh`, `tests/acceptance/`, `vitest*.config.ts`, `.claude/hooks/`, `.claude/settings.json`, `.github/`) without explaining why in the PR description.

Give a file and line as evidence for every finding. Skip what CI already checks: types, unit and acceptance tests, the build, and broken internal links. List at most five nits, and label them as nits.
