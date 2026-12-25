import Layout from '../components/site/Layout'
import HapticSwitch from '../components/site/HapticSwitch'
import { Intro, RowSection } from '../components/site/Row'
import { unlockToolbox } from '../components/toolbox/ToolboxMount'
import { usePrefs } from '../lib/prefs'
import { home } from '../lib/site'

/** Unlocks the toolbox when pressed, no keyboard needed. Hovers like a link until then, and is plain text after. */
const UNLOCK_WORD = 'designer'

export default function Home() {
  const { toolboxUnlocked } = usePrefs()
  const [before, after] = home.intro.split(UNLOCK_WORD)
  return (
    <Layout title={home.title} tabTitle="Jeff Su">
      <Intro>
        <>
          {before}
          {toolboxUnlocked ? (
            UNLOCK_WORD
          ) : (
            <button type="button" className="link" onClick={unlockToolbox}>
              {UNLOCK_WORD}
              <HapticSwitch />
            </button>
          )}
          {after}
        </>
      </Intro>
      <RowSection label="Work" rows={home.work} />
    </Layout>
  )
}
