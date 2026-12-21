import React from 'react'
import Layout from '../components/site/Layout'
import { Intro, Row, RowSection, Section } from '../components/site/Row'
import ClippingRow from '../components/clippings/ClippingRow'
import { thoughts } from '../lib/site'
import { listPieces, type PieceMeta } from '../lib/writing'

export default function ThoughtsPage({ pieces }: { pieces: PieceMeta[] }) {
  return (
    <Layout title={thoughts.title}>
      <Intro>{thoughts.intro}</Intro>
      <Section label="Writing">
        {pieces.map((piece) => (
          <Row key={piece.slug} primary={piece.title} value={piece.year} href={`/writing/${piece.slug}`} />
        ))}
      </Section>
      <Section label="Clippings">
        {thoughts.clippings.filter((c) => !c.hidden).map((c) => (
          <ClippingRow key={c.set} set={c.set} title={c.title} />
        ))}
      </Section>
      <RowSection label="Case studies" rows={thoughts.caseStudies} />
      <RowSection label="Links" rows={thoughts.links} />
    </Layout>
  )
}

export async function getStaticProps() {
  return { props: { pieces: listPieces() } }
}
