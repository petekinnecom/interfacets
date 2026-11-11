# frozen_string_literal: true

module Interfacets
  module Client
    class Template
      RESERVED_SLOTS = %i[render capture slots evaluator call]

      class << self
        def slot(name)
          name = name.to_sym
          if RESERVED_SLOTS.include?(name)
            raise(
              ArgumentError.new(
                "Slot name :#{name} is reserved"
              )
            )
          end

          (@declared_slots ||= []) << name
          define_method(name) do |&block|
            slots[name] = block
          end
        end

        def declared_slots
          inherited = superclass == Object ? [] : superclass.declared_slots
          inherited + (@declared_slots || [])
        end

        # rubocop:disable Style/ArgumentsForwarding, Naming/BlockForwarding
        def render(evaluator, c, **props, &block)
          instance = new(evaluator, c)
          instance.call(
            c,
            slots: instance.capture(&block),
            **props
          )
        end

        def create(evaluator, c, slots: [], &block)
          klass = Class.new(self)
          Array(slots).each { klass.slot(_1) }
          klass.new(evaluator, c).capture(&block)
        end
        # rubocop:enable Style/ArgumentsForwarding, Naming/BlockForwarding
      end

      attr_reader(:slots, :evaluator, :c)
      def initialize(evaluator, c)
        @evaluator = evaluator
        @c = c
        @slots = {}
      end

      # rubocop:disable Style/ArgumentsForwarding, Naming/BlockForwarding
      def render(target, **opts, &block)
        evaluator.render(target, **opts, &block)
      end

      def channel(name, **opts, &block)
        evaluator.channel(name, **opts, &block)
      end
      # rubocop:enable Style/ArgumentsForwarding, Naming/BlockForwarding

      def capture(&block)
        main_nodes = nil
        if block
          # `capture` absorbs any direct `c.div` calls.
          # Slot definitions (`s.header {}`) are just procs and aren't executed yet.
          main_nodes = c.capture { block.call(self) }
        end

        Interfacets::Client::Slots.new(
          c:,
          slots_hash: slots,
          declared: self.class.declared_slots,
          main_nodes:
        )
      end

      def main(&block)
        slots[:main] = block
      end

      def call(c, slots:, **props)
        raise(NotImplementedError)
      end
    end
  end
end
