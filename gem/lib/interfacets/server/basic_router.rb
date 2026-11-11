# frozen_string_literal: true

module Interfacets
  module Server
    class BasicRouter
      # Raised when no configured path (and no default) matches the url.
      class NotFound < RuntimeError; end

      class Evaluator
        attr_reader(:bus)
        def initialize(bus:)
          @bus = bus
        end

        def call(klass:, id:, query:, resolved_path:)
          klass
            .server_entity_class
            .find_for_basic_routing(id, query:, bus:)
            .tap { _1.entity.api_path = resolved_path }
        end
      end

      attr_reader(:paths, :bus, :default)
      def initialize(bus:, paths:, default: nil)
        @bus = bus
        @paths = paths
        @default = default
      end

      def call(url, query: {})
        path = normalize(url)
        route_path, id, resolved_path = route_for(path)

        evaluator.call(
          klass: klass_for(route_path),
          id:,
          query:,
          resolved_path:
        )
      end

      # Returns [configured path, record id, resolved path]
      def route_for(path)
        if path.nil? && default
          [default, nil, default]
        elsif normalized_paths.key?(path)
          [path, nil, path]
        else
          *parts, id = path.split("/")
          base_path = parts.join("/")

          if normalized_paths.key?(base_path)
            [base_path, id, path]
          elsif default
            [default, nil, default]
          else
            raise(
              NotFound.new("unhandled route: #{path}")
            )
          end
        end
      end

      def evaluator
        @evaluator ||= Evaluator.new(bus:)
      end

      def klass_for(path)
        val = normalized_paths.fetch(normalize(path))

        (val.is_a?(String) ? Object.const_get(val) : val)
      end

      def normalized_paths
        @normalized_paths ||= (
          paths
            .transform_keys { normalize(_1) }
        )
      end

      def normalize(path)
        path
          &.sub(/^#{bus.root_url}/, "/")
          &.sub(/^/, "/")
          &.sub(%r{^/*}, "/")
        end
    end
  end
end
