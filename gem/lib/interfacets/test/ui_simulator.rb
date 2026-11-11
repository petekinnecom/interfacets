# frozen_string_literal: true

module Interfacets
  module Test
    class UiSimulator
      TYPES = {
        inline: Js::InlineBus,
        nodo: Js::NodoBus,
        mruby_wasm: Js::NodoBus,
      }

      # The bus type used when none is given: the mruby/Nodo bus under NODO=1, otherwise inline.
      def self.default_type
        ENV.key?("NODO") ? :nodo : :inline
      end

      def self.new(type: default_type, **)
        type ||= default_type
        unless TYPES.keys.include?(type)
          raise(
            ArgumentError.new(
              "type: #{type.inspect} not allowed. Must be one of #{TYPES.keys}",
            ),
          )
        end

        super(type:, **).tap(&:system_json)
      end

      attr_reader(:facet_name)
      attr_reader(
        :bus,
        :router,
        :type,
        :contract_path,
        :validation
      )
      def initialize(
        bus:,
        router:,
        type:,
        contract_path: nil,
        validation: :strict
      )
        @bus = bus
        @type = type
        @router = router
        @contract_path = contract_path
        @validation = validation
      end

      # Serialize and deserialize to ensure proper data structure for JS
      def system_json
        @system_json ||= JSON.parse(
          bus.client_system_json(only_facets: type == :inline).to_json
        )
      end

      def visit(path)
        rendered = router.call(path).render
        @facet_name = rendered[:facet] || rendered["facet"]
        js.init(
          hydrated_facet: rendered,
        )
      end

      def patch(payload, facet_name: @facet_name, nesting: ["root"])
        facet = facet_name || @facet_name
        dispatch(
          "interfacets:api",
          {
            "facet" => facet,
            "action" => "patch",
            "nesting" => nesting,
            "payload" => payload,
          },
        )
      end

      def c(channel_id)
        js.handler(channel_id)
      end

      def dispatch(channel_id, event)
        js.dispatch(channel_id, event)
      end

      def url
        c("url")
      end

      def dom
        c("dom")
      end

      def timers
        c("timer")
      end

      def pubsub
        c("pubsub")
      end

      def audio
        c("audio")
      end

      private

      def js
        @js ||= (
          validation_engine = (
            if contract_path
              ValidationEngine.new(
                ComponentRegistry.load(contract_path),
                validation_mode: validation,
              )
            end
          )

          js_api = Test::Js::Receivers::Api.new(
            name: "interfacets:api",
            router:
          )
          js_react = Test::Js::Receivers::React.new(
            name: "dom",
            validation_engine:
          )
          js_url = Test::Js::Receivers::Url.new(name: "url", router:)
          js_timer = Test::Js::Receivers::Timer.new(name: "timer")
          js_pubsub = Test::Js::Receivers::Pubsub.new(name: "pubsub")
          js_audio = Test::Js::Receivers::Audio.new(name: "audio")
          receivers = [js_api, js_react, js_url, js_timer, js_pubsub, js_audio]

          TYPES
            .fetch(type)
            .new(
              receiver_index: receivers.to_h { [_1.name, _1] },
              client_system_json: system_json,
            )
        )
      end
    end
  end
end
