# frozen_string_literal: true

module Facets
  module WasmLab
    module Counted
      def self.extended(base)
        HookLog.record("extended:#{base.name}")
      end

      def counted_label
        "counted(#{name.split('::').last})"
      end
    end
  end
end
