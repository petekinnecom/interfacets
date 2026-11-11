# frozen_string_literal: true

module Interfacets
  module Test
    # Facets for facet_association_parent_defaults_test. They live in a fixture (an asset path) so
    # the same facets run on the inline bus and in mruby.
    module AssociationParentDefaults
      Item = Struct.new(:id, :label, :qty)
      Address = Struct.new(
        :id,
        :city,
        :state,
        :seen_parent
      )
      Order = Struct.new(
        :id,
        :name,
        :address,
        :items,
        :audit
      )
      Owner = Struct.new(:id, :name)
      Card = Struct.new(:id, :title, :owner, :badge)
      Badge = Struct.new(:id, :text)
      Page = Struct.new(:id, :card)

      class << self
        # The record the server-side `find` returns.
        attr_accessor(:record)
      end

      module OrderFacet
        include(Interfacets::Shared::Facet)
        include(
          Interfacets::Shared::BasicRoutable
        )

        view do |order|
          render_to(:dom) do |c|
            c.p(
              "name=#{order.name}",
              id: "name"
            )
            c.p(
              "addr=#{order.address.name_and_state}",
              id: "addr"
            )
            c.p(
              "city=#{order.address.city}",
              id: "city"
            )
            c.p(
              "tag=#{order.address.client_tag}",
              id: "tag"
            )
            c.p(
              "grand=#{order.address.grandparent_name}",
              id: "grand"
            )

            order.items.each do |item|
              c.p(
                "item=#{item.id}:#{item.label}:#{item.qty}:#{item.order_name}",
                class: "item"
              )
              c.p(

                "changed=#{item.changed?} error_visible=#{item.errors.visible_for?(:label)}",
                class: "item-state"

              )
            end

            c.button(
              "rename",
              onClick: -> { order.name = "Renamed" }
            )
            c.button(
              "clear_city",
              onClick: -> { order.address.city = nil }
            )
            c.button(
              "set_city",
              onClick: -> { order.address.city = "Paris" }
            )
            c.button(
              "save",
              onClick: -> { order.save }
            )
            c.button(
              "add_item",
              onClick: -> { order.items.build }
            )
            c.button(
              "add_item_qty_5",
              onClick: -> { order.items.build(qty: 5) }
            )
            c.button(
              "build_address",
              onClick: -> { order.association(:address).build }
            )
            c.button(
              "call_server_helper",
              onClick: -> { order.address.server_tag }
            )
            c.button(
              "capture_parent",
              onClick: -> { order.save_with_parent }
            )
          end
        end

        client_entity do
          # extend the association declared in entity_base on the client only
          reference(:address) do
            def name_and_state
              [parent.name, state].join(" - ")
            end

            def client_tag
              "client:#{parent.class == root.class}"
            end

            def grandparent_name
              parent.parent.inspect
            end

            def on_build
              self.city = "Springfield"
              self.state = "XX"
            end
          end

          collection(:items) do
            def order_name
              parent.name
            end

            def on_build
              self.qty = 1
            end
          end
        end

        entity_base do
          accessor(:id)
          accessor(:name)

          reference(:address) do
            accessor(:id)
            accessor(:city)
            accessor(:state)
          end

          collection(:items) do
            accessor(:id)
            accessor(:label)
            accessor(:qty)
            validates(:label, presence: true)
          end

          server_action(:save)
          server_action(:save_with_parent)
        end

        server_entity do
          find do |id, **|
            build(
              self,
              Interfacets::Test::AssociationParentDefaults.record
            )
          end

          # extend the same association on the server only
          reference(:address) do
            def server_tag
              "server:#{parent.name}"
            end
          end

          def save
          end

          def save_with_parent
            store.audit = address.server_tag
          end
        end
      end

      module OwnerFacet
        include(Interfacets::Shared::Facet)
        entity_base do
          accessor(:id)
          accessor(:name)
        end
      end

      module BadgeFacet
        include(Interfacets::Shared::Facet)
        entity_base do
          accessor(:id)
          accessor(:text)
        end
      end

      module CardFacet
        include(Interfacets::Shared::Facet)
        mount(

          facet: Interfacets::Test::AssociationParentDefaults::OwnerFacet,

          as: :owner,
          type: :reference

        )
        entity_base do
          accessor(:id)
          accessor(:title)
        end
        view do |card|
          render_to(:dom) do |c|
            c.h2(
              "#{card.title} by #{card.owner.name}"
            )
            c.p(
              "shown-by-base-view",
              class: "base"
            )
          end
        end
      end

      module PageFacet
        include(Interfacets::Shared::Facet)
        include(
          Interfacets::Shared::BasicRoutable
        )

        mount(

          facet: Interfacets::Test::AssociationParentDefaults::CardFacet,

          as: :card,
          type: :reference

        ) do
          mount(

            facet: Interfacets::Test::AssociationParentDefaults::BadgeFacet,

            as: :badge,
            type: :reference

          )
          entity_base do
            accessor(:shout)
          end
          client_entity do
            def banner
              "#{title.upcase}#{shout}"
            end
          end
        end

        view do |page|
          render_to(:dom) do |c|
            render(page.card)
            c.p(page.card.banner, id: "banner")
            c.p(

              "badge=#{page
                         .card
                         .badge
                         .text}",

              id: "badge"

            )
            c.p(

              "owner=#{page
                         .card
                         .owner
                         .name}",

              id: "owner"

            )
          end
        end

        server_entity do
          find { |id, **|
            build(
              self,
              Interfacets::Test::AssociationParentDefaults.record
            )
          }
        end
      end

      module PlainPageFacet
        include(Interfacets::Shared::Facet)
        include(
          Interfacets::Shared::BasicRoutable
        )
        mount(

          facet: Interfacets::Test::AssociationParentDefaults::CardFacet,

          as: :card,
          type: :reference

        )
        view do |page|
          render_to(:dom) do |c|
            render(page.card)
            c.p(

              page
                .card
                .respond_to?(:badge)
                .inspect,

              id: "has-badge"

            )
            c.p(

              page
                .card
                .respond_to?(:shout)
                .inspect,

              id: "has-shout"

            )
          end
        end
        server_entity do
          find { |id, **|
            build(
              self,
              Interfacets::Test::AssociationParentDefaults.record
            )
          }
        end
      end
    end
  end
end
