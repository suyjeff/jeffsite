import React from 'react'
import Head from 'next/head'
import Layout from './Layout'
import TextLink from './TextLink'

/**
 * A route that moved. The static export can't redirect, so the page replaces itself as soon as it loads (query
 * and hash carried over), and shows a plain link for anyone without scripts.
 */
export default function Forward({ to, title, label, children }: { to: string; title: string; label: string; children?: React.ReactNode }) {
  const forward = `location.replace(${JSON.stringify(to)} + location.search + location.hash)`
  return (
    <Layout title={title}>
      <Head>
        <script dangerouslySetInnerHTML={{ __html: forward }} />
        <meta name="robots" content="noindex" />
        {children}
      </Head>
      <div className="prose-block">
        <p>
          <TextLink href={to}>{label}</TextLink>
        </p>
      </div>
    </Layout>
  )
}
