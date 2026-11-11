import { describe, it, expect, vi, beforeEach, afterEach } from "vitest"
import React, { useContext } from "react"
import { render, screen, act, fireEvent } from "@testing-library/react"
import {
  InterfacetsProvider,
  reactHandler,
  reactElement,
  serializeEvent,
} from "./react.js"
import {
  startNavigation,
  finishNavigation,
  cancelNavigation,
  useNavigationState,
} from "../navigation.js"

describe("InterfacetsProvider & Navigation integration", () => {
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

  it("renders NavigationProgress by default and shows it when navigating", () => {
    const handler = reactHandler({ registry: {}, bus: "default" })

    const { rerender } = render(
      <InterfacetsProvider bus="default">
        <div data-testid="app-content">Hello App</div>
      </InterfacetsProvider>
    )

    // Simulate online state from reactHandler
    act(() => {
      handler({
        payload: { dom: [] },
        dispatch: vi.fn(),
      })
      handler({
        payload: { dom: [] },
        dispatch: vi.fn(),
      })
    })

    expect(screen.getByTestId("app-content")).not.toBeNull()
    expect(screen.queryByTestId("navigation-progress")).toBeNull()

    // Trigger navigation taking > 120ms
    act(() => {
      startNavigation("/some-page", { bus: "default", debounceMs: 120 })
      vi.advanceTimersByTime(130)
    })

    const progressEl = screen.getByTestId("navigation-progress")
    expect(progressEl).not.toBeNull()
    expect(progressEl.getAttribute("role")).toBe("progressbar")

    act(() => {
      finishNavigation({ bus: "default" })
      vi.advanceTimersByTime(210)
    })

    expect(screen.queryByTestId("navigation-progress")).toBeNull()
  })

  it("omits NavigationProgress when showNavigationProgress={false}", () => {
    const handler = reactHandler({ registry: {}, bus: "test-bus" })

    render(
      <InterfacetsProvider bus="test-bus" showNavigationProgress={false}>
        <div data-testid="app-content">No Bar</div>
      </InterfacetsProvider>
    )

    act(() => {
      handler({
        payload: { dom: [] },
        dispatch: vi.fn(),
      })
      handler({
        payload: { dom: [] },
        dispatch: vi.fn(),
      })
    })

    act(() => {
      startNavigation("/some-page", { bus: "test-bus", debounceMs: 120 })
      vi.advanceTimersByTime(150)
    })

    expect(screen.queryByTestId("navigation-progress")).toBeNull()
  })

  it("allows custom indicators using useNavigationState", () => {
    const CustomSpinner = () => {
      const { isNavigating, visible } = useNavigationState("custom-bus")
      if (!visible) return null
      return <div data-testid="custom-spinner">Loading spinner...</div>
    }

    render(<CustomSpinner />)
    expect(screen.queryByTestId("custom-spinner")).toBeNull()

    act(() => {
      startNavigation("/page", { bus: "custom-bus", debounceMs: 100 })
    })
    expect(screen.queryByTestId("custom-spinner")).toBeNull()

    act(() => {
      vi.advanceTimersByTime(110)
    })
    expect(screen.getByTestId("custom-spinner")).not.toBeNull()

    act(() => {
      finishNavigation({ bus: "custom-bus" })
      vi.advanceTimersByTime(210)
    })
    expect(screen.queryByTestId("custom-spinner")).toBeNull()
  })
})

describe("reactHandler element resolution & event serialization", () => {
  it("resolves unknown element to registry['_default'] without wrapping it in an array", () => {
    const FallbackComponent = ({ children, "data-testid": testId }) => (
      <div data-testid={testId || "fallback"}>{children || "fallback content"}</div>
    )

    reactHandler({
      registry: {
        _default: FallbackComponent,
      },
      bus: "fallback-bus",
    })

    const dom = [
      {
        type: "interfacets:react-dom:element",
        element: "UnknownCustomComponent",
        attributes: { "data-testid": "fallback-test" },
        children: [],
      },
    ]

    const rendered = reactElement({
      bus: "fallback-bus",
      dispatch: vi.fn(),
      state: { dom },
    })

    render(<div>{rendered}</div>)
    expect(screen.getByTestId("fallback-test")).not.toBeNull()
    expect(screen.getByTestId("fallback-test").textContent).toBe("fallback content")
  })

  it("safely serializes React synthetic events with circular references", () => {
    const circularObj = {}
    circularObj.self = circularObj

    const syntheticEvent = {
      preventDefault: vi.fn(),
      nativeEvent: circularObj,
      type: "change",
      target: {
        value: "updated-value",
        checked: true,
        name: "testField",
        circular: circularObj,
      },
    }

    const serialized = serializeEvent(syntheticEvent)
    expect(serialized.value).toBe("updated-value")
    expect(serialized.checked).toBe(true)
    expect(serialized.target.value).toBe("updated-value")
    expect(serialized.target.checked).toBe(true)
    expect(serialized.target.name).toBe("testField")
    expect(serialized.type).toBe("change")
    // Should not throw or retain circular reference
    expect(() => JSON.stringify(serialized)).not.toThrow()
  })

  it("safely serializes arbitrary circular objects without throwing", () => {
    const circularObj = { name: "test" }
    circularObj.self = circularObj

    expect(() => serializeEvent(circularObj)).not.toThrow()
    const result = serializeEvent(circularObj)
    expect(result.name).toBe("test")
    expect(result.self).toBeUndefined()
  })

  it("dispatches actions with safely serialized event when triggered", async () => {
    const dispatchMock = vi.fn()
    reactHandler({
      registry: {},
      bus: "action-bus",
    })

    const dom = [
      {
        type: "interfacets:react-dom:element",
        element: "button",
        attributes: {
          "data-testid": "action-button",
          onClick: {
            type: "interfacets:react-dom:action",
            payload: { id: "action_1" },
          },
        },
        children: [],
      },
    ]

    const rendered = reactElement({
      bus: "action-bus",
      dispatch: dispatchMock,
      state: { dom },
    })

    render(<div>{rendered}</div>)
    const button = screen.getByTestId("action-button")

    fireEvent.click(button)

    expect(dispatchMock).toHaveBeenCalledWith(
      expect.objectContaining({
        type: "interfacets:react-dom:action",
        payload: expect.objectContaining({
          id: "action_1",
          event: expect.objectContaining({
            type: "click",
          }),
        }),
      })
    )
  })
})
