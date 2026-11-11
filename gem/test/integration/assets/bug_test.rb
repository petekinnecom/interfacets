# frozen_string_literal: true

require_relative("./helper")

module Interfacets
  module Assets
    class BugTest < InterfacetsTest
      def test_constant__autoloads_standard_constants
        runner = nil
        server_bus = Server::Bus.new(
          root_url: "root_url",
          asset_paths: [File.expand_path(
            "../../assets_fixtures/bug",
            __dir__
          )],
        )

        # Generate E2E client system JSON
        client_system_json = H.j(
          server_bus.client_system_json(only_facets: false)
        )

        # Instantiate a fresh mruby environment
        runner = MrubyRunner.new(client_system_json)

        # Evaluate and verify if accessing a standard constant triggers autoloading successfully
        result = runner.eval_ruby(<<~RUBY)
          begin
            res = DependentClass.value
            js_eval("global.evaluationResult = '" + res.to_s + "'")
          rescue => e
            js_eval("global.evaluationResult = 'Error: ' + " + JSON.generate(e.message.to_s))
          end
        RUBY

        # This will fail with NameError before the fix!
        assert_equal("correct_value", result)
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
