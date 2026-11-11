# frozen_string_literal: true

module Facets
  module WasmLab
    # ActiveSupport::Concern style module (the client ships its own Concern).
    module Auditable
      extend(ActiveSupport::Concern)

      included do
        HookLog.record("included:#{name}")
      end

      class_methods do
        def audit_label
          "audited:#{name.split('::').last}"
        end
      end

      def audit_tag
        "tag-#{self.class.audit_label}"
      end
    end
  end
end
