/** What every clipping has, whatever it is: a file in clippings/<set>/ and its details (see source.ts, notes.ts). */
export type ClippingEntry = {
  /** The file name as a slug; also the start of a picture's asset filenames. */
  id: string
  /** The file's name in clippings/<set>/. */
  file: string
  /** What the clipping is, for screen readers. */
  alt: string
  /** Shown under the clipping in the focus view. */
  caption?: string
  /** YYYY-MM-DD. */
  added: string
}

export type Variant = { w: number; src: string }

/** A picture as scripts/clippings.ts writes it to content/clippings/generated/<set>.json. */
export type PictureClipping = ClippingEntry & {
  kind: 'picture'
  /** First 8 hex of the original's SHA-1: in the filenames, and how the script knows a picture is unchanged. */
  hash: string
  /** The original's pixel size (for an animation, one frame's). */
  width: number
  height: number
  /** The picture's dominant colour, filled in while it loads. */
  color: string
  /** A 16px-wide blurry copy, as a data URL, drawn under the picture while it loads. */
  lqip: string
  /** Still WebPs, narrowest first. For an animation these are its first frame (the poster). */
  stills: Variant[]
  /** An animation as H.264 MP4 (made when ffmpeg was around), preferred over `animated`. */
  video?: Variant
  /** An animation as animated WebPs, narrowest first (made with npm packages alone). */
  animated?: Variant[]
}

/** Where a snippet comes from. */
export type Source = {
  title: string
  /** A whole work (a book, a film) has its title in italics; a part of one (an article, a song) in quotation marks. */
  whole: boolean
  author?: string
  /** The newspaper, magazine, album or book it's in, or a book's publisher. */
  publication?: string
  /** YYYY, YYYY-MM or YYYY-MM-DD. */
  published?: string
  href?: string
}

/** A passage of someone's writing. */
export type TextClipping = ClippingEntry & { kind: 'text'; paragraphs: string[]; source: Source }

/** A link to a website. */
export type LinkClipping = ClippingEntry & {
  kind: 'link'
  href: string
  /** The site's address, or the title it was given. */
  name: string
  /** The line under the name. */
  note?: string
  /** The site's favicon as a data URL. Without one the card shows a pentagon. */
  icon?: string
}

export type CardClipping = TextClipping | LinkClipping
export type Clipping = PictureClipping | CardClipping

export type ClippingManifest = { set: string; items: Clipping[] }
