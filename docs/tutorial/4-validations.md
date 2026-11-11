**Tutorials**

- [Intro](0-intro.md)
- [Rendering](1-rendering.md)
- [Collections and Associations](2-collections-and-associations.md)
- [Server Actions](3-server-actions.md)
- Validations
- [Mounting and Templates](5-mounting-and-templates.md)
- [Testing](6-testing.md)
- [Configuring](7-configuring.md)
- [Changesets](8-changesets.md)
- [Real-time Patches](9-realtime-patches.md)
- [PubSub Channels](10-pubsub.md)

<br/>

# Validations

Entities have ActiveModel-style validations that work consistently across the server (CRuby) and client (in-browser MRuby).

## Defining Validations

Validations can be declared declaratively using `validates`, or imperatively using `validate`:

```ruby
entity_base do
  accessor :name
  accessor :email
  accessor :age
  accessor :tos_accepted

  # Declarative validators:
  validates :name, presence: true, length: { minimum: 2 }
  validates :email, presence: true, format: { with: /\A[^@\s]+@[^@\s]+\z/ }
  validates :age, numericality: { greater_than_or_equal_to: 18 }, allow_nil: true

  # Custom validator block:
  validate do
    if age && age < 21 && !guardian_present?
      errors.add(:age, "requires guardian if under 21")
    end
  end

  # Custom validator method:
  validate :must_accept_terms

  def must_accept_terms
    errors.add(:tos_accepted, "Must accept Terms of Service") unless tos_accepted
  end

  server_action :save
end
```

`errors.add` takes either a String message (type `:custom`) or one of the built-in type symbols
(`:blank`, `:invalid`, `:too_short`, `:too_long`, `:wrong_length`, `:not_a_number`, `:not_an_integer`,
`:greater_than`, `:greater_than_or_equal_to`, `:less_than`, `:less_than_or_equal_to`, `:equal_to`,
`:inclusion`, `:exclusion`, `:confirmation`). An unknown symbol raises `ArgumentError` so a typo is not
mistaken for `:invalid`; to use your own type, pass the message as well:
`errors.add(:name, :taken, message: "is already taken")`.

### Supported Declarative Validators

The following validators are built-in and pure-Ruby (running identically in MRuby and CRuby):

- **`presence: true`**: Checks presence via `Interfacets::Shared::Utils.present?`.
- **`format: { with: /pattern/ }`** or **`format: { without: /pattern/ }`**: Regular expression validation.
- **`length: { minimum: X, maximum: Y, is: Z, in: Range }`**: String length constraints.
- **`numericality: { only_integer: true, greater_than: X, greater_than_or_equal_to: X, less_than: X, less_than_or_equal_to: X, equal_to: X }`**: Numeric boundary checks.
- **`inclusion: { in: [...] }`** & **`exclusion: { in: [...] }`**: Value membership checks.
- **`confirmation: true`**: Validates that two attributes match (e.g. `validates :password, confirmation: true`). By default, it expects a corresponding `#{attribute}_confirmation` accessor on the entity (e.g., `password_confirmation`).
  - Options:
    - `case_sensitive: false` (default is `true`): Allows case-insensitive matching for strings.
    - `attribute: :custom_confirm`: Specifies a custom confirmation attribute name instead of the default `_confirmation` convention.
    - `message: "custom text"`: Custom error message.
  - Note: Following ActiveModel semantics, if the confirmation attribute is `nil`, the confirmation validation is skipped.
- Common options: `allow_nil: true`, `allow_blank: true`, `if: :method_or_proc`, `unless: :method_or_proc`, `message: "custom text"`.
- Not supported: `on:` (validation contexts such as `on: :create`). Declaring it raises `ArgumentError`.

---

## Validating on the Client & Error Visibility

In user interfaces, showing validation errors on a fresh form before the user has touched or edited anything creates a bad user experience. 

Interfacets addresses this with the **Visibility Lifecycle**:

```ruby
view do |form|
  render_to(:dom) do |d|
    # Evaluate validations before render
    form.validate

    d.input(
      :name,
      value: form.name,
      onChange: ->(val) { form.name = val },
      onBlur: -> { form.touch!(:name) }
    )

    # Only renders error if the field has been touched, edited, 
    # the form has been submitted, OR the error came from the server:
    if form.errors.visible_for?(:name)
      d.span(class: "error", form.errors[:name].first)
    end

    d.button(
      "save",
      onClick: -> {
        form.submitted!
        form.save if form.valid?
      }
    )
  end
end
```

### Error Visibility Rules

Calling `form.errors.visible_for?(:attribute)` returns `true` if and only if there are errors on `:attribute` AND:
1. **Server-originated errors**: Errors returned from the backend (e.g. uniqueness checks) are **always visible immediately**.
2. **Form submitted**: `form.submitted?` is `true`.
3. **Field touched**: `form.touch!(:attribute)` was triggered (e.g., via `onBlur`).
4. **Field dirty / changed**: The user modified the value (`form.changed?(:attribute)` is `true`).

You can also use `form.errors.visible_errors_for(:attribute)` to directly obtain an array of messages that satisfy the visibility check.

### Resetting Touch and Submission State

Entities provide methods to reset their touch tracking and submission status:

- **`form.untouched!`**: Clears touch tracking on the entity.
  - When called without arguments (`form.untouched!`), it clears all touched attributes, making them pristine again.
  - When called with specific attributes (`form.untouched!(:name, :email)`), only those attributes are marked as untouched.
  - Returns `self` for method chaining.
- **`form.reset_submission!`**: Resets the submission flag so that `form.submitted?` returns `false`. Returns `self` for method chaining.

These methods are particularly useful when resetting a form after canceling an edit or when discarding uncommitted changes. (Note: calling `form.revert!` on an entity automatically clears errors, resets touch tracking via `untouched!`, and resets submission state via `reset_submission!`).

---

## Validating Nested Associations

An entity's `valid?` and `validate` also cover the children of its `reference` and `collection` associations: if any loaded child is invalid, the parent is invalid and its `server_action(only_if_valid: true)` does not run. Child errors stay on the child (`person.address.errors`); they are not copied onto the parent's `errors`.

`submitted!`, `reset_submission!`, and `touch!` / `untouched!` without arguments propagate to those children, so their errors become visible when the parent is submitted or touched. Calls with specific attributes only affect the entity itself.

Use `validated:` to change this per association:

```ruby
entity_base do
  reference(:address) { validates :city, presence: true }       # validated (default)
  reference(:billing, validated: false)                          # parent ignores billing's validity
  mount(facet: NoteFacet, as: :note, type: :reference)           # mounts default to validated: false
  mount(facet: NoteFacet, as: :memo, type: :reference, validated: true)
end
```

`mount` defaults to `validated: false` because mounted facets are independent widgets that guard their own actions; an invalid widget should not block unrelated actions on the page that mounts it.

---

## Validating on the Server & Backend-Only Validations

The server will run all validations before triggering any `server_action(only_if_valid: true)`. If there are any errors, the server action will not execute.

### Handling DB Uniqueness & Model Errors

Validations that require server-side queries (like `validates_uniqueness_of`) can be added on the server entity or copied from the underlying ActiveRecord model using `merge_record_errors`:

```ruby
server_entity do
  def save
    return false unless valid?

    # Sync to record and save
    if record.save
      checkpoint!
    else
      # Automatically merges record.errors with origin: :server
      merge_record_errors(record)
      false
    end
  end
end
```

When the server action responds, `origin: :server` errors are sent over the Bus and applied to the client entity. On the frontend, `form.errors.visible_for?(:attr)` recognizes them as server errors and displays them immediately, even if the field was never blurred or touched by the user.

---

**Tutorials**

- [Intro](0-intro.md)
- [Rendering](1-rendering.md)
- [Collections and Associations](2-collections-and-associations.md)
- [Server Actions](3-server-actions.md)
- Validations
- [Mounting and Templates](5-mounting-and-templates.md)
- [Testing](6-testing.md)
- [Configuring](7-configuring.md)
- [Changesets](8-changesets.md)
- [Real-time Patches](9-realtime-patches.md)
- [PubSub Channels](10-pubsub.md)
