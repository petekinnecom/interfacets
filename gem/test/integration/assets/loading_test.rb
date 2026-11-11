# frozen_string_literal: true

require_relative("./helper")

module Interfacets
  module Assets
    # Mirrors what the browser used to check in wasm_assets_system_test.rb, but
    # against the real mruby wasm without a browser. The fixtures in
    # assets_fixtures/loading are a copy of the wasm_lab facet classes: a class
    # tree whose files sort children before parents, module hooks, concerns and
    # cross-file constants.
    class LoadingTest < InterfacetsTest
      LAB = "Facets::WasmLab"

      def test_child_classes__resolve_methods_through_the_chain_when_loaded_before_ancestors
        assert_equal(
          {
            "sports" => "SportsCar with 4 wheels / ts:tag-audited:SportsCar",
            "car" => "Car with 4 wheels / ts:tag-audited:Car",
            "horns" => "beep/BEEP",
            "ancestors" => "SportsCar,Car,Vehicle,Timestamped,Auditable",
            "is_a" => "true/true/true",
          },
          eval_lab(<<~RUBY),
            car = #{LAB}::Car.new
            sports = #{LAB}::SportsCar.new
            {
              "sports" => #{LAB}::Summarizer.call(sports),
              "car" => #{LAB}::Summarizer.call(car),
              "horns" => car.horn + "/" + sports.horn,
              "ancestors" => #{LAB}::SportsCar.ancestors.first(5).map { |m| m.name.to_s.split("::").last }.join(","),
              "is_a" => [sports.is_a?(#{LAB}::Vehicle), #{LAB}::SportsCar < #{LAB}::Vehicle, #{LAB}::Auditable === sports].join("/"),
            }
          RUBY
        )
      end

      def test_cross_file_constants__resolve_regardless_of_load_order
        assert_equal(
          { "reader" => "correct_value", "top_speeds" => "300/120" },
          eval_lab(<<~RUBY),
            {
              "reader" => #{LAB}::AReader.read,
              "top_speeds" => #{LAB}::SportsCar.new.top_speed.to_s + "/" + #{LAB}::TopSpeed.for(#{LAB}::Car).to_s,
            }
          RUBY
        )
      end

      def test_concerns__work_with_class_methods_and_dependent_concerns
        assert_equal(
          { "class_methods" => "audited:SportsCar|ts" },
          eval_lab(<<~RUBY),
            { "class_methods" => #{LAB}::SportsCar.audit_label + "|" + #{LAB}::SportsCar.stamp_prefix }
          RUBY
        )
      end

      def test_module_hooks__apply_prepend_and_extend
        assert_equal(
          { "prepend" => "HELLO!", "extend" => "counted(Speaker)" },
          eval_lab(<<~RUBY),
            { "prepend" => #{LAB}::Speaker.new.speak, "extend" => #{LAB}::Speaker.counted_label }
          RUBY
        )
      end

      # MRI runs `inherited` once per direct subclass.
      def test_module_hooks__fire_once_and_inherited_hooks_are_replayed_after_bootstrap
        events = eval_lab(<<~RUBY)
          #{LAB}::SportsCar # make sure the tree is loaded
          #{LAB}::Speaker
          #{LAB}::HookLog.events.sort
        RUBY

        assert_equal(
          [
            "extended:#{LAB}::Speaker",
            "included:#{LAB}::Vehicle",
            "inherited:#{LAB}::Car>#{LAB}::SportsCar",
            "inherited:#{LAB}::Vehicle>#{LAB}::Car",
            "prepended:#{LAB}::Speaker",
          ],
          events,
        )
      end

      private

      # Evaluates a Ruby expression in mruby and returns its (JSON-able) value.
      def eval_lab(expression)
        runner = MrubyRunner.new(client_system_json("loading"))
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

      def client_system_json(fixture)
        server_bus = Server::Bus.new(
          root_url: "root_url",
          asset_paths: [File.expand_path(
            "../../assets_fixtures/#{fixture}",
            __dir__
          )],
        )
        H.j(
          server_bus.client_system_json(only_facets: false)
        )
      end
    end
  end
end
