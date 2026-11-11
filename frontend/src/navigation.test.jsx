import { describe, it, expect, vi, beforeEach, afterEach } from "vitest"
import React from "react"
import { render, screen, act } from "@testing-library/react"
import {
  getNavigationState,
  subscribeNavigation,
  startNavigation,
  finishNavigation,
  cancelNavigation,
  navigate,
  useNavigationState,
  NavigationProgress,
  setupLinkInterceptor,
} from "./navigation.js"

const linkFetch = vi.hoisted(() => vi.fn())
vi.mock("./channels/api.js", () => ({ createDefaultApiFetch: () => linkFetch }))

describe("Navigation Store & Lifecycle", () => {
  beforeEach(() => {
    vi.useFakeTimers()
    cancelNavigation({ bus: "default" })
  })

  afterEach(() => {
    cancelNavigation({ bus: "default" })
    vi.useRealTimers()
  })

  it("returns default initial state", () => {
    const state = getNavigationState("default")
    expect(state).toEqual({
      isLoading: false,
      isNavigating: false,
      visible: false,
      progress: 0,
      targetUrl: null,
    })
  })

  it("subscribes and receives state updates", () => {
    const listener = vi.fn()
    const unsubscribe = subscribeNavigation(listener, "default")

    startNavigation("/test-url", { bus: "default" })
    expect(listener).toHaveBeenCalledWith(
      expect.objectContaining({
        isLoading: true,
        isNavigating: true,
        visible: false,
        targetUrl: "/test-url",
        progress: 15,
      })
    )

    unsubscribe()
    finishNavigation({ bus: "default" })
    expect(listener).toHaveBeenCalledTimes(1)
  })

  it("does not show indicator if navigation finishes before debounce threshold", () => {
    startNavigation("/fast-url", { bus: "default", debounceMs: 120 })
    expect(getNavigationState("default").visible).toBe(false)

    // Advance 50ms (less than 120ms debounce)
    vi.advanceTimersByTime(50)
    expect(getNavigationState("default").visible).toBe(false)

    finishNavigation({ bus: "default" })
    expect(getNavigationState("default")).toEqual(
      expect.objectContaining({
        isLoading: false,
        visible: false,
        progress: 0,
        targetUrl: null,
      })
    )
  })

  it("shows indicator and trickles progress after debounce threshold", () => {
    startNavigation("/slow-url", { bus: "default", debounceMs: 120 })
    expect(getNavigationState("default").visible).toBe(false)

    // Advance past debounce threshold
    vi.advanceTimersByTime(125)
    expect(getNavigationState("default").visible).toBe(true)
    const initialProgress = getNavigationState("default").progress
    expect(initialProgress).toBeGreaterThan(0)

    // Advance for progress trickle
    vi.advanceTimersByTime(250)
    expect(getNavigationState("default").progress).toBeGreaterThan(initialProgress)

    // Finish navigation
    finishNavigation({ bus: "default" })
    expect(getNavigationState("default").progress).toBe(100)
    expect(getNavigationState("default").isLoading).toBe(false)

    // Advance past completion fadeout
    vi.advanceTimersByTime(210)
    expect(getNavigationState("default").visible).toBe(false)
    expect(getNavigationState("default").progress).toBe(0)
  })

  it("resets state immediately on cancellation", () => {
    startNavigation("/cancel-url", { bus: "default", debounceMs: 120 })
    vi.advanceTimersByTime(150)
    expect(getNavigationState("default").visible).toBe(true)

    cancelNavigation({ bus: "default" })
    expect(getNavigationState("default")).toEqual(
      expect.objectContaining({
        isLoading: false,
        visible: false,
        progress: 0,
        targetUrl: null,
      })
    )
  })
})

describe("Navigation React Hook & Component", () => {
  beforeEach(() => {
    vi.useFakeTimers()
    cancelNavigation({ bus: "default" })
  })

  afterEach(() => {
    act(() => {
      cancelNavigation({ bus: "default" })
    })
    vi.useRealTimers()
  })

  it("useNavigationState hook updates reactively", () => {
    const TestComponent = () => {
      const { isNavigating, visible, progress } = useNavigationState("default")
      return (
        <div>
          <span data-testid="navigating">{String(isNavigating)}</span>
          <span data-testid="visible">{String(visible)}</span>
          <span data-testid="progress">{progress}</span>
        </div>
      )
    }

    render(<TestComponent />)
    expect(screen.getByTestId("navigating").textContent).toBe("false")
    expect(screen.getByTestId("visible").textContent).toBe("false")
    expect(screen.getByTestId("progress").textContent).toBe("0")

    act(() => {
      startNavigation("/hook-url", { bus: "default", debounceMs: 120 })
    })
    expect(screen.getByTestId("navigating").textContent).toBe("true")
    expect(screen.getByTestId("visible").textContent).toBe("false")

    act(() => {
      vi.advanceTimersByTime(130)
    })
    expect(screen.getByTestId("visible").textContent).toBe("true")
    expect(Number(screen.getByTestId("progress").textContent)).toBeGreaterThan(0)

    act(() => {
      finishNavigation({ bus: "default" })
    })
    expect(screen.getByTestId("progress").textContent).toBe("100")

    act(() => {
      vi.advanceTimersByTime(210)
    })
    expect(screen.getByTestId("visible").textContent).toBe("false")
    expect(screen.getByTestId("progress").textContent).toBe("0")
  })

  it("NavigationProgress renders only when active and applies styles", () => {
    const { container, rerender } = render(
      <NavigationProgress bus="default" color="#ff0000" height={4} />
    )
    expect(screen.queryByTestId("navigation-progress")).toBeNull()

    act(() => {
      startNavigation("/progress-test", { bus: "default", debounceMs: 120 })
      vi.advanceTimersByTime(130)
    })
    rerender(<NavigationProgress bus="default" color="#ff0000" height={4} />)

    const bar = screen.getByTestId("navigation-progress")
    expect(bar).not.toBeNull()
    expect(bar.getAttribute("role")).toBe("progressbar")
    expect(bar.style.backgroundColor).toBe("rgb(255, 0, 0)")
    expect(bar.style.height).toBe("4px")
    expect(bar.style.position).toBe("fixed")
    expect(bar.style.top).toBe("0px")
  })
})

describe("navigate Functionality", () => {
  let originalLocation
  let pushStateSpy

  beforeEach(() => {
    originalLocation = window.location
    pushStateSpy = vi.spyOn(window.history, "pushState").mockImplementation(() => {})
  })

  afterEach(() => {
    pushStateSpy.mockRestore()
    cancelNavigation({ bus: "default" })
  })

  it("updates history.pushState and dispatches facet JSON on success", async () => {
    const dispatchMock = vi.fn()
    const mockFacetJson = {
      facet: "person",
      payload: { type: "interfacets:entity:hydrate", payload: { attributes: { id: 1 } } }
    }
    const apiFetchMock = vi.fn().mockResolvedValue(mockFacetJson)

    const result = await navigate("/people/1", {
      bus: "default",
      apiFetch: apiFetchMock,
      dispatch: dispatchMock,
      shouldPushState: true,
      debounceMs: 50,
    })

    expect(apiFetchMock).toHaveBeenCalledWith(
      expect.objectContaining({
        url: "/people/1",
        method: "get",
      })
    )
    expect(pushStateSpy).toHaveBeenCalledWith({ targetUrl: "/people/1" }, "", "/people/1")
    expect(dispatchMock).toHaveBeenCalledWith(mockFacetJson)
    expect(result).toEqual(mockFacetJson)
  })

  it("does not call history.pushState when shouldPushState is false", async () => {
    const dispatchMock = vi.fn()
    const mockFacetJson = { facet: "dashboard", payload: {} }
    const apiFetchMock = vi.fn().mockResolvedValue(mockFacetJson)

    await navigate("/dashboard", {
      bus: "default",
      apiFetch: apiFetchMock,
      dispatch: dispatchMock,
      shouldPushState: false,
    })

    expect(pushStateSpy).not.toHaveBeenCalled()
    expect(dispatchMock).toHaveBeenCalledWith(mockFacetJson)
  })

  it("aborts in-flight navigation when a newer navigation is triggered", async () => {
    const dispatchMock = vi.fn()

    let resolveFirst
    const firstPromise = new Promise((resolve) => {
      resolveFirst = resolve
    })
    const secondFacetJson = { facet: "second", payload: {} }

    const apiFetchMock = vi.fn().mockImplementation(({ url }) => {
      if (url === "/first") return firstPromise
      if (url === "/second") return Promise.resolve(secondFacetJson)
    })

    // Start first navigation
    const nav1Promise = navigate("/first", {
      bus: "default",
      apiFetch: apiFetchMock,
      dispatch: dispatchMock,
    })

    // Immediately start second navigation
    const nav2Promise = navigate("/second", {
      bus: "default",
      apiFetch: apiFetchMock,
      dispatch: dispatchMock,
    })

    await nav2Promise

    // Now resolve first navigation late
    resolveFirst({ facet: "first", payload: {} })
    await nav1Promise

    // Only second navigation result must be dispatched!
    expect(dispatchMock).toHaveBeenCalledTimes(1)
    expect(dispatchMock).toHaveBeenCalledWith(secondFacetJson)
  })

  it("gracefully falls back when apiFetch encounters non-JSON or network error", async () => {
    const fallbackSpy = vi.fn()
    const networkError = new Error("Network request failed")
    const apiFetchMock = vi.fn().mockRejectedValue(networkError)

    await expect(
      navigate("/error-page", {
        bus: "default",
        apiFetch: apiFetchMock,
        fallbackNavigate: fallbackSpy,
      })
    ).rejects.toThrow("Network request failed")

    expect(fallbackSpy).toHaveBeenCalledWith("/error-page")
  })

  it("falls back to redirect URL if provided by error", async () => {
    const fallbackSpy = vi.fn()
    const redirectErr = new Error("Redirected to login")
    redirectErr.fallbackUrl = "/users/sign_in"
    const apiFetchMock = vi.fn().mockRejectedValue(redirectErr)

    await expect(
      navigate("/protected", {
        bus: "default",
        apiFetch: apiFetchMock,
        fallbackNavigate: fallbackSpy,
      })
    ).rejects.toThrow("Redirected to login")

    expect(fallbackSpy).toHaveBeenCalledWith("/users/sign_in")
  })
})

describe("setupLinkInterceptor", () => {
  let cleanup
  let pushStateSpy

  const addLink = (attrs = {}) => {
    const a = document.createElement("a")
    a.textContent = "link"
    Object.entries({ href: "/people/1", ...attrs }).forEach(([k, v]) => a.setAttribute(k, v))
    document.body.appendChild(a)
    return a
  }

  const click = (el, init = {}) => {
    const event = new MouseEvent("click", { bubbles: true, cancelable: true, button: 0, ...init })
    const result = { defaultPrevented: null }
    // Runs after the interceptor: record its verdict, then stop jsdom from really navigating.
    const record = (e) => {
      result.defaultPrevented = e.defaultPrevented
      e.preventDefault()
    }
    window.addEventListener("click", record, { once: true })
    el.dispatchEvent(event)
    window.removeEventListener("click", record)
    return result
  }

  beforeEach(() => {
    linkFetch.mockReset()
    linkFetch.mockResolvedValue({ facet: "person", payload: {} })
    pushStateSpy = vi.spyOn(window.history, "pushState").mockImplementation(() => {})
    cleanup = setupLinkInterceptor({ bus: "links" })
  })

  afterEach(() => {
    cleanup()
    pushStateSpy.mockRestore()
    cancelNavigation({ bus: "links" })
    document.body.innerHTML = ""
  })

  it("intercepts a same-origin link click and navigates in place", async () => {
    const event = click(addLink({ href: "/people/1?tab=a#top" }))

    expect(event.defaultPrevented).toBe(true)
    await vi.waitFor(() => expect(linkFetch).toHaveBeenCalledTimes(1))
    expect(linkFetch).toHaveBeenCalledWith(expect.objectContaining({ url: "/people/1?tab=a#top", method: "get" }))
    await vi.waitFor(() => expect(pushStateSpy).toHaveBeenCalled())
  })

  it("intercepts a click on an element nested inside the link", async () => {
    const a = addLink()
    const span = document.createElement("span")
    a.appendChild(span)

    expect(click(span).defaultPrevented).toBe(true)
    await vi.waitFor(() => expect(linkFetch).toHaveBeenCalledTimes(1))
  })

  it("accepts an absolute same-origin URL", async () => {
    const event = click(addLink({ href: `${window.location.origin}/people/2` }))

    expect(event.defaultPrevented).toBe(true)
    await vi.waitFor(() => expect(linkFetch).toHaveBeenCalledWith(expect.objectContaining({ url: "/people/2" })))
  })

  const bailOuts = {
    "a non-primary mouse button": [{}, { button: 1 }],
    "the meta key": [{}, { metaKey: true }],
    "the ctrl key": [{}, { ctrlKey: true }],
    "the shift key": [{}, { shiftKey: true }],
    "the alt key": [{}, { altKey: true }],
    "a target other than _self": [{ target: "_blank" }, {}],
    "a download link": [{ download: "" }, {}],
    "data-interfacets-native": [{ "data-interfacets-native": "" }, {}],
    "a hash-only link": [{ href: "#section" }, {}],
    "a javascript: link": [{ href: "javascript:void(0)" }, {}],
    "a mailto: link": [{ href: "mailto:a@example.com" }, {}],
    "a tel: link": [{ href: "tel:555" }, {}],
    "a cross-origin link": [{ href: "https://other.example.com/x" }, {}],
  }

  Object.entries(bailOuts).forEach(([name, [attrs, init]]) => {
    it(`leaves ${name} to the browser`, async () => {
      const event = click(addLink(attrs), init)
      await Promise.resolve()

      expect(event.defaultPrevented).toBe(false)
      expect(linkFetch).not.toHaveBeenCalled()
    })
  })

  it("allows target=_self", async () => {
    expect(click(addLink({ target: "_self" })).defaultPrevented).toBe(true)
    await vi.waitFor(() => expect(linkFetch).toHaveBeenCalledTimes(1))
  })

  it("ignores clicks that are not on a link or that another handler already prevented", async () => {
    const div = document.createElement("div")
    document.body.appendChild(div)
    expect(click(div).defaultPrevented).toBe(false)

    const a = addLink()
    a.addEventListener("click", (e) => e.preventDefault())
    click(a)
    await Promise.resolve()
    expect(linkFetch).not.toHaveBeenCalled()
  })

  it("stops intercepting after cleanup", async () => {
    cleanup()
    const event = click(addLink())
    await Promise.resolve()

    expect(event.defaultPrevented).toBe(false)
    expect(linkFetch).not.toHaveBeenCalled()
  })
})
