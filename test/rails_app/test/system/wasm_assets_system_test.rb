# frozen_string_literal: true

require("application_system_test_case")

# Behavior of the client-side asset loader (Interfacets::Client::Assets), which only
# runs inside mruby. The loader's own behavior (class trees loaded child-first, module
# hooks, concerns, cross-file constants) is covered without a browser by
# gem/test/integration/assets/loading_test.rb; this only checks that a facet in the
# real browser worker can use classes the loader brought in.
class WasmAssetsSystemTest < ApplicationSystemTestCase
  setup do
    visit("/ui/wasm_lab/loading")
    assert_selector("#loading-lab")
  end

  def test_client_entity__references_autoloaded_constants
    assert_selector(
      "#entity-label",

      text: "label: lab via SportsCar with 4 wheels / ts:tag-audited:SportsCar"
    )
  end
end
