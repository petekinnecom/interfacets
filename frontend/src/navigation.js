import React, { useSyncExternalStore, useCallback } from "react"
import { system, dispatchEvent } from "./system.js"
import { logger } from "./logger.js"

const defaultState = Object.freeze({
  isLoading: false,
  isNavigating: false,
  visible: false,
  progress: 0,
  targetUrl: null,
})

const statesByBus = new Map()
const listenersByBus = new Map()
const activeNavByBus = new Map()
const dispatchByBus = new Map()

const getState = (bus = "default") => {
  if (!statesByBus.has(bus)) {
    statesByBus.set(bus, defaultState)
  }
  return statesByBus.get(bus)
}

const updateState = (bus = "default", changes) => {
  const current = getState(bus)
  const next = Object.freeze({ ...current, ...changes })
  statesByBus.set(bus, next)
  notifyListeners(bus)
  return next
}

const getListeners = (bus = "default") => {
  if (!listenersByBus.has(bus)) {
    listenersByBus.set(bus, new Set())
  }
  return listenersByBus.get(bus)
}

const getActiveNav = (bus = "default") => {
  if (!activeNavByBus.has(bus)) {
    activeNavByBus.set(bus, {
      navId: 0,
      abortController: null,
      debounceTimer: null,
      progressTimer: null,
      finishTimer: null,
    })
  }
  return activeNavByBus.get(bus)
}

const notifyListeners = (bus = "default") => {
  const currentState = getState(bus)
  for (const listener of getListeners(bus)) {
    listener(currentState)
  }
}

export const getNavigationState = (bus = "default") => {
  return getState(bus)
}

export const subscribeNavigation = (listener, bus = "default") => {
  const listeners = getListeners(bus)
  listeners.add(listener)
  return () => {
    listeners.delete(listener)
  }
}

export const setNavigationDispatch = (bus = "default", dispatch) => {
  if (dispatch) {
    dispatchByBus.set(bus, dispatch)
  }
}

export const getNavigationDispatch = (bus = "default") => {
  return dispatchByBus.get(bus) || null
}

const clearTimers = (activeNav) => {
  if (activeNav.debounceTimer) {
    clearTimeout(activeNav.debounceTimer)
    activeNav.debounceTimer = null
  }
  if (activeNav.progressTimer) {
    clearInterval(activeNav.progressTimer)
    activeNav.progressTimer = null
  }
  if (activeNav.finishTimer) {
    clearTimeout(activeNav.finishTimer)
    activeNav.finishTimer = null
  }
}

export const startNavigation = (targetUrl, { bus = "default", debounceMs = 120 } = {}) => {
  const activeNav = getActiveNav(bus)
  clearTimers(activeNav)

  if (activeNav.abortController) {
    try {
      activeNav.abortController.abort()
    } catch (e) {}
  }

  activeNav.abortController = typeof AbortController !== "undefined" ? new AbortController() : null
  const navId = ++activeNav.navId

  updateState(bus, {
    isLoading: true,
    isNavigating: true,
    targetUrl,
    visible: false,
    progress: 15,
  })

  activeNav.debounceTimer = setTimeout(() => {
    const currentState = getState(bus)
    if (!currentState.isLoading || activeNav.navId !== navId) return

    updateState(bus, { visible: true })

    activeNav.progressTimer = setInterval(() => {
      const s = getState(bus)
      if (!s.isLoading || activeNav.navId !== navId) {
        clearInterval(activeNav.progressTimer)
        return
      }

      let nextProgress = s.progress
      if (s.progress < 50) {
        nextProgress += 15
      } else if (s.progress < 80) {
        nextProgress += 8
      } else if (s.progress < 90) {
        nextProgress += 2
      }
      updateState(bus, { progress: nextProgress })
    }, 200)
  }, debounceMs)

  return {
    navId,
    signal: activeNav.abortController?.signal,
  }
}

export const finishNavigation = ({ bus = "default" } = {}) => {
  const activeNav = getActiveNav(bus)
  clearTimers(activeNav)

  const current = getState(bus)
  if (current.visible) {
    updateState(bus, {
      isLoading: false,
      isNavigating: false,
      progress: 100,
    })

    activeNav.finishTimer = setTimeout(() => {
      updateState(bus, {
        visible: false,
        progress: 0,
        targetUrl: null,
      })
    }, 200)
  } else {
    updateState(bus, {
      isLoading: false,
      isNavigating: false,
      visible: false,
      progress: 0,
      targetUrl: null,
    })
  }
}

export const cancelNavigation = ({ bus = "default" } = {}) => {
  const activeNav = getActiveNav(bus)
  clearTimers(activeNav)

  updateState(bus, {
    isLoading: false,
    isNavigating: false,
    visible: false,
    progress: 0,
    targetUrl: null,
  })
}

export const resetNavigationState = (bus = "default") => {
  cancelNavigation({ bus })
}

export const navigate = async (targetUrl, {
  bus = "default",
  shouldPushState = true,
  apiFetch,
  dispatch,
  debounceMs = 120,
  fallbackNavigate,
} = {}) => {
  if (!targetUrl) return

  let resolvedFetch = apiFetch
  if (!resolvedFetch) {
    const { createDefaultApiFetch } = await import("./channels/api.js")
    resolvedFetch = createDefaultApiFetch()
  }

  const { navId, signal } = startNavigation(targetUrl, { bus, debounceMs })
  const activeNav = getActiveNav(bus)

  try {
    const json = await resolvedFetch({
      url: targetUrl,
      method: "get",
      signal,
    })

    if (activeNav.navId !== navId || signal?.aborted) {
      logger.debug("Navigation response dropped: superseded or aborted", { targetUrl, navId })
      return
    }

    if (!json || typeof json !== "object" || (!json.facet && !json.payload && !json.type)) {
      const err = new Error("Invalid facet JSON received during navigation")
      err.fallbackUrl = targetUrl
      throw err
    }

    const resolvedDispatch = dispatch || getNavigationDispatch(bus)
    if (resolvedDispatch) {
      await resolvedDispatch(json)
    } else {
      dispatchEvent({ busId: bus, channelId: "url", payload: json })
    }

    if (shouldPushState && typeof window !== "undefined" && window.history?.pushState) {
      try {
        const currentPath = window.location.pathname + window.location.search + window.location.hash
        let targetPath = targetUrl
        try {
          const parsed = new URL(targetUrl, window.location.origin)
          targetPath = parsed.pathname + parsed.search + parsed.hash
        } catch (e) {}

        if (currentPath !== targetPath) {
          window.history.pushState({ targetUrl: targetPath }, "", targetPath)
        }
      } catch (e) {
        logger.warn("history.pushState failed during navigation", e)
      }
    }

    finishNavigation({ bus })
    return json
  } catch (error) {
    if (signal?.aborted || error?.name === "AbortError" || activeNav.navId !== navId) {
      logger.debug("Navigation error ignored: aborted or superseded", { targetUrl, error })
      return
    }

    cancelNavigation({ bus })

    const fallbackUrl = error?.fallbackUrl || targetUrl
    logger.warn("Navigation failed, falling back to full page load", { targetUrl, fallbackUrl, error })

    if (fallbackNavigate) {
      fallbackNavigate(fallbackUrl)
    } else if (typeof window !== "undefined" && window.location) {
      window.location.href = fallbackUrl
    }
    throw error
  }
}

export function useNavigationState(bus = "default") {
  const subscribe = useCallback((onStoreChange) => {
    return subscribeNavigation(onStoreChange, bus)
  }, [bus])

  const getSnapshot = useCallback(() => {
    return getNavigationState(bus)
  }, [bus])

  return useSyncExternalStore(subscribe, getSnapshot, getSnapshot)
}

export const useNavigation = useNavigationState

export function NavigationProgress({
  bus = "default",
  color = "#2563eb",
  height = 3,
  style,
  className,
  ...props
}) {
  const { visible, progress, isLoading } = useNavigationState(bus)

  if (!visible && progress === 0) {
    return null
  }

  const barStyle = {
    position: "fixed",
    top: 0,
    left: 0,
    width: `${progress}%`,
    height: typeof height === "number" ? `${height}px` : height,
    backgroundColor: color,
    zIndex: 999999,
    pointerEvents: "none",
    transition: progress === 100
      ? "width 150ms ease-out, opacity 200ms ease-out"
      : "width 250ms ease-out",
    opacity: visible ? 1 : 0,
    ...style,
  }

  return (
    React.createElement("div", {
      role: "progressbar",
      "aria-valuemin": 0,
      "aria-valuemax": 100,
      "aria-valuenow": progress,
      "aria-busy": isLoading,
      "data-testid": "navigation-progress",
      className,
      style: barStyle,
      ...props,
    })
  )
}

export const setupLinkInterceptor = ({
  bus = "default",
  root = typeof document !== "undefined" ? document : null,
} = {}) => {
  if (!root || typeof window === "undefined" || !root.addEventListener) {
    return () => {}
  }

  const handleClick = (e) => {
    if (e.button !== 0 || e.metaKey || e.ctrlKey || e.shiftKey || e.altKey || e.defaultPrevented) {
      return
    }

    const anchor = e.target?.closest?.("a[href]")
    if (!anchor) return

    if (anchor.target && anchor.target !== "_self") return
    if (anchor.hasAttribute("download")) return
    if (anchor.getAttribute("data-interfacets-native") !== null) return

    const href = anchor.getAttribute("href")
    if (!href || href.startsWith("#") || href.startsWith("javascript:") || href.startsWith("mailto:") || href.startsWith("tel:")) {
      return
    }

    let targetUrl
    try {
      targetUrl = new URL(anchor.href, window.location.origin)
    } catch (err) {
      return
    }

    if (targetUrl.origin !== window.location.origin) return

    e.preventDefault()
    const path = targetUrl.pathname + targetUrl.search + targetUrl.hash
    navigate(path, { bus }).catch((err) => {
      logger.error("Link navigation failed", err)
    })
  }

  root.addEventListener("click", handleClick)
  return () => {
    root.removeEventListener("click", handleClick)
  }
}
