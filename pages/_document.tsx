import { Head, Html, Main, NextScript } from 'next/document'
import { themeInitScript } from '../lib/prefs'

/**
 * The document shell: declares the page language so screen readers pronounce it right (WCAG 3.1.1), and stamps
 * the visitor's palette and era on <html> before anything paints, so a static page never flashes the wrong theme.
 */
const Document = () => (
  <Html lang="en">
    <Head>
      <script dangerouslySetInnerHTML={{ __html: themeInitScript }} />
      {/* The two faces nearly every page sets text in, fetched alongside the CSS rather than after it. */}
      <link rel="preload" href="/fonts/Lars-Regular.ttf" as="font" type="font/ttf" crossOrigin="anonymous" />
      <link rel="preload" href="/fonts/Lars-Medium.ttf" as="font" type="font/ttf" crossOrigin="anonymous" />
    </Head>
    <body>
      <Main />
      <NextScript />
    </body>
  </Html>
)

export default Document
