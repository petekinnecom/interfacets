import { describe, it, expect, vi, beforeEach, afterEach } from "vitest"
import { pubsubHandler } from "./pubsub.js"

describe("pubsubHandler", () => {
  beforeEach(() => {
    vi.useFakeTimers()
  })

  afterEach(() => {
    vi.useRealTimers()
    vi.restoreAllMocks()
  })

  it("subscribes to initial listen topics and diffs on subsequent renders", () => {
    const unsubA = vi.fn()
    const unsubB = vi.fn()
    const unsubC = vi.fn()
    const unsubMap = {
      "topic:a": unsubA,
      "topic:b": unsubB,
      "topic:c": unsubC,
    }

    const subscribe = vi.fn((topic) => unsubMap[topic])
    const handler = pubsubHandler({ subscribe })
    const dispatch = vi.fn()

    // Initial render: listen to topic:a and topic:b
    handler({
      payload: {
        streams: {
          default: {
            listen: ["topic:a", "topic:b"],
          },
        },
      },
      dispatch,
    })

    expect(subscribe).toHaveBeenCalledTimes(2)
    expect(subscribe).toHaveBeenCalledWith("topic:a", expect.any(Function))
    expect(subscribe).toHaveBeenCalledWith("topic:b", expect.any(Function))
    expect([...handler.subscriptions.keys()]).toEqual(["topic:a", "topic:b"])

    // Second render: keep topic:b, remove topic:a, add topic:c
    handler({
      payload: {
        streams: {
          default: {
            listen: ["topic:b", "topic:c"],
          },
        },
      },
      dispatch,
    })

    expect(unsubA).toHaveBeenCalledTimes(1)
    expect(unsubB).not.toHaveBeenCalled()
    expect(subscribe).toHaveBeenCalledTimes(3)
    expect(subscribe).toHaveBeenCalledWith("topic:c", expect.any(Function))
    expect([...handler.subscriptions.keys()]).toEqual(["topic:b", "topic:c"])
  })

  it("coalesces rapid refresh signals over debounceMs", () => {
    let callbacks = {}
    const subscribe = vi.fn((topic, onReceive) => {
      callbacks[topic] = onReceive
      return () => {}
    })

    const handler = pubsubHandler({ subscribe, debounceMs: 50 })
    const dispatch = vi.fn()

    handler({
      payload: {
        streams: {
          default: {
            listen: ["hub:page:bookmarks"],
          },
        },
      },
      dispatch,
    })

    // Burst of 5 rapid signals
    for (let i = 0; i < 5; i++) {
      callbacks["hub:page:bookmarks"]({ action: "refresh", seq: i })
    }

    expect(dispatch).not.toHaveBeenCalled()

    vi.advanceTimersByTime(50)

    expect(dispatch).toHaveBeenCalledTimes(1)
    expect(dispatch).toHaveBeenCalledWith({
      topic: "hub:page:bookmarks",
      data: { action: "refresh", seq: 4 },
    })
  })

  it("dispatches direct patch payloads immediately without debouncing", () => {
    let callbacks = {}
    const subscribe = vi.fn((topic, onReceive) => {
      callbacks[topic] = onReceive
      return () => {}
    })

    const handler = pubsubHandler({ subscribe, debounceMs: 50 })
    const dispatch = vi.fn()

    handler({
      payload: {
        streams: {
          default: {
            listen: ["hub:page:bookmarks"],
          },
        },
      },
      dispatch,
    })

    const patchData = { facet: "Hub::Page", payload: { attributes: { title: "Updated" } } }
    callbacks["hub:page:bookmarks"](patchData)

    expect(dispatch).toHaveBeenCalledTimes(1)
    expect(dispatch).toHaveBeenCalledWith({
      topic: "hub:page:bookmarks",
      data: patchData,
    })
  })

  it("only debounces messages accepted by shouldDebounce (refresh signals by default)", () => {
    vi.useFakeTimers()
    try {
      const callbacks = {}
      const subscribe = vi.fn((topic, onReceive) => {
        callbacks[topic] = onReceive
        return () => {}
      })
      const listen = { payload: { streams: { default: { listen: ["t"] } } } }

      const custom = vi.fn()
      pubsubHandler({ subscribe, debounceMs: 50, shouldDebounce: (d) => d.kind === "poke" })({ ...listen, dispatch: custom })
      callbacks["t"]({ kind: "poke", n: 1 })
      callbacks["t"]({ kind: "poke", n: 2 })
      callbacks["t"]({ action: "refresh" }) // not debounced with a custom predicate
      expect(custom).toHaveBeenCalledTimes(1)
      vi.advanceTimersByTime(60)
      expect(custom).toHaveBeenCalledTimes(2)
      expect(custom).toHaveBeenLastCalledWith({ topic: "t", data: { kind: "poke", n: 2 } })

      const dflt = vi.fn()
      const subscribe2 = vi.fn((topic, onReceive) => {
        callbacks["u"] = onReceive
        return () => {}
      })
      pubsubHandler({ subscribe: subscribe2, debounceMs: 50 })({ payload: { streams: { default: { listen: ["u"] } } }, dispatch: dflt })
      callbacks["u"]({ something: "else" })
      expect(dflt).toHaveBeenCalledTimes(1)
    } finally {
      vi.useRealTimers()
    }
  })

  it("supports ActionCable consumer mode", () => {
    let receivedHandler = null
    const unsubscribeMock = vi.fn()
    const createMock = vi.fn((params, callbacks) => {
      receivedHandler = callbacks.received
      return { unsubscribe: unsubscribeMock }
    })

    const consumer = {
      subscriptions: {
        create: createMock,
      },
    }

    const handler = pubsubHandler({
      consumer,
      channel: "Hub::PageChannel",
      paramKey: "stream",
      debounceMs: 0,
    })
    const dispatch = vi.fn()

    handler({
      payload: {
        streams: {
          default: {
            listen: ["hub:page:debug/backups"],
          },
        },
      },
      dispatch,
    })

    expect(createMock).toHaveBeenCalledWith(
      { channel: "Hub::PageChannel", stream: "hub:page:debug/backups" },
      expect.objectContaining({ received: expect.any(Function) })
    )

    receivedHandler({ action: "refresh" })
    expect(dispatch).toHaveBeenCalledWith({
      topic: "hub:page:debug/backups",
      data: { action: "refresh" },
    })

    handler.cleanup()
    expect(unsubscribeMock).toHaveBeenCalledTimes(1)
    expect(handler.subscriptions.size).toBe(0)
  })

  it("debounces signals independently across multiple topics without overwriting", () => {
    let callbacks = {}
    const subscribe = vi.fn((topic, onReceive) => {
      callbacks[topic] = onReceive
      return () => {}
    })

    const handler = pubsubHandler({ subscribe, debounceMs: 50 })
    const dispatch = vi.fn()

    handler({
      payload: {
        streams: {
          default: {
            listen: ["topic:1", "topic:2"],
          },
        },
      },
      dispatch,
    })

    // Topic 1 fires at t=0
    callbacks["topic:1"]({ action: "refresh", seq: 1 })

    // Topic 2 fires at t=20
    vi.advanceTimersByTime(20)
    callbacks["topic:2"]({ action: "refresh", seq: 2 })

    // At t=49, neither should have fired yet
    vi.advanceTimersByTime(29)
    expect(dispatch).not.toHaveBeenCalled()

    // At t=50 (50ms after Topic 1 fired), Topic 1 fires
    vi.advanceTimersByTime(1)
    expect(dispatch).toHaveBeenCalledTimes(1)
    expect(dispatch).toHaveBeenCalledWith({
      topic: "topic:1",
      data: { action: "refresh", seq: 1 },
    })

    // At t=70 (50ms after Topic 2 fired), Topic 2 fires
    vi.advanceTimersByTime(20)
    expect(dispatch).toHaveBeenCalledTimes(2)
    expect(dispatch).toHaveBeenCalledWith({
      topic: "topic:2",
      data: { action: "refresh", seq: 2 },
    })
  })
})
