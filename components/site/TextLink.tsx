import type { AnchorHTMLAttributes, ReactNode } from 'react'
import Link from 'next/link'
import type { Cue } from '../../lib/sound'
import HapticSwitch from './HapticSwitch'

type Props = Omit<AnchorHTMLAttributes<HTMLAnchorElement>, 'href'> & {
  href: string
  children: ReactNode
  /** The current page: drawn in the secondary colour with no hover fill. */
  current?: boolean
  /** Override the click cue. By default a link inside the portfolio plays `open`, one that leaves plays `select`. */
  sound?: Cue | 'none'
  /** A cue for the mouse arriving on the link (quiet and quick; see lib/sound.ts). */
  soundHover?: Cue
}

/**
 * The site's link. Base: plain text. Hover: a straight-edged fill hugging the text. Active (`current`): secondary
 * colour. Routes inside the site go through next/link; http links open in a new tab.
 */
export default function TextLink({ href, children, current, sound, soundHover, className, ...rest }: Props) {
  const props = {
    ...rest,
    className: className ? `link ${className}` : 'link',
    'aria-current': current ? ('page' as const) : undefined,
    'data-sound': sound,
    'data-sound-hover': soundHover,
  }
  const haptic = sound === 'none' ? null : <HapticSwitch />
  if (href.startsWith('/')) {
    return (
      <Link href={href} {...props}>
        {children}
        {haptic}
      </Link>
    )
  }
  const web = /^https?:/.test(href)
  return (
    <a href={href} target={web ? '_blank' : undefined} rel={web ? 'noopener noreferrer' : undefined} {...props}>
      {children}
      {haptic}
    </a>
  )
}
