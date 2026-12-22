import React, { ReactNode } from 'react'
import TextLink from './TextLink'
import type { RowData } from '../../lib/site'

/** "Primary, Secondary": the primary half in the text colour, the rest in the secondary colour. */
export const RowLabel = ({ primary, secondary }: { primary: ReactNode; secondary?: ReactNode }) => (
  <>
    {primary}
    {secondary ? <span className="secondary">, {secondary}</span> : null}
  </>
)

type RowProps = Partial<RowData> & {
  /** Passed to the link when the row has an href (data attributes, hover handlers, a sound override). */
  linkProps?: Omit<React.ComponentProps<typeof TextLink>, 'href' | 'children'>
  /** Replaces the left side entirely, for a row whose link is its own component (the resumé). */
  children?: ReactNode
}

/** One line of a list: "Primary, Secondary" on the left, linked when there's an href, and a value on the right. */
export const Row = ({ primary, secondary, value, href, linkPrimary, linkProps, children }: RowProps) => {
  const link = (body: ReactNode) => (
    <TextLink href={href!} {...linkProps}>
      {body}
    </TextLink>
  )
  const label = !href ? (
    <RowLabel primary={primary} secondary={secondary} />
  ) : linkPrimary ? (
    <RowLabel primary={link(primary)} secondary={secondary} />
  ) : (
    link(<RowLabel primary={primary} secondary={secondary} />)
  )
  return (
    <li className="row">
      <span className="row-main">{children ?? label}</span>
      {value ? <span className="row-value">{value}</span> : null}
    </li>
  )
}

/** A labelled group of rows ("Work", "Writing"…). With no rows (everything in it hidden) it isn't drawn at all. */
export const Section = ({ label, children }: { label: string; children: ReactNode }) =>
  React.Children.count(children) ? (
    <section className="section">
      <h2 className="section-label">{label}</h2>
      <ul className="rows">{children}</ul>
    </section>
  ) : null

/** A section straight from data. */
export const RowSection = ({ label, rows }: { label: string; rows: RowData[] }) => (
  <Section label={label}>
    {rows.filter((row) => !row.hidden).map((row, i) => (
      <Row key={i} {...row} />
    ))}
  </Section>
)

/** The paragraphs under a page title. */
export const Intro = ({ children, long }: { children: string | string[]; long?: boolean }) => (
  <div className={long ? 'prose-block is-long' : 'prose-block'}>
    {(Array.isArray(children) ? children : [children]).map((p, i) => (
      <p key={i}>{p}</p>
    ))}
  </div>
)
