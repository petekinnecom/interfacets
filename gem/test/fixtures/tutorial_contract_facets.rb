# frozen_string_literal: true

module Interfacets
  module Test
    # Facets for facet_tutorial_contract_pinned_test.
    module TutorialContract
      module LabelledTextField
        include(Interfacets::Test::ThingFacet)
        view do |_thing|
          render_to(:dom) { |c| c.TextField(label: "x") }
        end
      end

      module BareTextField
        include(Interfacets::Test::ThingFacet)
        view do |_thing|
          render_to(:dom, &:TextField)
        end
      end
    end
  end
end
