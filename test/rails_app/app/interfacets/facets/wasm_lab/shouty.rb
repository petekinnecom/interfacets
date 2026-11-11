# frozen_string_literal: true

module Facets
  module WasmLab
    module Shouty
      def self.prepended(base)
        HookLog.record("prepended:#{base.name}")
      end

      def speak
        "#{super.upcase}!"
      end
    end
  end
end
