**Tutorials**

- [Intro](0-intro.md)
- [Rendering](1-rendering.md)
- [Collections and Associations](2-collections-and-associations.md)
- Server Actions
- [Validations](4-validations.md)
- [Mounting and Templates](5-mounting-and-templates.md)
- [Testing](6-testing.md)
- [Configuring](7-configuring.md)
- [Changesets](8-changesets.md)
- [Real-time Patches](9-realtime-patches.md)
- [PubSub Channels](10-pubsub.md)

<br/>

# Server Actions

Server actions are methods available to the client that send an API request to your server. The data flows like so:

- client: action invoked
- client: serializes entity
- client: sends API request
- server: receives API request
- server: maps URL to facet
- server: loads entity
- server: applies incoming attributes to entity
- server: invokes designated method
- server: serializes entity
- server: responds with an event for the same action, carrying `in_reply_to: <request event id>`
- client: applies incoming attributes to entity
- client: runs the `after(:name)` blocks

The nice thing about Interfacets is that it handles this all for you. Your entity definition includes all the getters and setters necessary to make this happen.

## "After" actions

Declare `after(:name) { ... }` in `client_entity` to run code when the client receives the API response to the server action `name`. They are optional. The block runs on the entity that handles the reply (so `self` is the entity), several blocks for the same action run in the order they are declared, and `after(:name)` raises an `ArgumentError` if `name` is not a declared server action, so a typo cannot go unnoticed. The reply is the same action again with an `in_reply_to` attribute naming the request it answers, and the presence of `in_reply_to` is what runs the blocks (the action itself is not run again). The client remembers the requests it has sent (and the page's own hydrate), and a reply is only processed if it answers one of them: it is consumed by the first reply, so a reply to an unknown or already-answered request, or to an entity that no longer exists (a cancelled draft, a dropped collection item), is ignored and runs no blocks. Server pushes such as `patch` are not replies and are unaffected. The initial page load works the same way: the browser's GET is the request and the reply is a `hydrate` event, so `after(:hydrate) { ... }` runs once when the entity first arrives. A method named `after_<name>` is not called. You might use them to track when a request is outstanding and put up a spinner or disable input buttons. For example:

```ruby
view do |entity|
  render_to(:dom) do |c|
    c.Spinner if entity.saving

    c.button(
      disabled: entity.saving,
      onClick: -> {
        entity.saving = true
        entity.save
      }
    )
  end
end

client_entity do
  attr_accessor :saving

  after(:save) do
    self.saving = false
  end
end

entity_base do
  server_action(:save)
end
```
## Returning data from an action

Server actions cannot "return" any data beyond the entity itself. This means that any data you want to communicate to the frontend must be an attribute of the entity.

Let's suppose when a record (eg, a `Person` record) is saved, we'd like to report the total number of records of that type (eg, `Person.count`). Importantly, we must compute this value on the server. In that case, we must make it an attribute. We might need some more attributes to support the view in deciding when to show that information or not.

In the following example, we only show the `Person.count` message after a save:

```ruby
view do |entity|
  render_to(:dom) do |c|
    c.p(person_count_message) if person_count_message

    c.button(onClick: -> { person.save })
  end
end

client_entity do
  accessor(:show_person_count)

  def person_count_message
    if show_person_count
      "There are #{person_count} Person records"
    end
  end

  after(:save) do
    self.show_person_count = true
  end
end

entity_base do
  accessor(:person_count, accepted_by: :client)
  server_action(:save)
end

server_entity do
  def person_count
    Person.count
  end

  def save
    logger.info("Save invoked")
  end
end
```

### Who applies an attribute: `accepted_by`

`accessor(:person_count, accepted_by: :client)` means the client is the one that accepts (applies) incoming values for `person_count`. The server ignores any value the client sends for it, so a client cannot overwrite server-computed data. Use `accepted_by: :server` for the reverse (client-owned data the server applies, but the client never overwrites from a reply). The default applies the value on both sides.

## Checking the HTTP Response Code

You can't, but also you probably shouldn't need to. Interfacets is in the business of passing back and forth ruby objects that represent the state of the interaction. Instead of using an HTTP status code to determine aspects of your view, use an attribute. (Under the hood, interfacets will try use appropriate HTTP methods and response codes, cause, you know, it is our duty as netizens.)

For example, if you want to indicate that a "save" action was unsuccessful due to a validation failure, you could set a flash message from the server:

```ruby
view do |entity|
  render_to(:dom) do |c|
    c.p(entity.flash_message) if entity.flash_message
    c.button(onClick: -> { entity.save })
  end
end

entity_base do
  accessor(:flash_message, accepted_by: :client)
  server_action(:save)
end

server_entity do
  def flash_message
    @flash_message
  end

  def save
    if record.valid?
      record.save
      @flash_message = "Saved!"
    else
      @flash_message = "Not saved: invalid"
    end
  end
end
```

## Overriding action methods on the client

The client entity class inherits from the entity base class. When you declare `server_action(:save)` in `entity_base`, Interfacets generates an action dispatch method on the base class.

To wrap or intercept an action on the client (for instance, to set a local loading flag or perform tracking before dispatching), define a method with the same name in `client_entity` and call `super`:

```ruby
client_entity do
  accessor(:saving)

  def save
    self.saving = true
    super
  end

  after(:save) do
    self.saving = false
  end
end

entity_base do
  server_action(:save)
end
```

Calling `super` delegates directly to the generated server action dispatch mechanism. The view can read `saving` to show a spinner or disable the button until the `after(:save)` block resets it.

> [!NOTE]
> Keep client-only state in `accessor`s declared in `client_entity`, not in instance variables. The client entity object is rebuilt from its store for every server reply, so instance variables are lost, while accessor values live in the store and survive. Only accessors declared in `entity_base` are sent over the wire; accessors declared in `client_entity` stay on the client.

## Action Invalidation (`invalidates: :parent`, `invalidates: :root`)

When an action is dispatched on a nested entity, it may change state that affects its parent or the root entity (such as altering collection members, recomputing totals, or updating top-level status). To ensure the response serialized back to the client reflects these changes, server actions can declare invalidation targets:

```ruby
entity_base do
  collection(:items) do
    accessor(:name)
    # Invalidate parent collection container
    server_action(:delete_item, invalidates: :parent)
    # Invalidate top-level page state
    server_action(:recalculate_all, invalidates: :root)
    # Invalidate both parent and root
    server_action(:reset_item, invalidates: [:parent, :root])
  end
end
```

> `on_invalidate` was previously named `refresh`. It was renamed so it cannot collide with the opt-in `refresh` *action* provided by [`Interfacets::Shared::Refreshable`](9-realtime-patches.md#refreshing-from-the-server-interfacetssharedrefreshable). A server entity that still defines a `refresh` method is no longer treated as an invalidation hook.

## Action options

`server_action(name, only_if_valid: true, invalidates: nil, stateless: false, reply: {})` declares the request action `name` and its reply (an event of the same action carrying `in_reply_to`). Lower-level `action(name, accepted_by:, only_if_valid:, invalidates:, patch:, stateless:)` takes the same flags:

- `patch: true`: the event is an *overlay* of server state onto a live entity, not a replacement. It is merged without checkpointing (local edits stay dirty), applies to the entity at the event's nesting, keeps unsaved drafts in collections, tolerates unknown collection ids, and uses `merge(attr, :patch)` / `protect_during_patch` rules. See [Real-time Patches](9-realtime-patches.md).
- `stateless: true`: the serialized request carries only the root's identity, not its attributes, so the server does not overwrite its own state with the client's.
- `reply: { ... }`: options for the reply to the request, e.g. `reply: { patch: true }` merges the reply as a patch. To key a merge rule to the reply use `merge(attr, :name, reply: true)`; `merge(attr, :reply)` applies to every reply.

### Refreshing State on Invalidation

When an action declares `invalidates: :parent` or `invalidates: :root`:
1. Interfacets invokes `invalidate!` on the target entity (`parent` or `root`).
2. If the target entity defines an `on_invalidate` method, that method is executed. You can define `on_invalidate` in `server_entity` to re-query database records or update internal collections before response serialization:
   ```ruby
   server_entity do
     def on_invalidate
       @items = record.items.active.to_a
     end
   end
   ```
3. If no `on_invalidate` method is defined but `store.respond_to?(:reload)`, Interfacets calls `store.reload` and resets cached association handlers automatically.

---

**Tutorials**

- [Intro](0-intro.md)
- [Rendering](1-rendering.md)
- [Collections and Associations](2-collections-and-associations.md)
- Server Actions
- [Validations](4-validations.md)
- [Mounting and Templates](5-mounting-and-templates.md)
- [Testing](6-testing.md)
- [Configuring](7-configuring.md)
- [Changesets](8-changesets.md)
- [Real-time Patches](9-realtime-patches.md)
- [PubSub Channels](10-pubsub.md)

## Reserved names

An accessor, association (`reference`, `collection`, `mount`) or action cannot be named after a method the framework calls on every entity, because it would replace that method and break the entity. Declaring one raises an `ArgumentError` that lists the reserved names: `store`, `parent`, `changeset`, `changed?`, `checkpoint!`, `revert!`, `record`, `entity_role`, `root`, `invalidate!`, `uid`, `entity_nesting`, `entity_at`, `association`, `errors`, `touched?`, `touch!`, `untouched!`, `submitted?`, `submitted!`, `reset_submission!`, `errors_if_changed`, `valid?`, `validate`, `validated_children`, `merge_record_errors`. Use a more specific name instead (for example `user_role`). A plain `role` is fine: the framework's own role method is `entity_role`.
