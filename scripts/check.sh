#!/usr/bin/env bash
# The one command that decides whether a change is done. CI runs it on every PR and before every deploy, and the
# Stop hook (.claude/hooks/on-stop.sh) runs it before a cloud session may finish. It works from a fresh clone on
# macOS or Ubuntu, needs no secrets or services, and exits non-zero as soon as anything fails.
set -euo pipefail
cd "$(dirname "$0")/.."

step() { printf '\n== %s\n' "$1"; }

# A fresh clone, or a lockfile that changed since the last install.
if [ ! -f node_modules/.package-lock.json ] || [ package-lock.json -nt node_modules/.package-lock.json ]; then
  step "install"
  npm ci --no-audit --no-fund
fi

# Web copies of the pictures in clippings/, which the tests and the build read.
step "clippings"
npx tsx scripts/clippings.ts

step "unit tests"
npx vitest run

# Builds out/ from scratch, so the acceptance tests never read a stale export.
step "build"
rm -rf out
npx next build --webpack

# After the build, which writes next-env.d.ts.
step "typecheck"
npx tsc --noEmit

step "acceptance tests"
npx vitest run --config vitest.acceptance.config.ts

printf '\nAll checks passed.\n'
