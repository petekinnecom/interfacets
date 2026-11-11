# frozen_string_literal: true

module Interfacets
  module Test
    # Facets for facet_association_spec_validation_test. They live in a fixture (an asset path) so
    # the same facets run on the inline bus and in mruby.
    module AssociationSpecValidation
      Row = Struct.new(:id, :name)
      Holder = Struct.new(:id, :rows)

      # A facet showing its rows; each variant declares `rows` differently in its own entity_base.
      module RowsBase
        extend(ActiveSupport::Concern)

        included do
          include(Interfacets::Shared::Facet)
          include(
            Interfacets::Shared::BasicRoutable
          )

          view do |thing|
            render_to(:dom) do |c|
              c.p("ok")
              thing.rows.each { c.div("#{_1.id}:#{_1.name}") } if thing.respond_to?(:rows)
            end
          end

          entity_base do
            accessor(:id)
          end

          server_entity do
            find do |id, **|
              build(
                self,
                Interfacets::Test::AssociationSpecValidation::Holder.new(
                  id,
                  [Interfacets::Test::AssociationSpecValidation::Row.new(7, "seven")]
                )
              )
            end
          end
        end
      end

      module BadTypeFacet
        include(RowsBase)
        entity_base { association(:rows, type: :bogus) }
      end

      module UntypedFacet
        include(RowsBase)
        entity_base { association(:rows, getter: -> { nil }) }
      end

      module ReferenceToCollectionFacet
        include(RowsBase)
        entity_base do
          reference(:rows)
          collection(:rows)
        end
      end

      module CollectionToReferenceFacet
        include(RowsBase)
        entity_base do
          collection(:rows)
          reference(:rows)
        end
      end

      module RedeclaredFacet
        include(RowsBase)
        entity_base do
          collection(:rows) { accessor(:id) }
          collection(:rows) { accessor(:name) }
        end
      end

      module StringTypeFacet
        include(RowsBase)
        entity_base do
          association(:rows, type: "collection") do
            accessor(:id)
            accessor(:name)
          end
        end
      end
    end
  end
end
