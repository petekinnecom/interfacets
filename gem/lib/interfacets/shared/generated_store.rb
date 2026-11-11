# frozen_string_literal: true

module Interfacets
  module Shared
    class GeneratedStore
      class Constructor
        def self.call(entity_class, klasses: nil)
          klass = Class.new(GeneratedStore) do
            define_singleton_method(:name) { "#{entity_class.name}.GeneratedStore" }
          end

          all_accessors = entity_class.accessors.dup
          all_associations = entity_class.associations.dup
          all_actions = entity_class.actions.dup

          if klasses
            klasses.values.each do |sub|
              all_accessors.merge!(sub.accessors)
              all_associations.merge!(sub.associations)
              all_actions.merge!(sub.actions)
            end
          end

          all_accessors.each_key { klass.accessor(_1) }

          all_associations.each do |name, spec|
            sub_klasses = spec.respond_to?(:klasses) ? spec.klasses : nil
            sub_class = call(
              spec.klass,
              klasses: sub_klasses
            )

            if spec.respond_to?(:polymorphic_key) && spec.polymorphic_key &&
               spec.polymorphic_key != Entities::Specs::NOT_PASSED.to_s
              sub_klasses&.each do |type, sub_facet|
                next if sub_facet.accessors.key?(spec.polymorphic_key.to_s)

                raise(
                  ArgumentError.new(
                    "Polymorphic type #{type.inspect} of association '#{name}' must declare " \
                    "accessor(:#{spec.polymorphic_key}) (the polymorphic_key), " \
                    "or the client cannot pick its facet"
                  )
                )
              end
              sub_class.accessor(spec.polymorphic_key)
            end

            if spec.type == :reference
              klass.association(name, klass: sub_class)
            else
              klass.collection(name, klass: sub_class)
            end
          end

          all_actions.each_key do |name|
            klass.define_method(name) do |entity:|
              Client::System
                .current_bus
                .channel("interfacets:api")
                .builder
                .submit(
                  name,
                  nesting: entity.entity_nesting
                )
            end
          end

          klass
        end
      end

      class Association
        attr_reader(:store, :spec)
        def initialize(store:, spec:)
          @store = store
          @spec = spec
        end

        def build
          if spec.type == :reference
            value = spec.klass.new
            store.send("#{spec.name}=", value)
            value
          else
            value = spec.klass.new
            items = store.send(spec.name)
            if items.nil?
              store.send("#{spec.name}=", [value])
            else
              items << value
            end

            value
          end
        end
      end

      class Spec
        attr_reader(:name, :klass, :type)
        def initialize(name:, klass:, type:)
          @name = name
          @klass = klass
          @type = type
        end
      end

      class << self
        # rubocop:disable Style/ArgumentsForwarding, Naming/BlockForwarding
        def construct(*args, **opts, &block)
          Constructor.call(*args, **opts, &block)
        end
        # rubocop:enable Style/ArgumentsForwarding, Naming/BlockForwarding

        def accessor(name)
          name = name.to_s

          define_method(name) do
            attributes[name]
          end

          define_method("#{name}=") do |val|
            attributes[name] = val
          end
        end

        def association(name, klass:, type: :reference)
          name = name.to_s

          associations[name] = Spec.new(
            name:,
            klass:,
            type:,
          )

          define_method(name) do
            attributes[name]
          end

          define_method("#{name}=") do |val|
            attributes[name] = val
          end
        end

        # rubocop:disable Style/ArgumentsForwarding
        def collection(*args, **opts)
          association(
            *args,
            **opts,
            type: :collection
          )
        end
        # rubocop:enable Style/ArgumentsForwarding

        def associations
          @associations ||= {}
        end
      end

      attr_accessor(:attributes)
      def initialize
        @attributes = {
          "internal_entity_id" => SecureRandom.uuid
        }
      end

      def ==(other)
        attributes == other.attributes
      end

      def association(name)
        @association_handlers ||= (
          self
            .class
            .associations
            .map { |name, spec| [name, Association.new(store: self, spec:)] }
            .to_h
        )

        @association_handlers.fetch(name.to_s)
      end
    end
  end
end
