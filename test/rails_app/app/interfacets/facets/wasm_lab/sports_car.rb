# frozen_string_literal: true

module Facets
  module WasmLab
    # File sorts after car.rb but before vehicle.rb: the child is defined
    # before its ancestors' bodies are evaluated.
    class SportsCar < Car
      def horn
        super.upcase
      end

      def top_speed
        TopSpeed.for(self.class)
      end
    end
  end
end
