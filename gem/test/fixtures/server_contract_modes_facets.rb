# frozen_string_literal: true

module Interfacets
  module Test
    # Facets for facet_server_contract_modes_test.
    module ServerContractModes
      module ModesFacet
        include(Interfacets::Shared::Facet)
        include(
          Interfacets::Shared::BasicRoutable
        )

        view do |m|
          render_to(:dom) do |c|
            c.h1("modes")
            c.UnknownWidget(foo: "bar")
          end
        end

        server_entity do
          find { |id, query:| build(self, {}) }
        end
      end
    end
  end
end
