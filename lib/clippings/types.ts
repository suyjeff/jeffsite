/** What a picture in clippings/<set>/ and its optional entry in captions.md say about it (see source.ts). */
export type ClippingEntry = {
  /** The file name as a slug; also the start of its asset filenames. */
  id: string
  /** The picture's filename in clippings/<set>/. */
  file: string
  /** What the picture shows, for screen readers. */
  alt: string
  /** Shown under the picture in the focus view. */
  caption?: string
  /** YYYY-MM-DD. */
  added: string
}

export type Variant = { w: number; src: string }

/** One clipping as scripts/clippings.ts writes it to content/clippings/generated/<set>.json. */
export type Clipping = ClippingEntry & {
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

export type ClippingManifest = { set: string; items: Clipping[] }
