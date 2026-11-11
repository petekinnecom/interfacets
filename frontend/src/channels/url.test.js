import { describe, it, expect, vi, beforeEach, afterEach } from "vitest"
import { urlHandler, toQueryParam } from "./url.js"
import { removePopstateListener } from "./api.js"
import * as navigationModule from "../navigation.js"

describe("urlHandler", () => {
  beforeEach(() => {
    removePopstateListener("default")
  })

  afterEach(() => {
    removePopstateListener("default")
    vi.restoreAllMocks()
  })

  it("converts hash to query param string via toQueryParam", () => {
    expect(toQueryParam({ date: "2026-10-12", filter: "all" })).toBe("date=2026-10-12&filter=all")
    expect(toQueryParam({ tags: ["work", "home"] })).toBe("tags[]=work&tags[]=home")
  })

  it("delegates renderUrlSpec to navigate with shouldPushState: true", async () => {
    const navigateSpy = vi.spyOn(navigationModule, "navigate").mockResolvedValue({
      facet: "daily",
      payload: {},
    })

    const customApiFetch = vi.fn()
    const handler = urlHandler({
      bus: "default",
      apiFetch: customApiFetch,
      debounceMs: 100,
    })

    const dispatchMock = vi.fn()
    const payload = {
      streams: {
        default: {
          renderUrlSpec: {
            url: "/daily",
            queryParams: { date: "2026-10-12" },
          },
        },
      },
    }

    await handler({ payload, dispatch: dispatchMock })

    expect(navigateSpy).toHaveBeenCalledWith(
      "/daily?date=2026-10-12",
      expect.objectContaining({
        bus: "default",
        shouldPushState: true,
        apiFetch: customApiFetch,
        dispatch: dispatchMock,
        debounceMs: 100,
      })
    )

    handler.cleanup()
  })

  it("delegates navigateUrlSpec to navigate with shouldPushState: true", async () => {
    const navigateSpy = vi.spyOn(navigationModule, "navigate").mockResolvedValue({
      facet: "task",
      payload: {},
    })

    const handler = urlHandler({ bus: "default" })
    const dispatchMock = vi.fn()
    const payload = {
      streams: {
        default: {
          navigateUrlSpec: {
            url: "/tasks/10",
          },
        },
      },
    }

    await handler({ payload, dispatch: dispatchMock })

    expect(navigateSpy).toHaveBeenCalledWith(
      "/tasks/10",
      expect.objectContaining({
        bus: "default",
        shouldPushState: true,
      })
    )

    handler.cleanup()
  })

  it("updates history.pushState when urlSpec is provided", async () => {
    const pushStateSpy = vi.spyOn(window.history, "pushState").mockImplementation(() => {})

    const handler = urlHandler({ bus: "default", enablePopstate: false })
    const payload = {
      streams: {
        default: {
          urlSpec: {
            url: "/settings",
            queryParams: { tab: "profile" },
          },
        },
      },
    }

    await handler({ payload, dispatch: vi.fn() })

    expect(pushStateSpy).toHaveBeenCalledWith(
      { fullUrl: "/settings?tab=profile" },
      "",
      "/settings?tab=profile"
    )

    pushStateSpy.mockRestore()
  })

  it("does not call pushState when urlSpec matches current window.location.href", async () => {
    window.history.replaceState({}, "", "/settings?tab=profile")
    const pushStateSpy = vi.spyOn(window.history, "pushState").mockImplementation(() => {})

    const handler = urlHandler({ bus: "default", enablePopstate: false })
    const payload = {
      streams: {
        default: {
          urlSpec: {
            url: "/settings",
            queryParams: { tab: "profile" },
          },
        },
      },
    }

    await handler({ payload, dispatch: vi.fn() })

    expect(pushStateSpy).not.toHaveBeenCalled()
    pushStateSpy.mockRestore()
  })
})
