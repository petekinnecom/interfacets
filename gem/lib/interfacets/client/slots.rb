# frozen_string_literal: true

module Interfacets
  module Client
    class Slots
      attr_reader(
        :c,
        :slots_hash,
        :declared,
        :main_nodes
      )
      def initialize(c:, slots_hash:, declared:, main_nodes:)
        @c = c
        @slots_hash = slots_hash
        @declared = declared
        @main_nodes = main_nodes
      end

      # rubocop:disable Style/ArgumentsForwarding, Naming/BlockForwarding
      def render(name, *args, **opts, &block)
        name = name.to_sym
        unless name == :main || declared.include?(name)
          raise(
            ArgumentError.new(
              "Unknown slot :#{name} (declared slots: #{declared.join(", ")})"
            )
          )
        end

        if name == :main && !slots_hash.key?(:main)
          c.apply(main_nodes) if main_nodes
        else
          slot = slots_hash[name]
          slot.call(*args, **opts, &block) if slot
        end
      end
      # rubocop:enable Style/ArgumentsForwarding, Naming/BlockForwarding

      def has?(name)
        name = name.to_sym
        slots_hash.key?(name) || (name == :main && !main_nodes.nil? && !main_nodes.empty?)
      end
    end
  end
end
