import React, { ReactNode } from 'react'
import Head from 'next/head'
import { useRouter } from 'next/router'
import HashNav from './HashNav'
import TextLink from './TextLink'
import { footerLinks, LAST_UPDATED } from '../../lib/site'

type Props = {
  /** The page title: the heading on the title row, and the browser tab unless `tabTitle` says otherwise. */
  title: string
  tabTitle?: string
  /** Right end of the title row: the year on a piece, "Last updated…" on a clipping page. */
  aside?: ReactNode
  /** Pieces and clipping pages have no footer. */
  footer?: boolean
  /** Full-width content under the column (the clippings canvas). */
  below?: ReactNode
  children?: ReactNode
}

/**
 * Every page of the site: one 544px column with the title row (hash nav in the left gutter, title, right slot),
 * the page's content, and the footer pinned to the bottom. Page-wide pieces that outlive a navigation (sound,
 * the toolbox, the gutter overlay) are in SiteShell, mounted once by pages/_app.tsx.
 */
const Layout = ({ title, tabTitle, aside, footer = true, below, children }: Props) => {
  const { pathname } = useRouter()
  return (
    <div className="site">
      <Head>
        <title>{tabTitle ?? title}</title>
        <meta charSet="utf-8" />
        <meta name="viewport" content="initial-scale=1.0, width=device-width" />
        <link rel="icon" href="/favicon.svg" type="image/svg+xml" />
      </Head>

      <main className="site-column site-main">
        <header className="title-row">
          <HashNav />
          <h1 className="title">{title}</h1>
          {aside ? <div className="title-aside">{aside}</div> : null}
        </header>
        {children}
      </main>

      {below ? <div className="site-below">{below}</div> : null}

      {footer ? (
        <footer className="site-footer site-column">
          <nav aria-label="Pages">
            {footerLinks.map((link) => {
              const here = pathname === link.href
              return (
                <TextLink
                  key={link.href}
                  href={link.href}
                  current={here}
                  // Already here: nothing happens, so it only murmurs a quiet error instead of the navigate cue.
                  sound={here ? 'error' : 'navigate'}
                  {...(here ? { 'data-sound-emphasis': 'subtle', 'data-sound-volume': 0.25 } : {})}
                  onClick={here ? (e) => e.preventDefault() : undefined}
                >
                  {link.label}
                </TextLink>
              )
            })}
          </nav>
          <div className="site-footer-updated hide-narrow">{LAST_UPDATED}</div>
        </footer>
      ) : null}
    </div>
  )
}

export default Layout
