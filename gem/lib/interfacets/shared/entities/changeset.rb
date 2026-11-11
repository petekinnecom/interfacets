# frozen_string_literal: true

module Interfacets
  module Shared
    module Entities
      # A [from, to] pair that also answers to :from/:to (and "from"/"to").
      # It is a real Array (not a Hash with #to_ary) so that `from, to = entry`
      # destructures under mruby, whose multiple assignment never calls #to_ary.
      class DiffEntry < Array
        def self.between(from, to)
          new.push(from, to)
        end

        def [](key)
          case key
          when :from, "from", 0
            super(0)
          when :to, "to", 1
            super(1)
          end
        end

        def to_hash
          { from: self[0], to: self[1] }
        end

        def ==(other)
          if other.is_a?(Hash)
            to_hash == other
          else
            super
          end
        end
      end

      class DiffHash < Hash
        def self.from(hash)
          new.tap do |diff|
            hash.each do |k, v|
              diff[k.to_s] = v
            end
          end
        end

        # Must not route through #fetch: under mruby, Hash#fetch is patched
        # (MrubyPatches::HashExt) to call self[], which would recurse forever.
        def [](key)
          super(key.to_s)
        end

        # rubocop:disable Style/ArgumentsForwarding, Naming/BlockForwarding
        def fetch(key, *args, &block)
          super(key.to_s, *args, &block)
        end
        # rubocop:enable Style/ArgumentsForwarding, Naming/BlockForwarding

        def key?(key)
          super(key.to_s)
        end
        alias_method(:include?, :key?)
        alias_method(:member?, :key?)
        alias_method(:has_key?, :key?)
      end

      class AttributeList < Array
        def include?(item)
          return false if item.nil?

          (item.respond_to?(:to_sym) && super(item.to_sym)) ||
            (item.respond_to?(:to_s) && super(item.to_s))
        end
      end

      class CollectionChangeset
        attr_reader(
          :entity,
          :name,
          :baseline,
          :proxy
        )
        def initialize(entity:, name:, baseline:, proxy: nil)
          @entity = entity
          @name = name&.to_s
          @baseline = baseline ? baseline.dup : []
          @proxy = proxy
        end

        def current
          if entity && name
            entity
              .association(name)
              .get
              .to_a
          elsif proxy
            proxy.to_a
          else
            raise(
              ArgumentError.new(
                "CollectionChangeset needs either entity: and name:, or proxy:"
              )
            )
          end
        end

        def added
          baseline_ids = baseline.to_h { [entity_identifier(_1), true] }
          current.reject { baseline_ids.key?(entity_identifier(_1)) }
        end

        def removed
          current_ids = current.to_h { [entity_identifier(_1), true] }
          baseline.reject { current_ids.key?(entity_identifier(_1)) }
        end

        def modified
          baseline_ids = baseline.to_h { [entity_identifier(_1), true] }
          current.select do |item|
            baseline_ids.key?(entity_identifier(item)) &&
              (item.respond_to?(:changed?) ? item.changed? : false)
          end
        end

        def any?
          added.any? || removed.any? || modified.any? || order_changed?
        end
        alias_method(:changed?, :any?)

        def empty?
          !any?
        end

        def order_changed?
          current.map { entity_identifier(_1) } != baseline.map { entity_identifier(_1) }
        end

        def revert!
          target_proxy = (
            if entity && name
              entity.association(name).get
            else
              proxy
            end
          )

          target_proxy&.replace(baseline)

          if entity && name && entity.respond_to?("#{name}=")
            entity.send("#{name}=", baseline.dup)
          end

          baseline.each do |item|
            item.changeset.revert! if item.respond_to?(:changeset)
          end

          self
        end

        private

        def entity_identifier(item)
          if item.respond_to?(:internal_entity_id)
            item.internal_entity_id
          else
            item.object_id
          end
        end
      end

      class Changeset
        def self.for(entity)
          new(entity).tap(&:checkpoint!)
        end

        attr_reader(
          :entity,
          :baseline_accessors,
          :baseline_references,
          :baseline_collections
        )
        def initialize(entity)
          @entity = entity
          @baseline_accessors = {}
          @baseline_references = {}
          @baseline_collections = {}
        end

        def checkpoint!(visited = {})
          return self if visited[self]

          visited[self] = true

          @baseline_accessors = {}
          @baseline_references = {}
          @baseline_collections = {}

          entity
            .class
            .accessors
            .each_key do |name|
              val = entity.respond_to?(name) ? entity.send(name) : nil
              baseline_accessors[name.to_s] = Utils.deep_dup(val)
            end

          entity
            .class
            .associations
            .each do |name, spec|
              name_str = name.to_s
              if spec.type == :reference
                child = entity.association(name_str).get
                baseline_references[name_str] = child
                child.changeset.checkpoint!(visited) if child.respond_to?(:changeset)
              elsif spec.type == :collection
                items = (
                  entity
                    .association(name_str)
                    .get
                    .to_a
                )
                baseline_collections[name_str] = items.dup
                items.each do |item|
                  item.changeset.checkpoint!(visited) if item.respond_to?(:changeset)
                end
              end
            end

          self
        end

        def checkpoint_accessor!(name, value)
          baseline_accessors[name.to_s] = Utils.deep_dup(value)
        end

        def any?
          changed?
        end

        def empty?
          !any?
        end

        def changed?(name = nil)
          if name.nil?
            entity
              .class
              .accessors
              .each_key
              .any? { accessor_changed?(_1) } ||
              entity
                .class
                .associations
                .values
                .any? { association_changed?(_1.name) }
          else
            name_str = name.to_s
            if entity
                 .class
                 .accessors
                 .key?(name_str)
              accessor_changed?(name_str)
            elsif entity
                    .class
                    .associations
                    .key?(name_str)
              association_changed?(name_str)
            else
              false
            end
          end
        end

        def original(name)
          name_str = name.to_s
          if entity
               .class
               .accessors
               .key?(name_str)
            Utils.deep_dup(baseline_accessors[name_str])
          elsif entity
                  .class
                  .associations
                  .key?(name_str)
            spec = entity.class.associations[name_str]
            if spec.type == :reference
              baseline_references[name_str]
            elsif spec.type == :collection
              (baseline_collections[name_str] || []).dup
            end
          end
        end
        alias_method(:server_value, :original)

        def attributes
          changed_keys = (
            entity
              .class
              .accessors
              .keys
              .select { accessor_changed?(_1) }
              .map(&:to_sym)
          )
          AttributeList.new(changed_keys)
        end

        def diff
          diff_hash = {}
          entity
            .class
            .accessors
            .each_key do |acc|
              next unless accessor_changed?(acc)

              old_val = Utils.deep_dup(baseline_accessors[acc.to_s])
              new_val = entity.send(acc)
              diff_hash[acc.to_s] = DiffEntry.between(old_val, new_val)
            end
          DiffHash.from(diff_hash)
        end

        def revert!(name = nil)
          if name.nil?
            entity
              .class
              .accessors
              .each_key do |acc|
                revert_accessor(acc)
              end

            entity
              .class
              .associations
              .each do |assoc_name, spec|
                if spec.type == :reference
                  revert_reference(assoc_name)
                elsif spec.type == :collection
                  collection_changeset(assoc_name).revert!
                end
              end
          else
            name_str = name.to_s
            if entity
                 .class
                 .accessors
                 .key?(name_str)
              revert_accessor(name_str)
            elsif entity
                    .class
                    .associations
                    .key?(name_str)
              spec = entity.class.associations[name_str]
              if spec.type == :reference
                revert_reference(name_str)
              elsif spec.type == :collection
                collection_changeset(name_str).revert!
              end
            end
          end

          self
        end

        def collection_changeset(name)
          name_str = name.to_s
          CollectionChangeset.new(
            entity: entity,
            name: name_str,
            baseline: baseline_collections[name_str] || [],
          )
        end

        private

        def accessor_changed?(name)
          name_str = name.to_s
          return false unless baseline_accessors.key?(name_str)

          baseline_val = baseline_accessors[name_str]
          current_val = entity.send(name_str)
          baseline_val != current_val
        end

        def association_changed?(name)
          name_str = name.to_s
          spec = entity.class.associations[name_str]
          return false unless spec

          if spec.type == :reference
            reference_changed?(name_str)
          elsif spec.type == :collection
            collection_changeset(name_str).any?
          else
            false
          end
        end

        def reference_changed?(name)
          name_str = name.to_s
          baseline_child = baseline_references[name_str]
          current_child = entity.association(name_str).get

          return false if baseline_child.nil? && current_child.nil?
          return true if baseline_child.nil? || current_child.nil?

          if baseline_child != current_child
            true
          elsif current_child.respond_to?(:changed?)
            current_child.changed?
          else
            false
          end
        end

        def revert_accessor(name)
          name_str = name.to_s
          return unless baseline_accessors.key?(name_str)

          entity.send(
            "#{name_str}=",
            Utils.deep_dup(baseline_accessors[name_str])
          )
        end

        def revert_reference(name)
          name_str = name.to_s
          baseline_child = baseline_references[name_str]
          entity.send("#{name_str}=", baseline_child)
          baseline_child&.changeset&.revert!
        end
      end
    end
  end
end
