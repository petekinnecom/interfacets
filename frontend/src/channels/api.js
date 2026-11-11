import { navigate } from "../navigation.js"

export const createDefaultApiFetch = () => {
  return ({ url, method = "get", body, signal }) => {
    const authenticityToken = (
      typeof document !== "undefined"
        ? document.querySelector("meta[name='csrf-token']")?.content
        : null
    )

    let targetUrl = url || (typeof window !== "undefined" ? window.location.href : "")
    try {
      if (typeof window !== "undefined") {
        const parsed = new URL(targetUrl, window.location.origin)
        targetUrl = parsed.pathname + parsed.search + parsed.hash
      }
    } catch (e) {}

    const isGet = (method || "").toLowerCase() === "get"

    return fetch(
      targetUrl,
      {
        method: method,
        body: isGet ? undefined : (body ? JSON.stringify(body) : undefined),
        headers: {
          ...(authenticityToken ? { "X-CSRF-Token": authenticityToken } : {}),
          ...(isGet ? {} : { "Content-Type": "application/json" }),
          "Accept": "application/json",
        },
        signal,
      }
    ).then(async (r) => {
      if (r.redirected) {
        const contentType = r.headers.get("content-type") || ""
        if (!contentType.includes("json")) {
          const err = new Error("Redirected to non-JSON")
          err.fallbackUrl = r.url
          throw err
        }
      }

      const contentType = r.headers.get("content-type") || ""
      if (contentType && !contentType.includes("json")) {
        const text = await r.text()
        const err = new Error(`Non-JSON response (${r.status}): ${text.slice(0, 100)}`)
        err.fallbackUrl = r.url || targetUrl
        err.status = r.status
        throw err
      }

      if (!r.ok) {
        const text = await r.text()
        const err = new Error(`${r.status}: ${text}`)
        err.status = r.status
        err.fallbackUrl = r.url || targetUrl
        throw err
      }

      return r.json()
    })
  }
}

const popstateListenersByBus = new Map()

export const setupPopstateListener = ({
  bus = "default",
  apiFetch,
  fallbackNavigate,
  debounceMs = 120,
} = {}) => {
  if (typeof window === "undefined" || !window.addEventListener) {
    return () => {}
  }

  // Remove existing listener for this bus if already registered
  removePopstateListener(bus)

  const listener = (event) => {
    const currentUrl = window.location.pathname + window.location.search + window.location.hash
    navigate(currentUrl, {
      bus,
      shouldPushState: false,
      apiFetch,
      fallbackNavigate,
      debounceMs,
    }).catch(() => {})
  }

  window.addEventListener("popstate", listener)
  popstateListenersByBus.set(bus, listener)

  return () => {
    removePopstateListener(bus)
  }
}

export const removePopstateListener = (bus = "default") => {
  if (typeof window === "undefined" || !window.removeEventListener) {
    return
  }

  const listener = popstateListenersByBus.get(bus)
  if (listener) {
    window.removeEventListener("popstate", listener)
    popstateListenersByBus.delete(bus)
  }
}

export const submitHandler = (optionsOrFetch) => {
  const options = typeof optionsOrFetch === "function"
    ? { apiFetch: optionsOrFetch }
    : (optionsOrFetch || {})

  let apiFetch = options.apiFetch
  if (!apiFetch) {
    apiFetch = createDefaultApiFetch()
  }

  const handler = ({ payload, dispatch }) => {
    const apiPayload = payload?.streams?.default
    if (!apiPayload) { return }

    return (
      apiFetch(apiPayload)
        .then((json) => dispatch(json))
        .catch((error) => {
          try {
            console.error("failed to save: " + String(error), { url: apiPayload.url, method: apiPayload.method })
          } catch (e) {}
        })
    )
  }

  return handler
}
