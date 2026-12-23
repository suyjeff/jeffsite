import type { ClippingSet } from '../site'
import type { Clipping, PictureClipping, Variant } from './types'
import basketball from '../../content/clippings/generated/basketball.json'
import ralphLauren from '../../content/clippings/generated/ralph-lauren.json'
import stuffILike from '../../content/clippings/generated/stuff-i-like.json'

export type { CardClipping, Clipping, PictureClipping, Variant } from './types'

/** Each set's clippings, as scripts/clippings.ts built them from clippings/<set>/. */
export const clippingSets: Record<ClippingSet, Clipping[]> = {
  basketball: basketball.items as Clipping[],
  'ralph-lauren': ralphLauren.items as Clipping[],
  'stuff-i-like': stuffILike.items as Clipping[],
}

export const srcSet = (variants: Variant[]) => variants.map((v) => `${v.src} ${v.w}w`).join(', ')

/** The narrowest still at least `cssWidth * dpr` wide (or the widest there is). */
export function stillFor(c: PictureClipping, cssWidth: number, dpr = 1): Variant {
  const need = cssWidth * dpr
  return c.stills.find((v) => v.w >= need) ?? c.stills[c.stills.length - 1]
}
