# frozen_string_literal: true

require_relative("./helper")

module Interfacets
  module Assets
    # The client OpenStruct port, against the real mruby wasm.
    class OpenStructTest < InterfacetsTest
      def test_open_struct__dynamic_accessors_index_access_and_delete_field
        code = <<~RUBY
          os = OpenStruct.new(name: "ada", "age" => 36)
          os.email = "ada@example.com"
          os[:team] = "core"
          had_team = os.respond_to?(:team)
          os.delete_field(:team)
          [os.name, os.age, os.email, os[:name], os["age"], os.missing.inspect, had_team, os.team.inspect].join("/")
        RUBY
        assert_equal(
          "ada/36/ada@example.com/ada/36/nil/true/nil",
          eval_ruby_value(code)
        )
      end

      def test_open_struct__to_h_and_each_pair
        code = <<~RUBY
          os = OpenStruct.new(name: "ada", age: 36, email: "ada@example.com")
          pairs = []
          os.each_pair { |k, v| pairs << "\#{k}=\#{v}" }
          [os.to_h.keys.sort.join(","), pairs.sort.join(",")].join("/")
        RUBY
        assert_equal(
          "age,email,name/age=36,email=ada@example.com,name=ada",
          eval_ruby_value(code)
        )
      end

      def test_open_struct__equality_compares_contents
        code = <<~RUBY
          a = OpenStruct.new(name: "ada", age: 36)
          [
            a == OpenStruct.new(name: "ada", age: 36),
            a == OpenStruct.new(name: "ada", age: 37),
            a == { name: "ada", age: 36 },
            a.eql?(OpenStruct.new(name: "ada", age: 36)),
            a.eql?(OpenStruct.new(name: "bob", age: 36)),
          ].join("/")
        RUBY
        assert_equal(
          "true/false/false/true/false",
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
