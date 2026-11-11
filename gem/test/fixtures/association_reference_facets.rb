# frozen_string_literal: true

module Interfacets
  module Test
    # Facets for facet_association_reference_test. They live in a fixture (an asset path) so the
    # same facets run on the inline bus and in mruby. The logs are written by server-side
    # builders/setters.
    module AssociationReference
      Address = Struct.new(:id, :city)
      Person = Struct.new(:id, :name, :address)
      UuidAddress = Struct.new(:uuid, :city)

      module PersonFacet
        include(Interfacets::Shared::Facet)
        include(
          Interfacets::Shared::BasicRoutable
        )

        class << self
          attr_accessor(:record, :log)
        end

        view do |person|
          render_to(:dom) do |c|
            c.p("name:#{person.name}")

            if person.address
              c.span(

                "address:#{person
                             .address
                             .id
                             .inspect}:#{person.address.city}"

              )
            else
              c.span("no address")
            end

            c.button(
              "Add Address",
              onClick: -> { person.association(:address).build }
            )
            c.button(

              "Add Address With City",

              onClick: -> {
                person.association(:address).build(city: "Built")
              }

            )
            c.button(
              "Remove Address",
              onClick: -> { person.address = nil }
            )
            c.button(
              "Edit City",
              onClick: -> { person.address.city = "Edited" }
            )
            c.button(
              "Change Address Id",
              onClick: -> { person.address.id = 99 }
            )
            c.button(
              "Save",
              onClick: -> { person.save }
            )
          end
        end

        entity_base do
          accessor(:id)
          accessor(:name)
          reference(:address) do
            accessor(:id)
            accessor(:city)
          end
          server_action(:save)
        end

        server_entity do
          find do |id, **|
            build(
              self,
              Interfacets::Test::AssociationReference::PersonFacet.record
            )
          end

          def save
          end

          reference(
            :address,
            builder: -> { PersonFacet.log << :build; Address.new },
            setter: ->(val) {
              Interfacets::Test::AssociationReference::PersonFacet.log << [:set, val&.id];
              store.address = val
            },
          )
        end
      end

      module UuidPersonFacet
        include(Interfacets::Shared::Facet)
        include(
          Interfacets::Shared::BasicRoutable
        )

        class << self
          attr_accessor(:record, :log)
        end

        view do |person|
          render_to(:dom) do |c|
            c.span(
              "address:#{person.address.uuid}"
            )
            c.button(
              "Change Uuid",
              onClick: -> { person.address.uuid = "b" }
            )
            c.button(
              "Save",
              onClick: -> { person.save }
            )
          end
        end

        entity_base do
          accessor(:id)
          reference(:address, identifier: :uuid) do
            accessor(:uuid)
            accessor(:city)
          end
          server_action(:save)
        end

        server_entity do
          find do |id, **|
            build(
              self,
              Interfacets::Test::AssociationReference::UuidPersonFacet.record
            )
          end

          def save
          end

          reference(
            :address,
            builder: -> { UuidPersonFacet.log << :build; UuidAddress.new },
            setter: ->(val) { store.address = val },
          )
        end
      end

      module ArgBuilderPersonFacet
        include(Interfacets::Shared::Facet)
        include(
          Interfacets::Shared::BasicRoutable
        )

        class << self
          attr_accessor(:record, :received)
        end

        view do |person|
          render_to(:dom) do |c|
            c.span(
              person.address ? "address:#{person.address.city}" : "no address"
            )
            c.button(

              "Add Address",

              onClick: -> {
                person.association(:address).build(city: "Built")
              }

            )
            c.button(
              "Save",
              onClick: -> { person.save }
            )
          end
        end

        entity_base do
          accessor(:id)
          reference(:address) do
            accessor(:id)
            accessor(:city)
          end
          server_action(:save)
        end

        server_entity do
          find do |id, **|
            build(
              self,
              Interfacets::Test::AssociationReference::ArgBuilderPersonFacet.record
            )
          end

          def save
          end

          reference(
            :address,
            builder: ->(attrs) { ArgBuilderPersonFacet.received = attrs.dup; Address.new },
          )
        end
      end
    end
  end
end
