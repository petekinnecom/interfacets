# frozen_string_literal: true

require_relative("test_helper")
require("ostruct")

module Interfacets
  class ValidationsTest < InterfacetsTest
    class TestEntity < Shared::Entity
      accessor(:name)
      accessor(:email)
      accessor(:age)
      accessor(:bio)

      validates(
        :name,
        presence: true,
        length: { minimum: 3 }
      )
      validates(:email, format: { with: /@/ })
      validates(
        :age,
        numericality: { greater_than_or_equal_to: 18 },
        allow_nil: true
      )
    end

    def setup
      super
      @store = OpenStruct.new(
        name: "Bob",
        email: "bob@example.com",
        age: 25,
        bio: "hello"
      )
      @entity = TestEntity.new(
        store: @store,
        nesting: [],
        parent: nil
      )
    end

    def test_valid__entity_has_no_errors
      assert(@entity.valid?)
      assert_empty(@entity.errors)
    end

    def test_presence__validation
      @entity.name = ""
      refute(@entity.valid?)
      assert_includes(
        @entity.errors[:name],
        "can't be blank"
      )
    end

    def test_length__validation
      @entity.name = "Al"
      refute(@entity.valid?)
      assert_includes(
        @entity.errors[:name],
        "is too short (minimum is 3)"
      )
    end

    def test_format__validation
      @entity.email = "not-an-email"
      refute(@entity.valid?)
      assert_includes(
        @entity.errors[:email],
        "is invalid"
      )
    end

    def test_numericality__validation
      @entity.age = 16
      refute(@entity.valid?)
      assert_includes(
        @entity.errors[:age],
        "must be greater than or equal to 18"
      )

      @entity.age = "not-a-number"
      refute(@entity.valid?)
      assert_includes(
        @entity.errors[:age],
        "is not a number"
      )

      @entity.age = nil
      assert(@entity.valid?)
    end

    def test_touched__and_changed_tracking
      # Fresh entity is not touched and not changed
      refute(@entity.touched?(:name))
      refute(@entity.changed?(:name))
      refute(@entity.submitted?)

      # Touch single attribute
      @entity.touch!(:name)
      assert(@entity.touched?(:name))
      refute(@entity.touched?(:email))

      # Touch all attributes
      @entity.untouched!
      refute(@entity.touched?(:name))
      @entity.touch!
      assert(@entity.touched?(:name))
      assert(@entity.touched?(:email))

      # Submissions
      @entity.submitted!
      assert(@entity.submitted?)
      @entity.reset_submission!
      refute(@entity.submitted?)
    end

    def test_errors__visible_for_rules
      # Create an entity initialized with invalid blank values (not edited yet, pristine)
      pristine_store = OpenStruct.new(
        name: "",
        email: "bob@example.com",
        age: 25
      )
      pristine_entity = TestEntity.new(
        store: pristine_store,
        nesting: [],
        parent: nil
      )
      refute(pristine_entity.valid?)
      assert_includes(
        pristine_entity.errors[:name],
        "can't be blank"
      )

      # 1. Initially (not touched, not changed from baseline, not submitted): NOT visible
      refute(
        pristine_entity.changed?(:name)
      )
      refute(
        pristine_entity.touched?(:name)
      )
      refute(pristine_entity.submitted?)
      refute(
        pristine_entity.errors.visible_for?(:name)
      )
      assert_empty(
        pristine_entity.errors.visible_errors_for(:name)
      )

      # 2. When touched (e.g. blurred): visible
      pristine_entity.touch!(:name)
      assert(
        pristine_entity.errors.visible_for?(:name)
      )
      assert_includes(
        pristine_entity.errors.visible_errors_for(:name),
        "can't be blank"
      )

      # 3. When untouched but submitted: visible
      pristine_entity.untouched!(:name)
      refute(
        pristine_entity.errors.visible_for?(:name)
      )
      pristine_entity.submitted!
      assert(
        pristine_entity.errors.visible_for?(:name)
      )

      # 4. When form not submitted, but attribute was edited/changed: visible
      fresh_store = OpenStruct.new(
        name: "ValidName",
        email: "bob@example.com",
        age: 25
      )
      fresh_entity = TestEntity.new(
        store: fresh_store,
        nesting: [],
        parent: nil
      )
      assert(fresh_entity.valid?)

      # User edits name to blank
      fresh_entity.name = ""
      fresh_entity.valid?
      assert(fresh_entity.changed?(:name))
      assert(
        fresh_entity.errors.visible_for?(:name)
      )
    end

    def test_server_errors__are_always_visible
      # Simulate a server validation error (e.g. uniqueness check from DB)
      @entity.errors.add(
        :email,
        "has already been taken",
        origin: :server
      )

      # Even if untouched, unsubmitted, and clean:
      refute(@entity.touched?(:email))
      refute(@entity.submitted?)
      refute(@entity.changed?(:email))

      # Server error MUST be visible immediately!
      assert(
        @entity.errors.visible_for?(:email)
      )
      assert_equal(
        ["has already been taken"],
        @entity.errors.visible_errors_for(:email)
      )

      # Calling validate (local validations) preserves server errors as long as value is unchanged
      @entity.valid?
      assert(
        @entity.errors.visible_for?(:email)
      )
      assert_equal(
        ["has already been taken"],
        @entity.errors[:email]
      )

      # Modifying email to a new value clears the server error so form can be submitted
      @entity.email = "brand_new@example.com"
      assert(@entity.valid?)
      refute(
        @entity.errors.visible_for?(:email)
      )
      assert_empty(@entity.errors[:email])
    end

    def test_server_errors__on_nil_attributes_cleared_when_updated
      store = OpenStruct.new(
        name: "Bob",
        email: nil,
        age: 25
      )
      entity = TestEntity.new(
        store: store,
        nesting: [],
        parent: nil
      )
      assert_nil(entity.email)

      # Add a server error for the nil attribute
      entity.errors.add(
        :email,
        "can't be blank",
        origin: :server
      )

      # Server error is visible initially
      assert(
        entity.errors.visible_for?(:email)
      )
      assert_equal(
        ["can't be blank"],
        entity.errors.visible_errors_for(:email)
      )

      # Update email to a valid email
      entity.email = "user@example.com"

      # Calling valid? clears the server error
      assert(entity.valid?)
      assert_empty(entity.errors[:email])
      refute(
        entity.errors.visible_for?(:email)
      )
    end

    def test_server_errors__on_nil_attributes_preserved_if_unchanged
      entity = TestEntity.new(
        store: OpenStruct.new(
          name: "Bob",
          email: "bob@example.com",
          bio: nil,
          age: 25
        ),
        nesting: [],
        parent: nil,
      )
      assert_nil(entity.bio)
      entity.errors.add(
        :bio,
        "must be provided",
        origin: :server
      )
      assert(
        entity.errors.visible_for?(:bio)
      )

      refute(entity.valid?)
      assert(
        entity.errors.visible_for?(:bio)
      )
      assert_equal(
        ["must be provided"],
        entity.errors[:bio]
      )
    end

    def test_server_errors__on_base_preserved
      entity = TestEntity.new(
        store: @store,
        nesting: [],
        parent: nil
      )
      refute(entity.respond_to?(:base))

      entity.errors.add(
        :base,
        "Service unavailable",
        origin: :server
      )
      assert(
        entity.errors.visible_for?(:base)
      )
      assert_equal(
        ["Service unavailable"],
        entity.errors[:base]
      )

      # Calling valid? preserves base errors
      refute(entity.valid?)
      assert(
        entity.errors.visible_for?(:base)
      )
      assert_equal(
        ["Service unavailable"],
        entity.errors[:base]
      )
    end

    def test_server_errors__cleared_when_changed_to_nil
      entity = TestEntity.new(
        store: OpenStruct.new(
          name: "Bob",
          email: "bob@example.com",
          bio: "something",
          age: 25
        ),
        nesting: [],
        parent: nil,
      )
      entity.errors.add(
        :bio,
        "is inappropriate",
        origin: :server
      )
      assert(
        entity.errors.visible_for?(:bio)
      )

      entity.bio = nil
      assert(entity.valid?)
      refute(
        entity.errors.visible_for?(:bio)
      )
      assert_empty(entity.errors[:bio])
    end

    def test_errors_add__deep_dups_value
      klass =
        Class.new(Shared::Entity) do
          accessor(:tags)
        end
      tags_array = ["ruby", "rails"]
      entity = klass.new(
        store: OpenStruct.new(tags: tags_array),
        nesting: [],
        parent: nil
      )
      err = entity.errors.add(
        :tags,
        "invalid tags",
        origin: :server
      )

      # Mutate the original tags array
      tags_array << "extra"
      refute_equal(tags_array, err.value)
      assert_equal(["ruby", "rails"], err.value)
    end

    def test_utils_presence__returns_the_value_or_nil
      assert_equal(
        "hello",
        Shared::Utils.presence("hello")
      )
      assert_equal(
        [1],
        Shared::Utils.presence([1])
      )
      assert_nil(Shared::Utils.presence(""))
      assert_nil(Shared::Utils.presence("   "))
      assert_nil(Shared::Utils.presence(nil))
      assert_nil(Shared::Utils.presence([]))
    end

    def test_utils_blank__and_presence_for_various_types
      assert(Shared::Utils.blank?(nil))
      assert(Shared::Utils.blank?(false))
      refute(Shared::Utils.blank?(true))
      refute(Shared::Utils.blank?(0))
      refute(Shared::Utils.blank?(25))
      assert(Shared::Utils.blank?(""))
      assert(Shared::Utils.blank?("   "))
      refute(Shared::Utils.blank?("hello"))
      assert(Shared::Utils.blank?([]))
      refute(Shared::Utils.blank?([1]))
      assert(Shared::Utils.blank?({}))
      refute(Shared::Utils.blank?({ a: 1 }))

      klass =
        Class.new(Shared::Entity) do
          accessor(:count)
          accessor(:active)
          validates(:count, presence: true)
          validates(:active, presence: true)
        end

      ent = klass.new(
        store: OpenStruct.new(count: 0, active: true),
        nesting: [],
        parent: nil
      )
      assert(ent.valid?)

      ent_invalid = klass.new(
        store: OpenStruct.new(count: nil, active: false),
        nesting: [],
        parent: nil,
      )
      refute(ent_invalid.valid?)
      assert_includes(
        ent_invalid.errors[:count],
        "can't be blank"
      )
      assert_includes(
        ent_invalid.errors[:active],
        "can't be blank"
      )
    end

    def test_length__is_and_range_messages
      klass =
        Class.new(Shared::Entity) do
          accessor(:code)
          accessor(:desc)
          validates(:code, length: { is: 5 })
          validates(:desc, length: { in: 3..5 })
        end

      # Wrong length message
      ent = klass.new(
        store: OpenStruct.new(code: "ABC", desc: "ABCD"),
        nesting: [],
        parent: nil
      )
      refute(ent.valid?)
      assert_equal(
        ["is the wrong length (should be 5 characters)"],
        ent.errors[:code]
      )

      # Range too short message
      ent_short = klass.new(
        store: OpenStruct.new(code: "12345", desc: "A"),
        nesting: [],
        parent: nil,
      )
      refute(ent_short.valid?)
      assert_equal(
        ["is too short (minimum is 3)"],
        ent_short.errors[:desc]
      )

      # Range too long message
      ent_long = klass.new(
        store: OpenStruct.new(
          code: "12345",
          desc: "WAY_TOO_LONG"
        ),
        nesting: [],
        parent: nil,
      )
      refute(ent_long.valid?)
      assert_equal(
        ["is too long (maximum is 5)"],
        ent_long.errors[:desc]
      )
    end

    def test_errors_to_h__omits_empty_keys
      assert(@entity.valid?)
      # Querying valid attributes must not inject empty keys into to_h
      _ = @entity.errors[:name]
      _ = @entity.errors.visible_for?(:email)
      assert_equal({}, @entity.errors.to_h)
    end

    def test_touch__without_arguments_touches_associations
      parent_klass =
        Class.new(Shared::Entity) do
          accessor(:name)
          association(:profile, type: :reference)
        end

      store = OpenStruct.new(
        name: "Alice",
        profile: OpenStruct.new(title: "Dr")
      )
      ent = parent_klass.new(
        store: store,
        nesting: [],
        parent: nil
      )

      refute(ent.touched?(:name))
      refute(ent.touched?(:profile))

      ent.touch!
      assert(ent.touched?(:name))
      assert(ent.touched?(:profile))
    end

    def test_conditional_validations__if_option
      klass =
        Class.new(Shared::Entity) do
          accessor(:age)
          accessor(:parent_consent)
          validates(
            :parent_consent,
            presence: true,
            if: :minor?
          )

          def minor?
            age.to_i < 18
          end
        end

      store = OpenStruct.new(age: 15, parent_consent: nil)
      ent = klass.new(
        store: store,
        nesting: [],
        parent: nil
      )
      refute(ent.valid?)
      assert_includes(
        ent.errors[:parent_consent],
        "can't be blank"
      )

      store.age = 20
      assert(ent.valid?)
    end

    def test_conditional_validations__with_arity_one_proc
      klass =
        Class.new(Shared::Entity) do
          accessor(:role)
          accessor(:badge)
          validates(
            :badge,
            presence: true,
            if: ->(record) { record.role == "admin" }
          )
        end

      user = klass.new(
        store: OpenStruct.new(role: "user", badge: nil),
        nesting: [],
        parent: nil
      )
      assert(user.valid?)

      admin = klass.new(
        store: OpenStruct.new(role: "admin", badge: nil),
        nesting: [],
        parent: nil
      )
      refute(admin.valid?)
      assert_includes(
        admin.errors[:badge],
        "can't be blank"
      )
    end

    def test_custom_validate__block_and_method
      klass =
        Class.new(Shared::Entity) do
          accessor(:title)
          validate(:custom_check)
          validate do
            errors.add(
              :title,
              "cannot contain exclamation"
            ) if title&.include?("!")
          end

          def custom_check
            errors.add(
              :title,
              "must start with Capital"
            ) if title && !title.match?(/\A[A-Z]/)
          end
        end

      store = OpenStruct.new(title: "lower!")
      ent = klass.new(
        store: store,
        nesting: [],
        parent: nil
      )
      refute(ent.valid?)
      assert_includes(
        ent.errors[:title],
        "must start with Capital"
      )
      assert_includes(
        ent.errors[:title],
        "cannot contain exclamation"
      )
    end

    def test_custom_validate__block_with_record_parameter
      klass =
        Class.new(Shared::Entity) do
          accessor(:title)
          validate do |record|
            record.errors.add(
              :title,
              "cannot contain exclamation"
            ) if record.title&.include?("!")
          end
        end

      store = OpenStruct.new(title: "hello!")
      ent = klass.new(
        store: store,
        nesting: [],
        parent: nil
      )
      refute(ent.valid?)
      assert_includes(
        ent.errors[:title],
        "cannot contain exclamation"
      )

      store.title = "hello"
      assert(ent.valid?)
    end

    def test_validate__multiple_methods_with_options
      klass =
        Class.new(Shared::Entity) do
          accessor(:step)
          accessor(:title)
          accessor(:summary)

          validate(
            :check_title,
            :check_summary,
            if: :check_step?
          )

          def check_step?
            step == 2
          end

          def check_title
            errors.add(:title, "too short") if title.to_s.length < 3
          end

          def check_summary
            errors.add(:summary, "too short") if summary.to_s.length < 5
          end
        end

      store = OpenStruct.new(
        step: 1,
        title: "a",
        summary: "b"
      )
      ent = klass.new(
        store: store,
        nesting: [],
        parent: nil
      )
      assert(ent.valid?)

      store.step = 2
      refute(ent.valid?)
      assert_includes(
        ent.errors[:title],
        "too short"
      )
      assert_includes(
        ent.errors[:summary],
        "too short"
      )

      store.title = "Good"
      refute(ent.valid?)
      assert_empty(ent.errors[:title])
      assert_includes(
        ent.errors[:summary],
        "too short"
      )

      store.summary = "Good summary"
      assert(ent.valid?)
    end

    def test_confirmation__validation
      klass =
        Class.new(Shared::Entity) do
          accessor(:password)
          accessor(:password_confirmation)
          validates(:password, confirmation: true)
        end

      # When password_confirmation is nil, no error
      store = OpenStruct.new(
        password: "secret",
        password_confirmation: nil
      )
      ent = klass.new(
        store: store,
        nesting: [],
        parent: nil
      )
      assert(ent.valid?)
      assert_empty(ent.errors[:password])

      # When password_confirmation does not match, error is added
      store.password_confirmation = "wrong"
      refute(ent.valid?)
      assert_includes(
        ent.errors[:password],
        "doesn't match Password confirmation"
      )

      # Case sensitive by default: mismatch if cases differ
      store.password_confirmation = "Secret"
      refute(ent.valid?)
      assert_includes(
        ent.errors[:password],
        "doesn't match Password confirmation"
      )

      # When password_confirmation matches, entity is valid
      store.password_confirmation = "secret"
      assert(ent.valid?)
      assert_empty(ent.errors[:password])
    end

    def test_confirmation__custom_message
      klass =
        Class.new(Shared::Entity) do
          accessor(:password)
          accessor(:password_confirmation)
          validates(
            :password,
            confirmation: { message: "passwords must match" }
          )
        end

      store = OpenStruct.new(
        password: "secret",
        password_confirmation: "wrong"
      )
      ent = klass.new(
        store: store,
        nesting: [],
        parent: nil
      )
      refute(ent.valid?)
      assert_includes(
        ent.errors[:password],
        "passwords must match"
      )

      # Also test top-level message option
      klass_with_message =
        Class.new(Shared::Entity) do
          accessor(:password)
          accessor(:password_confirmation)
          validates(
            :password,
            confirmation: true,
            message: "must match confirmation"
          )
        end

      ent_with_message = klass_with_message.new(
        store: OpenStruct.new(
          password: "secret",
          password_confirmation: "wrong"
        ),
        nesting: [],
        parent: nil,
      )
      refute(ent_with_message.valid?)
      assert_includes(
        ent_with_message.errors[:password],
        "must match confirmation"
      )
    end

    def test_confirmation__case_sensitive_option
      klass =
        Class.new(Shared::Entity) do
          accessor(:password)
          accessor(:password_confirmation)
          validates(
            :password,
            confirmation: { case_sensitive: false }
          )
        end

      store = OpenStruct.new(
        password: "Secret",
        password_confirmation: "secret"
      )
      ent = klass.new(
        store: store,
        nesting: [],
        parent: nil
      )
      assert(ent.valid?)
      assert_empty(ent.errors[:password])

      store.password_confirmation = "different"
      refute(ent.valid?)
      assert_includes(
        ent.errors[:password],
        "doesn't match Password confirmation"
      )
    end

    def test_confirmation__custom_attribute
      klass =
        Class.new(Shared::Entity) do
          accessor(:password)
          accessor(:custom_confirm)
          validates(
            :password,
            confirmation: { attribute: :custom_confirm }
          )
        end

      store = OpenStruct.new(
        password: "secret",
        custom_confirm: "wrong"
      )
      ent = klass.new(
        store: store,
        nesting: [],
        parent: nil
      )
      refute(ent.valid?)
      assert_includes(
        ent.errors[:password],
        "doesn't match Custom confirm"
      )

      store.custom_confirm = "secret"
      assert(ent.valid?)
      assert_empty(ent.errors[:password])
    end

    def test_confirmation__ignored_when_entity_does_not_respond
      klass =
        Class.new(Shared::Entity) do
          accessor(:password)
          validates(:password, confirmation: true)
        end

      store = OpenStruct.new(password: "secret")
      ent = klass.new(
        store: store,
        nesting: [],
        parent: nil
      )
      assert(ent.valid?)
    end

    def test_full_messages__omits_base_prefix_for_base_errors
      entity = TestEntity.new(
        store: @store,
        nesting: [],
        parent: nil
      )
      entity.errors.add(:base, "Invalid credentials")
      entity.errors.add(:name, "can't be blank")

      full_msgs = entity.errors.full_messages
      assert_includes(
        full_msgs,
        "Invalid credentials"
      )
      refute_includes(
        full_msgs,
        "Base Invalid credentials"
      )
      assert_includes(
        full_msgs,
        "Name can't be blank"
      )
    end

    def test_full_messages_for__base_and_attributes
      entity = TestEntity.new(
        store: @store,
        nesting: [],
        parent: nil
      )
      entity.errors.add(:base, "Invalid credentials")
      entity.errors.add(:name, "can't be blank")
      entity.errors.add(:name, "is too short")

      assert_equal(
        ["Invalid credentials"],
        entity.errors.full_messages_for(:base)
      )
      assert_equal(
        ["Invalid credentials"],
        entity.errors.full_messages_for("base")
      )
      assert_equal(
        ["Name can't be blank", "Name is too short"],
        entity.errors.full_messages_for(:name),
      )
      assert_equal(
        ["Name can't be blank", "Name is too short"],
        entity.errors.full_messages_for("name"),
      )
      assert_equal(
        [],
        entity.errors.full_messages_for(:email)
      )
    end

    def test_full_message__formats_base_and_attributes
      entity = TestEntity.new(
        store: @store,
        nesting: [],
        parent: nil
      )
      assert_equal(
        "msg",
        entity.errors.full_message(:base, "msg")
      )
      assert_equal(
        "msg",
        entity.errors.full_message("base", "msg")
      )
      assert_equal(
        "Name msg",
        entity.errors.full_message(:name, "msg")
      )
      assert_equal(
        "Name msg",
        entity.errors.full_message("name", "msg")
      )
    end

    def test_errors__include_key_and_any_with_attribute
      entity = TestEntity.new(
        store: @store,
        nesting: [],
        parent: nil
      )
      refute(entity.errors.include?(:name))
      refute(entity.errors.include?("name"))
      refute(entity.errors.key?(:name))
      refute(entity.errors.key?("name"))
      refute(entity.errors.has_key?(:name))
      refute(entity.errors.has_key?("name"))
      # rubocop:enable Style/PreferredHashMethods
      refute(entity.errors.any?(:name))
      refute(entity.errors.any?("name"))
      refute(entity.errors.any?)

      entity.errors.add(:name, "can't be blank")

      assert(entity.errors.include?(:name))
      assert(entity.errors.include?("name"))
      assert(entity.errors.key?(:name))
      assert(entity.errors.key?("name"))
      # rubocop:disable Style/PreferredHashMethods
      assert(entity.errors.has_key?(:name))
      assert(entity.errors.has_key?("name"))
      # rubocop:enable Style/PreferredHashMethods
      assert(entity.errors.any?(:name))
      assert(entity.errors.any?("name"))
      assert(entity.errors.any?)

      refute(entity.errors.include?(:email))
      refute(
        entity.errors.include?("email")
      )
      refute(entity.errors.key?(:email))
      refute(entity.errors.key?("email"))
      # rubocop:disable Style/PreferredHashMethods
      refute(entity.errors.has_key?(:email))
      refute(
        entity.errors.has_key?("email")
      )
      # rubocop:enable Style/PreferredHashMethods
      refute(entity.errors.any?(:email))
      refute(entity.errors.any?("email"))
    end

    def test_inclusion__validation
      klass =
        Class.new(Shared::Entity) do
          accessor(:role)
          accessor(:rating)
          accessor(:plan)

          validates(
            :role,
            inclusion: { in: ["admin", "user", "guest"] }
          )
          validates(
            :rating,
            inclusion: { in: 1..5 }
          )
          validates(
            :plan,
            inclusion: { in: ["basic", "pro"], message: "is not a supported plan" }
          )
        end

      store = OpenStruct.new(
        role: "user",
        rating: 3,
        plan: "pro"
      )
      ent = klass.new(
        store: store,
        nesting: [],
        parent: nil
      )
      assert(ent.valid?)
      assert_empty(ent.errors)

      # Array of values
      store.role = "superuser"
      refute(ent.valid?)
      assert_includes(
        ent.errors[:role],
        "is not included in the list"
      )

      # Range of values
      store.role = "admin"
      store.rating = 0
      refute(ent.valid?)
      assert_includes(
        ent.errors[:rating],
        "is not included in the list"
      )

      store.rating = 6
      refute(ent.valid?)
      assert_includes(
        ent.errors[:rating],
        "is not included in the list"
      )

      # Custom message
      store.rating = 5
      store.plan = "enterprise"
      refute(ent.valid?)
      assert_includes(
        ent.errors[:plan],
        "is not a supported plan"
      )
    end

    def test_exclusion__validation
      klass =
        Class.new(Shared::Entity) do
          accessor(:username)
          accessor(:subdomain)

          validates(
            :username,
            exclusion: { in: ["admin", "root", "system"] }
          )
          validates(
            :subdomain,
            exclusion: { in: ["api", "mail", "test"], message: "is taken" }
          )
        end

      store = OpenStruct.new(
        username: "john",
        subdomain: "blog"
      )
      ent = klass.new(
        store: store,
        nesting: [],
        parent: nil
      )
      assert(ent.valid?)
      assert_empty(ent.errors)

      # Reserved values
      store.username = "root"
      refute(ent.valid?)
      assert_includes(
        ent.errors[:username],
        "is reserved"
      )

      # Custom message
      store.username = "alice"
      store.subdomain = "api"
      refute(ent.valid?)
      assert_includes(
        ent.errors[:subdomain],
        "is taken"
      )
    end

    def test_allow_blank__on_format_length_and_numericality
      klass =
        Class.new(Shared::Entity) do
          accessor(:code)
          accessor(:description)
          accessor(:count)

          validates(
            :code,
            format: { with: /\A[A-Z]+\z/ },
            allow_blank: true
          )
          validates(
            :description,
            length: { minimum: 10 },
            allow_blank: true
          )
          validates(
            :count,
            numericality: { greater_than: 0 },
            allow_blank: true
          )
        end

      # Empty strings should pass
      store = OpenStruct.new(
        code: "",
        description: "",
        count: ""
      )
      ent = klass.new(
        store: store,
        nesting: [],
        parent: nil
      )
      assert(ent.valid?)
      assert_empty(ent.errors[:code])
      assert_empty(ent.errors[:description])
      assert_empty(ent.errors[:count])

      # Whitespace strings should pass
      store.code = "   "
      store.description = " \t\n "
      store.count = "  "
      assert(ent.valid?)
      assert_empty(ent.errors[:code])
      assert_empty(ent.errors[:description])
      assert_empty(ent.errors[:count])

      # Nil should also pass (blank)
      store.code = nil
      store.description = nil
      store.count = nil
      assert(ent.valid?)
      assert_empty(ent.errors[:code])
      assert_empty(ent.errors[:description])
      assert_empty(ent.errors[:count])

      # Invalid non-blank values must fail
      store.code = "123"
      store.description = "short"
      store.count = -5
      refute(ent.valid?)
      assert_includes(
        ent.errors[:code],
        "is invalid"
      )
      assert_includes(
        ent.errors[:description],
        "is too short (minimum is 10)"
      )
      assert_includes(
        ent.errors[:count],
        "must be greater than 0"
      )

      # Valid non-blank values must pass
      store.code = "ABC"
      store.description = "long enough description"
      store.count = 5
      assert(ent.valid?)
      assert_empty(ent.errors)
    end

    def test_view_evaluator__automatically_validates_entity
      store = OpenStruct.new(name: "")
      entity = TestEntity.new(
        store: store,
        nesting: [],
        parent: nil
      )

      assert_empty(entity.errors[:name])

      evaluator = Shared::View::Evaluator.new(
        entity: entity,
        channels: {},
        block: proc {},
      )
      evaluator.call

      refute_empty(entity.errors[:name])
      assert_includes(
        entity.errors[:name],
        "can't be blank"
      )
    end

    def test_errors_add__deduplicates_identical_messages
      entity = TestEntity.new(
        store: @store,
        nesting: [],
        parent: nil
      )
      entity.errors.add(:name, "can't be blank")
      entity.errors.add(:name, "can't be blank")

      assert_equal(
        ["can't be blank"],
        entity.errors[:name]
      )
    end

    def test_revert__all_resets_changeset_errors_touched_and_submission
      entity = TestEntity.new(
        store: @store,
        nesting: [],
        parent: nil
      )
      assert(entity.valid?)
      assert_empty(entity.errors)

      entity.touch!(:name)
      entity.touch!(:email)
      entity.submitted!
      entity.name = ""
      entity.email = "invalid-email"
      refute(entity.valid?)

      assert(entity.changed?(:name))
      assert(entity.changed?(:email))
      assert(entity.touched?(:name))
      assert(entity.touched?(:email))
      assert(entity.submitted?)
      assert(
        entity.errors.visible_for?(:name)
      )
      assert(
        entity.errors.visible_for?(:email)
      )
      refute_empty(entity.errors[:name])
      refute_empty(entity.errors[:email])

      res = entity.revert!
      assert_same(entity, res)

      assert_equal("Bob", entity.name)
      assert_equal(
        "bob@example.com",
        entity.email
      )
      refute(entity.changed?(:name))
      refute(entity.changed?(:email))
      refute(entity.changed?)
      refute(entity.touched?(:name))
      refute(entity.touched?(:email))
      refute(entity.submitted?)
      assert_empty(entity.errors)
      assert_empty(entity.errors[:name])
      assert_empty(entity.errors[:email])
      refute(
        entity.errors.visible_for?(:name)
      )
      refute(
        entity.errors.visible_for?(:email)
      )
    end

    def test_revert__single_attribute_resets_only_specified_attribute
      entity = TestEntity.new(
        store: @store,
        nesting: [],
        parent: nil
      )
      entity.name = ""
      entity.email = "invalid-email"
      entity.touch!(:name)
      entity.touch!(:email)
      entity.submitted!
      refute(entity.valid?)

      assert(
        entity.errors.visible_for?(:name)
      )
      assert(
        entity.errors.visible_for?(:email)
      )

      # Revert single attribute with symbol
      res = entity.revert!(:name)
      assert_same(entity, res)

      assert_equal("Bob", entity.name)
      refute(entity.changed?(:name))
      refute(entity.touched?(:name))
      assert_empty(entity.errors[:name])
      # Even though submitted is true, name has no errors
      refute(
        entity.errors.visible_for?(:name)
      )

      # Email state is preserved
      assert_equal("invalid-email", entity.email)
      assert(entity.changed?(:email))
      assert(entity.touched?(:email))
      refute_empty(entity.errors[:email])
      assert(
        entity.errors.visible_for?(:email)
      )
      assert(entity.submitted?)

      # Revert remaining attribute with string
      entity.revert!("email")
      assert_equal(
        "bob@example.com",
        entity.email
      )
      refute(entity.changed?(:email))
      refute(entity.touched?(:email))
      assert_empty(entity.errors[:email])
      refute(
        entity.errors.visible_for?(:email)
      )
    end

    def test_revert__all_on_pristine_invalid_entity_clears_touched_and_visibility
      pristine_store = OpenStruct.new(
        name: "",
        email: "bob@example.com",
        age: 25
      )
      entity = TestEntity.new(
        store: pristine_store,
        nesting: [],
        parent: nil
      )
      refute(entity.valid?)
      refute(
        entity.errors.visible_for?(:name)
      )

      entity.touch!(:name)
      assert(
        entity.errors.visible_for?(:name)
      )

      entity.revert!
      refute(entity.touched?(:name))
      assert_empty(entity.errors)
      refute(
        entity.errors.visible_for?(:name)
      )
    end

    def test_merge_record_errors__direct_object
      err_class = Struct.new(:attribute, :message)

      # 1. ActiveModel::Error-style objects responding to attribute and message
      record_with_am_errors = Struct.new(:errors).new(
        [
          err_class.new(:name, "is already taken"),
          err_class.new(
            :email,
            "is not registered",
          ),
        ],
      )
      @entity.merge_record_errors(record_with_am_errors)
      assert_includes(
        @entity.errors[:name],
        "is already taken"
      )
      assert_includes(
        @entity.errors[:email],
        "is not registered"
      )
      assert(
        @entity.errors.visible_for?(:name)
      )
      assert(
        @entity.errors.visible_for?(:email)
      )
      assert(

        @entity
          .errors
          .for(:name)
          .first
          .server?

      )

      # 2. Hash of errors
      @entity.errors.clear
      record_with_hash_errors = Struct.new(:errors).new(
        {
          name: ["must be unique"],
          email: ["is invalid format", "is blocked"],
        },
      )
      @entity.merge_record_errors(record_with_hash_errors)
      assert_includes(
        @entity.errors[:name],
        "must be unique"
      )
      assert_includes(
        @entity.errors[:email],
        "is invalid format"
      )
      assert_includes(
        @entity.errors[:email],
        "is blocked"
      )

      # 3. Array of pairs
      @entity.errors.clear
      record_with_pairs = Struct.new(:errors).new(
        [
          [:name, "cannot be changed"],
          [:bio, "is too long"],
        ],
      )
      @entity.merge_record_errors(record_with_pairs)
      assert_includes(
        @entity.errors[:name],
        "cannot be changed"
      )
      assert_includes(
        @entity.errors[:bio],
        "is too long"
      )
    end

    def test_merge_record_errors__unwraps_model_on_wrapper_object
      # Wrapper that does not respond to :errors
      model = Struct.new(:errors).new(
        { name: ["taken from unwrapped model"] }
      )
      wrapper_without_errors = Struct.new(:model).new(model)
      @entity.errors.clear
      @entity.merge_record_errors(wrapper_without_errors)
      assert_includes(
        @entity.errors[:name],
        "taken from unwrapped model"
      )

      # Wrapper that responds to :errors, but wrapper.errors is empty while model.errors is not
      empty_errors_wrapper_class =
        Struct.new(:model) do
          def errors
            []
          end
        end
      second_model = Struct.new(:errors).new(
        { email: ["taken from model when wrapper errors empty"] },
      )
      wrapper_with_empty_errors = empty_errors_wrapper_class.new(second_model)
      @entity.errors.clear
      @entity.merge_record_errors(wrapper_with_empty_errors)
      assert_includes(
        @entity.errors[:email],
        "taken from model when wrapper errors empty"
      )
    end

    def test_merge_record_errors__no_arguments_defaults_to_record
      record_error_entity = Class.new(Shared::Entity) do
        accessor(:name)
        accessor(:email)
      end

      # Inside an entity where self.record has .model
      model = Struct.new(:errors).new(
        { name: ["record.model error via default rec"] }
      )
      wrapper = OpenStruct.new(
        name: "Bob",
        email: "bob@example.com",
        model: model
      )
      entity_with_wrapper = record_error_entity.new(
        store: wrapper,
        nesting: [],
        parent: nil
      )
      entity_with_wrapper.merge_record_errors
      assert_includes(
        entity_with_wrapper.errors[:name],
        "record.model error via default rec"
      )

      # Inside an entity where self.record directly has .errors
      direct_model = OpenStruct.new(
        name: "Bob",
        email: "bob@example.com",
        errors: { email: ["direct record error via default rec"] },
      )
      entity_with_direct = record_error_entity.new(
        store: direct_model,
        nesting: [],
        parent: nil
      )
      entity_with_direct.merge_record_errors
      assert_includes(
        entity_with_direct.errors[:email],
        "direct record error via default rec"
      )
    end

    def test_merge_record_errors__nil_and_missing_errors_graceful
      # Entity with empty accessors and nil store
      empty_entity_class = Class.new(Shared::Entity)
      nil_entity = empty_entity_class.new(
        store: nil,
        nesting: [],
        parent: nil
      )
      nil_entity.merge_record_errors
      assert_empty(nil_entity.errors)

      # Explicit nil
      @entity.errors.clear
      @entity.merge_record_errors(nil)
      assert_empty(@entity.errors)

      # Object without model or errors
      @entity.merge_record_errors(Object.new)
      assert_empty(@entity.errors)

      # Wrapper with nil model
      @entity.merge_record_errors(Struct.new(:model).new(nil))
      assert_empty(@entity.errors)

      # Wrapper with model lacking errors
      @entity.merge_record_errors(
        Struct.new(:model).new(Object.new)
      )
      assert_empty(@entity.errors)
    end
  end
end
