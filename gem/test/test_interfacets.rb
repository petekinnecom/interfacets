# frozen_string_literal: true

class TestInterfacets < Minitest::Test
  def test_version__is_present
    refute_nil(::Interfacets::VERSION)
  end

  def test_gemspec__files_do_not_bundle_stray_or_node_modules
    gemspec_path = File.expand_path(
      "../interfacets.gemspec",
      __dir__
    )
    spec = Gem::Specification.load(gemspec_path)
    refute_nil(spec)

    assert(
      spec.files.none? { _1.split("/").include?("node_modules") }
    )
    assert(
      spec.files.none? { _1.split("/").include?("scratch") }
    )
    assert(
      spec.files.none? { _1.start_with?("test/") }
    )
    assert(
      spec.files.none? { _1.start_with?(".git") }
    )
    assert(
      spec.files.none? { _1.end_with?(".gem") }
    )
    assert(
      spec.files.include?("lib/interfacets.rb")
    )
  end
end
