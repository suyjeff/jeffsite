import React from 'react'
import {
  AtSymbolIcon as AtOutline,
  BookOpenIcon as BookOutline,
  CubeIcon as CubeOutline,
  HashtagIcon as HashOutline,
} from '@heroicons/react/24/outline'
import {
  ArrowLeftIcon as ArrowLeftSolid,
  AtSymbolIcon as AtSolid,
  BookOpenIcon as BookSolid,
  CubeIcon as CubeSolid,
  HashtagIcon as HashSolid,
} from '@heroicons/react/24/solid'

/**
 * The hash nav's glyphs: Heroicons v2 (MIT, https://heroicons.com). At rest each is the 24/outline drawing;
 * hovered, focused or current it takes the 24/solid one, as in the Figma's hash nav frame.
 */
const ICONS = {
  hash: HashOutline,
  'hash-solid': HashSolid,
  'arrow-left-solid': ArrowLeftSolid,
  at: AtOutline,
  'at-solid': AtSolid,
  cube: CubeOutline,
  'cube-solid': CubeSolid,
  'book-open': BookOutline,
  'book-open-solid': BookSolid,
} as const

export type IconName = keyof typeof ICONS

export const Icon = ({ name, ...rest }: { name: IconName } & React.SVGAttributes<SVGSVGElement>) => {
  const Glyph = ICONS[name]
  return <Glyph width={16} height={16} aria-hidden="true" focusable="false" {...rest} />
}
