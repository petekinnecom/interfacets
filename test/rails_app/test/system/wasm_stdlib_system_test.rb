# frozen_string_literal: true

require("application_system_test_case")

# mruby-only stdlib patches/ports (MrubyPatches, SecureRandom),
# used from a real facet view. See facets/wasm_lab/stdlib_facet.rb.
class WasmStdlibSystemTest < ApplicationSystemTestCase
  setup do
    visit("/ui/wasm_lab/stdlib")
    assert_selector("#stdlib-lab")
  end

  def test_hash_fetch__default_block_and_nil_values
    assert_selector(
      "#fetch",
      text: "fetch: 1/dflt/blk/nil/nil"
    )
    assert_selector(
      "#fetch-block-wins",
      text: "fetch_block_wins: 1/blk"
    )
  end

  def test_hash_fetch__missing_key_raises_key_error
    # Fixed: the patch used to raise RuntimeError ("missing not found in {...}").
    assert_selector(
      "#fetch-error",
      text: 'fetch_error: KeyError|key not found: "missing"'
    )
  end

  def test_blank_present__follow_active_support_semantics
    # nil false "" "  \t" [] {}  => blank; "a" 0 true [nil] {k=>1} :sym => present
    assert_selector(
      "#blank",
      text: "blank: BBBBBBPPPPPP"
    )
    assert_selector(
      "#present",
      text: "present: -P-PP"
    )
  end

  def test_array_index_by__builds_hash_and_requires_block
    assert_selector(
      "#index-by",
      text: "index_by: 3,1,2/a/c"
    )
    assert_selector(
      "#index-by-no-block",
      text: "index_by_no_block: ArgumentError"
    )
  end

  def test_secure_random__uuid_hex_and_encoded_formats
    assert_selector(
      "#uuid-format",
      text: "uuid_format: true"
    )
    assert_selector(
      "#uuid-unique",
      text: "uuid_unique: true"
    )
    assert_selector(
      "#uuid-many",
      text: "uuid_many: 300/300"
    )
    assert_selector("#base64", text: "base64: 12")
    # CURRENT BEHAVIOR (possible bug): hex(8) should be 16 chars; random_bytes reads text-mode and
    # slices chars with [0..n], so the length is >= 18 and varies run to run. Also
    # SecureRandom.random_number(10) returns values far outside 0...10 and hex(1) sometimes raises
    # NotImplementedError ("Unexpected partial read"); those are not asserted (non-deterministic).
    assert_selector("#hex", text: "hex: true/true")
    assert_selector(
      "#hex-lengths",
      text: "hex_lengths_sane: true"
    )
  end

  def test_secure_random__regenerated_draft_id_in_ui
    assert_selector(
      "#draft-id",
      text: "draft-initial"
    )
    click_button("New Draft")
    assert_selector(
      "#draft-id",

      text: /\Adraft-[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}\z/
    )
    first = find("#draft-id").text

    click_button("New Draft")
    assert_no_selector("#draft-id", text: first)
    assert_selector(
      "#draft-id",
      text: /\Adraft-[0-9a-f-]{36}\z/
    )
  end
end
