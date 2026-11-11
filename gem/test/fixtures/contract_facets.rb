# frozen_string_literal: true

module Interfacets
  module Test
    # Facets for facet_contract_test.
    module ContractFacets
      Person = Struct.new(:id, :name)

      module ContractTestFacet
        include(Interfacets::Shared::Facet)
        include(
          Interfacets::Shared::BasicRoutable
        )

        class << self
          attr_accessor(:db)
        end

        view do |person|
          render_to(:dom) do |c|
            c.h1(person.name)
            # TextField is in components.yml and requires 'label' as string
            c.TextField(
              label: person.name,
              onChange: c.f(
                :change,
                ->(v) {
                  person.name = v["value"]
                  person.save
                }
              )
            )

            # UnknownComponent is NOT in components.yml (for testing MissingComponentContractError)
            # We'll use a conditional to trigger this specific failure
            if person.name == "trigger_missing"
              c.UnknownComponent(foo: "bar")
            end

            c.button(
              "Click Me",
              onClick: ->(e) { person.name = "clicked" }
            )
          end
        end

        entity_base do
          accessor(:id, accepted_by: :client)
          # No accepted_by: the server must accept the name the client handler sets before calling
          # save.
          accessor(:name)
          server_action(:save)
        end

        server_entity do
          find do |id, query:|
            build(
              self,
              Interfacets::Test::ContractFacets::ContractTestFacet.db.fetch(id)
            )
          end
          entity_role("server")

          # The db is server-side state, so the change made by the client handler reaches it via
          # this action.
          def save
            store.name = name
          end
        end
      end
    end
  end
end
