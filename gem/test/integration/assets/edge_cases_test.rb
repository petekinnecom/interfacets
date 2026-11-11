# frozen_string_literal: true

require_relative("./helper")

module Interfacets
  module Assets
    # Loader behavior outside the happy path, against the real mruby wasm.
    class EdgeCasesTest < InterfacetsTest
      def test_anonymous_classes__can_be_created_and_subclassed_after_bootstrap
        code = <<~RUBY
          anon = Class.new(SimpleClass)
          sub = Class.new(anon)
          sub.hello + "/" + sub.class.name
        RUBY
        assert_equal(
          "world/Class",
          eval_ruby_value(code)
        )
      end

      def test_missing_constant__raises_name_error
        code = <<~RUBY
          begin
            DefinitelyNotDefined
            "no error"
          rescue NameError => e
            e.class.name
          end
        RUBY
        assert_equal(
          "NameError",
          eval_ruby_value(code)
        )
      end

      def test_loader__is_done_bootstrapping_and_knows_loaded_paths
        code = <<~RUBY
          loader = Interfacets::Client::Assets.loader
          path = loader.assets.fetch("const_map").fetch("SimpleClass").first
          [loader.bootstrapping?, loader.path_loaded?(path)].join("/")
        RUBY
        assert_equal(
          "false/true",
          eval_ruby_value(code)
        )
      end

      private

      def eval_ruby_value(expression)
        server_bus = Server::Bus.new(
          root_url: "root_url",
          asset_paths: [File.expand_path(
            "../../assets_fixtures/simple",
            __dir__
          )],
        )
        runner = MrubyRunner.new(
          H.j(
            server_bus.client_system_json(only_facets: false)
          )
        )
        result = runner.eval_ruby(<<~RUBY)
          begin
            value = begin
          #{expression}
            end
            js_eval("global.evaluationResult = " + JSON.generate(value))
          rescue => e
            js_eval("global.evaluationResult = 'Error: ' + " + JSON.generate(e.class.name.to_s + ": " + e.message.to_s))
          end
        RUBY
        flunk(result) if result.is_a?(String) && result.start_with?("Error: ")
        result
      ensure
        if ($! || ENV["DEBUG"]) && runner
          runner.logs.each { |log| puts("[mruby log] #{log["value"]}") }
        end
      end
    end
  end
end
