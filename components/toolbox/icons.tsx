
/**
 * Toolbox glyphs: Heroicons v2 (MIT, https://heroicons.com), 20/solid, the official paths verbatim:
 * wrench-screwdriver (the button), x-mark (the button while a tool's panel is open), clock, speaker-wave,
 * speaker-x-mark, command-line, swatch. Heroicons has no type icon, so `typeface` (the typeface changer's boxed "Tt") is
 * drawn to match them: a filled 20px tile like command-line's, with the letters knocked out in the path itself.
 * Not through an SVG mask: that came out blurry in Safari on a phone.
 * Inlined as SVG markup because they're painted through a mask (so skins can fill them with gradients).
 */
export const TOOLBOX_ICONS = {
  "tools": "<path fill-rule=\"evenodd\" clip-rule=\"evenodd\" d=\"M14.5 10a4.5 4.5 0 0 0 4.284-5.882c-.105-.324-.51-.391-.752-.15L15.34 6.66a.454.454 0 0 1-.493.11 3.01 3.01 0 0 1-1.618-1.616.455.455 0 0 1 .11-.494l2.694-2.692c.24-.241.174-.647-.15-.752a4.5 4.5 0 0 0-5.873 4.575c.055.873-.128 1.808-.8 2.368l-7.23 6.024a2.724 2.724 0 1 0 3.837 3.837l6.024-7.23c.56-.672 1.495-.855 2.368-.8.096.007.193.01.291.01ZM5 16a1 1 0 1 1-2 0 1 1 0 0 1 2 0Z\"/><path d=\"M14.5 11.5c.173 0 .345-.007.514-.022l3.754 3.754a2.5 2.5 0 0 1-3.536 3.536l-4.41-4.41 2.172-2.607c.052-.063.147-.138.342-.196.202-.06.469-.087.777-.067.128.008.257.012.387.012ZM6 4.586l2.33 2.33a.452.452 0 0 1-.08.09L6.8 8.214 4.586 6H3.309a.5.5 0 0 1-.447-.276l-1.7-3.402a.5.5 0 0 1 .093-.577l.49-.49a.5.5 0 0 1 .577-.094l3.402 1.7A.5.5 0 0 1 6 3.31v1.277Z\"/>",
  "x": "<path d=\"M6.28 5.22a.75.75 0 0 0-1.06 1.06L8.94 10l-3.72 3.72a.75.75 0 1 0 1.06 1.06L10 11.06l3.72 3.72a.75.75 0 1 0 1.06-1.06L11.06 10l3.72-3.72a.75.75 0 0 0-1.06-1.06L10 8.94 6.28 5.22Z\"/>",
  "clock": "<path fill-rule=\"evenodd\" clip-rule=\"evenodd\" d=\"M10 18a8 8 0 1 0 0-16 8 8 0 0 0 0 16Zm.75-13a.75.75 0 0 0-1.5 0v5c0 .414.336.75.75.75h4a.75.75 0 0 0 0-1.5h-3.25V5Z\"/>",
  "speaker": "<path d=\"M10.5 3.75a.75.75 0 0 0-1.264-.546L5.203 7H2.667a.75.75 0 0 0-.7.48A6.985 6.985 0 0 0 1.5 10c0 .887.165 1.737.468 2.52.111.29.39.48.7.48h2.535l4.033 3.796a.75.75 0 0 0 1.264-.546V3.75ZM16.45 5.05a.75.75 0 0 0-1.06 1.061 5.5 5.5 0 0 1 0 7.778.75.75 0 0 0 1.06 1.06 7 7 0 0 0 0-9.899Z\"/><path d=\"M14.329 7.172a.75.75 0 0 0-1.061 1.06 2.5 2.5 0 0 1 0 3.536.75.75 0 0 0 1.06 1.06 4 4 0 0 0 0-5.656Z\"/>",
  "speaker-x": "<path d=\"M10.047 3.062a.75.75 0 0 1 .453.688v12.5a.75.75 0 0 1-1.264.546L5.203 13H2.667a.75.75 0 0 1-.7-.48A6.985 6.985 0 0 1 1.5 10c0-.887.165-1.737.468-2.52a.75.75 0 0 1 .7-.48h2.535l4.033-3.796a.75.75 0 0 1 .811-.142ZM13.78 7.22a.75.75 0 1 0-1.06 1.06L14.44 10l-1.72 1.72a.75.75 0 0 0 1.06 1.06l1.72-1.72 1.72 1.72a.75.75 0 1 0 1.06-1.06L16.56 10l1.72-1.72a.75.75 0 0 0-1.06-1.06L15.5 8.94l-1.72-1.72Z\"/>",
  "terminal": "<path fill-rule=\"evenodd\" clip-rule=\"evenodd\" d=\"M3.25 3A2.25 2.25 0 0 0 1 5.25v9.5A2.25 2.25 0 0 0 3.25 17h13.5A2.25 2.25 0 0 0 19 14.75v-9.5A2.25 2.25 0 0 0 16.75 3H3.25Zm.943 8.752a.75.75 0 0 1 .055-1.06L6.128 9l-1.88-1.693a.75.75 0 1 1 1.004-1.114l2.5 2.25a.75.75 0 0 1 0 1.114l-2.5 2.25a.75.75 0 0 1-1.06-.055ZM9.75 10.25a.75.75 0 0 0 0 1.5h2.5a.75.75 0 0 0 0-1.5h-2.5Z\"/>",
  "swatches": "<path fill-rule=\"evenodd\" clip-rule=\"evenodd\" d=\"M3.5 2A1.5 1.5 0 0 0 2 3.5V15a3 3 0 1 0 6 0V3.5A1.5 1.5 0 0 0 6.5 2h-3Zm11.753 6.99L9.5 14.743V6.257l1.51-1.51a1.5 1.5 0 0 1 2.122 0l2.121 2.121a1.5 1.5 0 0 1 0 2.122ZM8.364 18H16.5a1.5 1.5 0 0 0 1.5-1.5v-3a1.5 1.5 0 0 0-1.5-1.5h-2.136l-6 6ZM5 16a1 1 0 1 0 0-2 1 1 0 0 0 0 2Z\"/>",
  "typeface": "<path fill-rule=\"evenodd\" clip-rule=\"evenodd\" d=\"M3.25 2.5h13.5A2.25 2.25 0 0 1 19 4.75v10.5a2.25 2.25 0 0 1-2.25 2.25H3.25A2.25 2.25 0 0 1 1 15.25V4.75A2.25 2.25 0 0 1 3.25 2.5ZM5.05 5.413a.792.792 0 0 0 0 1.584h2.013v6.963a.792.792 0 0 0 1.584 0V6.997h2.013a.792.792 0 0 0 0-1.584H5.05ZM12.013 8.35v1.023h-.528a.792.792 0 0 0 0 1.584h.528v1.518a2.277 2.277 0 0 0 2.277 2.277h.33a.792.792 0 0 0 0-1.584h-.33a.693.693 0 0 1-.693-.693v-1.518h1.023a.792.792 0 0 0 0-1.584h-1.023V8.35a.792.792 0 0 0-1.584 0Z\"/>",
} as const

export type ToolboxIconName = keyof typeof TOOLBOX_ICONS

const masks = Object.fromEntries(
  Object.entries(TOOLBOX_ICONS).map(([name, paths]) => [
    name,
    `url("data:image/svg+xml,${encodeURIComponent(`<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 20 20">${paths}</svg>`)}")`,
  ]),
) as Record<ToolboxIconName, string>

/**
 * A toolbox glyph drawn as a mask, so a skin can paint it with any background (the eras' gradients and inset
 * looks) instead of a flat colour. The outer span is free for filters (drop shadows) that must not be masked.
 */
export function ToolboxIcon({ name, className = '' }: { name: ToolboxIconName; className?: string }) {
  return (
    <span className={`tb-icon ${className}`} aria-hidden="true">
      <span className="tb-icon-paint" style={{ ['--tb-mask' as string]: masks[name] }} />
    </span>
  )
}
