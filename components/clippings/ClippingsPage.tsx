import React from 'react'
import Layout from '../site/Layout'
import { Intro } from '../site/Row'
import ClippingCanvas from './ClippingCanvas'
import { clippingIntro, clippingTitle, LAST_UPDATED, type ClippingSet } from '../../lib/site'
import { clippingSets } from '../../lib/clippings'

/** A clipping page: the title row with its date, the description, and the set's canvas underneath. */
export default function ClippingsPage({ set }: { set: ClippingSet }) {
  const intro = clippingIntro[set]
  const items = clippingSets[set]
  return (
    <Layout
      title={clippingTitle(set)}
      aside={<span className="hide-narrow">{LAST_UPDATED}</span>}
      footer={false}
      below={items.length ? <ClippingCanvas clippings={items} /> : undefined}
    >
      {intro.length ? <Intro long>{intro}</Intro> : null}
    </Layout>
  )
}
