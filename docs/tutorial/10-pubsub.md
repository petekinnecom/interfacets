**Tutorials**

- [Intro](0-intro.md)
- [Rendering](1-rendering.md)
- [Collections and Associations](2-collections-and-associations.md)
- [Server Actions](3-server-actions.md)
- [Validations](4-validations.md)
- [Mounting and Templates](5-mounting-and-templates.md)
- [Testing](6-testing.md)
- [Configuring](7-configuring.md)
- [Changesets](8-changesets.md)
- [Real-time Patches](9-realtime-patches.md)
- PubSub Channels

<br/>

# PubSub Channels (`:pubsub`) & Reactive Subscriptions

While [Real-time Patches](9-realtime-patches.md) explain how incoming server payloads safely merge into live client entities, applications also need a clean way to declare *which* streams or topics a page or mounted widget should subscribe to—without maintaining duplicate routing tables in JavaScript.

Interfacets provides a built-in, transport-agnostic `:pubsub` channel (`Interfacets::Client::Channels::Pubsub` and `pubsubHandler` in JavaScript) that lets any facet or nested child facet declare topic subscriptions directly inside its `view` block.

---

## 1. Declaring Subscriptions in Views

Inside a `view` block, use `channel(:pubsub)` (either with a block or inline) or `render_to(:pubsub)` to declare the topics your facet wants to listen to:

```ruby
view do |page|
  if Interfacets::Shared::Utils.present?(page.page_id)
    channel(:pubsub) do |c|
      c.listen("hub:page:#{page.page_id}")
    end
  end

  # Inline syntax is also supported:
  # channel(:pubsub).listen("hub:page:#{page.page_id}")

  # Or via render_to:
  # render_to(:pubsub) do |c|
  #   c.listen("hub:page:#{page.page_id}")
  # end

  render_to(:dom) do |c|
    # ...
  end
end
```

### Nested Facets & Automatic Bubbling

Mounted child facets share the same channel bus during rendering. When a parent facet calls `render(child_entity)`, any `channel(:pubsub)` declarations inside the child's `view` block automatically aggregate into the root `:pubsub` channel output:

```ruby
module BackupRunWidget
  include Interfacets::Shared::Facet

  view do |run|
    if Interfacets::Shared::Utils.present?(run.id)
      channel(:pubsub) do |c|
        c.listen("backup_run:#{run.id}")
      end
    end

    render_to(:dom) do |c|
      c.div("Backup Run ##{run.id}: #{run.status}")
    end
  end
end
```

On every render pass:
1. `Channels::Pubsub` resets its topic list before evaluating the root `view` block.
2. Every `c.listen(...)` call across the root facet and its rendered children appends unique topic names to the active list.
3. If a child facet unmounts or its state changes (e.g., switching from `backup_run:42` to `backup_run:99`), the emitted `listen` array automatically reflects the new set of topics on the very next render.

---

## 2. Signal-Triggered Non-Destructive Refreshes

When a background job finishes work, it often doesn't know which clients are viewing a page or what URL query parameters (filters, pagination, active date) each client is using.

Instead of serializing heavy facet payloads in background workers, the server can broadcast a lightweight refresh signal to the topic:

```ruby
ActionCable.server.broadcast("hub:page:debug/backups", { action: "refresh" })
```

`Channels::Pubsub` does not interpret messages: it calls `on_pubsub(topic:, data:)` on the root client entity (messages are dropped, with a debug log, if the entity does not define it). Include [`Interfacets::Shared::Refreshable`](9-realtime-patches.md#refreshing-from-the-server-interfacetssharedrefreshable) to get a default handler:

1. A message carrying `"attributes"` (or a full patch envelope as built by `Interfacets::Server::Api#patch`) is merged directly as a `patch`, without a round-trip.
2. Any other message (such as `{ action: "refresh" }`) calls the `refresh` action: a stateless request to the entity's `api_path`, answered with a `refresh` event carrying `in_reply_to`.
3. The client merges the `refresh` reply with patch semantics, preserving unpersisted draft items (`id: nil`) and any dirty fields protected with `protect_during_patch`.

To handle messages yourself, define `on_pubsub` on the client entity:

```ruby
client_entity do
  def on_pubsub(topic:, data:)
    self.banner = data["text"] if data["kind"] == "banner"
    refresh if data["kind"] == "changed"   # refresh requires Refreshable (or your own action)
  end
end
```

On the JavaScript side `pubsubHandler` coalesces rapid `{ action: "refresh" }` signals per topic (`debounceMs`, default 50). Pass `shouldDebounce: (data) => ...` to choose which messages are coalesced; all others are delivered immediately.

---

## 3. Frontend Wiring with `pubsubHandler`

In your JavaScript entry point, register `pubsubHandler` on the `pubsub` channel when calling `initBus`:

### Using an ActionCable Consumer

```javascript
import { initBus, pubsubHandler } from "@petekinnecom/interfacets"
import { createConsumer } from "@rails/actioncable"

const consumer = createConsumer()

await initBus({
  rubyWorker,
  clientSystemJson,
  hydratedFacet,
  bus: { id: "default" },
  channels: {
    dom: { receive: reactHandler(rootEl) },
    url: { receive: urlHandler() },
    "interfacets:api": { receive: submitHandler() },
    pubsub: {
      receive: pubsubHandler({
        consumer,
        channel: "Hub::PageChannel", // ActionCable channel class name
        paramKey: "stream",          // Subscription param key (default: "stream")
        debounceMs: 50,              // Coalesces rapid signals (default: 50ms)
      }),
    },
  },
})
```

### Using a Custom `subscribe` Adapter

Because `pubsubHandler` is transport-agnostic, you can also provide a custom `subscribe(topic, onReceive)` function (for example, using SSE, WebSockets, or Phoenix Channels) that returns an unsubscribe function or an object with `.unsubscribe()`:

```javascript
pubsub: {
  receive: pubsubHandler({
    subscribe(topic, onReceive) {
      const sub = consumer.subscriptions.create(
        { channel: "Hub::PageChannel", stream: topic },
        { received: (data) => onReceive(data) }
      )
      return () => sub.unsubscribe()
    },
  }),
}
```

`pubsubHandler` automatically diffs `payload.streams.default.listen` after every render—subscribing to newly added topics, keeping existing ones untouched, and unsubscribing from topics that are no longer rendered.

---

## 4. Testing with `UiSimulator#pubsub`

`Interfacets::Test::UiSimulator` includes a built-in `:pubsub` receiver (`ui.pubsub`) so you can assert active subscriptions and simulate incoming signals in fast unit/integration tests:

```ruby
def test_pubsub_subscriptions_and_refresh_signal
  ui = Interfacets::Test::UiSimulator.new(
    bus: server_bus,
    router: router,
  )

  ui.visit("/pages/1")

  # Assert active topics declared by root and nested facets
  assert ui.pubsub.listening?("hub:page:debug/backups")
  assert_includes ui.pubsub.topics, "backup_run:42"

  # Update server state in background
  record.update!(status: "completed")

  # Simulate a signal arriving on a subscribed topic
  ui.pubsub.notify("hub:page:debug/backups", { "action" => "refresh" })

  # Client automatically refreshes (requires Refreshable) and re-renders
  assert_equal "completed", ui.dom.find_by_test_id("status").content
end
```
