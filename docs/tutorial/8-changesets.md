**Tutorials**

- [Intro](0-intro.md)
- [Rendering](1-rendering.md)
- [Collections and Associations](2-collections-and-associations.md)
- [Server Actions](3-server-actions.md)
- [Validations](4-validations.md)
- [Mounting and Templates](5-mounting-and-templates.md)
- [Testing](6-testing.md)
- [Configuring](7-configuring.md)
- Changesets
- [Real-time Patches](9-realtime-patches.md)
- [PubSub Channels](10-pubsub.md)

<br/>

# Changesets & Dirty Tracking

When building interactive applications, users expect smart, responsive feedback in forms and dashboards:
- A "Save" button that stays disabled until something is actually modified.
- An "Unsaved Changes" badge or warning banner.
- An "Undo" or "Revert" button to quickly discard accidental edits on a single field or an entire form.
- Visual diffs showing what was changed before committing.

In typical single-page apps or React setups, dirty tracking requires tangled local state, form library ceremonies, or manual bookkeeping. In Interfacets, dirty tracking is built straight into the entity layer via **Changesets**.

---

## How It Works

Dirty tracking in Interfacets is fully automatic:
1. **Hydration**: When an entity is loaded on the client from the server, the framework automatically snapshots the initial state as the "last-known server value."
2. **Mutations**: As the user edits inputs or manipulates collections, the entity tracks the delta between the current client state and that baseline.
3. **Server Action Completion**: When a `server_action` completes (e.g. after calling `save`), the incoming response establishes a new baseline before your client-side `after(:action)` blocks run. `entity.changed?` flips back to `false` automatically.

You don't need any special macros or configuration in `entity_base`—dirty tracking works out of the box for all accessors, references, and collections.

---

## Entity Dirty Tracking: `changed?`

The quickest way to check if an entity or specific attribute has changed is with `changed?`:

```ruby
# Check if any attribute or association on the entity has changed
entity.changed? # => true / false

# Check a specific attribute
entity.changed?(:first_name) # => true / false
entity.changed?(:email)      # => true / false
```

### Realistic Example: Enabling the Save Button

You can use `entity.changed?` directly in your view builder to conditionally disable the save button and display an unsaved changes indicator:

```ruby
view do |user|
  render_to(:dom) do |c|
    c.div(class: "form-header") do
      c.h2("Edit Profile")
      if user.changed?
        c.span("● Unsaved changes", class: "badge-warning")
      end
    end

    c.input(
      value: user.name,
      onChange: ->(val) { user.name = val }
    )

    c.button(
      "Save Changes",
      disabled: !user.changed?,
      onClick: -> { user.save }
    )
  end
end
```

---

## The Changeset Object

For deeper inspection or restoring previous state, every entity provides a `changeset` object:

```ruby
cs = user.changeset
```

### Checking for Changes

```ruby
# True if any tracked attributes have changed
cs.any?

# True if no tracked attributes have changed
cs.empty?

# Check a specific attribute
cs.changed?(:name)
```

### Inspecting Original Values

You can inspect the baseline value from the server using `original` (or its alias `server_value`):

```ruby
user.name = "Alice"
user.changeset.original(:name)      # => "Bob"
user.changeset.server_value(:name)  # => "Bob"
```

This is handy for displaying tooltips or diff hints like:
```ruby
if user.changed?(:email)
  c.small("Previously: #{user.changeset.original(:email)}", class: "text-muted")
end
```

For a collection or reference, `original` returns the baseline **objects**, not copies of their old values. Only the membership and order of a collection are baselined, so after editing an item, `original(:phones)` still contains that same (edited) item. To see what an item used to look like, ask the item's own changeset:

```ruby
phone.changeset.original(:number)   # => the number as loaded from the server
user.changeset.original(:phones)    # => the same item objects as before; use added/removed/modified to see what changed
```

### Accessing Attributes and Diffs

- `changeset.attributes`: Returns the set or list of changed attribute names.
- `changeset.diff`: Returns a hash mapping changed attributes to their `[original_value, current_value]` pair.

```ruby
user.first_name = "Jane"
user.email = "jane@example.com"

user.changeset.attributes
# => [:first_name, :email]

user.changeset.diff
# => {
#      first_name: ["Janet", "Jane"],
#      email: ["janet@example.com", "jane@example.com"]
#    }
```

### Reverting Changes: `user.revert!` vs `user.changeset.revert!`

Users make mistakes, and Interfacets makes it trivial to undo them. You can revert changes at either the changeset level or the entity level:

#### `user.changeset.revert!` (Data Only)

Reverts attribute values back to their baseline without modifying validation errors or form metadata:

```ruby
# Revert a single attribute back to its server baseline
user.changeset.revert!(:first_name)
user.first_name # => "Janet"
user.changed?(:first_name) # => false

# Revert all attributes on the entity back to their server baseline
user.changeset.revert!
user.changed? # => false
```

#### `user.revert!` (Full Pristine Reset)

When implementing a form-level "Cancel" or "Reset" button, you usually want to restore data *and* clear any validation or submission artifacts. Calling `user.revert!` restores attributes to baseline and additionally:
1. **Clears validation errors**: Calls `errors.clear` (or removes errors for that specific attribute if given an argument, e.g. `user.revert!(:first_name)`).
2. **Resets touch tracking**: Calls `untouched!` (or `untouched!(name)`), returning fields to an untouched, pristine state.
3. **Resets submission state**: Calls `reset_submission!`, setting `submitted?` back to `false`.

```ruby
# Revert a single field, clearing its errors and touch tracking:
user.revert!(:first_name)

# Complete form reset:
user.revert!
user.changed?    # => false
user.submitted?  # => false
user.errors      # => empty
```

---

## References (Singular Associations)

Singular associations declared with `reference` support dirty tracking both on the relationship itself and within the nested child entity:

```ruby
entity_base do
  accessor :name
  reference :address do
    accessor :city
    accessor :zip
  end
end
```

### Tracking Reference Changes

- `user.changed?(:address)`: Returns `true` if the reference itself changed (e.g. address was set to `nil` or reassigned to a different record) or if attributes inside the address entity were modified.
- `user.address.changed?`: Returns `true` if attributes *inside* the address entity were modified.
- `user.address.changed?(:city)`: Checks whether `city` specifically was modified.
- `user.changed?`: Returns `true` if *either* the parent attributes or any associated references are dirty.

### Reverting References

You can revert nested child entities independently or revert everything from the parent:

```ruby
# Revert just the address
user.address.changeset.revert!

# Or revert a specific field on the address
user.address.changeset.revert!(:city)
```

---

## Collection Dirty Tracking

Collections created with `collection` track added, removed, and modified items individually.

```ruby
entity_base do
  collection :phone_numbers do
    accessor :kind
    accessor :number
  end
end
```

### Checking Collection Changes

```ruby
# Has the phone numbers collection changed at all?
user.changed?(:phone_numbers)
user.phone_numbers.changed?
```

### The Collection Changeset

Collections provide their own `changeset` with granular arrays for inspection:

```ruby
cs = user.phone_numbers.changeset

# Array of newly built items that do not yet exist on the server
cs.added

# Array of existing items removed/deleted on the client
cs.removed

# Array of existing items whose attributes have been modified
cs.modified

# Boolean indicating whether the sequence of item ids differs from the baseline
cs.order_changed?

# Query helpers (true if anything was added, removed, modified or reordered)
cs.any?
cs.empty?
```

- **`order_changed?`**: Returns `true` if the sequence of item ids differs from the baseline sequence from the server. Adding or removing an item also changes the sequence, so it counts: with a baseline of `A B C`, both `A C B` (reordered) and `A B D C` (D inserted) report `true`, and so does removing `B`. Use `added`, `removed` and `modified` to tell those cases apart. This is the predicate to check when you need to persist item positions.
- **`any?` (and alias `changed?`)**: Evaluates to `true` if `order_changed?` is true or if any elements have been added, removed, or modified.

### Reverting Collections

Calling `revert!` on a collection changeset restores the entire collection to its server baseline:
- Any added items are discarded.
- Any removed items are restored.
- Any modified items are reverted back to their original attributes.

```ruby
user.phone_numbers.changeset.revert!
user.phone_numbers.changed? # => false
```

---

## Complete Real-World Example

Here is a full facet demonstrating dirty tracking in action: a user editor with a profile, an address reference, and a list of phone numbers. Notice how clean the view logic is when driving UI states like badge indicators, disabled buttons, and undo actions.

```ruby
class UserProfileFacet
  include Interfacets::Shared::Facet
  include Interfacets::Shared::BasicRoutable

  view do |user|
    render_to(:dom) do |c|
      c.div(class: "profile-editor") do
        # --- Header with status badge & reset all ---
        c.div(class: "editor-header") do
          c.h1("User Profile: #{user.changeset.original(:name)}")

          if user.changed?
            c.span("Unsaved Changes", class: "badge badge-warning")
            c.button("Discard All", onClick: -> { user.changeset.revert! })
          end
        end

        # --- Name input with single-field revert ---
        c.div(class: "form-group") do
          c.label("Name")
          c.input(
            value: user.name,
            onChange: ->(val) { user.name = val }
          )
          if user.changed?(:name)
            c.small("Original: #{user.changeset.original(:name)}")
            c.button("Undo", onClick: -> { user.changeset.revert!(:name) })
          end
        end

        # --- Nested Reference: Address ---
        if user.address
          c.fieldset do
            c.legend("Address")
            c.input(
              value: user.address.city,
              onChange: ->(val) { user.address.city = val }
            )
            if user.address.changed?(:city)
              c.button("Undo City", onClick: -> { user.address.changeset.revert!(:city) })
            end
          end
        end

        # --- Collection: Phone Numbers ---
        c.fieldset do
          c.legend do
            c.span("Phone Numbers")
            if user.phone_numbers.changed?
              cs = user.phone_numbers.changeset
              c.span(" (+#{cs.added.size} / -#{cs.removed.size} / ~#{cs.modified.size})")
              c.button("Reset Phones", onClick: -> { user.phone_numbers.changeset.revert! })
            end
          end

          user.phone_numbers.each do |phone|
            c.div(class: "phone-row") do
              c.input(
                value: phone.number,
                onChange: ->(val) { phone.number = val }
              )
              c.button("Remove", onClick: -> { user.phone_numbers.delete(phone) })
            end
          end

          c.button(
            "Add Phone",
            onClick: -> { user.association(:phone_numbers).build }
          )
        end

        # --- Footer Save Button ---
        c.div(class: "editor-footer") do
          c.button(
            "Save",
            class: "btn-primary",
            disabled: !user.changed?,
            onClick: -> { user.save }
          )
        end
      end
    end
  end

  entity_base do
    accessor :name
    server_action :save

    reference :address do
      accessor :city
    end

    collection :phone_numbers do
      accessor :number
    end
  end

  server_entity do
    find { |id, **| build(self, User.find(id)) }

    def save
      record.name = name
      record.address.city = address.city if address
      record.save!
    end
  end
end
```

---

## Server Action Lifecycle

When `user.save` is called:
1. The client sends the serialized entity to the server.
2. The server processes and saves the changes.
3. The server returns the updated entity payload.
4. Interfacets updates the client entity attributes **and resets the baseline server snapshot**.
5. Client-side `after(:save)` blocks execute.
6. When the view re-renders, `user.changed?` is now `false`, disabling the Save button and hiding the unsaved changes badge.

No manual resetting or bookkeeping required.

---

## Real-Time Patch Protection: `protect_during_patch`

When external updates arrive via ActionCable or WebSockets (see [Real-time Patches](9-realtime-patches.md)), you can protect dirty fields from being clobbered using `protect_during_patch`:

```ruby
entity_base do
  accessor :title
  accessor :url

  protect_during_patch :title, :url
end
```

When a patch arrives, attributes that have unsaved changes (`entity.changeset.changed?(attr) == true`) reject the server assignment, while clean attributes accept the new values.

---

**Tutorials**

- [Intro](0-intro.md)
- [Rendering](1-rendering.md)
- [Collections and Associations](2-collections-and-associations.md)
- [Server Actions](3-server-actions.md)
- [Validations](4-validations.md)
- [Mounting and Templates](5-mounting-and-templates.md)
- [Testing](6-testing.md)
- [Configuring](7-configuring.md)
- Changesets
- [Real-time Patches](9-realtime-patches.md)
- [PubSub Channels](10-pubsub.md)
