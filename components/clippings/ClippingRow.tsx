import { useState } from 'react'
import { Row } from '../site/Row'
import ClippingFan from './ClippingFan'
import type { ClippingSet } from '../../lib/site'

/** A clippings row on /thoughts: links to the set's page, and fans its clippings into the right gutter on hover. */
export default function ClippingRow({ set, title }: { set: ClippingSet; title: string }) {
  const [open, setOpen] = useState(false)
  return (
    <>
      <Row
        primary={title}
        href={`/clippings/${set}`}
        linkProps={{
          soundHover: 'count',
          onPointerEnter: (e) => e.pointerType === 'mouse' && setOpen(true),
          onPointerLeave: () => setOpen(false),
          onFocus: (e) => e.currentTarget.matches(':focus-visible') && setOpen(true),
          onBlur: () => setOpen(false),
        }}
      />
      <ClippingFan set={set} open={open} />
    </>
  )
}
