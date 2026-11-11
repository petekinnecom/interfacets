# frozen_string_literal: true

module Interfacets
  module Shared
    module EntityDsl
      extend(ActiveSupport::Concern)

      # Instance methods the framework calls on every entity. Declaring an accessor,
      # association or action with one of these names would silently replace the
      # method and break the bus (e.g. `accessor(:store)`), so the DSL rejects them.
      RESERVED_NAMES = %w[
        store parent changeset changed? checkpoint! revert! record entity_role root invalidate!
        entity_nesting entity_at association on_build
        errors touched? touch! untouched! submitted? submitted! reset_submission!
        errors_if_changed valid? validate validated_children merge_record_errors
      ]

      included do |base|
        if base.respond_to?(:inherit_attributes)
          base.inherit_attributes(self)
        end
      end

      class_methods do
        attr_accessor(:manifest)

        def entity_role(name = nil)
          if name
            @entity_role = name.to_s
          else
            @entity_role
          end
        end

        def inheritable_attributes
          {
            accessors:,
            actions:,
            after_hooks:,
            mergers:,
            entity_role: @entity_role,
            associations:,
            validators:
          }
        end

        def inherit_attributes(parent)
          return unless parent.respond_to?(:inheritable_attributes)
          attrs = parent.inheritable_attributes
          @accessors = attrs[:accessors].dup.merge(accessors)
          @actions = attrs[:actions].dup.merge(actions)
          @after_hooks = (
            attrs[:after_hooks]
              .to_h { |k, v|
                [k, v.dup]
              }
              .merge(after_hooks) { |_, inherited, own| inherited + own }
          )
          @mergers = attrs[:mergers].dup.merge(mergers)
          @entity_role ||= attrs[:entity_role]

          attrs[:associations].each do |name, spec|
            associations[name] ||= spec.dup_for(self)
          end

          @validators = (attrs[:validators].dup + validators).uniq
        end

        # `merge(attr, :save)` applies to the request, `merge(attr, :save, reply: true)`
        # to the reply to that request, `merge(attr, :reply)` to every reply,
        # `merge(attr, :patch)` to every patch-like event.
        def merge(name, *events, reply: false, &block)
          spec = Entities::Specs::Merger.new(
            name:,
            block:
          )

          target = (mergers[name.to_s] ||= {})

          if events.empty?
            target[:default] = spec
            target["default"] = spec
          else
            events.each do |event|
              key = reply ? "reply:#{event}" : event.to_s
              target[key.to_sym] = spec
              target[key] = spec
            end
          end
        end

        def protect_during_patch(*attribute_names)
          attribute_names.each do |attr_name|
            merge(attr_name, :patch) do |entity, server_val|
              entity.send("#{attr_name}=", server_val) unless entity.changed?(attr_name)
            end
          end
        end

        def reject_reserved_name!(name, kind)
          return unless RESERVED_NAMES.include?(name.to_s)

          raise(
            ArgumentError.new(
              "#{kind} name '#{name}' is reserved: it is an Interfacets::Shared::Entity method " \
                "(reserved names: #{RESERVED_NAMES.join(", ")})"
            )
          )
        end

        def accessor(
          name,
          getter: nil,
          setter: nil,
          accepted_by: Entities::Specs::ANY
        )
          name = name.to_s
          reject_reserved_name!(name, "Accessor")
          accessors[name] = Entities::Specs::Accessor.new(name:, accepted_by:)

          setter ||= ->(val) {
            if store.respond_to?("#{name}=")
              store.send("#{name}=", val)
            else
              instance_variable_set("@#{name}", val)
            end
          }

          getter ||= -> {
            if store.respond_to?(name)
              store.send(name)
            elsif instance_variable_defined?("@#{name}")
              instance_variable_get("@#{name}")
            end
          }

          define_method(name, &getter)
          define_method("#{name}=", &setter)
        end

        # rubocop:disable Style/ArgumentsForwarding, Naming/BlockForwarding
        def association(name, mod = nil, **spec_params, &block)
          name = name.to_s
          reject_reserved_name!(name, "Association")
          associations[name] ||= Entities::Specs::Association.new(parent: self, name: name)
          associations[name].apply(mod:, **spec_params, &block)

          define_method(name) do
            association(name).get
          end

          define_method("#{name}=") do |val|
            association(name).set(val)
          end
        end
        # rubocop:enable Style/ArgumentsForwarding, Naming/BlockForwarding

        # rubocop:disable Style/ArgumentsForwarding, Naming/BlockForwarding
        def reference(*args, **opts, &block)
          association(
            *args,
            **opts, type: :reference,
            &block
          )
        end
        # rubocop:enable Style/ArgumentsForwarding, Naming/BlockForwarding

        # rubocop:disable Style/ArgumentsForwarding, Naming/BlockForwarding
        def collection(*args, **opts, &block)
          association(
            *args,
            **opts, type: :collection,
            &block
          )
        end
        # rubocop:enable Style/ArgumentsForwarding, Naming/BlockForwarding

        # Declares an action the client asks the server to run. The server
        # answers with an event of the same action carrying `in_reply_to`.
        # `reply:` holds options for that reply (`reply: { patch: true }` merges
        # it as a patch). Run code when the reply arrives with
        # `after(:name) { ... }`.
        def server_action(name, only_if_valid: true, invalidates: nil, stateless: false, reply: {})
          action(
            name,
            accepted_by: :server,
            only_if_valid:,
            invalidates:,
            stateless:,
            reply_accepted_by: :client,
            reply_patch: reply.fetch(:patch, false)
          )

          define_method(name) do
            store.send(name, entity: self)
          end
        end

        # Runs the block (instance_exec'd on the entity) when the server's
        # reply to the server action `name` arrives. Blocks stack in
        # definition order.
        def after(name, &block)
          name = name.to_s
          unless actions[name]&.replies?
            raise(
              ArgumentError.new(
                "after(:#{name}) has no matching server_action(:#{name})"
              )
            )
          end

          (after_hooks[name] ||= []) << block
        end

        def after_hooks
          @after_hooks ||= {}
        end

        def action(name, accepted_by: Entities::Specs::ANY, only_if_valid: false, invalidates: nil,
          patch: false, stateless: false, reply_accepted_by: nil, reply_patch: false)
          name = name.to_s
          reject_reserved_name!(name, "Action")
          actions[name] = Entities::Specs::Action.new(
            name:,
            accepted_by:,
            only_if_valid:,
            invalidates:,
            patch:,
            stateless:,
            reply_accepted_by:,
            reply_patch:
          )

          define_method(name) {}
        end

        def accessors
          @accessors ||= {}
        end

        def associations
          @associations ||= {}
        end

        def actions
          @actions ||= {}
        end

        def mergers
          @mergers ||= Hash.new { |h, k|
            h[k] = {
              default: Entities::Specs::Merger.new(
                name: k,
                block: ->(entity, value) {
                  entity.send("#{k}=", value)
                }
              )
            }
          }
        end

        def attributes
          accessors.merge(associations)
        end

        def validators
          @validators ||= []
        end
      end
    end
  end
end
