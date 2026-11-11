import {
  navigate,
  setNavigationDispatch,
} from "../navigation.js"
import {
  createDefaultApiFetch,
  setupPopstateListener,
  removePopstateListener,
} from "./api.js"

export const toQueryParam = (hash) => {
  return Object.keys(hash)
    .map(key => {
      const value = hash[key];
      if (Array.isArray(value)) {
        return value.map(v => `${encodeURIComponent(key)}[]=${encodeURIComponent(v)}`).join('&');
      } else {
        return `${encodeURIComponent(key)}=${encodeURIComponent(value)}`;
      }
    })
    .join('&');
};

function isPresent(obj) {
  return obj && Object.keys(obj).length > 0;
}

export const urlHandler = (optionsOrFetch = {}) => {
  const options = typeof optionsOrFetch === "function"
    ? { apiFetch: optionsOrFetch }
    : (optionsOrFetch || {})

  const {
    bus = "default",
    debounceMs = 120,
    enablePopstate = true,
    fallbackNavigate,
    apiFetch: customApiFetch,
  } = options

  let apiFetch = customApiFetch
  if (!apiFetch) {
    apiFetch = createDefaultApiFetch()
  }

  if (enablePopstate && typeof window !== "undefined") {
    setupPopstateListener({ bus, apiFetch, fallbackNavigate, debounceMs })
  }

  const handler = ({ payload, dispatch }) => {
    setNavigationDispatch(bus, dispatch)

    const renderSpec = payload?.streams?.default?.renderUrlSpec || payload?.streams?.default?.navigateUrlSpec
    if (renderSpec) {
      const { url, queryParams } = renderSpec
      const fullUrl = url + (isPresent(queryParams) ? `?${toQueryParam(queryParams)}` : '')
      return navigate(fullUrl, {
        bus,
        shouldPushState: true,
        apiFetch,
        dispatch,
        debounceMs,
        fallbackNavigate,
      })
    }

    const urlSpec = payload?.streams?.default?.urlSpec
    if (urlSpec) {
      const { url, queryParams } = urlSpec
      const fullUrl = url + (isPresent(queryParams) ? `?${toQueryParam(queryParams)}` : '')
      if (typeof window !== "undefined" && new URL(fullUrl, window.location.origin).href !== window.location.href) {
        history.pushState({ fullUrl }, "", fullUrl)
      }
    }

    const redirectSpec = payload?.streams?.default?.redirectUrlSpec
    if (redirectSpec) {
      const { url, queryParams } = redirectSpec
      const fullUrl = url + (isPresent(queryParams) ? `?${toQueryParam(queryParams)}` : '')
      if (typeof window !== "undefined" && new URL(fullUrl, window.location.origin).href !== window.location.href) {
        window.location = fullUrl
      }
    }
  }

  handler.cleanup = () => {
    removePopstateListener(bus)
  }

  return handler
}
