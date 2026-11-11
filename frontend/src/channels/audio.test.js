import { describe, it, expect, vi, beforeEach, afterEach } from "vitest"
import { audioHandler } from "./audio.js"

// Stubbed AudioContext whose clock the test controls; records the `when` of every start().
const fakeContext = { currentTime: 0, starts: [] }

class FakeAudioContext {
  get currentTime() { return fakeContext.currentTime }
  get destination() { return {} }
  decodeAudioData() { return Promise.resolve({}) }
  createGain() { return { gain: {}, connect() {} } }
  createBufferSource() {
    return { connect() {}, stop() {}, start(when) { fakeContext.starts.push(when) } }
  }
}

describe("audioHandler playSounds timeline", () => {
  let handler

  const play = (resetOffset) => {
    fakeContext.starts.length = 0
    handler({
      payload: { streams: { default: { type: "play", payload: { resetOffset, sounds: [{ id: "s", volume: 1, offset: 0.25 }] } } } },
      dispatch: () => {},
    })
    return fakeContext.starts[0]
  }

  beforeEach(async () => {
    fakeContext.currentTime = 0
    vi.stubGlobal("AudioContext", FakeAudioContext)
    handler = audioHandler()
    await new Promise((resolve) => {
      handler({
        payload: { streams: { default: { type: "load", id: 1, payload: [{ id: "s", data: btoa("x") }] } } },
        dispatch: resolve,
      })
    })
  })

  afterEach(() => vi.unstubAllGlobals())

  it("keeps the origin captured at clock 0 until reset_offset is given", () => {
    expect(play()).toBe(0.25)
    fakeContext.currentTime = 5
    expect(play()).toBe(0.25)
  })

  it("keeps a non-zero origin", () => {
    fakeContext.currentTime = 3
    expect(play()).toBe(3.25)
    fakeContext.currentTime = 5
    expect(play()).toBe(3.25)
  })

  it("reset_offset at clock 0 sets the origin to 0", () => {
    expect(play(true)).toBe(0.25)
    fakeContext.currentTime = 7
    expect(play()).toBe(0.25)
  })

  it("reset_offset re-bases the origin to now", () => {
    fakeContext.currentTime = 3
    play()
    fakeContext.currentTime = 9
    expect(play(true)).toBe(9.25)
  })
})
