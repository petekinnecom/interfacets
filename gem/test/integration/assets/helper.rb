# frozen_string_literal: true

require_relative("../../test_helper")
require("nodo")

module Interfacets
  module Assets
    class MrubyRunner < Nodo::Core
      import(
        app: File.expand_path(
          "../../wasm/assets_test_runner.mjs",
          __dir__
        )
      )

      def initialize(client_system_json)
        super()
        @client_system_json = client_system_json
      end

      def eval_ruby(code)
        boot
        js_execute_ruby(code)
      end

      def logs
        boot
        js_get_logs
      end

      def boot
        @booted ||= (js_init(@client_system_json) || true)
      end

      function(:js_init, <<~JS)
        async (clientSystemJson) => {
          await app.init(clientSystemJson);
        }
      JS

      function(:js_execute_ruby, <<~JS)
        (code) => app.executeRuby(code)
      JS

      function(:js_get_logs, <<~JS)
        () => app.getLogs()
      JS
    end
  end
end
