import React from 'react'
import Layout from '../components/site/Layout'
import { Intro, RowSection } from '../components/site/Row'
import { projects } from '../lib/site'

export default function ProjectsPage() {
  return (
    <Layout title={projects.title}>
      <Intro>{projects.intro}</Intro>
      <RowSection label="Web" rows={projects.web} />
    </Layout>
  )
}
