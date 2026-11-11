export const pubsubHandler = (optionsOrSubscribe = {}) => {
  const options = typeof optionsOrSubscribe === "function"
    ? { subscribe: optionsOrSubscribe }
    : (optionsOrSubscribe || {})

  const {
    subscribe: customSubscribe,
    consumer,
    channel = "Hub::PageChannel",
    paramKey = "stream",
    debounceMs = 50,
    // Only messages for which this returns true are coalesced (latest wins per
    // topic). Anything else is delivered immediately, so e.g. patches are
    // never dropped.
    shouldDebounce = (data) => data?.action === "refresh",
  } = options

  const subscriptions = new Map()
  let latestDispatch = null
  const debounceTimers = new Map()
  const pendingSignals = new Map()

  const resolveSubscribe = () => {
    if (customSubscribe) {
      return customSubscribe
    }
    if (consumer) {
      return (topic, onReceive) => {
        const resolvedConsumer = typeof consumer === "function" ? consumer() : consumer
        const sub = resolvedConsumer.subscriptions.create(
          { channel, [paramKey]: topic },
          {
            received(data) {
              onReceive(data)
            },
          }
        )
        return () => {
          if (sub && typeof sub.unsubscribe === "function") {
            sub.unsubscribe()
          }
        }
      }
    }
    return null
  }

  const normalizeUnsubscribe = (subResult) => {
    if (typeof subResult === "function") {
      return subResult
    }
    if (subResult && typeof subResult.unsubscribe === "function") {
      return () => subResult.unsubscribe()
    }
    return () => {}
  }

  const onMessage = (topic, data = {}) => {
    if (!latestDispatch) return

    if (!shouldDebounce(data) || debounceMs <= 0) {
      latestDispatch({ topic, data })
      return
    }

    if (debounceTimers.has(topic)) {
      clearTimeout(debounceTimers.get(topic))
    }
    pendingSignals.set(topic, { topic, data })

    const timer = setTimeout(() => {
      const event = pendingSignals.get(topic)
      pendingSignals.delete(topic)
      debounceTimers.delete(topic)
      if (latestDispatch && event) {
        latestDispatch(event)
      }
    }, debounceMs)
    debounceTimers.set(topic, timer)
  }

  const handler = ({ payload, dispatch }) => {
    latestDispatch = dispatch

    const listenList = payload?.streams?.default?.listen || []
    const desired = new Set(listenList.map(String).filter(Boolean))

    for (const [topic, unsubscribe] of subscriptions.entries()) {
      if (!desired.has(topic)) {
        if (debounceTimers.has(topic)) {
          clearTimeout(debounceTimers.get(topic))
          debounceTimers.delete(topic)
        }
        pendingSignals.delete(topic)
        unsubscribe()
        subscriptions.delete(topic)
      }
    }

    const subscribeFn = resolveSubscribe()
    if (!subscribeFn) return

    for (const topic of desired) {
      if (!subscriptions.has(topic)) {
        const subResult = subscribeFn(topic, (data) => onMessage(topic, data))
        subscriptions.set(topic, normalizeUnsubscribe(subResult))
      }
    }
  }

  handler.subscriptions = subscriptions
  handler.cleanup = () => {
    for (const timer of debounceTimers.values()) {
      clearTimeout(timer)
    }
    debounceTimers.clear()
    pendingSignals.clear()
    for (const [, unsubscribe] of subscriptions.entries()) {
      unsubscribe()
    }
    subscriptions.clear()
  }

  return handler
}
