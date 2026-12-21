import React, { useEffect, useRef } from 'react'
import { ERAS, prefs, usePrefs, type Era } from '../../lib/prefs'
import { sound } from '../../lib/sound'
import {
  ARC_END,
  ARC_RADIUS,
  ARC_START,
  BAND,
  BOX,
  CX,
  CY,
  arcLength,
  arcPath,
  bandPath,
  polar,
  stopAngle,
  stopAt,
  startCapPath,
  stopForKey,
} from './geometry'

/** What a screen reader hears for each stop. */
const ERA_NAMES: Record<Era, string> = {
  y2k: 'Y2K',
  aqua: 'Aqua',
  normal: 'Normal',
  'liquid-glass': 'Liquid glass',
}

const BODY = bandPath(ARC_START, ARC_END)
const TRACK = arcPath(ARC_START, ARC_END)
const TRACK_LENGTH = arcLength(ARC_START, ARC_END)
/** The fill sits inset inside the band. */
const FILL_WIDTH = BAND - 8
const KNOB = polar(ARC_START, ARC_RADIUS, CX, CY)
const NOTCHES = ERAS.map((_, i) => polar(stopAngle(i), ARC_RADIUS, CX, CY))
/** Normal's thumb: a pill-round bar across the band, a little longer than the band is wide so it overhangs. */
const BAR = { length: BAND + 8, thickness: 8 }
/** The fill's round start, drawn on its own so the fill itself can end square under the bar (normal). */
const FILL_CAP = startCapPath(ARC_START, FILL_WIDTH)
/**
 * Opening, the band draws itself out along the arc from its base: an SVG mask stroked along the centre line, its
 * dash growing, so the leading edge is the band's own round end and notches and thumb show as it reaches them.
 * The thumb's mask is wider, for normal's overhanging bar.
 */
const GROW_WIDTH = BAND + 2
const GROW_WIDTH_THUMB = BAND + 12
/**
 * The glass (liquid glass's blur, an HTML element, so no SVG mask) follows on a conic sweep (CSS degrees: 0° up,
 * clockwise) with a hard edge that never runs past the band's round leading end: from the start cap's tip, by the
 * arc plus one cap.
 */
const CAP_DEG = ((BAND / 2 / ARC_RADIUS) * 180) / Math.PI
const SWEEP_FROM = 90 - ARC_START - CAP_DEG + 360
const SWEEP_CLOSED = CAP_DEG
const SWEEP_OPEN = ARC_START - ARC_END + CAP_DEG * 2
const RI = ARC_RADIUS - BAND / 2
const RO = ARC_RADIUS + BAND / 2
/** Liquid glass's rim catches the light where the outer edge faces it most (up and to the left), fading off. */
const RIM_HOT = polar((ARC_START + ARC_END) / 2, RO, CX, CY)

/**
 * The time machine's curved meter: a band on the arc around the toolbox button with one notch per era (in
 * ERAS order, bottom to top). Drag along it, click it, or use the arrow keys on its knob; it snaps to notches and
 * every era it passes sounds `type`.
 */
export default function Meter({ open }: { open: boolean }) {
  const { era } = usePrefs()
  const index = ERAS.indexOf(era)
  const knobRef = useRef<SVGCircleElement>(null)
  const dragging = useRef(false)

  // Opening it puts the knob under the keyboard.
  useEffect(() => {
    if (open && document.activeElement?.closest('.tb')) knobRef.current?.focus({ preventScroll: true })
  }, [open])

  const go = (i: number) => {
    if (i === ERAS.indexOf(prefs.get().era)) return
    prefs.set({ era: ERAS[i] })
    sound.play('type', { key: 'printable' })
  }

  const fromPointer = (e: React.PointerEvent<SVGSVGElement>) => {
    const box = e.currentTarget.getBoundingClientRect()
    go(stopAt(e.clientX - box.left, e.clientY - box.top))
  }

  const onDown = (e: React.PointerEvent<SVGSVGElement>) => {
    if (!(e.target as Element).closest('.tb-meter-hit')) return
    e.preventDefault()
    dragging.current = true
    e.currentTarget.setPointerCapture(e.pointerId)
    knobRef.current?.focus({ preventScroll: true })
    fromPointer(e)
  }
  const onMove = (e: React.PointerEvent<SVGSVGElement>) => {
    if (dragging.current) fromPointer(e)
  }
  const onUp = () => {
    dragging.current = false
  }

  const onKey = (e: React.KeyboardEvent) => {
    const next = stopForKey(e.key, index)
    if (next === null) return
    e.preventDefault()
    go(next)
  }

  const turn = index * (ARC_START - stopAngle(1))
  const filled = (index / (ERAS.length - 1)) * TRACK_LENGTH

  return (
    <div
      className="tb-meter"
      data-open={open ? '' : undefined}
      style={
        {
          left: BOX.left,
          top: BOX.top,
          width: BOX.width,
          height: BOX.height,
          '--tb-sweep-from': `${SWEEP_FROM}deg`,
          '--tb-sweep-closed': `${SWEEP_CLOSED}deg`,
          '--tb-sweep-open': `${SWEEP_OPEN}deg`,
          '--tb-grow-len': `${TRACK_LENGTH}px`,
        } as React.CSSProperties
      }
    >
      {/* The body as an element too, so glass skins can blur what's behind it (SVG can't backdrop-filter). */}
      <div className="tb-meter-glass" style={{ clipPath: `path('${BODY}')` }} aria-hidden="true" />
      <svg
        className="tb-meter-svg"
        width={BOX.width}
        height={BOX.height}
        viewBox={`0 0 ${BOX.width} ${BOX.height}`}
        data-sound="none"
        onPointerDown={onDown}
        onPointerMove={onMove}
        onPointerUp={onUp}
        onPointerCancel={onUp}
      >
        <defs>
          {/* Across the band, inner edge to outer: the gel and sheen run along the curve. */}
          <radialGradient id="tb-meter-body" gradientUnits="userSpaceOnUse" cx={CX} cy={CY} r={RO}>
            <stop offset={RI / RO} className="tb-stop-body-in" />
            <stop offset={(RI + BAND * 0.5) / RO} className="tb-stop-body-mid" />
            <stop offset={1} className="tb-stop-body-out" />
          </radialGradient>
          <radialGradient id="tb-meter-fill" gradientUnits="userSpaceOnUse" cx={CX} cy={CY} r={RO - 4}>
            <stop offset={(RI + 4) / (RO - 4)} className="tb-stop-fill-in" />
            <stop offset={(RI + 4 + FILL_WIDTH * 0.42) / (RO - 4)} className="tb-stop-fill-mid" />
            <stop offset={(RI + 4 + FILL_WIDTH * 0.58) / (RO - 4)} className="tb-stop-fill-deep" />
            <stop offset={1} className="tb-stop-fill-out" />
          </radialGradient>
          <radialGradient id="tb-meter-rim" gradientUnits="userSpaceOnUse" cx={RIM_HOT.x} cy={RIM_HOT.y} r={ARC_RADIUS}>
            <stop offset={0} className="tb-stop-rim-hi" />
            <stop offset={1} className="tb-stop-rim-lo" />
          </radialGradient>
          <mask id="tb-meter-grow" maskUnits="userSpaceOnUse" x={0} y={0} width={BOX.width} height={BOX.height}>
            <path className="tb-meter-grow" d={TRACK} strokeWidth={GROW_WIDTH} />
          </mask>
          <mask id="tb-meter-grow-thumb" maskUnits="userSpaceOnUse" x={0} y={0} width={BOX.width} height={BOX.height}>
            <path className="tb-meter-grow" d={TRACK} strokeWidth={GROW_WIDTH_THUMB} />
          </mask>
        </defs>
        <g mask="url(#tb-meter-grow)">
          <path className="tb-meter-body tb-meter-hit" d={BODY} />
          <path className="tb-meter-groove" d={TRACK} strokeWidth={FILL_WIDTH} />
          <path className="tb-meter-fill-cap" d={FILL_CAP} />
          <path
            className="tb-meter-fill"
            d={TRACK}
            strokeWidth={FILL_WIDTH}
            strokeDasharray={`${filled} ${TRACK_LENGTH + 40}`}
          />
          {/* Sheen: a thin light line just inside the outer edge. */}
          <path className="tb-meter-sheen" d={arcPath(ARC_START, ARC_END, RO - 3)} />
          {/* Liquid glass's specular rim, right on the outer edge. */}
          <path className="tb-meter-rim" d={arcPath(ARC_START, ARC_END, RO - 0.5)} />
          {NOTCHES.map((p, i) => (
            <circle key={ERAS[i]} className="tb-meter-notch" cx={p.x} cy={p.y} r={2} data-on={i <= index ? '' : undefined} />
          ))}
        </g>
        <g mask="url(#tb-meter-grow-thumb)">
          {/* Turned around the button to its notch, then turned back around itself so its gloss stays on top. */}
          <g className="tb-meter-knob-turn" style={{ transform: `rotate(${turn}deg)`, transformOrigin: `${CX}px ${CY}px` }}>
            {/* Normal's thumb: laid across the band (along the radius), so it turns with the arc and isn't turned back. */}
            <rect
              className="tb-meter-bar tb-meter-hit"
              x={KNOB.x - BAR.length / 2}
              y={KNOB.y - BAR.thickness / 2}
              width={BAR.length}
              height={BAR.thickness}
              rx={BAR.thickness / 2}
              transform={`rotate(${-ARC_START} ${KNOB.x} ${KNOB.y})`}
              aria-hidden="true"
            />
            {/* Its keyboard focus ring, clear of the bar. */}
            <rect
              className="tb-meter-bar-ring"
              x={KNOB.x - BAR.length / 2 - 3}
              y={KNOB.y - BAR.thickness / 2 - 3}
              width={BAR.length + 6}
              height={BAR.thickness + 6}
              rx={BAR.thickness / 2 + 3}
              transform={`rotate(${-ARC_START} ${KNOB.x} ${KNOB.y})`}
              aria-hidden="true"
            />
            <g className="tb-meter-knob-turn" style={{ transform: `rotate(${-turn}deg)`, transformOrigin: `${KNOB.x}px ${KNOB.y}px` }}>
            <circle
              ref={knobRef}
              className="tb-meter-knob tb-meter-hit"
              cx={KNOB.x}
              cy={KNOB.y}
              r={BAND / 2 - 3}
              role="slider"
              tabIndex={open ? 0 : -1}
              aria-label="Time machine"
              aria-orientation="vertical"
              aria-valuemin={0}
              aria-valuemax={ERAS.length - 1}
              aria-valuenow={index}
              aria-valuetext={ERA_NAMES[era]}
              onKeyDown={onKey}
            />
            <circle className="tb-meter-knob-gloss" cx={KNOB.x} cy={KNOB.y - 3.5} r={BAND / 2 - 8} />
            </g>
          </g>
        </g>
      </svg>
    </div>
  )
}
