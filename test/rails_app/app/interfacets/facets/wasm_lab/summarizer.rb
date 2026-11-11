# frozen_string_literal: true

module Facets
  module WasmLab
    class Summarizer
      def self.call(vehicle)
        "#{vehicle.describe} / #{vehicle.stamp}"
      end
    end
  end
end
