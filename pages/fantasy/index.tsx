import React from 'react'
import Forward from '../../components/site/Forward'

// The fantasy app moved to its own site. Links already shared to sujeff.com/fantasy (league, season and reveal in the
// query, the section in the hash) carry on to the same place there, so this keeps both.
const APP = 'https://ff.sujeff.com/'

export default function FantasyMoved() {
  return (
    <Forward to={APP} title="Fantasy" label="ff.sujeff.com">
      {/* Link previews don't run the script, so an old link still unfurls to the app's card. */}
      <meta property="og:title" content="Weekly Power Rank" />
      <meta property="og:url" content={APP} />
      <meta property="og:image" content={`${APP}og.png`} />
      <meta name="twitter:card" content="summary_large_image" />
    </Forward>
  )
}
