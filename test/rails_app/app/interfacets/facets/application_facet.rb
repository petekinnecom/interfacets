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
      # Refresh actions + pubsub handling (opt-in):
      mod.include(
        Interfacets::Shared::Refreshable
      )
    end
  end
end
