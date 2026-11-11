# frozen_string_literal: true

module Interfacets
  module Test
    # Facets for facet_association_collection_test. They live in a fixture (an asset path) so the
    # same facets run on the inline bus and in mruby. Everything the tests observe on the server
    # (records, handler calls) goes through the accessors on AssociationCollection; on_missing
    # handlers only run in CRuby.
    module AssociationCollection
      Item = Struct.new(:id, :title)
      Todo = Struct.new(:id, :items)

      # Returned by the KeptValue handler.
      KEPT = Item.new("b", "from-handler")

      class << self
        # The record the facets find, and what the server-side handlers/builders observed.
        attr_accessor(:record, :calls, :received)
      end

      # A todo list with edit/remove/add/save buttons; variants only differ in their `on_missing:`
      # policy.
      module ListBase
        extend(ActiveSupport::Concern)

        included do
          include(Interfacets::Shared::Facet)
          include(
            Interfacets::Shared::BasicRoutable
          )

          view do |list|
            render_to(:dom) do |c|
              list.items.each do |item|
                c.div(
                  "#{item.id.inspect}:#{item.title}"
                )
                c.button(
                  "Edit #{item.title}",
                  onClick: -> { item.title = "#{item.title}!" }
                )
                c.button(
                  "Remove #{item.title}",
                  onClick: -> { list.items.delete(item) }
                )
              end
              c.button(
                "Add",
                onClick: -> { list.items.build(title: "New") }
              )
              c.button(

                "Add Via Association",

                onClick: -> {
                  list.association(:items).build(title: "Assoc")
                }

              )
              c.button(
                "Save",
                onClick: -> { list.save }
              )
            end
          end

          entity_base do
            accessor(:id)
            collection(:items) do
              accessor(:id)
              accessor(:title)
            end
            server_action(:save)
          end

          server_entity do
            find do |id, **|
              build(
                self,
                Interfacets::Test::AssociationCollection.record
              )
            end

            def save
            end

            collection(
              :items,
              builder: -> { Interfacets::Test::AssociationCollection::Item.new }
            )
          end
        end
      end

      module List
        include(ListBase)
      end

      module RaisePolicy
        include(ListBase)
        entity_base { collection(:items, on_missing: :raise) }
      end

      module BogusPolicy
        include(ListBase)
        entity_base { collection(:items, on_missing: :bogus) }
      end

      module NilPolicy
        include(ListBase)
        entity_base { collection(:items, on_missing: nil) }
      end

      module DropPolicy
        include(ListBase)
        entity_base { collection(:items, on_missing: :drop) }
      end

      module IgnorePolicy
        include(ListBase)
        entity_base { collection(:items, on_missing: :ignore) }
      end

      module OmitPolicy
        include(ListBase)
        entity_base { collection(:items, on_missing: :omit) }
      end

      module PrunePolicy
        include(ListBase)
        entity_base { collection(:items, on_missing: :prune) }
      end

      module Arity0
        include(ListBase)
        entity_base do
          collection(
            :items,
            on_missing: -> { AssociationCollection.calls << [0]; nil }
          )
        end
      end

      module Arity1
        include(ListBase)
        entity_base do
          collection(
            :items,
            on_missing: ->(id) { AssociationCollection.calls << [1, id]; nil }
          )
        end
      end

      module Arity2
        include(ListBase)
        entity_base do
          collection(

            :items,

            on_missing: ->(id, val) {
              AssociationCollection.calls << [2, id, val["title"]]; nil
            }

          )
        end
      end

      module Arity3
        include(ListBase)
        entity_base do
          collection(
            :items,
            on_missing: ->(id, val, coll) {
              AssociationCollection.calls << [3, id, val["title"], coll.name]; nil
            }
          )
        end
      end

      module Arity4
        include(ListBase)
        entity_base do
          collection(
            :items,
            on_missing: ->(id, val, coll, entity) {
              AssociationCollection.calls << [4, id, val["title"], coll.name, entity
                                                                                .class
                                                                                .entity_role
                                                                                .to_s];
              nil
            }
          )
        end
      end

      module Variadic
        include(ListBase)
        entity_base do
          collection(
            :items,
            on_missing: ->(*args) { AssociationCollection.calls << args; nil }
          )
        end
      end

      module NilOnMissing
        include(ListBase)
        entity_base {
          collection(
            :items,
            on_missing: ->(*) { nil }
          )
        }
      end

      module DropSymbolOnMissing
        include(ListBase)
        entity_base {
          collection(
            :items,
            on_missing: ->(*) { :drop }
          )
        }
      end

      module Resurrect
        include(ListBase)
        entity_base do
          collection(

            :items,

            on_missing: ->(id, _val, coll, entity) {
              entity.association(coll.name).build(id: id)
            }

          )
        end
      end

      module ResurrectWithPlaceholder
        include(ListBase)
        entity_base do
          collection(
            :items,
            on_missing: ->(id, _val, coll, entity) {
              entity.association(coll.name).build(id: id, title: "Placeholder")
            }
          )
        end
      end

      module KeptValue
        include(ListBase)
        entity_base {
          collection(
            :items,
            on_missing: ->(*) { Interfacets::Test::AssociationCollection::KEPT }
          )
        }
      end

      module RaisingOnMissing
        include(ListBase)
        entity_base {
          collection(
            :items,
            on_missing: ->(*) { raise("custom boom") }
          )
        }
      end

      # tutorial: with a noop setter and a builder that adds to the collection, items are only
      # removed when explicitly destroyed.
      module NoopSetter
        include(Interfacets::Shared::Facet)
        include(
          Interfacets::Shared::BasicRoutable
        )

        view do |list|
          render_to(:dom) do |c|
            list.items.each do |item|
              c.div(
                "#{item.id.inspect}:#{item.title}"
              )
            end
            c.button(
              "Add",
              onClick: -> { list.items.build(title: "New") }
            )
            c.button(
              "Save",
              onClick: -> { list.save }
            )
          end
        end

        entity_base do
          accessor(:id)
          collection(:items) do
            accessor(:id)
            accessor(:title)
          end
          server_action(:save)
        end

        server_entity do
          find do |id, **|
            build(
              self,
              Interfacets::Test::AssociationCollection.record
            )
          end

          def save
          end

          collection(
            :items,
            builder: -> {
              Interfacets::Test::AssociationCollection::Item.new.tap {
                store.items << _1
              }
            },
            setter: ->(_coll) {},
          )
        end
      end


      module MountedItemFacet
        include(Interfacets::Shared::Facet)

        view do |item|
          render_to(:dom) do |c|
            c.div(
              "#{item.id.inspect}:#{item.title}"
            )
            c.button(
              "Edit #{item.title}",
              onClick: -> { item.title = "#{item.title}!" }
            )
          end
        end

        entity_base do
          accessor(:id)
          accessor(:title)
        end
      end

      module MountedListBase
        extend(ActiveSupport::Concern)

        included do
          include(Interfacets::Shared::Facet)
          include(
            Interfacets::Shared::BasicRoutable
          )

          view do |list|
            render_to(:dom) do |c|
              list.items.each { render(_1) }
              c.button(
                "Save",
                onClick: -> { list.save }
              )
            end
          end

          entity_base do
            accessor(:id)
            server_action(:save)
          end

          server_entity do
            find do |id, **|
              build(
                self,
                Interfacets::Test::AssociationCollection.record
              )
            end

            def save
            end

            collection(
              :items,
              builder: -> { Interfacets::Test::AssociationCollection::Item.new }
            )
          end
        end
      end

      module MountedList
        include(MountedListBase)
        mount(

          facet: Interfacets::Test::AssociationCollection::MountedItemFacet,

          as: :items,
          type: :collection

        )
      end

      module MountedListDrop
        include(MountedListBase)
        mount(
          facet: Interfacets::Test::AssociationCollection::MountedItemFacet,
          as: :items,
          type: :collection,
          on_missing: :drop
        )
      end


      module BuilderWithArgument
        include(Interfacets::Shared::Facet)
        include(
          Interfacets::Shared::BasicRoutable
        )

        view do |list|
          render_to(:dom) do |c|
            list.items.each { c.div(_1.title.to_s) }
            c.button(
              "Add",
              onClick: -> { list.items.build(title: "New") }
            )
            c.button(
              "Save",
              onClick: -> { list.save }
            )
          end
        end

        entity_base do
          accessor(:id)
          collection(:items) do
            accessor(:id)
            accessor(:title)
          end
          server_action(:save)
        end

        server_entity do
          find do |id, **|
            build(
              self,
              Interfacets::Test::AssociationCollection.record
            )
          end

          def save
          end

          collection(
            :items,
            builder: ->(attrs) {
              Interfacets::Test::AssociationCollection.received << attrs.dup
              Interfacets::Test::AssociationCollection::Item.new
            },
          )
        end
      end

      # Items identified by :uuid instead of :id (no `id` accessor on the items at all).
      UuidItem = Struct.new(:uuid, :title)

      module UuidList
        include(Interfacets::Shared::Facet)
        include(
          Interfacets::Shared::BasicRoutable
        )

        view do |list|
          render_to(:dom) do |c|
            list.items.each do |item|
              c.div(
                "#{item.uuid.inspect}:#{item.title}"
              )
              c.button(
                "Edit #{item.title}",
                onClick: -> { item.title = "#{item.title}!" }
              )
            end
            c.button(
              "Save",
              onClick: -> { list.save }
            )
          end
        end

        entity_base do
          accessor(:id)
          collection(:items, identifier: :uuid) do
            accessor(:uuid)
            accessor(:title)
          end
          server_action(:save)
        end

        server_entity do
          find do |id, **|
            build(
              self,
              Interfacets::Test::AssociationCollection.record
            )
          end

          def save
          end
        end
      end
    end
  end
end
