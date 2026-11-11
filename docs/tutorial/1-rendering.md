**Tutorials**

- [Intro](0-intro.md)
- Rendering
- [Collections and Associations](2-collections-and-associations.md)
- [Server Actions](3-server-actions.md)
- [Validations](4-validations.md)
- [Mounting and Templates](5-mounting-and-templates.md)
- [Testing](6-testing.md)
- [Configuring](7-configuring.md)
- [Changesets](8-changesets.md)
- [Real-time Patches](9-realtime-patches.md)
- [PubSub Channels](10-pubsub.md)

<br/>

# Rendering

The entity can be rendered to various "channels." Channels are stateful connections between ruby and javascript that communicate via JSON under-the-hood. Each channel provides a builder API for you to use within your facet.

# The DOM channel

This channel allows you to to render React components. It yields a builder object. Methods invoked on the builder are the names of React components.

## Rendering elements

A component that accepts children can be passed a block.

Strings can be attached to the DOM in two ways:
- by invoking `c.string("the string")`
- if the component has one child that is a string, it can be passed as the first positional parameter: `c.p("the string")`

```ruby
view do |entity|
  render_to(:dom) do |c|
    c.div do
      c.string("Here's a string in a div")
    end

    c.p("this string is in a p")
  end
end
```

### Custom React components

In order to render a custom react component, you must pass it to Interfacets' registry in your javascript configuration:

```javascript
import { MyComponent1 } from "some-awesome-library"
import { MyComponent2 } from "some-average-library"
import { MyComponent3 } from "some-excellent-library"

initBus({
  ...
  channels: {
    dom: {
      receive: reactHandler({
        bus: "default",
        registry: {
          MyComponent1,
          MyComponent2,
          CustomComponentName: MyComponent3
        },
      })
    },
    ...
  }
})
```

The above configuration will make those components available to you in ruby:

```ruby
view do |entity|
  render_to(:dom) do |c|
    c.MyComponent1 do
      c.string("Here's a string in a div")
    end

    c.MyComponent2(onChange: -> { puts "blah"})

    c.CustomComponentName(excellent: true)
  end
end
```

### Component Registry & Validation (`components.yml`)

While you can manually register components in your JavaScript configuration, Interfacets provides a "contract-first" approach using a `config/interfacets/components.yml` file. This file acts as a central source of truth for your component interfaces.

#### Defining the Contract

Each component is defined with its contract, which includes expected `props` (which can be either data props or event handlers). You can also provide metadata for JavaScript generation.

Props and events are defined in a single, consolidated `props` object.

```yaml
# config/interfacets/components.yml
TextField:
  js:
    path: "./components/inputs/TextField"
    default: true
  props:
    label:
      type: string
    value:
      type: string
    onChange:
      type: event
      is_event: true
      payload:
        type: object
        required: [value]
        properties:
          value: { type: string }
```

#### Event Validation

You can specify that a component prop is an event callback by adding `is_event: true` to its definition. You can also provide a `payload` schema to validate the data passed to the event.

```yaml
# components.yml
MyComponent:
  props:
    onAction:
      is_event: true
      payload:
        type: object
        required: [id]
        properties:
          id: { type: integer }
```

#### Declarative Event Transformations

When using JavaScript components, you often need to map complex browser events (like DOM `onChange`) to simple serializable hashes. You can do this declaratively in `components.yml` by adding a `transform` key to an event prop.

```yaml
# components.yml
MyInput:
  js: { path: "./MyInput", default: true }
  props:
    onChange:
      is_event: true
      transform:
        value: [0, "target", "value"]
```

The transformation path is an array where the first element is the argument index, and subsequent elements are property names to traverse. In the example above, it extracts `arguments[0].target.value` and maps it to the `value` key in the event payload.

#### Automated Registry Generation

Instead of manually importing every component in your `initBus` call, you can generate a `registry.js` file from your YAML manifest.

```ruby
# In a Rake task or initialization script
registry = Interfacets::ComponentRegistry.new(config_path: "config/interfacets/components.yml")
registry.write_client_registry(path: "app/javascript/interfacets/registry.js")
```

In a Rails application, you can automate this with a Rake task and ensure it runs before your JavaScript build:

```ruby
# lib/tasks/interfacets.rake
namespace :interfacets do
  desc "Synchronize component registry"
  task :sync => :environment do
    require "interfacets/component_registry"
    registry = Interfacets::ComponentRegistry.new(
      config_path: Rails.root.join("config/components.yml")
    )
    registry.write_client_registry(
      path: Rails.root.join("app/javascript/interfacets/registry.js")
    )
    puts "Interfacets registry synchronized"
  end
end

# Ensure interfacets:sync runs before javascript:build
if Rake::Task.task_defined?("javascript:build")
  Rake::Task["javascript:build"].enhance(["interfacets:sync"])
end
```

The generated file will contain the necessary ES6 imports and a mapping that can be imported directly into your JavaScript setup.

#### Schema Validation in Tests

One of the most powerful features of `components.yml` is automatic contract enforcement during tests. When you render a component in a Ruby test, Interfacets will:

1.  **Verify the component exists**:
    - For **custom components**, if it's rendered but not defined in `components.yml`, it will raise a `MissingComponentContractError`.
    - For **standard HTML/SVG components** (e.g., `div`, `button`, `svg`), this check is optional. You can use them without a contract.
2.  **Validate Props**:
    - For **custom components**, a `props` schema is mandatory. Missing schemas will raise a `ValidationError`.
    - For **standard components**, validation only occurs if a `props` schema is explicitly provided in `components.yml`.
3.  **Validate Event Payloads**:
    - Similar to props, events for custom components must have a schema, while standard components only validate if a schema is defined.

This ensures that your Ruby code always sends data that your React components expect, and vice-versa, while allowing you to use standard web primitives with zero configuration.

## Callbacks

If a prop's value is a lambda, it will be converted to a function before being passed to the react component. The arguments to the lambda are controlled by the component.

The native HTML components invoked callbacks with event objects. Interfacets overrides this behavior for a subset of components. (🚧 🚧 🚧: specify components and their behaviors)

For example:

```ruby
view do |person|
  render_to(:dom) do |c|
    c.MyCustomComponent(
      onChange: ->(new_value) { person.thing = new_value },
      onCancel: -> { puts "Canceled!" }
    )
  end
end
```

## Capturing elements

Some React components accept elements as props. In order to pass an element to a prop, you must "capture" it.

For example:

```ruby
view do |entity|
  render_to(:dom) do |c|
    c.MyLayoutComponent(
      header: c.capture { c.p("The header") },
      body: c.capture { c.p("The body") },
      footer: c.capture { c.p("The footer") },
    )
  end
end
```

In facet tests, a captured prop is read with `attribute` (or `props`) and comes back as an array of nodes. Captured content is not part of the component's children, because the simulator cannot know where the component would render it:

```ruby
layout = ui.dom.one("MyLayoutComponent")
layout.attribute("header").first.content # => "The header"
layout.all("p")                           # => [] (captured nodes are not children)
```

## The URL channel

This channel allows you to update the URL in the location bar as well as redirect the user.

This channel can be invoked both in the "view" block but also as part of a call back or "after" action.

For example:

```ruby
view do |entity|
  render_to(:url) do |c|
    c.path("/people/#{entity.uuid}")
  end

  render_to(:dom) do |c|
    c.button(
      "Back to dashboard",

      # Redirect will be a full page reload
      onClick: -> { channel(:url).redirect("/dashboard")}
    )
  end
end

client_entity do
  after(:save) do
    channel(:url).redirect("/people/list")
  end
end
```

## The URL channel & In-Place Facet Navigation

The `:url` channel handles browser location, URLs, and navigation. Beyond modifying the browser path (`c.path(...)`) or issuing full-page redirects (`c.redirect(...)`), it provides in-place facet navigation via its `render` (or `navigate`) method:

```ruby
view do |entity|
  render_to(:dom) do |c|
    c.button(
      "View person 17",
      onClick: -> {
        channel(:url).render("/people/17", query: { tab: "activity" })
        # or navigate:
        # channel(:url).navigate("/people/17", query: { tab: "activity" })
      }
    )
  end
end
```

Both `render` and its alias `navigate` accept an optional `query:` hash argument (e.g. `query: { tab: "activity", filter: "recent" }`). These parameters are automatically serialized as URL query parameters on the target URL.

### Architectural Benefits: Avoiding Worker & MRuby Re-instantiation

In standard multi-page apps or when using `channel(:url).redirect(...)`, navigating to a new URL triggers a full browser reload (`window.location.href`). In an Interfacets app, a full reload requires:
1. Re-downloading or re-parsing the JavaScript bundles.
2. Re-spawning the Web Worker.
3. Re-instantiating the MRuby/WASM virtual machine inside the worker.
4. Re-initializing the client bus and component trees.

With in-place facet navigation via `channel(:url).render(path)` (or `channel(:url).navigate(path)`):
- The browser fetches the new facet's JSON payload asynchronously.
- The existing Web Worker and running MRuby instance remain active in memory.
- The client runtime immediately swaps and renders the new facet, eliminating worker and VM startup latency.

### Browser History & Back/Forward Support

When navigating in-place:
- **`history.pushState`**: The browser URL updates automatically to match the target path without a page reload.
- **`popstate` Listener**: Clicking the browser's Back or Forward buttons is intercepted by `urlHandler` (via `setupPopstateListener`), which fetches and re-renders the previous facet in-place without reloading the page (`shouldPushState: false`).

### Automatic Link Interception

By default, `<InterfacetsProvider />` intercepts standard HTML link clicks via `setupLinkInterceptor`:

```jsx
<InterfacetsProvider interceptLinks={true}>
  <App />
</InterfacetsProvider>
```

When enabled (the default), clicks on standard `<a href="...">` links within the same origin are caught and converted into fast in-place facet navigations (`navigate(path, { bus })`), preventing full-page browser reloads.

- **Smart Filtering**: The interceptor automatically bypasses interception (allowing normal browser navigation) for:
  - Clicks with modifier keys (`Cmd`, `Ctrl`, `Shift`, `Alt`) or non-primary mouse buttons.
  - Links targeting other tabs or frames (`target="_blank"` or anything other than `_self`).
  - Anchor tags with the `download` attribute.
  - In-page anchors (`#hash`) and non-HTTP protocols (`mailto:`, `tel:`, `javascript:`).
  - Links pointing to external origins / domains.
- **Opting Out with `data-interfacets-native`**: To force a standard full-page browser reload for a specific link, add the `data-interfacets-native` attribute:
  ```ruby
  # In Ruby views:
  c.a("Log Out", href: "/logout", data_interfacets_native: true)
  ```
  ```html
  <!-- In JSX / HTML: -->
  <a href="/logout" data-interfacets-native>Log Out</a>
  ```
- **Disabling Globally or Standalone Usage**:
  - To disable link interception globally across the application, set `<InterfacetsProvider interceptLinks={false}>`.
  - In custom setups outside `<InterfacetsProvider>`, you can manually attach and clean up the interceptor using `setupLinkInterceptor`:
    ```javascript
    import { setupLinkInterceptor } from "@petekinnecom/interfacets"

    const cleanup = setupLinkInterceptor({ bus: "default", root: document })
    // Later to unbind:
    cleanup()
    ```

### Loading Indicator & Progress Bar

Navigation can take time depending on network latency. Interfacets includes a built-in top progress bar indicator:
- **Visual Progress Bar (`<NavigationProgress />`)**: Rendered automatically at the top of the viewport by `<InterfacetsProvider />`.
- **Debounced Display (~120ms)**: Fast responses that resolve within 120ms will never flash a loading bar, preventing visual flicker.
- **Trickle & Completion Animations**: If a request exceeds the debounce threshold, the progress bar smoothly trickles forward (15% -> 50% -> 80% -> 90%) and snaps to 100% on completion before fading out.
- **Opt-out & Custom Indicators**:
  - Disable the default bar: `<InterfacetsProvider showNavigationProgress={false}>`
  - Render custom spinners or loading indicators using the `useNavigationState` (or `useNavigation`) hook:
    ```jsx
    import { useNavigationState } from "@petekinnecom/interfacets"

    function MyLoadingSpinner() {
      const { isLoading, visible, progress, targetUrl } = useNavigationState()
      if (!visible) return null
      return <div className="spinner">Loading {targetUrl}... ({progress}%)</div>
    }
    ```

### In-Flight Request Cancellation & Resilience

- **Cancellation**: Rapid clicks or successive navigations automatically abort previous in-flight fetch requests via `AbortController`, preventing race conditions or out-of-order renders.
- **Automatic Fallback to Full Page Load**: If a navigation request encounters a network error, a 4xx/5xx status code, or receives a non-JSON response (e.g. an HTML error page or an external redirect), Interfacets automatically falls back to full browser navigation (`window.location.href = targetUrl`).

## Other channels

There are some other channels in there, including a way to control the Audio engine. Poke around the code to see them or contact me for help.

---

**Tutorials**

- [Intro](0-intro.md)
- Rendering
- [Collections and Associations](2-collections-and-associations.md)
- [Server Actions](3-server-actions.md)
- [Validations](4-validations.md)
- [Mounting and Templates](5-mounting-and-templates.md)
- [Testing](6-testing.md)
- [Configuring](7-configuring.md)
- [Changesets](8-changesets.md)
- [Real-time Patches](9-realtime-patches.md)
- [PubSub Channels](10-pubsub.md)
