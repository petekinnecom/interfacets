# frozen_string_literal: true

require("active_support/all")
require("ostruct")

module Interfacets
  module Server
    class Registry
      class Channel
        attr_reader(:facet)

        attr_reader(:registry)
        def initialize(registry:)
          @registry = registry
        end

        def render_facet(in_reply_to:)
          facet.render(in_reply_to:)
        end

        def rendered?
          facet
        end

        def render(klass, store)
          @facet = registry.build(klass, store)
        end
      end

      def build(name, store)
        facet = name.is_a?(Module) ? name : Object.const_get(name)
        if facet.name.nil?
          raise(
            ArgumentError.new(
              "Facet #{facet.inspect} must be a named module: " \
                "the client looks facets up by constant name"
            )
          )
        end

        Api.new(
          registry: self,
          name:,
          entity: (
            facet
              .server_entity_class
              .new(
                store: store.is_a?(Hash) ? OpenStruct.new(store) : store,
                nesting: "root",
                parent: nil,
                channel: Channel.new(registry: self)
              )
          )
        )
      end
    end
  end
end
