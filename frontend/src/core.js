// Core functionality without React dependencies

// System
export { connect as initBus } from "./bus.js"
export { init as initWorker } from "./worker.js"
export { dispatchEvent } from "./system.js"

// Testing utilities
export { init as initTestWorker } from "./system/test-worker.js"

// Navigation (non-React)
export {
  navigate,
  getNavigationState,
  subscribeNavigation,
  startNavigation,
  finishNavigation,
  cancelNavigation,
  setupLinkInterceptor,
} from "./navigation.js"

// Channel handlers (non-React)
export {
  submitHandler,
  createDefaultApiFetch,
  setupPopstateListener,
  removePopstateListener,
} from "./channels/api.js"
export { audioHandler } from "./channels/audio.js"
export { pubsubHandler } from "./channels/pubsub.js"
export { timerHandler } from "./channels/timer.js"
export { urlHandler, toQueryParam } from "./channels/url.js"

// Logging
export { logger } from "./logger.js"
