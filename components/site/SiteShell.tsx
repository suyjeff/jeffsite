import React, { ReactNode, useEffect, useState } from 'react'
import { createPortal } from 'react-dom'
import { bindSound } from '../../lib/sound'
import { bindEmptyPress } from '../../lib/emptyPress'
import ToolboxMount from '../toolbox/ToolboxMount'

export const GUTTER_RIGHT_ID = 'gutter-right'

/**
 * Mounted once around every site page by pages/_app.tsx, so it survives navigation: the page's one sound
 * listener, the toolbox's mount point, and the right-gutter slot overlays render into.
 */
export default function SiteShell({ children }: { children: ReactNode }) {
  useEffect(() => bindSound(), [])
  useEffect(() => bindEmptyPress(), [])
  return (
    <>
      {children}
      <div id={GUTTER_RIGHT_ID} className="gutter-right" />
      <div className="toolbox-anchor">
        <ToolboxMount />
      </div>
    </>
  )
}

/**
 * Render into the right gutter: a fixed, click-through box covering the right third of the viewport (from the
 * column's right edge to the screen edge, full height). Centre things in it with top/left 50%.
 */
export function GutterPortal({ children }: { children: ReactNode }) {
  const [host, setHost] = useState<HTMLElement | null>(null)
  useEffect(() => setHost(document.getElementById(GUTTER_RIGHT_ID)), [])
  return host ? createPortal(children, host) : null
}
