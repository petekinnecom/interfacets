# frozen_string_literal: true

module Facets
  module WasmLab
    # Concern that depends on another concern (Auditable).
    module Timestamped
      extend(ActiveSupport::Concern)

      include(Auditable)

      class_methods do
        def stamp_prefix
          "ts"
        end
      end

      def stamp
        "#{self.class.stamp_prefix}:#{audit_tag}"
      end
    end
  end
end
