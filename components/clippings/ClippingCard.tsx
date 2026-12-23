import React, { type ReactNode } from 'react'
import { ArrowTopRightOnSquareIcon } from '@heroicons/react/24/outline'
import type { CardClipping } from '../../lib/clippings'
import { citedTitle, formatPublished, nested } from '../../lib/clippings/cite'
import type { Source } from '../../lib/clippings/types'
import TextLink from '../site/TextLink'

/**
 * A snippet or a link, drawn the same on the canvas, in the focus view and in the fan-out (`--k` sizes it, see
 * styles/clippings.css). Its source is the one thing on it that leaves the site; `inert` draws that as plain text.
 */
export default function ClippingCard({ clipping: c, inert }: { clipping: CardClipping; inert?: boolean }) {
  const link = (href: string | undefined, className: string, children: ReactNode) =>
    href && !inert ? (
      <TextLink href={href} className={className} draggable={false}>
        {children}
      </TextLink>
    ) : (
      <span className={className}>{children}</span>
    )

  if (c.kind === 'link') {
    return (
      <div className="clip-card">
        {c.icon ? <img className="clip-card-icon" src={c.icon} alt="" draggable={false} /> : <Pentagon />}
        {link(
          c.href,
          'clip-source clip-site',
          <>
            <span>{c.name}</span>
            <ArrowTopRightOnSquareIcon aria-hidden="true" />
          </>,
        )}
        {c.note ? <p className="clip-card-note">{c.note}</p> : null}
      </div>
    )
  }

  return (
    <figure className="clip-card">
      <blockquote cite={c.source.href}>
        {c.paragraphs.map((p, i) => (
          // Every paragraph opens the quotation, and the last one closes it.
          <p key={i}>
            “{nested(p)}
            {i === c.paragraphs.length - 1 ? '”' : null}
          </p>
        ))}
      </blockquote>
      <figcaption className={c.source.whole ? 'clip-cite' : 'clip-cite clip-cite-quoted'}>
        {link(c.source.href, 'clip-source', <Citation source={c.source} />)}
      </figcaption>
    </figure>
  )
}

/** The title on its own line, then who wrote it, where it ran and when. */
function Citation({ source: s }: { source: Source }) {
  const details = [
    s.author,
    // What a part is in is itself a whole work; what puts out a whole work is a publisher.
    s.publication && (s.whole ? s.publication : <cite>{s.publication}</cite>),
    s.published && formatPublished(s.published),
  ].filter(Boolean)
  return (
    <>
      {s.whole ? <cite>{s.title}</cite> : citedTitle(s)}
      {details.length ? <br /> : null}
      {details.map((d, i) => (
        <React.Fragment key={i}>
          {i ? ', ' : null}
          {d}
        </React.Fragment>
      ))}
    </>
  )
}

/** The Figma frame's polygon: a regular pentagon in a 24px circle. */
const Pentagon = () => (
  <svg className="clip-card-icon" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true">
    <path d="M12 0 23.413 8.292 19.053 21.708H4.947L.587 8.292Z" />
  </svg>
)
