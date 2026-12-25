import Layout from '../components/site/Layout'
import { Intro, RowSection } from '../components/site/Row'
import { unlockToolbox } from '../components/toolbox/ToolboxMount'
import { home } from '../lib/site'

/** Unlocks the toolbox when tapped, since a phone has no keyboard to type the secret on. Looks like plain text. */
const TAP_WORD = 'designer'

export default function Home() {
  const [before, after] = home.intro.split(TAP_WORD)
  return (
    <Layout title={home.title} tabTitle="Jeff Su">
      <Intro>
        <>
          {before}
          <span onClick={unlockToolbox}>{TAP_WORD}</span>
          {after}
        </>
      </Intro>
      <RowSection label="Work" rows={home.work} />
    </Layout>
  )
}
