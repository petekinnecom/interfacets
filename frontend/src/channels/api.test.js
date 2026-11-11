import { describe, it, expect, vi, beforeEach, afterEach } from "vitest"
import {
  submitHandler,
  createDefaultApiFetch,
  setupPopstateListener,
  removePopstateListener,
} from "./api.js"
import * as navigationModule from "../navigation.js"

describe("submitHandler", () => {
  it("handles action requests (e.g. PUT submit) directly via apiFetch and dispatch", async () => {
    const mockResponse = { success: true }
    const customApiFetch = vi.fn().mockResolvedValue(mockResponse)
    const handler = submitHandler({
      apiFetch: customApiFetch,
    })

    const dispatchMock = vi.fn()
    const payload = {
      streams: {
        default: {
          url: "/people/42",
          method: "put",
          body: { name: "Alice" },
        },
      },
    }

    await handler({ payload, dispatch: dispatchMock })

    expect(customApiFetch).toHaveBeenCalledWith(payload.streams.default)
    expect(dispatchMock).toHaveBeenCalledWith(mockResponse)
  })

  it("logs error to console.error without calling window.alert on failure", async () => {
    const error = new Error("Network connection lost")
    const customApiFetch = vi.fn().mockRejectedValue(error)
    const alertSpy = vi.spyOn(window, "alert").mockImplementation(() => {})
    const consoleErrorSpy = vi.spyOn(console, "error").mockImplementation(() => {})

    const handler = submitHandler({
      apiFetch: customApiFetch,
    })

    const payload = {
      streams: {
        default: {
          url: "/items",
          method: "post",
          body: { name: "Widget" },
        },
      },
    }

    await handler({ payload, dispatch: vi.fn() })

    expect(alertSpy).not.toHaveBeenCalled()
    expect(consoleErrorSpy).toHaveBeenCalledWith(
      expect.stringContaining("failed to save: Error: Network connection lost"),
      { url: "/items", method: "post" }
    )
    expect(document.querySelector("#interfacets-error-log")).toBeNull()

    alertSpy.mockRestore()
    consoleErrorSpy.mockRestore()
  })
})

describe("setupPopstateListener", () => {
  beforeEach(() => {
    removePopstateListener("default")
  })

  afterEach(() => {
    removePopstateListener("default")
    vi.restoreAllMocks()
  })

  it("registers popstate listener and triggers navigation with shouldPushState: false", async () => {
    const navigateSpy = vi.spyOn(navigationModule, "navigate").mockResolvedValue({})

    const cleanup = setupPopstateListener({
      bus: "default",
    })

    window.dispatchEvent(new PopStateEvent("popstate"))

    expect(navigateSpy).toHaveBeenCalledWith(
      window.location.pathname + window.location.search + window.location.hash,
      expect.objectContaining({
        bus: "default",
        shouldPushState: false,
      })
    )

    cleanup()
  })
})

describe("createDefaultApiFetch", () => {
  let originalFetch
  let originalLocation

  beforeEach(() => {
    originalFetch = global.fetch
    originalLocation = window.location
  })

  afterEach(() => {
    global.fetch = originalFetch
    document.head.querySelectorAll("meta[name='csrf-token']").forEach(el => el.remove())
    vi.restoreAllMocks()
  })

  it("includes CSRF token from document meta tag", async () => {
    const meta = document.createElement("meta")
    meta.name = "csrf-token"
    meta.content = "secret-token-123"
    document.head.appendChild(meta)

    const fetchMock = vi.fn().mockResolvedValue({
      ok: true,
      headers: new Headers({ "content-type": "application/json" }),
      json: async () => ({ facet: "test" }),
    })
    global.fetch = fetchMock

    const apiFetch = createDefaultApiFetch()
    await apiFetch({ url: "/test", method: "get" })

    expect(fetchMock).toHaveBeenCalledWith(
      "/test",
      expect.objectContaining({
        method: "get",
        headers: expect.objectContaining({
          "X-CSRF-Token": "secret-token-123",
          Accept: "application/json",
        }),
      })
    )
  })

  it("throws error with fallbackUrl when redirected to non-JSON", async () => {
    const fetchMock = vi.fn().mockResolvedValue({
      ok: true,
      redirected: true,
      url: "http://localhost/users/sign_in",
      headers: new Headers({ "content-type": "text/html" }),
      text: async () => "<html>Login Page</html>",
    })
    global.fetch = fetchMock

    const apiFetch = createDefaultApiFetch()
    await expect(apiFetch({ url: "/dashboard", method: "get" })).rejects.toMatchObject({
      message: "Redirected to non-JSON",
      fallbackUrl: "http://localhost/users/sign_in",
    })
  })

  it("throws error with fallbackUrl on non-JSON response", async () => {
    const fetchMock = vi.fn().mockResolvedValue({
      ok: false,
      status: 404,
      url: "http://localhost/not-found",
      headers: new Headers({ "content-type": "text/html" }),
      text: async () => "<html>404 Not Found</html>",
    })
    global.fetch = fetchMock

    const apiFetch = createDefaultApiFetch()
    await expect(apiFetch({ url: "/not-found", method: "get" })).rejects.toMatchObject({
      fallbackUrl: "http://localhost/not-found",
      status: 404,
    })
  })

  it("passes AbortSignal to fetch", async () => {
    const controller = new AbortController()
    const fetchMock = vi.fn().mockResolvedValue({
      ok: true,
      headers: new Headers({ "content-type": "application/json" }),
      json: async () => ({ facet: "ok" }),
    })
    global.fetch = fetchMock

    const apiFetch = createDefaultApiFetch()
    await apiFetch({ url: "/test", method: "get", signal: controller.signal })

    expect(fetchMock).toHaveBeenCalledWith(
      "/test",
      expect.objectContaining({
        signal: controller.signal,
      })
    )
  })
})
