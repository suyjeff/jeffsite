/**
 * A critically damped spring on one number, for morphs drawn by hand: no overshoot, and a reversal mid-flight turns
 * it around from where it is, keeping its speed. `rest` is how close (and how slow) counts as arrived.
 */
export function createSpring(omega: number, rest: { distance: number; speed: number }, draw: (x: number) => void) {
  let x = 0
  let v = 0
  let target = 0
  let frame = 0
  let last = 0

  const step = (now: number) => {
    // Clamp the step so a dropped frame or a background tab can't fling it.
    const dt = Math.min((now - last) / 1000, 1 / 30)
    last = now
    // Two half steps, for stability.
    for (let k = 0; k < 2; k++) {
      v += ((-omega * omega * (x - target) - 2 * omega * v) * dt) / 2
      x += (v * dt) / 2
    }
    const there = Math.abs(x - target) < rest.distance && Math.abs(v) < rest.speed
    if (there) {
      x = target
      v = 0
    }
    draw(x)
    frame = there ? 0 : requestAnimationFrame(step)
  }

  const stop = () => {
    cancelAnimationFrame(frame)
    frame = 0
  }

  return {
    to(t: number) {
      target = t
      if (frame || x === t) return
      last = performance.now()
      frame = requestAnimationFrame(step)
    },
    jump(t: number) {
      stop()
      x = target = t
      v = 0
      draw(x)
    },
    stop,
  }
}
