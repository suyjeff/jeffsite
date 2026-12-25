---
name: verify
description: Run sujeff.com for real and check a change the way a visitor sees it. Use after any change to pages, components, styles, writing or the résumé viewer, before calling the work done; scripts/check.sh proves it builds, this proves it looks and behaves right.
---

# Verify a change on the real site

`bash scripts/check.sh` must pass first. It builds `out/`, which is exactly what GitHub Pages serves, so verify against that build rather than the dev server whenever you can: the static export is where routing, `.html` paths and asset URLs differ from dev.

## Serve it

- Built site (preferred): `python3 -m http.server 3200 -d out`, then open http://localhost:3200. GitHub Pages serves `/about` from `about.html`, but this server doesn't, so open `/about.html` and `/writing/<slug>.html` locally. Links clicked inside the site still work because Next routes them on the client.
- Dev server, for quick style iteration: `npm run dev` (port 3000).
- In the desktop app, use the browser pane (`preview_start`); `.claude/launch.json` may define `jeffsite-dev` and `jeffsite-static` on this machine. In a cloud session without a browser, use `curl -sf` against the static server and read the HTML.

## Check

1. The pages the change touches, plus `/`, `/thoughts` and one writing piece: no console errors, no 404s in the network log.
2. Widths 320, 390, 768 and 1280px. The layout is a single 544px column; nothing should scroll sideways.
3. All four palettes, and all four eras if the hash nav or toolbox changed. The system theme plays no part. Type `y2k` on the home page, or tap "designer" in its intro, to unlock the toolbox, or set the `jeffsite:prefs` key in localStorage (`lib/prefs.ts`).
4. The résumé link on `/about` opens the viewer (the genie animation from `components/resume/genie.ts`) and closes back into the link; the PDF download works.
5. Motion: the reveal plays on load and on every page change, and with reduced motion turned on nothing moves.
6. `/fantasy` forwards to ff.sujeff.com with the query string and hash kept.

## Report

Say which pages, widths, palettes and eras you checked and what you could not check (for example, no browser in a cloud session). Attach a screenshot of the changed page at 390px and 1280px when you have a browser.
