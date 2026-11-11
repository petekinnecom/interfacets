# frozen_string_literal: true

require_relative("../test_helper")

module Interfacets
  class EntityAtTest < InterfacetsTest
    Item = Struct.new(:id, :title, :status)

    def build_entity
      klass = Class.new(Shared::Entity) do
        entity_role(:client)
        collection(
          :items,
          builder: -> { Item.new }
        ) do
          accessor(:id)
          accessor(:title)
          accessor(:status)
        end
      end
      klass.manifest = klass

      store = Shared::GeneratedStore.construct(klass).new
      store.items = [Item.new(
        id: nil,
        title: "Draft",
        status: "draft"
      )]
      klass.new(
        store:,
        nesting: "root",
        parent: nil
      )
    end

    def test_entity_at__does_not_match_unpersisted_drafts_with_blank_id
      entity = build_entity

      assert_nil(
        entity.entity_at(["root", ["items", ""]])
      )
      assert_nil(
        entity.entity_at(["root", ["items", nil]])
      )
      assert_nil(
        entity.entity_at(["root", ["items", "999"]])
      )
      assert_equal(

        entity.items.first,
        entity.entity_at(

          ["root", ["items", entity
                               .items
                               .first
                               .internal_entity_id]]

        )

      )
    end
  end
end
