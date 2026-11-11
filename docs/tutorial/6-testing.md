**Tutorials**

- [Intro](0-intro.md)
- [Rendering](1-rendering.md)
- [Collections and Associations](2-collections-and-associations.md)
- [Server Actions](3-server-actions.md)
- [Validations](4-validations.md)
- [Mounting and Templates](5-mounting-and-templates.md)
- Testing
- [Configuring](7-configuring.md)
- [Changesets](8-changesets.md)
- [Real-time Patches](9-realtime-patches.md)
- [PubSub Channels](10-pubsub.md)

<br/>

# Testing

Your backend is ruby and now your frontend is ruby. You can test them together! <sub>...mostly</sub>

The browser (javascript) and your frontend facet code (ruby) communicate by passing JSON events back and forth. Your frontend facet code communicates with your backend facet code by passing JSON events back and forth over the network.

For testing, Interfacets allows you to start your frontend and backend in the same ruby process. It provides a small "browser" helper that allows you to simulate user actions. This allows you to test the behavior of your client code as well as simulate network requests to confirm the integration between server and client.

The tests end up looking a lot like browser tests (eg, using Capybara). The key difference is that the simulated "browser" is not actually rendering your React frontend, instead it just holds the JSON events sent to it. In summary, these tests do not confirm that your facet will render correctly nor will they confirm that your javascript is all wired up correctly. On the other hand, they're simpler to write, faster to execute, and don't involve the latency/timing issues of a Capybara test.

In summary, put them somewhere in your testing pyramid, near the top I guess?

## The setup

> 🚧 🚧 🚧: Unfortunately, the setup is a bit verbose and requires you to duplicate some configuration.

```ruby
# all communications flow through a server bus

server_bus = Interfacets::Server::Bus.new(
  root_url: "http://test.host",
  asset_paths: []
)

# unfortunately, we currently must rebuild your router
# so that it routes through your test bus :(
router = Interfacets::Server::BasicRouter.new(
  bus: server_bus,
  paths: {
    "/ui/users" => Facets::Users::Show
  }
)

# Here we make the browser. This is too verbose
# but hey, it will get better someday, I promise.
ui = Interfacets::Test::UiSimulator.new(
  bus: server_bus,
  router: router,
  type: :inline
)
```

## A simple test

Here we'll create a user, change the name, and save it.

It's all ruby running locally, so you can debug using your normal methods.

```ruby
user = User.create!(name: "user-name")
browser.visit("/ui/users/#{user.id}")

assert_equal "hello user-name!", browser.dom.one("p").content

# Change the name
name_input = browser.dom.one("input")
name_input.trigger("onChange", "Updated Name")
assert_equal "hello Updated Name!", browser.dom.one("p").content

# Click the save button
browser.dom.one("Button").trigger("onClick")

# confirm persisted on the server
assert_equal "Updated Name", user.reload.name
```

## Testing Timers

Timer callbacks can be tested by manually triggering them instead of waiting for the actual timeout to occur.

First, register a timer callback in your client entity:

```ruby
client_entity do
  def setup_auto_save
    channel(:timer).callback(in_ms: 5 * 1000.0) do
      self.save
    end
  end
end
```

In your view, trigger the timer setup:

```ruby
view do |user|
  render_to(:dom) do |c|
    c.button("Enable auto-save", onClick: -> { user.setup_auto_save })
  end
end
```

Then in your test, you can manually trigger the timer:

```ruby
user = User.create!(name: "user-name")
browser.visit("/ui/users/#{user.id}")

# Click button to register the timer
browser.dom.one("button", content: "Enable auto-save").trigger("onClick")

# Verify a timer was registered
assert_equal 1, browser.timers.registrations.size
assert_equal 5000.0, browser.timers.first.ms

# Manually trigger the timer (instead of waiting 5 seconds)
browser.timers.first.notify

# Verify the callback executed
assert_equal true, user.reload.auto_saved
```

You can access all registered timers through `browser.timers.registrations` and trigger them individually with `.notify`. This allows you to test timer-based behavior without actually waiting for timeouts, keeping your tests fast and deterministic.

## Running tests through MRuby/WASM

MRuby is not exactly the same as CRuby (aka, MRI). Your tests will give you more confidence if the client code is interpreted by MRuby running in WASM, as it will occur on the client.

You can change your facet tests to instead run the client-side code in a separate MRuby in WASM process. To do so, simply change your browser's `type`:

```ruby
ui = Interfacets::Test::UiSimulator.new(
  bus: server_bus,
  router: router,
  type: :mruby_wasm,
)
```

Making this change makes your tests higher-fidelity, as they more closely resemble the true environment. The downside is that debugging becomes tricky as you can only use `puts` debugging for your client code.

I suggest writing and debugging your tests using the `:inline` strategy. Once they're stable, run your tests with both runners for super-bonus gloriousness.

### Errors raised in client code

In the browser, client code runs in the mruby/WASM worker, and an exception raised there is not propagated anywhere. The worker rescues it and writes the exception class, the message and the backtrace to the browser console (`console.error`), one entry per line. That event renders nothing and no error appears in the UI. State changed before the raise is kept, and later events keep working. Use the browser's dev tools to find these errors.

Under the `:inline` runner the exception raises normally in your test, which is another reason to debug with it first.

## Component Contract Validation

Interfacets allows you to define component contracts using JSON-schema in a central `config/interfacets/components.yml` file. These contracts are automatically enforced in your Ruby tests.

### Features

- **Component Prop Validation**: Automatically fails tests if incorrect property types are sent to React components.
- **Event Trigger Validation**: Fails tests if an event is triggered with data that doesn't match the expected schema.
- **Strict Enforcement**: All components rendered in tests must have a corresponding entry in the registry.
- **Shared Definitions**: Supports `$ref` and shared schemas for complex definitions.

### Setup

1. Add `json_schemer` to your `Gemfile`:
   ```ruby
   gem "json_schemer"
   ```

2. Create `config/interfacets/components.yml` and define your schemas:
   ```yaml
   definitions:
     style:
       type: object
       properties:
         color: { type: string }

   TextField:
     props:
       label: { type: string }
       style: { $ref: "#/definitions/style" }
       onChange:
         is_event: true
         payload:
           type: object
           required: [value]
           properties:
             value: { type: string }
   ```

   `props` is a flat map of prop name to JSON schema. Events are props marked `is_event: true`, with the
   schema of the event data under `payload:`. Every event a component can trigger must be declared this way.
   Props cannot be marked required: a contract only checks the type of the props that are passed. (`required`
   works inside an event's `payload:`, as above.)

   Event payload objects are strict: a payload with a key the schema does not declare under `properties`
   raises `ValidationError`, so a bare `payload: {type: object}` accepts only `{}`. To allow extra keys, set
   `additionalProperties: true` on the payload schema. The strict default applies only to the top-level payload
   object; nested object schemas follow the normal JSON Schema default and accept extra keys.

### Usage in Tests

Validation is active for a browser session when you pass the `contract_path` to the initializer.

```ruby
browser = Interfacets::Test::UiSimulator.new(
  bus: server_bus,
  router: router,
  type: :inline,
  contract_path: "config/interfacets/components.yml"
)

# Raises Interfacets::ValidationError if a prop has the wrong type (label must be a string)
browser.dom.one("TextField", label: 123)

# Raises Interfacets::ValidationError if payload is invalid
browser.dom.one("TextField").trigger("onChange", { wrong: "payload" })
```

### Error Handling

- `Interfacets::ValidationError`: Raised when data does not match the schema.
- `Interfacets::MissingComponentContractError`: Raised when a component is encountered that is not in the registry.

---

## Simulating Real-Time Patches: `patch`

You can simulate server-pushed updates (WebSockets, ActionCable, or background jobs) using `ui.patch`:

```ruby
# Push an attribute patch into the running facet
ui.patch({ "status" => "completed" })

# Push a collection patch
ui.patch({
  "bookmarks" => [
    { "id" => "1", "status" => "done" }
  ]
})

# The view re-renders automatically
assert_equal "done", ui.dom.all("div").first.content
```

Target a nested entity with `nesting:` (`ui.patch({ "status" => "done" }, nesting: ["root", ["items", "2"]])`).

See [Real-time Patches](9-realtime-patches.md) for full details on patch merge semantics and draft preservation.

---

**Tutorials**

- [Intro](0-intro.md)
- [Rendering](1-rendering.md)
- [Collections and Associations](2-collections-and-associations.md)
- [Server Actions](3-server-actions.md)
- [Validations](4-validations.md)
- [Mounting and Templates](5-mounting-and-templates.md)
- Testing
- [Configuring](7-configuring.md)
- [Changesets](8-changesets.md)
- [Real-time Patches](9-realtime-patches.md)
- [PubSub Channels](10-pubsub.md)
