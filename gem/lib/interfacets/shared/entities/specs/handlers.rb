# frozen_string_literal: true

module Interfacets
  module Shared
    module Entities
      module Specs
        module Handlers
          class Base
            attr_reader(:entity, :spec, :cache)
            def initialize(entity:, spec:)
              @entity = entity
              @spec = spec
              @cache = {}
            end

            def unwrap(value)
              if value.is_a?(Entity)
                value.store
              elsif value.is_a?(Array)
                value.map { unwrap(_1) }
              else
                value
              end
            end

            def wrap(value)
              if value.is_a?(Entity)
                cache[value.store.object_id] = value # rubocop:disable Lint/HashCompareByIdentity
                value
              elsif cache[value.object_id] # rubocop:disable Lint/HashCompareByIdentity
                cache[value.object_id] # rubocop:disable Lint/HashCompareByIdentity
              elsif value
                cache[value.object_id] = spec.klass_for(value).new( # rubocop:disable Lint/HashCompareByIdentity
                  store: value.is_a?(Hash) ? OpenStruct.new(value) : value,
                  nesting: spec.name,
                  parent: entity
                )
              end
            end

            private

            def build_value(attributes)
              value = unwrap(
                if spec.builder && spec.builder.arity != 0
                  entity.instance_exec(attributes, &spec.builder)
                else
                  entity.instance_exec(&spec.builder)
                end
              )
              # The attributes go on first because they may carry the polymorphic type that
              # `wrap` needs to pick the facet. `on_build` then runs on that entity, and the
              # attributes are applied again so explicit values win over its initial ones.
              assign_attributes(value, attributes)
              built = wrap(value)
              built.on_build
              assign_attributes(value, attributes)
              # Initial values are the baseline, not edits: nothing is dirty, so no validation
              # error is shown for them until the user changes or touches a field.
              built.checkpoint!
              value
            end

            def assign_attributes(value, attributes)
              attributes.each do |name, val|
                value.send("#{name}=", val) if value.respond_to?("#{name}=")
              end
            end
          end

          class Reference < Base
            def collection?
              false
            end

            def reference?
              true
            end

            def get
              wrap(
                entity.instance_exec(&spec.getter)
              )
                .tap {
                  @cache = {}
                  cache[_1.store.object_id] = _1 if _1 # rubocop:disable Lint/HashCompareByIdentity
                }
            end

            def set(val)
              cache[val.store.object_id] = val if val.is_a?(Entity) # rubocop:disable Lint/HashCompareByIdentity
              entity.instance_exec(unwrap(val), &spec.setter)
              wrap(val)
            end

            def build(**attributes)
              value = build_value(attributes)

              wrap(value)
            end
          end

          class Collection < Base
            def collection?
              true
            end

            def reference?
              false
            end

            def get
              values = entity.instance_exec(&spec.getter) || []

              CollectionProxy
                .new(
                  values,
                  wrap: ->(val) { wrap(val) },
                  unwrap: ->(val) { unwrap(val) },
                  entity: entity,
                  name: spec.name,
                )
                .tap { |entities|
                  @cache = entities.map { [_1.store.object_id, _1] }.to_h
                }
            end

            def set(val)
              val.each do |item|
                cache[item.store.object_id] = item if item.is_a?(Entity) # rubocop:disable Lint/HashCompareByIdentity
              end

              entity.instance_exec(unwrap(val), &spec.setter)
            end

            def build(**attributes)
              value = build_value(attributes)

              items = entity.instance_exec(&spec.getter)

              if items.nil?
                set([value])
              elsif !items.include?(value)
                items << value
              end

              wrap(value)
            end
          end
        end
      end
    end
  end
end
