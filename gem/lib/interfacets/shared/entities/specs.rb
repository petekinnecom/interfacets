# frozen_string_literal: true

module Interfacets
  module Shared
    module Entities
      module Specs
        # I would like to use Object.new for object equality here, however,
        # in the intergration tests, our shared code gets evaled on the frontend
        # and again on the backend (for now). For that reason, we cannot use
        # object equality because the constant will be overridden.
        NOT_PASSED = :interfacets__not_passed_flag
        ANY = :interfacets__any_flag

        module Acceptable
          def accepted_by?(role)
            standardized_accepted_by == ANY || standardized_accepted_by.include?(role)
          end

          def standardized_accepted_by
            @standardized_accepted_by ||= (
              if accepted_by == ANY
                ANY
              else
                Array(accepted_by).map(&:to_s)
              end
            )
          end
        end

        class Action
          include(Acceptable)

          # patch:     the event is an overlay of server state onto a live
          #            entity rather than a full replacement. It is merged
          #            without checkpointing (so local edits stay dirty),
          #            applies to the entity at the event's nesting, keeps
          #            unsaved drafts, tolerates unknown ids, and uses the
          #            `merge(attr, :patch)` / `protect_during_patch` rules.
          # stateless: the serialized request carries only the root's identity,
          #            not its attributes, so the receiver does not overwrite
          #            its own state with the sender's.
          # replies:   (server actions) the receiver answers the request with
          #            an event of the same action carrying `in_reply_to`.
          #            `for_reply` is the view of the action used for that
          #            event: accepted by `reply_accepted_by`, patch-like if
          #            `reply_patch`, and dispatching the `after(:name)` hooks
          #            instead of the action itself.
          attr_reader(
            :name,
            :accepted_by,
            :only_if_valid,
            :invalidates,
            :reply_accepted_by,
            :patch,
            :stateless,
            :reply_patch,
            :reply
          )
          def initialize(
            name:,
            accepted_by:,
            only_if_valid:,
            invalidates: nil,
            patch: false,
            stateless: false,
            reply_accepted_by: nil,
            reply_patch: false,
            reply: false
          )
            @name = name
            @accepted_by = accepted_by
            @only_if_valid = only_if_valid
            @invalidates = Array(invalidates).map(&:to_sym)
            @patch = patch
            @stateless = stateless
            @reply_accepted_by = reply_accepted_by
            @reply_patch = reply_patch
            @reply = reply
          end

          def patch?
            patch
          end

          def stateless?
            stateless
          end

          def reply?
            reply
          end

          def replies?
            !reply_accepted_by.nil?
          end

          def for_reply
            Action.new(
              name:,
              accepted_by: reply_accepted_by,
              only_if_valid: false,
              patch: reply_patch,
              reply: true
            )
          end

          # Names under which `merge(attr, *events)` rules apply to this action.
          # A reply uses `merge(attr, :name, reply: true)`, then `:patch`
          # (if the reply is patch-like), then `merge(attr, :reply)`.
          def merge_events
            if reply?
              events = ["reply:#{name}", :"reply:#{name}"]
              events.push("patch", :patch) if patch?
              events.push("reply", :reply)
            else
              events = [name.to_s, name.to_sym]
              events.push("patch", :patch) if patch?
            end
            events
          end

          def type
            :action
          end

          def dispatch(entity)
            return if only_if_valid && !entity.valid?

            if reply?
              entity
                .class
                .after_hooks
                .fetch(name, [])
                .each { entity.instance_exec(&_1) }
            else
              entity.send(name)
            end
          end
        end

        class Accessor
          include(Acceptable)

          attr_reader(:name, :accepted_by)
          def initialize(name:, accepted_by:)
            @name = name
            @accepted_by = accepted_by
          end

          def type
            :accessor
          end
        end

        class Association
          include(Acceptable)

          attr_reader(
            :type,
            :polymorphic_key,
            :klasses
          )

          # Whether the parent's validation includes this association's
          # children. Defaults to true for references and collections.
          def validated?
            @validated.nil? ? [:reference, :collection].include?(type) : @validated
          end

          attr_reader(
            :name,
            :accepted_by,
            :klass,
            :getter,
            :setter,
            :builder,
            :parent,
            :identifier,
            :on_missing
          )
          def initialize(parent:, name:)
            @parent = parent
            @name = name
            @accepted_by = Entities::Specs::ANY
            @getter = -> { store.send(name) }
            @setter = ->(val) { store.send("#{name}=", val) }
            @builder = ->() { store.association(name).build }
            @identifier = "id"
            @on_missing = :raise

            @klass = Class.new(Entity) do
              define_singleton_method(:name) { "#{parent.name}.#{name}" }
            end
          end

          def apply(
            accepted_by: NOT_PASSED,
            getter: NOT_PASSED,
            setter: NOT_PASSED,
            builder: NOT_PASSED,
            identifier: NOT_PASSED,
            mod: nil,
            type: NOT_PASSED,
            polymorphic_key: NOT_PASSED,
            on_missing: NOT_PASSED,
            validated: NOT_PASSED,
            &block
          )
            @accepted_by = Array(accepted_by).map(&:to_s) unless accepted_by == NOT_PASSED
            @getter = getter unless getter == NOT_PASSED
            @setter = setter unless setter == NOT_PASSED
            @builder = builder unless builder == NOT_PASSED
            @identifier = identifier.to_s unless identifier == NOT_PASSED
            @polymorphic_key = polymorphic_key.to_s unless polymorphic_key == NOT_PASSED
            @on_missing = on_missing unless on_missing == NOT_PASSED
            @validated = validated unless validated == NOT_PASSED

            if type && type != NOT_PASSED
              type = type.to_sym
              unless [:reference, :collection].include?(type)
                raise(
                  ArgumentError.new(
                    "invalid association type: #{type.inspect}"
                  )
                )
              end

              if @type && type != @type
                raise(
                  ArgumentError.new(
                    "invalid association cannot change type"
                  )
                )
              end

              @type = type
            end

            if mod.is_a?(Hash)
              @klasses ||= {}
              parent_name = parent.name
              assoc_name = name
              mod.each do |k, m|
                klasses[k.to_s] ||= Class.new(klass) do
                  define_singleton_method(:name) { "#{parent_name}.#{assoc_name}.#{k}" }
                end
                klasses[k.to_s].include(m)
              end
            else
              klass.include(mod) if mod
              klass.class_exec(&block) if block
            end
          end

          def klass_for(value)
            if klasses && polymorphic_key
              key = polymorphic_key
              type_val = (
                if value.respond_to?(key)
                  value.send(key)
                         elsif value.respond_to?(:attributes) &&
                               value.attributes.respond_to?(:key?) &&
                               value.attributes.key?(key)
                           value.attributes[key]
                         elsif value.is_a?(Hash)
                           value[key] || value[key.to_sym]
                         end
              )
              return klass if type_val.nil? || type_val.to_s.empty?

              klasses.fetch(type_val.to_s) do
                raise(
                  ArgumentError.new(
                    "Unknown polymorphic type #{type_val.to_s.inspect} " \
                    "for association '#{name}' " \
                    "(known types: #{klasses.keys.join(", ")})"
                  )
                )
              end
            else
              klass
            end
          end

          def dup_for(new_parent)
            dup.tap do |new_spec|
              new_spec.instance_variable_set(:@parent, new_parent)
              new_spec.instance_variable_set(:@klass, Class.new(klass))
              if klasses
                new_klasses = klasses.transform_values { Class.new(_1) }
                new_spec.instance_variable_set(:@klasses, new_klasses)
              end
            end
          end

          def handler(entity)
            klass = (
              if type == :reference
                Handlers::Reference
              elsif type == :collection
                Handlers::Collection
              else
                raise(
                  "Type was never set for association #{parent.name}.#{name}"
                )
              end
            )

            klass.new(entity:, spec: self)
          end
        end

        class Merger
          attr_reader(:name, :block)
          def initialize(name:, block:)
            @name = name
            @block = block
          end

          def call(entity, value)
            block.call(entity, value)
          end
        end
      end
    end
  end
end
