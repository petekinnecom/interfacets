# frozen_string_literal: true

module Interfacets
  module Shared
    module Entities
      class CollectionProxy
        include(Enumerable)

        attr_reader(
          :wrap,
          :unwrap,
          :entity,
          :name,
          :collection,
          :baseline
        )
        def initialize(collection, wrap:, unwrap:, entity: nil, name: nil)
          @collection = collection
          @wrap = wrap
          @unwrap = unwrap
          @entity = entity
          @name = name
          @baseline = (to_a if @entity.nil?)
        end

        def changeset
          if entity && name
            entity.changeset.collection_changeset(name)
          else
            @changeset ||= CollectionChangeset.new(
              entity: nil,
              name: nil,
              baseline: baseline || to_a,
              proxy: self,
            )
          end
        end

        def changed?
          changeset.any?
        end

        def revert!
          changeset.revert!
          self
        end

        def build(**attributes)
          if entity && name
            entity.association(name).build(**attributes)
          else
            raise(
              "Cannot build on standalone CollectionProxy"
            )
          end
        end

        def first
          val = collection.first
          val.nil? ? nil : wrap.call(val)
        end

        def last
          val = collection.last
          val.nil? ? nil : wrap.call(val)
        end

        def [](index)
          val = collection[index]
          val.nil? ? nil : wrap.call(val)
        end

        def at(index)
          val = collection.at(index)
          val.nil? ? nil : wrap.call(val)
        end

        def each(&block)
          collection.each { block.call(wrap.call(_1)) }
        end

        def size
          collection.size
        end
        alias_method(:length, :size)
        alias_method(:count, :size)

        def empty?
          collection.empty?
        end

        def <<(item)
          collection << unwrap.call(item)
          self
        end

        def push(*items)
          collection.push(
            *items.map { unwrap.call(_1) }
          )
          self
        end

        def pop
          val = collection.pop
          val.nil? ? nil : wrap.call(val)
        end

        def shift
          val = collection.shift
          val.nil? ? nil : wrap.call(val)
        end

        def unshift(*items)
          collection.unshift(
            *items.map { unwrap.call(_1) }
          )
          self
        end

        def []=(index, item)
          collection[index] = unwrap.call(item)
        end

        def delete(item)
          unwrapped = unwrap.call(item)
          val = collection.delete(unwrapped)
          val.nil? ? nil : wrap.call(val)
        end

        def delete_at(index)
          val = collection.delete_at(index)
          val.nil? ? nil : wrap.call(val)
        end

        def clear
          collection.clear
          self
        end

        def insert(index, *items)
          collection.insert(
            index,
            *items.map { unwrap.call(_1) }
          )
          self
        end

        def concat(other_array)
          collection.concat(
            other_array.map { unwrap.call(_1) }
          )
          self
        end

        def replace(other_array)
          collection.replace(
            other_array.map { unwrap.call(_1) }
          )
          self
        end

        def select(&block)
          selected = collection.select { block.call(wrap.call(_1)) }
          derive(selected)
        end
        alias_method(:filter, :select)

        def reject(&block)
          rejected = collection.reject { block.call(wrap.call(_1)) }
          derive(rejected)
        end

        def take(n)
          taken = collection.take(n)
          derive(taken)
        end

        def take_while(&block)
          taken = collection.take_while { block.call(wrap.call(_1)) }
          derive(taken)
        end

        def drop(n)
          dropped = collection.drop(n)
          derive(dropped)
        end

        def drop_while(&block)
          dropped = collection.drop_while { block.call(wrap.call(_1)) }
          derive(dropped)
        end

        def reverse
          reversed = collection.reverse
          derive(reversed)
        end

        def sort(&block)
          sorted = (
            if block
              collection.sort { block.call(wrap.call(_1), wrap.call(_2)) }
            else
              collection.sort
            end
          )
          derive(sorted)
        end

        def sort_by(&block)
          sorted = collection.sort_by { block.call(wrap.call(_1)) }
          derive(sorted)
        end

        def uniq(&block)
          uniqued = (
            if block
              collection.uniq { block.call(wrap.call(_1)) }
            else
              collection.uniq
            end
          )
          derive(uniqued)
        end

        def compact
          compacted = collection.compact
          derive(compacted)
        end

        # rubocop:disable Style/ArgumentsForwarding
        def slice(*args)
          sliced = collection.slice(*args)
          if sliced.is_a?(Array)
            derive(sliced)
          else
            sliced.nil? ? nil : wrap.call(sliced)
          end
        end
        # rubocop:enable Style/ArgumentsForwarding

        private

        def derive(items)
          CollectionProxy.new(items, wrap:, unwrap:)
        end
      end
    end
  end
end
