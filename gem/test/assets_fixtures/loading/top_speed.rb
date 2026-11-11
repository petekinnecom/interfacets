# frozen_string_literal: true

module Facets
  module WasmLab
    class TopSpeed
      SPEEDS = { "SportsCar" => 300 }
      DEFAULT = 120

      def self.for(klass)
        SPEEDS.fetch(
          klass
            .name
            .split("::")
            .last,
          DEFAULT
        )
      end
    end
  end
end
