# frozen_string_literal: true

require_relative("./helper")

module Interfacets
  module Assets
    class SimpleTest < InterfacetsTest
      def test_bootstrapping__loads_constants
        runner = nil
        server_bus = Server::Bus.new(
          root_url: "root_url",
          asset_paths: [File.expand_path(
            "../../assets_fixtures/simple",
            __dir__
          )],
        )

        # Generate E2E client system JSON (containing fs_map, const_map, scaffolding)
        client_system_json = H.j(
          server_bus.client_system_json(only_facets: false)
        )

        # Instantiate a fresh mruby environment
        runner = MrubyRunner.new(client_system_json)

        # Evaluate the SimpleClass.hello in the E2E environment
        result = runner.eval_ruby(<<~RUBY)
          begin
            res = SimpleClass.hello
            js_eval("global.evaluationResult = '" + res.to_s + "'")
          rescue => e
            js_eval("global.evaluationResult = 'Error: ' + " + JSON.generate(e.message.to_s))
          end
        RUBY

        # Assert that the bootstrapped mruby successfully resolved the constant, loaded, and called
        # the method
        assert_equal("world", result)
      ensure
        if ($! || ENV["DEBUG"]) && runner
          runner.logs.each do |log|
            puts("[mruby log] #{log["value"]}")
          end
        end
      end
    end
  end
end
