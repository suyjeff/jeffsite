// Renders an icon SVG to a 1024 × 1024 PNG with Chromium (Playwright).
//   node Tools/render_icon.js icon.svg AppIcon.png
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');

(async () => {
  const [svgPath, outPath] = process.argv.slice(2);
  const svg = fs.readFileSync(svgPath, 'utf8');
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 1024, height: 1024 }, deviceScaleFactor: 1 });
  await page.setContent(`<html><body style="margin:0;background:#000">${svg}</body></html>`);
  await page.screenshot({ path: path.resolve(outPath), clip: { x: 0, y: 0, width: 1024, height: 1024 } });
  await browser.close();
})();
