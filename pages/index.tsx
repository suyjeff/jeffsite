import React from 'react'
import Layout from '../components/site/Layout'
import { Intro, RowSection } from '../components/site/Row'
import { home } from '../lib/site'

export default function Home() {
  return (
    <Layout title={home.title} tabTitle="Jeff Su">
      <Intro>{home.intro}</Intro>
      <RowSection label="Work" rows={home.work} />
    </Layout>
  )
}
