# frozen_string_literal: true

if ENV["COVERAGE"]
  require("simplecov")
  SimpleCov.start do
    enable_coverage(:branch)
    add_filter(%r{\A#{Dir.pwd}/test/})
    track_files("lib/**/*.rb")
  end
end

$interfacets_dev_mode = true
$LOAD_PATH.unshift(
  File.expand_path("../lib", __dir__)
)
require("interfacets")
require("minitest/autorun")
require("json")

Interfacets.reload

class InterfacetsTest < Minitest::Test
  module H
    def self.j(hash)
      JSON.parse(hash.to_json)
    end
  end

  def setup
    FileUtils.rm_rf("tmp/build")
  end
end
