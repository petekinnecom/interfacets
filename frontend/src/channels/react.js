import React, {
  useState,
  useEffect,
  createContext,
  useContext,
  forwardRef,
} from "react"

import { withTransform } from "../interfacets/withTransform"
import { useNavigationState, NavigationProgress, setupLinkInterceptor } from "../navigation.js"

export { useNavigationState, NavigationProgress, setupLinkInterceptor }
export const useNavigation = useNavigationState
const buses = {}
const defaultState = {}

export const serializeEvent = (ev) => {
  if (ev === null || ev === undefined) {
    return ev
  }
  if (typeof ev !== "object") {
    return ev
  }
  if (ev.target || ev.nativeEvent || typeof ev.preventDefault === "function") {
    const extracted = {}
    if (ev.target) {
      const target = {}
      if ("value" in ev.target) target.value = ev.target.value
      if ("checked" in ev.target) target.checked = ev.target.checked
      if ("name" in ev.target) target.name = ev.target.name
      extracted.target = target
      if ("value" in ev.target) extracted.value = ev.target.value
      if ("checked" in ev.target) extracted.checked = ev.target.checked
    }
    if (ev.type) extracted.type = ev.type
    if (ev.key !== undefined) extracted.key = ev.key
    return extracted
  }

  try {
    const seen = new WeakSet()
    const serialized = JSON.stringify(ev, (key, val) => {
      if (typeof val === "object" && val !== null) {
        if (
          seen.has(val) ||
          (typeof Element !== "undefined" && val instanceof Element) ||
          (typeof window !== "undefined" && val === window)
        ) {
          return undefined
        }
        seen.add(val)
      }
      return val
    })
    return serialized ? JSON.parse(serialized) : {}
  } catch (_e) {
    return {}
  }
}

const memoizedActions = {}

const memoizedAction = (value, dispatch) => {
  const id = value.payload.id

  if (!memoizedActions[id]) {
    memoizedActions[id] = async (ev) => {
      value.payload["event"] = serializeEvent(ev)
      dispatch(value)
    }
  }

  return memoizedActions[id]
}

const convertAttributesToJs = ({
  value,
  dispatch,
  jsProps,
  registry,
  depth = 0,
}) => {
  if (depth > 10) {
    return value
  } else if (value?.type == "interfacets:react-dom:action") {
    return async (ev) => {
      ev?.preventDefault ? ev.preventDefault() : null
      value.payload["event"] = serializeEvent(ev)
      dispatch(value)
    }
  } else if (value?.type == "interfacets:react-dom:memoized-action") {
    return memoizedAction(value, dispatch)
  } else if (value?.type == "interfacets:react-dom:prop") {
    // ['a', 'b', 'c'] => jsProps.a.b.c
    return value.payload["path"].reduce((o, i) => o[i], jsProps)
  } else if (value?.type == "interfacets:react-dom:element") {
    return render({ ...value, dispatch, registry })
  } else if (value?.type == "interfacets:mount-metadata") {
    return render({ ...value['content'], dispatch, registry })
  } else if (Array.isArray(value)) {
    return value.map(v => convertAttributesToJs({ registry, value: v, dispatch, jsProps, depth: depth + 1 }))
  } else if (value === null || value === undefined) {
    return null;
  } else if (typeof value == "object") {
    return Object.entries(value).reduce((acc, [key, v]) => {
      acc[key] = convertAttributesToJs({ registry, value: v, dispatch, jsProps, depth: depth + 1 })
      return acc;
    }, {});
  } else {
    return value;
  }
}

const Config = {
  renderer: React,
}

const render = ({
  type,
  element,
  children,
  attributes,
  key = 0,
  dispatch,
  registry,
  jsProps,
}) => {
  if (type == "interfacets:string-node") {
    return attributes.value;
  }

  let props = convertAttributesToJs({
    value: (attributes || {}),
    dispatch,
    jsProps,
    registry,
  })
  props.key || (props.key = key)

  if (children?.length > 0) {
    props = {...props, children: children?.map((c, i) => render({ ...c, key: i, dispatch, registry })) }
  }

  let resolvedElement = registry[element] || registry["_default"] || element

  return Config.renderer.createElement(resolvedElement, props)
}

// React startup is a mess of dependencies.
// should turn it into a promise or something
// and use suspense or something.

const defaultInput = (props) => {
  return React.createElement(
    "input", {
      ...props,
      value: props.value || "",
      onChange: (event) => {
        props.onChange && props.onChange(event.target.value)
      }
  })
}

export function reactHandler({ registry, bus }) {
  registry["React.Fragment"] ||= React.Fragment
  registry["input"] ||= defaultInput

  buses[bus] = {
    ...buses[bus],
    renderCount: 0,
    context: createContext(null),
    registry
  }

  return ({ payload, dispatch }) => {
    if (!buses[bus].component?.online) {
      buses[bus].component.online = true
      dispatch({ type: "interfacets:react-dom:online" })
    } else {
      buses[bus].component.updateState({
        state: payload,
        dispatch
      })

    }
  }
}

export function reactElement({ bus, dispatch, state, jsProps, ref }) {
  const registry = buses[bus].registry

  return state.dom.map((d, i) => (
    render({ ...d, key: i, dispatch, registry, jsProps, ref })
  ))
}

export function handle({ bus, payload }) {
  buses[bus].updateState(payload)
}

export function InterfacetsProvider({
  bus = "default",
  showNavigationProgress = true,
  interceptLinks = true,
  children,
  ...props
}) {
  const [state, updateState] = useState({ offline: true })
  const navState = useNavigationState(bus)

  buses[bus] ||= {}
  buses[bus].component ||= { updateState, online: false }
  buses[bus].context ||= createContext(null)

  useEffect(() => {
    buses[bus].component.updateState = updateState
  })

  useEffect(() => {
    if (!interceptLinks) return
    return setupLinkInterceptor({ bus })
  }, [bus, interceptLinks])

  if (state.offline) { return null }

  const value = {
    ...state,
    navigation: navState,
  }

  const elements = []
  if (showNavigationProgress) {
    elements.push(
      React.createElement(NavigationProgress, {
        key: "interfacets-navigation-progress",
        bus,
      })
    )
  }
  if (children) {
    elements.push(children)
  }

  return (
    React.createElement(
      buses[bus].context.Provider,
      { ...props, value },
      ...elements
    )
  )
}

export const FacetRenderer = ({ bus = "default", stream = "default", ...jsProps }) => {
  const { state, dispatch } = useContext(buses[bus].context)
  const streamData = (state?.streams || {})[stream]
  if (!streamData) {
    return React.createElement("div", { style: { width: "10px", height: "10px", backgroundColor: "red" } })
  }

  return reactElement({ bus, dispatch, state: streamData, jsProps})
}
