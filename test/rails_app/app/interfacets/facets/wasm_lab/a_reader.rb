# frozen_string_literal: true

module Facets
  module WasmLab
    # Sorts before value_holder.rb; the constant it reads lives in a later file.
    class AReader
      def self.read
        ValueHolder::MY_VALUE
      end
    end
  end
end
