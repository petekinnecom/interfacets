**Tutorials**

- [Intro](0-intro.md)
- [Rendering](1-rendering.md)
- [Collections and Associations](2-collections-and-associations.md)
- [Server Actions](3-server-actions.md)
- [Validations](4-validations.md)
- Mounting and Templates
- [Testing](6-testing.md)
- [Configuring](7-configuring.md)
- [Changesets](8-changesets.md)
- [Real-time Patches](9-realtime-patches.md)
- [PubSub Channels](10-pubsub.md)

<br/>

## Mounting (Facet Composition)

> Facets that are rendered or visited directly must be named modules (assigned to a constant): the client looks them up by constant name. Visiting an anonymous `Module.new` facet raises `ArgumentError`. Facets created by `mount ... do` blocks are only mounted as children, so they are fine.

Facets are most powerful when they are composed. This allows you to build complex, stateful UIs from smaller, reusable parts.

### The Scenario: From Page to Component

Imagine we have a `Facets::Person::ShowPage`. It’s a routable facet that renders a user's profile, including the site navigation, a sidebar, and the profile details.

```ruby
module Facets::Person::ShowPage
  include Interfacets::Shared::Facet
  include Interfacets::Shared::BasicRoutable

  view do |page|
    render_to(:dom) do |c|
      c.div(class: "app-layout") do
        c.nav("Home | Search | Logout") # Site Chrome
        c.div(class: "profile-details") do
          c.h1(page.name)
          c.div(page.bio)
        end
      end
    end
  end
end
```

Now, we want to add a `Facets::Person::ListPage`. We want to show a grid of these same person profiles.

#### The Issue: View Duplication

If we just copy the rendering logic into the list, we’ve duplicated code. But more importantly, we can't just `mount` the `ShowPage` inside our list, because the `ShowPage` includes the "App Layout" (navigation, etc.). We don't want 20 navigation bars inside our grid!

### The Solution: Extraction

To solve this, we extract the core profile UI into a reusable component: `Facets::Person`.

```ruby
module Facets::Person
  include Interfacets::Shared::Facet

  view do |person|
    render_to(:dom) do |c|
      c.div(class: "person-card") do
        c.h1(person.name)
        c.div(person.bio)
      end
    end
  end
end
```

Now, our `ListPage` can mount this as a **collection**:

```ruby
module Facets::Person::ListPage
  include Interfacets::Shared::Facet
  include Interfacets::Shared::BasicRoutable

  mount(facet: Facets::Person, as: :persons, type: :collection)

  view do |list|
    render_to(:dom) do |c|
      c.div(class: "grid") do
        list.persons.each { |p| render(p) }
      end
    end
  end
end
```

And our `ShowPage` can mount it as a **reference**:

```ruby
module Facets::Person::ShowPage
  include Interfacets::Shared::Facet
  include Interfacets::Shared::BasicRoutable

  mount(facet: Facets::Person, as: :person, type: :reference)

  view do |page|
    render_to(:dom) do |c|
      c.div(class: "app-layout") do
        c.nav("...")
        render(page.person) # Reuse the card UI!
      end
    end
  end
end
```

### Stateful Layouts

As your app grows, even the "App Layout" (navigation, sidebar) usually needs to be its own stateful facet. For example, the sidebar might need to show the `current_user`'s notifications or avatar.

Instead of duplicating the layout logic in every "Page" facet, we can use **Nested Mounting**.

#### Final Example: Nested Mounts

First, we define our stateful `AppLayout`. Notice that it doesn't know what its `content` is; it just knows it has some.

```ruby
module Facets::AppLayout
  include Interfacets::Shared::Facet

  # We don't mount anything here yet!
  # The Page facet will "inject" the content via a block.

  view do |layout|
    render_to(:dom) do |c|
      c.div(class: "app-frame") do
        c.nav("...") # Stateful chrome here
        c.main do
          # This renders whatever was mounted as 'content'
          render(layout.content)
        end
      end
    end
  end
end
```

Now, the `ShowPage` mounts this layout and **dynamically injects** the `Person` facet into the layout's "content" slot using a block.

```ruby
module Facets::Person::ShowPage
  include Interfacets::Shared::Facet
  include Interfacets::Shared::BasicRoutable

  # 1. Mount the Layout, and inject the Person component into it!
  mount(facet: Facets::AppLayout, as: :layout, type: :reference) do
    mount(facet: Facets::Person, as: :content, type: :reference)
  end

  view do |page|
    render_to(:dom) { |c| render(page.layout) }
  end

  server_entity do
    find do |id, query:|
      person = Person.find(id)

      # 2. Pass the data through the nesting using a hash
      build(self, layout: { content: person })
    end
  end
end
```

#### Alternative: Array-based Nested Mounting

If you prefer a simpler declaration syntax, or if you don't need a complex layout inject block, you can specify `as:` as an array of associations. This will automatically nest the mounted facet under those associations.

```ruby
module Facets::Person::ShowPage
  include Interfacets::Shared::Facet
  include Interfacets::Shared::BasicRoutable

  # Mounts the Person facet under the `:grandchild` association of the `:child` association.
  mount(facet: Facets::Person, as: [:child, :grandchild], type: :reference)

  # Note: Intermediate associations (like :child) are created without an explicit type (untyped).
  # You must specify their types later in the entity_base definition:
  entity_base do
    association(:child, type: :reference)
  end

  view do |page|
    render_to(:dom) do |c|
      c.div(class: "app-frame") do
        # Access the nested association directly
        render(page.child.grandchild)
      end
    end
  end

  server_entity do
    find do |id, query:|
      person = Person.find(id)
      # Build the nested structures in the data payload
      build(self, id: nil, child: Child.new(person))
    end
  end
end
```

### Polymorphic Mounts

Sometimes a single mount point (like a collection of `widgets` or a `content_block` reference) needs to support multiple different Facet types. You can achieve this by passing a Hash to `mount` that maps data types to Facet modules. 

Interfacets reads one key from each item to determine which Facet to instantiate: `type` by default, or whatever you pass as `polymorphic_key`. No other key (such as `_type`) is checked, and the type is never inferred from the item's Ruby class name.

```ruby
module Facets::TextWidget
  include Interfacets::Shared::Facet

  entity_base do
    accessor(:_type) # every sub-facet must declare the polymorphic key
    accessor(:content)
  end
end

module Facets::ImageWidget
  include Interfacets::Shared::Facet

  entity_base do
    accessor(:_type)
    accessor(:url)
  end
end

module Facets::Page
  include Interfacets::Shared::Facet

  mount(
    facet: { text: Facets::TextWidget, image: Facets::ImageWidget },
    as: :widgets,
    type: :collection,
    polymorphic_key: :_type
  )
    
  server_entity do
    find do
      build(self, widgets: [
        { _type: 'text', content: 'Hello World' },
        { _type: 'image', url: 'http://example.com/img.png' }
      ])
    end
  end

  view do |page|
    render_to(:dom) do |c|
      # When iterating, 'w' will automatically be a TextWidget or an ImageWidget
      # depending on its `_type` property.
      page.widgets.each { |w| render(w) }
    end
  end
end
```

Every sub-facet in the map must declare the polymorphic key as an accessor (`accessor(:_type)` above); the server only sends declared accessors, and without the key the client cannot choose a facet. A sub-facet that omits it raises an `ArgumentError` naming the type, e.g. `Polymorphic type "text" of association 'widgets' must declare accessor(:_type) (the polymorphic_key), or the client cannot pick its facet`.

If an item's type is present but has no entry in the facet map (for example `video` above), Interfacets raises an `ArgumentError` naming the type and the known types: `Unknown polymorphic type "video" for association 'widgets' (known types: text, image)`. An item with no type at all falls back to the association's base entity.

### Handling Stale or Missing Objects (`on_missing:`)

When a client submits updates or actions that target nested or mounted collections, an item in the client state may reference a record ID that has been deleted or no longer exists on the server (e.g. deleted concurrently by another user).

By default, Interfacets enforces strict consistency: if a collection item sent by the client cannot be found in the server's collection, it raises:
```ruby
Interfacets::Shared::Entities::Bus::StaleObjectError
```

The check runs before any item of that collection is merged, so a failed save leaves the collection's records unchanged. Other associations of the same entity (siblings, or children of the items) may already have been merged when the error is raised; wrap the action in a transaction if you need all-or-nothing across the whole tree.

You can customize this behavior when mounting using the `on_missing:` option:

```ruby
module Facets::ProjectPage
  include Interfacets::Shared::Facet

  # Drop missing/stale items silently:
  mount(facet: Facets::Task, as: :tasks, type: :collection, on_missing: :drop)
end
```

The supported policies for `on_missing:` are:

- **`:raise`** (default): Raises `Interfacets::Shared::Entities::Bus::StaleObjectError`.
- **`:drop`**, **`:ignore`**, **`:omit`**, **`:prune`**: Silently ignores/drops the missing item from the collection, allowing the rest of the operation to proceed cleanly.
- **`Proc` / callable**: Accepts `->(id, val, collection, entity) { ... }`:
  - If the block returns a record (for example a restored or newly created model, or the result of `entity.association(collection.name).build(...)`), Interfacets wraps it, merges the incoming attributes into it and keeps it in the collection. You never construct entities yourself.
  - If the block returns `:drop` or `nil`, the item is omitted from the collection.
  - If the block raises an exception, the error propagates as expected.

## Templates (Stateless UI Patterns)

While Mounting is perfect for stateful components, sometimes you just need to reuse a UI pattern (like a Card, Modal, or Layout) that doesn't need its own independent state or backend integration. Interfacets provides two ways to do this: **Template Classes** and **Facets as Templates**.

### 1. Template Classes

A Template Class is a class that inherits from `Interfacets::Client::Template`. It defines its structure using `slot` and implements a `call` method.

```ruby
class CardTemplate < Interfacets::Client::Template
  slot :header
  slot :footer

  def call(c, slots:, title:)
    c.div(class: "card") do
      if slots.has?(:header)
        c.div(class: "card-header") do
          # You can pass arguments to slots!
          slots.render(:header, title)
        end
      end

      c.div(class: "card-body") do
        # The 'main' slot is available by default for
        # content not wrapped in a specific slot block.
        slots.render(:main)
      end

      if slots.has?(:footer)
        c.div(class: "card-footer") do
          slots.render(:footer)
        end
      end
    end
  end
end
```

#### Rendering Undeclared Slots

`slots.render(:name)` raises an `ArgumentError` (`Unknown slot :sidbar (declared slots: header, footer)`) when `:name` was never declared, so a typo in the template is caught. `:main` is always allowed. A declared slot that the caller did not fill is a silent no-op, so optional slots need no guard (use `slots.has?(:name)` when you need to render something else instead). `has?` never raises.

#### Reserved Slot Names

When declaring slots on a Template with `slot :name`, slot names must not conflict with internal template methods. The following method names are reserved:

```ruby
[:render, :capture, :slots, :evaluator, :call]
```

Attempting to declare a slot with any of these names (such as `slot :render` or `slot :slots`) raises an `ArgumentError` (e.g. `"Slot name :render is reserved"`). Note that `:main` represents the primary content slot; it can be explicitly declared (`slot :main`) or used implicitly for any content passed to the template outside an explicit slot block.

### 2. Facets as Templates

Sometimes, a stateful facet itself needs to behave like a template—accepting custom content from its parent while still managing its own state. You can achieve this by declaring `slots` in your `render_to` call.

When a facet is rendered with arguments or a block (e.g., `render(person, title: "...") { ... }`), its `view` block receives three arguments: the builder `c`, `args:`, and `slots:`.

```ruby
module Facets::Person
  include Interfacets::Shared::Facet

  view do |person|
    # Declare supported slots via the :slots argument
    render_to(:dom, slots: [:header, :footer]) do |c, args:, slots:|
      c.div(class: "person-card") do
        if slots.has?(:header)
          c.div(class: "header") do
            # Access passed arguments via args[:]
            slots.render(:header, args[:title] || person.name)
          end
        end

        # Render the default 'main' content
        slots.render(:main)

        slots.render(:footer) if slots.has?(:footer)
      end
    end
  end
end
```

### Using Templates and Facet Templates

You use both Template Classes and Facet Templates within a `view` block by calling `render` with the target and any required arguments/blocks.

```ruby
view do |page|
  render_to(:dom) do |c|
    # Rendering a Template Class
    render(CardTemplate, title: "Static Card") do
      c.p("I am just a stateless card.")
    end

    # Rendering a Facet as a Template
    render(page.person, title: "Custom Title") do |s|
      s.header do |title|
        c.h1(title)
      end

      c.p("This content goes into the :main slot of the Person facet!")

      s.footer do
        c.button("Click Me")
      end
    end
  end
end
```

## Choosing: Mounting vs. Templates

| Feature | Mounting | Templates |
| :--- | :--- | :--- |
| **State** | **Stateful**: Has its own entity and lifecycle. | **Stateless**: Purely for rendering logic. |
| **Backend** | Full integration: Can have `server_entity` and `server_action`. | No backend: Defined entirely on the client. |
| **Overhead** | Higher: Manages state syncing and component mounting. | Minimal: Executes as part of the parent's render loop. |
| **Best For** | Reusable business components (Profile, Post, Comment). | UI Patterns (Cards, Modals, Layouts, Buttons). |

As a rule of thumb: **Mount** when the child needs to talk to the server or manage its own data. **Template** when you just want to wrap some HTML in a reusable structure.

---

**Tutorials**

- [Intro](0-intro.md)
- [Rendering](1-rendering.md)
- [Collections and Associations](2-collections-and-associations.md)
- [Server Actions](3-server-actions.md)
- [Validations](4-validations.md)
- Mounting and Templates
- [Testing](6-testing.md)
- [Configuring](7-configuring.md)
- [Changesets](8-changesets.md)
- [Real-time Patches](9-realtime-patches.md)
- [PubSub Channels](10-pubsub.md)
