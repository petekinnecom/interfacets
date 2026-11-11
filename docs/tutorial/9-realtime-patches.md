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
- Real-time Patches
- [PubSub Channels](10-pubsub.md)

<br/>

# Real-time Patches & Safe Merging

Modern applications often receive real-time updates pushed from background jobs, WebSockets, or ActionCable channels (for example, pipeline completion statuses, notification badges, or live data feeds).

Interfacets provides a first-class, transport-agnostic **patch** mechanism with symmetric, safe merge semantics designed to protect in-flight user work:
1. **Unpersisted Draft Preservation**: Active forms and drafts in collections (`id.nil?`) are never clobbered or discarded when server patches arrive.
2. **Relative Ordering**: In-progress items maintain their relative positions within collections (whether at the top, bottom, or inline).
3. **Dirty-State & Edit Protection**: Fields currently being edited or marked dirty can conditionally reject incoming server values using action-aware mergers or `protect_during_patch`.
4. **Instant View Re-rendering**: Incoming patches merge into the active entity and trigger an immediate view re-render via the DOM channel.

---

## 1. Frontend Ingestion: `dispatchPatch`

From the JavaScript main thread (e.g. inside an ActionCable subscription, WebSocket handler, or EventSource callback), use `dispatchPatch` to forward incoming updates to the client MRuby worker:

```javascript
import { dispatchPatch } from "@petekinnecom/interfacets"
import { createConsumer } from "@rails/actioncable"

const consumer = createConsumer()

consumer.subscriptions.create(
  { channel: "Hub::PageChannel", page_id: "bookmarks" },
  {
    received(data) {
      // Forward external patch directly to Interfacets MRuby worker
      dispatchPatch({
        busId: "default",          // defaults to "default"
        channelId: "interfacets:api", // defaults to "interfacets:api"
        payload: data,
      })
    },
  }
)
```

The payload can be:
- A full serialized bus event from `Shared::Entities::Bus#serialize(to: "client", action: "patch", nesting: ["root"])`.
- A structured hash: `{ facet: "Hub::Page", action: "patch", nesting: ["root"], payload: { attributes: { ... } } }`.
- Or a direct attributes hash `{ attributes: { ... } }`.

A `patch` is an ordinary action declared with `patch: true` (every entity has one). Any action declared with `patch: true` is merged with the semantics described below: nothing is checkpointed, so fields the user has edited stay dirty; the event targets the entity at its `nesting`; unsaved draft items are kept; and `merge(attr, :patch)` / `protect_during_patch` rules decide what happens to dirty fields.

---

## Refreshing from the server: `Interfacets::Shared::Refreshable`

A refresh asks the server for its current state and merges it as a patch. It is opt-in: include `Interfacets::Shared::Refreshable` in the facets that want it, typically from your `ApplicationFacet`:

```ruby
class ApplicationFacet
  include Interfacets::Shared::Facet

  def self.inherited(mod)
    mod.include(Interfacets::Shared::BasicRoutable)
    mod.include(Interfacets::Shared::Refreshable)
  end
end
```

This adds:
- a `refresh` server action (`server_action(:refresh, stateless: true, reply: { patch: true })`). The request carries no attributes, so stale client state cannot clobber the server's; the server replies with a `refresh` event carrying `in_reply_to`, which the client merges with patch semantics and then runs `after(:refresh)`. Call it from a view (`onClick: -> { page.refresh }`); a mounted facet that includes `Refreshable` refreshes just itself (`page.child.refresh`). Collection items cannot refresh individually; refresh their parent.
- a client `on_pubsub(topic:, data:)` handler, see [PubSub](10-pubsub.md). Facets that do not include `Refreshable` have no `refresh` action and ignore pubsub messages unless they define `on_pubsub`.

Because the reply to `refresh` is merged as a patch, dirty fields and drafts survive a refresh exactly as they do for a pushed patch:

```ruby
entity_base do
  accessor :title
  protect_during_patch :title   # dirty titles survive refresh and pushed patches alike
end
```

You can run code on the reply in the client with `after(:refresh) { ... }`, like for any other server action. To make your own refresh-like action, declare `server_action(:reload_prices, stateless: true, reply: { patch: true })`.

---

## 2. Symmetric Collection Merging & Draft Preservation

When an external patch updates a collection, Interfacets reconciles incoming items by their identifier (defaults to `:id`):
- Persisted existing items matching the incoming records are updated recursively.
- New records arriving in the patch are built.
- **Unpersisted items (`id.nil?` or blank) are retained**: If the user has clicked "Add New" and is currently filling out a form, that in-memory draft entity is preserved and kept in its relative position.
- This logic runs symmetrically across both client and server roles.

```ruby
entity_base do
  collection :bookmarks do
    accessor :id
    accessor :title
    accessor :url
    accessor :status
  end
end
```

If the user adds a draft item (`id: nil`) to `bookmarks`, and a background pipeline patch arrives with updated persisted bookmarks, the draft bookmark remains in the collection with its current form state intact.

---

## 3. Protecting User Edits During Patches

When a patch arrives while the user is actively typing into an input, you often want to reject server values for that specific field while still accepting server updates for background statuses.

### Declarative Changeset Protection: `protect_during_patch`

If your entity uses changesets, use `protect_during_patch` to skip incoming patch assignments whenever the field has unsaved local edits (`changed?(attr)`):

```ruby
entity_base do
  accessor :title, default: ""
  accessor :url, default: ""
  accessor :status, default: "pending"

  # Protects title and url from server overwrites if they have unsaved local edits
  protect_during_patch :title, :url
end
```

### Action-Aware Custom Mergers: `merge(attr, :patch)`

`merge(attr, :patch)` applies to every action declared with `patch: true` (the `patch` action and replies declared with `reply: { patch: true }`, such as the reply to `refresh`). You can also key a merger on the reply to one specific action, e.g. `merge(attr, :refresh, reply: true)`, which takes precedence; `merge(attr, :reply)` applies to every reply. For custom edit states (e.g. an `editing?` toggle or modal state), define an event-specific merger:

```ruby
entity_base do
  accessor :title, default: ""

  # Both symbol (:patch) and string ("patch") actions are normalized
  merge(:title, :patch) do |entity, server_val|
    entity.title = server_val unless entity.respond_to?(:editing?) && entity.editing?
  end
end
```

#### Rules without an event

`merge(attr) { |entity, val| ... }` with no event is the default rule for that attribute: it replaces plain assignment for every merge (hydration, the server applying client values, replies and patches) unless an event-specific rule matches. A merge rule decides between the value you have and the incoming one (keep it, take the incoming one, or pick by some policy). It is not a place to transform values: the same rule runs on every side and may see a value more than once.

#### Rules run on both sides

Rules are stored per entity class. A rule declared in `entity_base` is inherited by both the client and the server entity, so it runs wherever a merge happens: on the client for hydration, replies and patches, and on the server for values sent by the client. A rule that only makes sense on one side (for example one that checks client-only UI state such as `editing?`) belongs in that side's block:

```ruby
client_entity do
  merge(:title, :patch) { |entity, server_val| entity.title = server_val unless entity.editing? }
end

server_entity do
  merge(:title) { |entity, client_val| entity.title = client_val.strip }
end
```

---

## 4. Testing Patches with `UiSimulator#patch`

In your unit and integration tests, simulate external push events using the `patch` helper on `UiSimulator`:

```ruby
def test_pipeline_status_updates_in_real_time
  ui = Interfacets::Test::UiSimulator.new(
    bus: server_bus,
    router: router,
    type: :inline,
  )

  ui.visit("/bookmarks")
  assert_equal "pending", ui.dom.find_by_test_id("status-badge").content

  # Simulate ActionCable / WebSocket push event
  ui.patch({
    "bookmarks" => [
      { "id" => "1", "status" => "done" }
    ]
  })

  # View re-renders immediately with updated state
  assert_equal "done", ui.dom.find_by_test_id("status-badge").content
end
```
