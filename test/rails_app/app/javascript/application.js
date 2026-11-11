import {
  reactHandler,
  InterfacetsProvider,
  FacetRenderer,
  initBus,
  submitHandler,
  urlHandler,
  timerHandler,
  pubsubHandler,
  dispatchPatch,
  audioHandler,
} from "interfacets"

import { registry } from "./interfacets/registry"

import React, { useEffect } from "react"
import { createRoot } from "react-dom/client";

// Expose pubsub/patch test hooks on window for Capybara E2E tests
const testPubsubListeners = new Map()
window.__interfacetsTestPubsub = {
  topics: () => Array.from(testPubsubListeners.keys()),
  notify: (topic, data) => {
    const cb = testPubsubListeners.get(topic)
    if (cb) {
      cb(data)
      return true
    }
    return false
  },
  dispatchPatch: (payload, options = {}) => dispatchPatch(payload, options),
}

// Initialize the worker
const workerPath = document.querySelector("#interfacets-worker-path")?.text
const rubyWorker = workerPath ? new Worker(workerPath) : null

// Pull the system assets
const clientSystemJsonElement = document.querySelector("#interfacets-client-system-json")
const clientSystemJson = clientSystemJsonElement?.text
  ? JSON.parse(clientSystemJsonElement.text)
  : null

// Pull the facet data on initial page load
const hydratedFacetElement = document.querySelector("#interfacets-facet")
const hydratedFacet = hydratedFacetElement?.text
  ? JSON.parse(hydratedFacetElement.text)
  : null

// Make a renderable component
const MyApp = ({ }) => {
  useEffect(() => {
    if (!rubyWorker || !clientSystemJson || !hydratedFacet) return

    initBus({
      clientSystemJson,
      rubyWorker,
      hydratedFacet,
      bus: {
        id: "default",
      },

      // Configure our channels
      channels: {
        dom: {
          receive: reactHandler({
            bus: "default",
            registry,
          })
        },
        url: { receive: urlHandler() },
        timer: { receive: timerHandler() },
        pubsub: {
          receive: pubsubHandler({
            debounceMs: 0,
            subscribe: (topic, onReceive) => {
              testPubsubListeners.set(topic, onReceive)
              return () => {
                testPubsubListeners.delete(topic)
              }
            },
          }),
        },
        audio: {
          receive: (() => {
            // Test hook: record the events the Ruby client sends to the audio channel.
            const handler = audioHandler()
            window.__audioEvents = []
            return (args) => {
              const event = args?.payload?.streams?.default
              if (event) window.__audioEvents.push(JSON.parse(JSON.stringify(event)))
              return handler(args)
            }
          })()
        },
        "interfacets:api": {
          receive: submitHandler()
        },
      },
    })
  }, [])


  // equivalent to:
  // <InterfacetsProvider>
  //   <FacetRenderer />
  // </InterfacetsProvider>

  return (
    React.createElement(
      InterfacetsProvider,
      {
        children: React.createElement(FacetRenderer)
      }
    )
  )
}

// Render it on page load:
document.addEventListener("DOMContentLoaded", async () => {
  const mainElement = document.getElementById("main")
  if (!mainElement || !rubyWorker) return

  const appRoot = createRoot(mainElement)
  appRoot.render(React.createElement(MyApp))
});
