import React from 'react'
import Layout from '../components/site/Layout'
import { Intro, Row, RowLabel, RowSection, Section } from '../components/site/Row'
import ResumeLink from '../components/resume/ResumeLink'
import { about } from '../lib/site'

export default function AboutPage() {
  const { x, linkedin, github, email } = about.links
  return (
    <Layout title={about.title}>
      <Intro>{about.intro}</Intro>
      <RowSection label="Education" rows={about.education} />
      <Section label="Links and socials">
        <Row {...x} />
        <Row {...linkedin} />
        <Row>
          <ResumeLink className="link">
            <RowLabel primary="Resumé" />
          </ResumeLink>
        </Row>
        <Row {...github} />
        <Row {...email} />
      </Section>
      <RowSection label="Colophon" rows={about.colophon} />
    </Layout>
  )
}
