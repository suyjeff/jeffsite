import type { ClippingSet } from '../site'
import type { Clipping, Variant } from './types'
import basketball from '../../content/clippings/generated/basketball.json'
import ralphLauren from '../../content/clippings/generated/ralph-lauren.json'

export type { Clipping, Variant } from './types'

/** Each set's clippings, as `npm run clippings` built them (content/clippings/generated/). */
export const clippingSets: Record<ClippingSet, Clipping[]> = {
  basketball: basketball.items as Clipping[],
  'ralph-lauren': ralphLauren.items as Clipping[],
}

export const srcSet = (variants: Variant[]) => variants.map((v) => `${v.src} ${v.w}w`).join(', ')

/** The narrowest still at least `cssWidth * dpr` wide (or the widest there is). */
export function stillFor(c: Clipping, cssWidth: number, dpr = 1): Variant {
  const need = cssWidth * dpr
  return c.stills.find((v) => v.w >= need) ?? c.stills[c.stills.length - 1]
}
