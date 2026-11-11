# frozen_string_literal: true

module Interfacets
  module Shared
    module Entities
      class StaleObjectError < StandardError; end

      class Bus
        StaleObjectError = Interfacets::Shared::Entities::StaleObjectError
        InvalidAction = Class.new(StandardError)
        InvalidReceiver = Class.new(StandardError)

        # event schema:
        # {
        #   from: (role),
        #   to: (role),
        #   action:,
        #   payload: {
        #   }
        # }

        attr_reader(:manifest, :entity)
        def initialize(entity:)
          @manifest = entity.class.manifest
          @entity = entity
        end

        # `root_id` identifies the root entity instance on the client. A request carries
        # the client's id and the reply echoes it back; without one the entity's own id is used.
        def serialize(to:, action:, nesting:, in_reply_to: nil, root_id: nil)
          reply = !in_reply_to.nil?
          assert_valid_action(action:, to:, nesting:, reply:)

          spec = spec_for(action, nesting)
          spec = spec.for_reply if reply && spec

          # Patch-like events describe the entity at the nesting; everything else
          # describes the whole root.
          target = (spec&.patch? && nesting.is_a?(Array) && entity.entity_at(nesting)) || entity

          attributes = (
            if spec&.stateless?
              { "internal_entity_id" => entity.internal_entity_id }
                       else
                         serialize_attributes(
                           manifest: manifest_for(target),
                           entity: target,
                           to:
                         )
                       end
          )

          {
            id: SecureRandom.uuid,
            from: entity.entity_role,
            to: to,
            nesting:,
            root_id: root_id || entity.internal_entity_id,
            action:,
            in_reply_to:,
            payload: {
              attributes:
            }
          }.compact
        end

        # Canonical nesting: ["root"] or ["root", [assoc, id], ...]
        def self.validate_nesting!(nesting)
          valid = nesting.is_a?(Array) &&
            nesting.first == "root" &&
            nesting.drop(1).all? { |seg| seg.is_a?(Array) && seg.size == 2 }
          return nesting if valid

          raise(
            ArgumentError.new(
              "malformed nesting #{nesting.inspect}: expected [\"root\", [assoc, id], ...]"
            )
          )
        end

        def handle(event:)
          action = event.fetch("action")
          nesting = self.class.validate_nesting!(event.fetch("nesting"))

          reply = !event["in_reply_to"].nil?

          assert_valid_receiver(to: event.fetch("to"))
          assert_valid_action(
            action:,
            to: entity.entity_role,
            nesting:,
            reply:
          )

          attributes = event.fetch("payload").fetch("attributes", {})

          target_entity = entity.entity_at(nesting)
          spec = (target_entity || entity).class.actions[action.to_s]
          spec = spec.for_reply if reply && spec
          patch = spec&.patch?

          merge_target = (patch && target_entity) || entity
          merge(
            entity: merge_target,
            manifest: manifest_for(merge_target),
            attributes:,
            action:,
            spec:,
          )

          if (event["from"] == "server" || entity.entity_role.to_s == "client") && !patch
            entity.checkpoint!
          end

          # Merging can create the target (e.g. a new collection item), so resolve it
          # again if we could not before.
          target_entity ||= entity.entity_at(nesting)
          return unless target_entity

          spec ||= target_entity.class.actions[action.to_s]&.then { reply ? _1.for_reply : _1 }
          spec&.dispatch(target_entity)

          spec&.invalidates&.each do |target|
            case target
            when :parent
              target_entity.parent&.invalidate!
            when :root
              target_entity.root&.invalidate!
            end
          end
        end

        def spec_for(action, nesting)
          target = (nesting.is_a?(Array) && entity.entity_at(nesting)) || entity
          target.class.actions[action.to_s]
        end

        def manifest_for(target)
          if target.class.respond_to?(:manifest) && target.class.manifest
            target.class.manifest
          elsif target.class.respond_to?(:accessors)
            target.class
          else
            manifest
          end
        end

        def serialize_attributes(manifest:, entity:, to:)
          return if entity.nil?

          data = {}

          if entity.respond_to?(:errors)
            data[:errors] = (
              if entity.errors.respond_to?(:to_h)
                entity.errors.to_h
                            else
                              entity.errors.to_hash
                            end
            )
          end

          manifest
            .accessors
            .each do |name, spec|
              data[name] = entity.send(name)
            end

          manifest
            .associations
            .each do |name, spec|
              if spec.type == :reference
                child = entity.send(name)
                child_manifest = (
                  child && spec.respond_to?(:klass_for) && child.respond_to?(:store) &&
                    spec.klass_for(child.store)
                ) || spec.klass
                data[name] = serialize_attributes(
                  manifest: child_manifest,
                  entity: child,
                  to:
                )
              else
                data[name] = (entity.send(name) || []).map { |child|
                  child_manifest = (
                    child && spec.respond_to?(:klass_for) && child.respond_to?(:store) &&
                      spec.klass_for(child.store)
                  ) || spec.klass
                  serialize_attributes(
                    manifest: child_manifest,
                    entity: child,
                    to:
                  )
                }
              end
            end

          data
        end

        def merge(manifest:, entity:, attributes:, action:, spec:)
          merge_errors(entity:, attributes:)
          merge_accessors(
            manifest:,
            entity:,
            attributes:,
            action:,
            spec:
          )
          merge_references(
            manifest:,
            entity:,
            attributes:,
            action:,
            spec:
          )
          merge_collections(
            manifest:,
            entity:,
            attributes:,
            action:,
            spec:
          )
        end

        def merge_errors(entity:, attributes:)
          errs = attributes[:errors] || attributes["errors"]
          return unless errs

          entity.errors.clear if entity.errors.respond_to?(:clear)
          origin = entity.entity_role.to_s == "client" ? :server : :client
          errs.each do |k, vs|
            attr_sym = k.to_sym
            val = (
              if attributes.key?(k)
                attributes[k]
              elsif attributes.key?(attr_sym)
                attributes[attr_sym]
              elsif entity.respond_to?(attr_sym)
                entity.send(attr_sym)
              end
            )
            Array(vs).each {
              entity.errors.add(
                attr_sym,
                _1,
                origin:,
                value: val
              )
            }
          end
        end

        def merge_accessors(manifest:, entity:, attributes:, action:, spec:)
          patch = spec&.patch?
          events = spec ? spec.merge_events : [action.to_s, action.to_s.to_sym]

          manifest
            .accessors
            .values
            .select { _1.accepted_by?(entity.entity_role) }
            .each do |attribute|
              attr_key = key_in(attributes, attribute.name)
              next unless attr_key

              attr_val = attributes[attr_key]
              attr_mergers = entity.class.mergers[attribute.name]
              merger = (
                events
                  .map { attr_mergers[_1] }
                  .compact
                  .first || attr_mergers[:default] || attr_mergers["default"]
              )

              merger.call(entity, attr_val)

              if patch && entity.respond_to?(:changeset)
                current_val = entity.respond_to?(attribute.name) ? entity.send(attribute.name) : nil
                if current_val == attr_val && entity.changeset.respond_to?(:checkpoint_accessor!)
                  entity.changeset.checkpoint_accessor!(attribute.name, current_val)
                end
              end
            end
        end

        def merge_references(manifest:, entity:, attributes:, action:, spec:)
          manifest
            .associations
            .values
            .select { _1.type == :reference }
            .select { _1.accepted_by?(entity.entity_role) }
            .each do |association|
              assoc_key = key_in(attributes, association.name)
              next unless assoc_key

              value = attributes.fetch(assoc_key)

              if value.nil?
                entity.association(association.name).set(nil)
                next
              end

              handler = entity.association(association.name)
              identifier = association.identifier
              incoming_id_key = [identifier, identifier.to_sym].find { value.key?(_1) }

              handler
                .get
                .then { |existing|
                  # A different incoming id means a different record: build a
                  # replacement instead of overwriting the id of the existing one.
                  replace = existing && incoming_id_key &&
                    association
                      .klass
                      .accessors
                      .key?(identifier) &&
                    existing.send(identifier).to_s != value[incoming_id_key].to_s
                  replace ? handler.build : (existing || handler.build)
                }
                .tap { |nested_entity|
                  merge(
                    entity: nested_entity,
                    manifest: association.klass,
                    attributes: value,
                    action:,
                    spec:
                  )
                }
                .then { entity.association(association.name).set(_1) }
            end
        end

        def merge_collections(manifest:, entity:, attributes:, action:, spec:)
          patch = spec&.patch?

          manifest
            .associations
            .values
            .select { _1.type == :collection }
            .select { _1.accepted_by?(entity.entity_role) }
            .each do |collection|
              coll_key = key_in(attributes, collection.name)
              next unless coll_key

              identifier = collection.identifier

              incoming_coll = attributes.fetch(coll_key) || []
              existing_coll = (entity.send(collection.name) || []).to_a
              is_client = entity.entity_role.to_s == "client"

              persisted_existing, unpersisted_existing = existing_coll.partition { |item|
                id_val = item.send(identifier) if item.respond_to?(identifier)
                !id_val.nil? && !id_val.to_s.empty?
              }

              incoming_coll.each do |val|
                next if val.is_a?(Hash)

                raise(
                  InvalidAction.new(
                    "invalid item in collection '#{collection.name}': " \
                      "expected a Hash, got #{val.class}"
                  )
                )
              end

              if !is_client && !patch
                reject_stale_items!(
                  collection:,
                  incoming_coll:,
                  persisted_existing:,
                  identifier:
                )
              end

              items = incoming_coll.map {
                merge_collection_item(
                  collection:,
                  val: _1,
                  entity:,
                  action:,
                  spec:,
                  persisted_existing:,
                  is_client:,
                  patch:
                )
              }

              if patch && unpersisted_existing.any?
                result_items = reinsert_unpersisted(
                  items.compact,
                  existing_coll,

                  unpersisted_existing
                )
                entity.association(collection.name).set(result_items)
              else
                entity.association(collection.name).set(items.compact)
              end
            end
        end

        def merge_collection_item(collection:, val:, entity:, action:, spec:, persisted_existing:,
          is_client:, patch:)
          identifier = collection.identifier
          id_val = val[identifier] || val[identifier.to_s] || val[identifier.to_sym]
          id_present = !id_val.nil? && !id_val.to_s.empty?
          found_item = (
            id_present &&
              persisted_existing.find { _1.send(identifier).to_s == id_val.to_s }
          )

          if found_item
            found_item.tap {
              merge_item(
                collection:,
                item: _1,
                val:,
                action:,
                spec:
              )
            }
          elsif !is_client && id_present && !patch
            handle_missing_item(
              collection:,
              id_val:,
              val:,
              entity:,
              action:,
              spec:
            )
          else
            child_manifest = (
              collection.respond_to?(:klass_for) && collection.klass_for(val)
            ) || collection.klass
            assoc_keys = (
              if child_manifest.respond_to?(:associations)
                child_manifest
                  .associations
                  .keys
                  .flat_map { [_1.to_sym, _1.to_s] }
              else
                []
              end
            )
            attrs = val.except(*assoc_keys).transform_keys(&:to_sym)
            entity
              .association(collection.name)
              .build(**attrs)
              .tap {
                merge_item(
                  collection:,
                  item: _1,
                  val:,
                  action:,
                  spec:
                )
              }
          end
        end

        def merge_item(collection:, item:, val:, action:, spec:)
          item_manifest = (
            item.respond_to?(:store) && collection.respond_to?(:klass_for) &&
              collection.klass_for(item.store)
          ) || collection.klass
          merge(
            entity: item,
            manifest: item_manifest,
            attributes: val,
            action:,
            spec:
          )
        end

        # Keeps unsaved local items where the user left them, next to the
        # nearest neighbour that survived the patch.
        def reinsert_unpersisted(reconciled_items, existing_coll, unpersisted_existing)
          result_items = reconciled_items.dup
          surviving = ->(e) { result_items.any? { _1.internal_entity_id == e.internal_entity_id } }

          unpersisted_existing.each do |unpersisted_item|
            orig_idx = existing_coll.index(unpersisted_item)

            prev_item = (
              existing_coll
                .slice(0, orig_idx)
                .reverse
                .find(&surviving)
            )
            next_item = existing_coll.slice(
              orig_idx + 1,
              existing_coll.size
            ).find(&surviving)

            if prev_item
              prev_idx = result_items.index {
                _1.internal_entity_id == prev_item.internal_entity_id
              }
              result_items.insert(prev_idx + 1, unpersisted_item)
            elsif next_item
              next_idx = result_items.index {
                _1.internal_entity_id == next_item.internal_entity_id
              }
              result_items.insert(next_idx, unpersisted_item)
            else
              result_items << unpersisted_item
            end
          end

          result_items
        end

        def key_in(attributes, name)
          if attributes.key?(name)
            name
          elsif attributes.key?(name.to_sym)
            name.to_sym
          end
        end

        # Raises for a stale item before any item of the collection is merged, so a
        # failed save leaves the collection's records untouched. Only the built-in
        # raising policy can be decided up front; callables still run per item.
        def reject_stale_items!(collection:, incoming_coll:, persisted_existing:, identifier:)
          return unless raises_on_missing?(collection)

          existing_ids = persisted_existing.map { _1.send(identifier).to_s }
          incoming_coll.each do |val|
            next unless val.is_a?(Hash)

            id_val = val[identifier] || val[identifier.to_s] || val[identifier.to_sym]
            next if id_val.nil? || id_val.to_s.empty? || existing_ids.include?(id_val.to_s)

            raise_stale!(collection, id_val)
          end
        end

        def raises_on_missing?(collection)
          handler = collection.respond_to?(:on_missing) ? collection.on_missing : :raise
          handler.nil? || handler == :raise || !(%i[drop ignore omit
            prune].include?(handler) || handler.respond_to?(:call))
        end

        def raise_stale!(collection, id_val)
          raise(
            StaleObjectError.new(
              "Stale object in collection '#{collection.name}' with id '#{id_val}' " \
                "not found on server"
            )
          )
        end

        def handle_missing_item(collection:, id_val:, val:, entity:, action:, spec:)
          handler = collection.respond_to?(:on_missing) ? collection.on_missing : :raise
          handler = :raise if handler.nil?

          case handler
          when :raise
            raise_stale!(collection, id_val)
          when :drop, :ignore, :omit, :prune
            nil
          else
            if handler.respond_to?(:call)
              result = (
                if handler.arity >= 0
                  args = [id_val, val, collection, entity].take(handler.arity)
                  handler.call(*args)
                       else
                         handler.call(
                           id_val,
                           val,
                           collection,
                           entity
                         )
                       end
              )

              # The handler returns a record (or the result of `association.build`).
              # The framework wraps it, so user code never has to construct entities.
              return nil if result.nil? || result == :drop

              item = entity.association(collection.name).wrap(result)
              item_manifest = (
                collection.respond_to?(:klass_for) && collection.klass_for(item.store)
              ) || collection.klass
              merge(
                entity: item,
                manifest: item_manifest,
                attributes: val,
                action:,
                spec:
              )
              item
            else
              raise_stale!(collection, id_val)
            end
          end
        end

        def assert_valid_action(action:, to:, nesting:, reply: false)
          target_entity = nesting.is_a?(Array) ? entity.entity_at(nesting) : entity
          return if target_entity && accepts_action?(
            target_entity.class.actions[action.to_s],
            to,

            reply
          )

          current_manifests = [manifest]

          nesting_chain = Array(nesting)[1..-1] || []
          nesting_chain.each do |assoc_name, _id|
            next_manifests = []
            current_manifests.each do |m|
              assoc = m.associations[assoc_name]
              next unless assoc

              if assoc.respond_to?(:klasses) && assoc.klasses
                next_manifests.concat(assoc.klasses.values)
              elsif assoc.klass
                next_manifests << assoc.klass
              end
            end
            current_manifests = next_manifests
            break if current_manifests.empty?
          end

          valid = current_manifests.any? {
            accepts_action?(
              _1.actions[action.to_s],
              to,
              reply
            )
          }

          raise(
            InvalidAction.new("invalid action: #{action}")
          ) unless valid
        end

        def accepts_action?(spec, to, reply)
          return false unless spec

          if reply
            spec.replies? && spec.for_reply.accepted_by?(to.to_s)
          else
            spec.accepted_by?(to.to_s)
          end
        end

        def assert_valid_receiver(to:)
          if to.to_s != entity.entity_role.to_s
            raise(
              InvalidReceiver.new(
                "invalid receiver role: to: #{to}, entity: #{entity.entity_role.inspect}"
              )
            )
          end
        end
      end
    end
  end
end
