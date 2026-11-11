# frozen_string_literal: true

module Facets
  class ApplicationFacet
    include(Interfacets::Shared::Facet)

    # Make all facets routable:
    def self.inherited(mod)
      super
      mod.include(
        Interfacets::Shared::BasicRoutable
      )
    end
  end
end
