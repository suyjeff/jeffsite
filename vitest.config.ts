import { defineConfig } from 'vitest/config'

export default defineConfig({
  test: {
    environment: 'jsdom',
    // These need a built site; scripts/check.sh runs them with vitest.acceptance.config.ts after the build.
    exclude: ['**/node_modules/**', 'tests/acceptance/**'],
  },
})
