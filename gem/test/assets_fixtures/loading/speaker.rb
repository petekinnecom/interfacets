# frozen_string_literal: true

module Facets
  module WasmLab
    class Speaker
      prepend(Shouty)
      extend(Counted)

      def speak
        "hello"
      end
    end
  end
end
