import { defineConfig } from 'vitest/config'

// Acceptance tests read the built site in out/, so they run after `next build` (scripts/check.sh), not with `npm test`.
export default defineConfig({
  test: {
    environment: 'node',
    include: ['tests/acceptance/**/*.test.ts'],
  },
})
