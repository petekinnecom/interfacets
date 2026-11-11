# frozen_string_literal: true

require_relative("./helper")

module Interfacets
  module Assets
    class ComplexTest < InterfacetsTest
      def test_autoloading__resolves_complex_inheritance
        runner = nil
        server_bus = Server::Bus.new(
          root_url: "root_url",
          asset_paths: [File.expand_path(
            "../../assets_fixtures/complex",
            __dir__
          )],
        )

        # Generate E2E client system JSON
        client_system_json = H.j(
          server_bus.client_system_json(only_facets: false)
        )

        # Instantiate a fresh mruby environment
        runner = MrubyRunner.new(client_system_json)

        result = runner.eval_ruby(<<~RUBY)
          begin
            instance = ChildClass.new
            inherited_hook_fired = ChildClass.instance_variable_get(:@inherited_hook_fired)

            js_code = "global.evaluationResult = { child_method: '" + instance.child_method.to_s + "', base_method: '" + instance.base_method.to_s + "', module_method: '" + instance.module_method.to_s + "', inherited_hook_fired: " + (!!inherited_hook_fired).to_s + " }"
            js_eval(js_code)
          rescue => e
            js_eval("global.evaluationResult = 'Error: ' + " + JSON.generate(e.message.to_s))
          end
        RUBY

        # Assertions
        assert_kind_of(

          Hash,

          result,
          "Evaluation returned error or unexpected type: #{result.inspect}"

        )
        assert_equal(
          "from child",
          result["child_method"]
        )
        assert_equal(
          "from base",
          result["base_method"]
        )
        assert_equal(
          "from module",
          result["module_method"]
        )
        assert_equal(

          true,

          result["inherited_hook_fired"],
          "Inherited hook did not fire correctly on BaseClass"

        )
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
