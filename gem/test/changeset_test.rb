# frozen_string_literal: true

require_relative("test_helper")
require("fixtures/changeset_ui_facets")

module Interfacets
  class ChangesetTest < InterfacetsTest
    MANIFEST_BLOCK = (
      ->(*) {
        entity_role(:manifest)

        accessor(:first_name)
        accessor(:last_name)
        accessor(:email)

        action(:after_load)
        action(:save, accepted_by: :server)
        action(
          :after_save,
          accepted_by: :client
        )

        reference(:address) do
          accessor(:city)
          accessor(:zip)
        end

        collection(:phone_numbers) do
          accessor(:id)
          accessor(:kind)
          accessor(:number)
        end
      }
    )

    CLIENT_BLOCK = (
      ->(*) {
        entity_role(:client)

        reference(
          :address,
          builder: -> { ServerAddress.new }
        )
        collection(
          :phone_numbers,
          builder: -> { ServerPhone.new }
        )

        def after_load; end
        def after_save; end
      }
    )

    SERVER_BLOCK = (
      ->(*) {
        entity_role(:server)

        reference(
          :address,
          builder: -> { ServerAddress.new }
        )
        collection(
          :phone_numbers,
          builder: -> { ServerPhone.new }
        )
      }
    )

    class ServerPerson
      attr_accessor(
        :first_name,
        :last_name,
        :email,
        :address,
        :phone_numbers
      )
      def initialize(
        first_name: "John",
        last_name: "Doe",
        email: "john@example.com",
        address: nil,
        phone_numbers: []
      )
        @first_name = first_name
        @last_name = last_name
        @email = email
        @address = address
        @phone_numbers = phone_numbers
      end
    end

    class ServerAddress
      attr_accessor(:city, :zip)
      def initialize(city: "Boston", zip: "02101")
        @city = city
        @zip = zip
      end
    end

    class ServerPhone
      attr_accessor(:id, :kind, :number)
      def initialize(id: nil, kind: "home", number: "123-4567")
        @id = id
        @kind = kind
        @number = number
      end
    end

    class ClientStore
      attr_accessor(
        :first_name,
        :last_name,
        :email,
        :address,
        :phone_numbers
      )
      def initialize
        @phone_numbers = []
      end
    end

    def setup
      super
      @manifest = Class.new(
        Shared::Entity,
        &MANIFEST_BLOCK
      )
      @client_class = Class.new(@manifest, &CLIENT_BLOCK)
      @client_class.manifest = @manifest

      @server_class = Class.new(@manifest, &SERVER_BLOCK)
      @server_class.manifest = @manifest

      @client_store_klass = Shared::GeneratedStore.construct(@client_class)
    end

    def test_changeset__initial_state_is_clean
      store = ClientStore.new
      store.first_name = "Alice"
      store.last_name = "Smith"
      entity = @client_class.new(
        store: store,
        nesting: ["root"],
        parent: nil
      )

      refute(entity.changed?)
      refute(entity.changed?(:first_name))
      refute(entity.changed?(:last_name))
      refute(entity.changeset.any?)
      refute(entity.changeset.changed?)
      assert(entity.changeset.empty?)
      assert_equal(
        [],
        entity.changeset.attributes
      )
      assert_empty(entity.changeset.diff)
      assert_equal(
        "Alice",
        entity.changeset.original(:first_name)
      )
      assert_equal(
        "Alice",
        entity.changeset.server_value(:first_name)
      )
    end

    def test_changeset__accessor_dirty_tracking_and_diff
      store = ClientStore.new
      store.first_name = "Alice"
      store.last_name = "Smith"
      entity = @client_class.new(
        store: store,
        nesting: ["root"],
        parent: nil
      )

      entity.first_name = "Bob"

      assert(entity.changed?)
      assert(entity.changed?(:first_name))
      refute(entity.changed?(:last_name))

      assert(entity.changeset.any?)
      assert(entity.changeset.changed?)
      assert(
        entity.changeset.changed?(:first_name)
      )
      refute(
        entity.changeset.changed?(:last_name)
      )
      refute(entity.changeset.empty?)

      assert_includes(
        entity.changeset.attributes,
        :first_name
      )
      assert(

        entity
          .changeset
          .attributes
          .include?("first_name")

      )
      refute_includes(
        entity.changeset.attributes,
        :last_name
      )

      assert_equal(
        "Alice",
        entity.changeset.original(:first_name)
      )
      assert_equal(
        "Alice",
        entity.changeset.server_value(:first_name)
      )

      diff = entity.changeset.diff
      assert_equal(
        { "first_name" => { from: "Alice", to: "Bob" } },
        diff
      )
      assert_equal(
        "Alice",
        diff["first_name"][:from]
      )
      assert_equal("Bob", diff["first_name"][:to])
      assert_equal(
        "Alice",
        diff[:first_name][:from]
      )
      assert_equal("Bob", diff[:first_name][:to])
      assert_equal("Alice", diff["first_name"][0])
      assert_equal("Bob", diff["first_name"][1])

      # Array destructuring and equality
      old_val, new_val = diff[:first_name]
      assert_equal("Alice", old_val)
      assert_equal("Bob", new_val)
      assert_equal(
        ["Alice", "Bob"],
        diff[:first_name]
      )
      assert_equal(
        diff[:first_name],
        ["Alice", "Bob"]
      )

      # DiffHash fetch with symbol and string
      assert_equal(
        ["Alice", "Bob"],
        diff.fetch(:first_name)
      )
      assert_equal(
        ["Alice", "Bob"],
        diff.fetch("first_name")
      )

      # AttributeList safe include?
      refute(

        entity
          .changeset
          .attributes
          .include?(nil)

      )
      refute(

        entity
          .changeset
          .attributes
          .include?(123)

      )
    end

    def test_changeset__changing_back_to_original_value_resets_changed
      store = ClientStore.new
      store.first_name = "Alice"
      entity = @client_class.new(
        store: store,
        nesting: ["root"],
        parent: nil
      )

      entity.first_name = "Bob"
      assert(entity.changed?)

      entity.first_name = "Alice"
      refute(entity.changed?)
      refute(entity.changed?(:first_name))
      assert(entity.changeset.empty?)
      assert_empty(entity.changeset.diff)
    end

    def test_changeset__revert_single_attribute
      store = ClientStore.new
      store.first_name = "Alice"
      store.last_name = "Smith"
      entity = @client_class.new(
        store: store,
        nesting: ["root"],
        parent: nil
      )

      entity.first_name = "Bob"
      entity.last_name = "Jones"
      assert(entity.changed?)

      entity.changeset.revert!(:first_name)
      assert_equal("Alice", entity.first_name)
      refute(entity.changed?(:first_name))
      assert(entity.changed?(:last_name))

      assert_equal("Jones", entity.last_name)
    end

    def test_changeset__revert_all_attributes
      store = ClientStore.new
      store.first_name = "Alice"
      store.last_name = "Smith"
      entity = @client_class.new(
        store: store,
        nesting: ["root"],
        parent: nil
      )

      entity.first_name = "Bob"
      entity.last_name = "Jones"

      entity.changeset.revert!
      assert_equal("Alice", entity.first_name)
      assert_equal("Smith", entity.last_name)
      refute(entity.changed?)
      assert(entity.changeset.empty?)
    end

    def test_changeset__checkpoint_snapshots_current_state
      store = ClientStore.new
      store.first_name = "Alice"
      entity = @client_class.new(
        store: store,
        nesting: ["root"],
        parent: nil
      )

      entity.first_name = "Bob"
      assert(entity.changed?)

      entity.changeset.checkpoint!
      refute(entity.changed?)
      assert_equal(
        "Bob",
        entity.changeset.original(:first_name)
      )

      entity.first_name = "Charlie"
      assert(entity.changed?)
      assert_equal(
        "Bob",
        entity.changeset.original(:first_name)
      )
    end

    def test_reference__dirty_tracking_when_child_changes
      store = ClientStore.new
      store.first_name = "Alice"
      store.address = ServerAddress.new(city: "Boston", zip: "02101")
      entity = @client_class.new(
        store: store,
        nesting: ["root"],
        parent: nil
      )

      refute(entity.changed?)
      refute(entity.changed?(:address))
      refute(entity.address.changed?)
      refute(entity.address.changed?(:city))

      entity.address.city = "Cambridge"

      assert(entity.address.changed?)
      assert(entity.address.changed?(:city))
      assert(entity.changed?(:address))
      assert(entity.changed?)

      assert_equal(

        "Boston",

        entity
          .address
          .changeset
          .original(:city)

      )
      assert_equal(

        { "city" => { from: "Boston", to: "Cambridge" } },

        entity
          .address
          .changeset
          .diff

      )

      entity
        .address
        .changeset
        .revert!(:city)
      assert_equal("Boston", entity.address.city)
      refute(entity.address.changed?)
      refute(entity.changed?(:address))
      refute(entity.changed?)
    end

    def test_reference__dirty_tracking_when_reassigned_or_nil
      store = ClientStore.new
      store.first_name = "Alice"
      store.address = ServerAddress.new(city: "Boston", zip: "02101")
      entity = @client_class.new(
        store: store,
        nesting: ["root"],
        parent: nil
      )

      # Setting reference to nil
      entity.address = nil
      assert(entity.changed?(:address))
      assert(entity.changed?)

      # Reverting reference restores it
      entity.changeset.revert!(:address)
      assert(entity.address)
      assert_equal("Boston", entity.address.city)
      refute(entity.changed?(:address))
      refute(entity.changed?)

      # Changing to a new address object
      new_addr = ServerAddress.new(city: "New York", zip: "10001")
      entity.address = new_addr
      assert(entity.changed?(:address))
      assert(entity.changed?)

      entity.changeset.revert!(:address)
      assert_equal("Boston", entity.address.city)
      refute(entity.changed?(:address))
    end

    def test_collection__dirty_tracking_added_removed_modified
      store = ClientStore.new
      store.phone_numbers = [
        ServerPhone.new(
          id: "1",
          kind: "home",
          number: "111-1111"
        ),
        ServerPhone.new(
          id: "2",
          kind: "work",
          number: "222-2222"
        ),
      ]
      entity = @client_class.new(
        store: store,
        nesting: ["root"],
        parent: nil
      )

      refute(entity.phone_numbers.changed?)
      refute(
        entity.changed?(:phone_numbers)
      )
      refute(entity.changed?)

      cs = entity.phone_numbers.changeset
      assert_empty(cs.added)
      assert_empty(cs.removed)
      assert_empty(cs.modified)
      assert(cs.empty?)
      refute(cs.any?)

      # 1. Modify an existing item
      first_phone = entity.phone_numbers.first
      first_phone.number = "999-9999"

      assert(first_phone.changed?)
      assert(first_phone.changed?(:number))
      assert(entity.phone_numbers.changed?)
      assert(
        entity.changed?(:phone_numbers)
      )
      assert(entity.changed?)

      assert_equal(

        1,

        entity
          .phone_numbers
          .changeset
          .modified
          .size

      )
      assert_equal(
        first_phone.internal_entity_id,
        entity
          .phone_numbers
          .changeset
          .modified
          .first
          .internal_entity_id,
      )

      # 2. Add a new item
      new_phone = entity.phone_numbers.build(
        id: "3",
        kind: "mobile",
        number: "333-3333"
      )
      assert(entity.phone_numbers.changed?)
      assert_equal(

        1,

        entity
          .phone_numbers
          .changeset
          .added
          .size

      )
      assert_equal(
        new_phone.internal_entity_id,
        entity
          .phone_numbers
          .changeset
          .added
          .first
          .internal_entity_id,
      )

      # 3. Remove an existing item
      second_phone = entity.phone_numbers.find { _1.id == "2" }
      entity.phone_numbers.delete(second_phone)

      cs = entity.phone_numbers.changeset
      assert_equal(1, cs.added.size)
      assert_equal(1, cs.removed.size)
      assert_equal(1, cs.modified.size)
      assert_equal(

        second_phone.internal_entity_id,

        cs
          .removed
          .first
          .internal_entity_id

      )
      assert(cs.any?)
      refute(cs.empty?)

      # 4. Revert collection
      entity
        .phone_numbers
        .changeset
        .revert!

      refute(entity.phone_numbers.changed?)
      refute(
        entity.changed?(:phone_numbers)
      )
      refute(entity.changed?)

      assert_equal(2, entity.phone_numbers.size)
      assert_equal(
        ["1", "2"],
        entity.phone_numbers.map(&:id)
      )
      assert_equal(

        "111-1111",

        entity
          .phone_numbers
          .first
          .number

      )
      refute(

        entity
          .phone_numbers
          .first
          .changed?

      )
    end

    def test_changeset__revert_all_reverts_accessors_references_and_collections
      store = ClientStore.new
      store.first_name = "Alice"
      store.address = ServerAddress.new(city: "Boston", zip: "02101")
      store.phone_numbers = [ServerPhone.new(
        id: "1",
        kind: "home",
        number: "111-1111"
      )]
      entity = @client_class.new(
        store: store,
        nesting: ["root"],
        parent: nil
      )

      entity.first_name = "Bob"
      entity.address.city = "Providence"
      entity
        .phone_numbers
        .first
        .number = "888-8888"
      entity.phone_numbers.build(
        id: "2",
        kind: "work",
        number: "222-2222"
      )

      assert(entity.changed?)
      assert(entity.changed?(:first_name))
      assert(entity.changed?(:address))
      assert(
        entity.changed?(:phone_numbers)
      )

      entity.changeset.revert!

      refute(entity.changed?)
      assert_equal("Alice", entity.first_name)
      assert_equal("Boston", entity.address.city)
      assert_equal(1, entity.phone_numbers.size)
      assert_equal(

        "111-1111",

        entity
          .phone_numbers
          .first
          .number

      )
      refute(entity.address.changed?)
      refute(entity.phone_numbers.changed?)
    end

    def test_bus__lifecycle_hydration_and_server_action_resets_dirty_state
      server_store = ServerPerson.new(
        first_name: "John",
        last_name: "Doe",
        email: "john@example.com",
        address: ServerAddress.new(city: "Boston", zip: "02101"),
        phone_numbers: [ServerPhone.new(
          id: "1",
          kind: "home",
          number: "111-1111"
        )],
      )
      server_entity = @server_class.new(
        store: server_store,
        nesting: ["root"],
        parent: nil
      )

      client_store = ClientStore.new
      client_entity = @client_class.new(
        store: client_store,
        nesting: ["root"],
        parent: nil
      )

      server_bus = Shared::Entities::Bus.new(entity: server_entity)
      client_bus = Shared::Entities::Bus.new(entity: client_entity)

      # 1. Hydration (after_load event from server)
      load_event = H.j(
        server_bus.serialize(
          to: "client",
          action: "after_load",
          nesting: server_entity.entity_nesting,
        ),
      )
      client_bus.handle(event: load_event)

      # Baseline is now established from server
      assert_equal(
        "John",
        client_entity.first_name
      )
      assert_equal(
        "Boston",
        client_entity.address.city
      )
      assert_equal(
        1,
        client_entity.phone_numbers.size
      )
      refute(client_entity.changed?)
      refute(client_entity.address.changed?)
      refute(
        client_entity.phone_numbers.changed?
      )

      # 2. Client mutations
      client_entity.first_name = "Johnny"
      client_entity.address.city = "Cambridge"
      client_entity
        .phone_numbers
        .first
        .number = "999-9999"
      client_entity.phone_numbers.build(
        id: "2",
        kind: "work",
        number: "222-2222"
      )

      assert(client_entity.changed?)
      assert(
        client_entity.changed?(:first_name)
      )
      assert(
        client_entity.changed?(:address)
      )
      assert(
        client_entity.changed?(:phone_numbers)
      )
      assert(
        client_entity.phone_numbers.changed?
      )

      # 3. Simulate Server Action completion (after_save event from server)
      server_store.first_name = "Johnny"
      server_store.address.city = "Cambridge"
      server_store.phone_numbers = [
        ServerPhone.new(
          id: "1",
          kind: "home",
          number: "999-9999"
        ),
        ServerPhone.new(
          id: "2",
          kind: "work",
          number: "222-2222"
        ),
      ]

      save_event = H.j(
        server_bus.serialize(
          to: "client",
          action: "after_save",
          nesting: server_entity.entity_nesting,
        ),
      )
      client_bus.handle(event: save_event)

      # After server response merges, new baseline is checkpointed!
      refute(client_entity.changed?)
      refute(
        client_entity.changed?(:first_name)
      )
      refute(
        client_entity.changed?(:address)
      )
      refute(
        client_entity.changed?(:phone_numbers)
      )
      refute(client_entity.address.changed?)
      refute(
        client_entity.phone_numbers.changed?
      )
      assert(client_entity.changeset.empty?)
      assert_equal(
        "Johnny",
        client_entity.changeset.original(:first_name)
      )
      assert_equal(

        "Cambridge",

        client_entity
          .address
          .changeset
          .original(:city)

      )
    end

    PersonRecord = Test::ChangesetUi::PersonRecord
    ChangesetUiFacet = Test::ChangesetUi::ChangesetUiFacet

    def test_ui_simulator__facet_dirty_tracking_and_revert
      db = { "1" => PersonRecord.new("1", "original_name", false) }
      ChangesetUiFacet.db = db

      server_bus = Server::Bus.new(
        root_url: "root_url",
        asset_paths: [File.expand_path("fixtures", __dir__)],
      )

      router = Server::BasicRouter.new(
        bus: server_bus,
        paths: {
          "/person" => ChangesetUiFacet,
        },
      )

      ui = Test::UiSimulator.new(
        bus: server_bus,
        router: router,
      )

      # 1. Initial render should be clean
      ui.visit("/person/1")
      assert_equal(

        "clean",

        ui
          .dom
          .one("span")
          .content

      )
      assert_equal(

        "original_name",

        ui
          .dom
          .one("div")
          .content

      )

      # 2. Mutate on client
      ui
        .dom
        .one("div")
        .trigger("onClick")
      assert_equal(

        "dirty",

        ui
          .dom
          .one("span")
          .content

      )
      assert_equal(

        "clicked",

        ui
          .dom
          .one("div")
          .content

      )

      # 3. Revert should restore clean state
      ui
        .dom
        .all("button")
        .find { _1.content == "revert" }
        .trigger("onClick")
      assert_equal(

        "clean",

        ui
          .dom
          .one("span")
          .content

      )
      assert_equal(

        "original_name",

        ui
          .dom
          .one("div")
          .content

      )

      # 4. Mutate and save
      ui
        .dom
        .one("div")
        .trigger("onClick")
      assert_equal(

        "dirty",

        ui
          .dom
          .one("span")
          .content

      )

      ui
        .dom
        .all("button")
        .find { _1.content == "save" }
        .trigger("onClick")
      assert_equal(

        "clean",

        ui
          .dom
          .one("span")
          .content

      )
      assert_equal(

        "clicked",

        ui
          .dom
          .one("div")
          .content

      )
      assert(db["1"].saved)
      assert_equal("clicked", db["1"].name)
    end

    def test_collection__reordering_marks_dirty_and_reverts
      store = ClientStore.new
      store.phone_numbers = [
        ServerPhone.new(
          id: "1",
          kind: "home",
          number: "111-1111"
        ),
        ServerPhone.new(
          id: "2",
          kind: "work",
          number: "222-2222"
        ),
      ]
      entity = @client_class.new(
        store: store,
        nesting: ["root"],
        parent: nil
      )

      refute(entity.phone_numbers.changed?)
      refute(entity.changed?)

      # Reverse the collection
      reversed = (
        entity
          .phone_numbers
          .reverse
          .to_a
      )
      entity.phone_numbers.replace(reversed)

      assert(entity.phone_numbers.changed?)
      assert(
        entity.changed?(:phone_numbers)
      )
      assert(entity.changed?)
      assert(

        entity
          .phone_numbers
          .changeset
          .order_changed?

      )

      # Revert restores original order and clean state
      entity
        .phone_numbers
        .changeset
        .revert!

      refute(entity.phone_numbers.changed?)
      refute(entity.changed?)
      assert_equal(
        ["1", "2"],
        entity.phone_numbers.map(&:id)
      )
    end

    def test_derived_collection_proxy__is_standalone
      store = ClientStore.new
      store.phone_numbers = [
        ServerPhone.new(
          id: "1",
          kind: "home",
          number: "111-1111"
        ),
        ServerPhone.new(
          id: "2",
          kind: "work",
          number: "222-2222"
        ),
      ]
      entity = @client_class.new(
        store: store,
        nesting: ["root"],
        parent: nil
      )

      filtered = entity.phone_numbers.select { _1.kind == "home" }
      assert_equal(1, filtered.size)

      # Cannot build on standalone/derived proxy
      assert_raises(RuntimeError) do
        filtered.build(id: "3", number: "333-3333")
      end

      # Standalone proxy tracks its own dirty state without mutating entity
      refute(filtered.changed?)
      filtered.first.number = "999-9999"
      assert(filtered.changed?)
      filtered.revert!
      refute(filtered.changed?)
      assert_equal(
        "111-1111",
        filtered.first.number
      )
    end

    def test_changeset__single_checkpoint_on_init_and_bus_merge
      checkpoints = 0
      orig_checkpoint = Shared::Entities::Changeset.instance_method(:checkpoint!)
      Shared::Entities::Changeset.define_method(:checkpoint!) do |*args|
        checkpoints += 1
        orig_checkpoint.bind(self).call(*args)
      end

      begin
        store = ClientStore.new
        entity = @client_class.new(
          store: store,
          nesting: ["root"],
          parent: nil
        )

        # Entity.new should only checkpoint once (not twice)
        assert_equal(1, checkpoints)

        server_store = ServerPerson.new(first_name: "Jane")
        server_entity = @server_class.new(
          store: server_store,
          nesting: ["root"],
          parent: nil
        )
        server_bus = Shared::Entities::Bus.new(entity: server_entity)
        client_bus = Shared::Entities::Bus.new(entity: entity)

        event = H.j(
          server_bus.serialize(
            to: "client",
            action: "after_load",
            nesting: server_entity.entity_nesting,
          ),
        )

        before_merge = checkpoints
        client_bus.handle(event: event)

        # Bus handling should only checkpoint once (not twice)
        assert_equal(1, checkpoints - before_merge)
      ensure
        Shared::Entities::Changeset.define_method(:checkpoint!, orig_checkpoint)
      end
    end
  end
end
