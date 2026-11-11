# frozen_string_literal: true

module Interfacets
  module Test
    # Facets for facet_association_polymorphic_test. They live in a fixture (an asset path) so the
    # same facets run on the inline bus and in mruby.
    module AssociationPolymorphic
      TypedText = Struct.new(:id, :content, :_type)
      TypedImage = Struct.new(:id, :url, :_type)
      PlainTypeText = Struct.new(:id, :content, :type)
      PlainTypeImage = Struct.new(:id, :url, :type)
      # an ActiveRecord-like value that exposes its type in `attributes`
      AttrText = Struct.new(:id, :content, :kind) do
        def attributes
          { "kind" => kind }
        end
      end
      AttrImage = Struct.new(:id, :url, :kind) do
        def attributes
          { "kind" => kind }
        end
      end
      Page = Struct.new(:id, :blocks, :hero)

      class << self
        # The record the server-side `find` returns.
        attr_accessor(:record)
      end

      module TextFacet
        include(Interfacets::Shared::Facet)

        view do |block|
          render_to(:dom) do |c|
            c.p("text:#{block.content}")
            c.button(
              "Edit #{block.id}",
              onClick: -> { block.content = "#{block.content}!" }
            )
          end
        end

        entity_base do
          accessor(:id)
          accessor(:content)
          # the client can only infer the type from an attribute the server sends
          accessor(:_type)
          accessor(:type)
          accessor(:kind)
        end

        client_entity do
          def kind
            "text"
          end
        end
      end

      module ImageFacet
        include(Interfacets::Shared::Facet)

        view do |block|
          render_to(:dom) do |c|
            c.p("image:#{block.url}")
            c.button(
              "Edit #{block.id}",
              onClick: -> { block.url = "#{block.url}?v2" }
            )
          end
        end

        entity_base do
          accessor(:id)
          accessor(:url)
          accessor(:_type)
          accessor(:type)
          accessor(:kind)
        end

        client_entity do
          def kind
            "image"
          end
        end
      end

      # Shared body of the pages below, which only differ in how `blocks` is mounted.
      module PageBase
        extend(ActiveSupport::Concern)

        included do
          include(Interfacets::Shared::Facet)
          include(
            Interfacets::Shared::BasicRoutable
          )

          view do |page|
            render_to(:dom) do |c|
              page.blocks.each { render(_1) }
              c.button(
                "Save",
                onClick: -> { page.save }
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
                Interfacets::Test::AssociationPolymorphic.record
              )
            end

            def save
            end

            collection(
              :blocks,
              builder: -> { Object.new }
            )
          end
        end
      end

      module TypedPage
        include(PageBase)
        mount(
          facet: {
            "text" => Interfacets::Test::AssociationPolymorphic::TextFacet,
            "image" => Interfacets::Test::AssociationPolymorphic::ImageFacet,
          },
          as: :blocks,
          type: :collection,
          polymorphic_key: :_type
        )
      end

      module PlainTypePage
        include(PageBase)
        mount(
          facet: {
            "text" => Interfacets::Test::AssociationPolymorphic::TextFacet,
            "image" => Interfacets::Test::AssociationPolymorphic::ImageFacet,
          },
          as: :blocks,
          type: :collection
        )
      end

      module HashKeyPage
        include(PageBase)
        mount(
          facet: {
            "text" => Interfacets::Test::AssociationPolymorphic::TextFacet,
            "image" => Interfacets::Test::AssociationPolymorphic::ImageFacet,
          },
          as: :blocks,
          type: :collection,
          polymorphic_key: :kind
        )
      end
    end
  end
end
