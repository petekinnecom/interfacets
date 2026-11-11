# frozen_string_literal: true

require_relative("../../test_helper")

module Interfacets
  module Shared
    module Entities
      class CollectionProxyTest < InterfacetsTest
        class Thing
          attr_reader(:value)
          def initialize(value)
            @value = value
          end
        end

        def proxy(array)
          CollectionProxy.new(
            array,
            wrap: ->(value) { Thing.new(value) },
            unwrap: lambda(&:value)
          )
        end

        def test_first__wraps_item
          proxy = proxy(["hello"])

          assert(proxy.first.is_a?(Thing))
          assert_equal("hello", proxy.first.value)
        end

        def test_last__wraps_item
          proxy = proxy(["first", "last"])

          assert(proxy.last.is_a?(Thing))
          assert_equal("last", proxy.last.value)
        end

        def test_index__wraps_item
          proxy = proxy(["zero", "one", "two"])

          assert(proxy[0].is_a?(Thing))
          assert_equal("zero", proxy[0].value)
          assert_equal("one", proxy[1].value)
          assert_equal("two", proxy[2].value)
        end

        def test_at__wraps_item
          proxy = proxy(["zero", "one", "two"])

          assert(proxy.at(1).is_a?(Thing))
          assert_equal("one", proxy.at(1).value)
        end

        def test_each__wraps_items
          proxy = proxy(["a", "b", "c"])
          results = []

          proxy.each do |item|
            assert(item.is_a?(Thing))
            results << item.value
          end

          assert_equal(["a", "b", "c"], results)
        end

        def test_map__wraps_items
          proxy = proxy(["a", "b", "c"])

          result = proxy.map { _1.value.upcase }
          assert_equal(["A", "B", "C"], result)
        end

        def test_map__returns_plain_array_not_proxy
          proxy = proxy(["a", "b", "c"])

          result = proxy.map { _1.value.upcase }
          # map should return a plain array, not a CollectionProxy
          refute(result.is_a?(CollectionProxy))
          assert(result.is_a?(Array))
          assert_equal(["A", "B", "C"], result)
        end

        def test_map__receives_wrapped_items
          proxy = proxy(["a", "b", "c"])

          result = proxy.map { |item|
            # Items passed to the block should be wrapped (Thing instances)
            assert(item.is_a?(Thing))
            item.value.upcase
          }
          assert_equal(["A", "B", "C"], result)
        end

        def test_select__returns_proxy_with_wrapped_items
          proxy = proxy(["apple", "banana", "apricot"])

          result = proxy.select { _1.value.start_with?("a") }
          assert(result.is_a?(CollectionProxy))
          assert_equal(2, result.size)
          assert_equal("apple", result.first.value)
        end

        def test_reject__returns_proxy_with_wrapped_items
          proxy = proxy(["apple", "banana", "apricot"])

          result = proxy.reject { _1.value.start_with?("a") }
          assert(result.is_a?(CollectionProxy))
          assert_equal(1, result.size)
          assert_equal("banana", result.first.value)
        end

        def test_find__wraps_item
          proxy = proxy(["apple", "banana", "apricot"])

          result = proxy.find { _1.value.start_with?("b") }
          assert(result.is_a?(Thing))
          assert_equal("banana", result.value)
        end

        def test_all__predicate
          proxy = proxy(["apple", "apricot"])

          assert(
            proxy.all? { _1.value.start_with?("a") }
          )
          refute(
            proxy.all? { _1.value.start_with?("b") }
          )
        end

        def test_any__predicate
          proxy = proxy(["apple", "banana"])

          assert(
            proxy.any? { _1.value.start_with?("b") }
          )
          refute(
            proxy.any? { _1.value.start_with?("c") }
          )
        end

        def test_size__matches_length_and_count
          proxy = proxy(["a", "b", "c"])

          assert_equal(3, proxy.size)
          assert_equal(3, proxy.length)
          assert_equal(3, proxy.count)
        end

        def test_empty__predicate
          proxy = proxy([])
          assert(proxy.empty?)

          proxy = proxy(["a"])
          refute(proxy.empty?)
        end

        def test_push__mutates_underlying_collection
          collection = ["a"]
          proxy = proxy(collection)

          proxy.push(Thing.new("b"))
          assert_equal(["a", "b"], collection)
        end

        def test_shovel__mutates_underlying_collection
          collection = ["a"]
          proxy = proxy(collection)

          proxy << Thing.new("b")
          assert_equal(["a", "b"], collection)
        end

        def test_pop__removes_and_wraps_item
          collection = ["a", "b", "c"]
          proxy = proxy(collection)

          result = proxy.pop
          assert(result.is_a?(Thing))
          assert_equal("c", result.value)
          assert_equal(["a", "b"], collection)
        end

        def test_shift__removes_and_wraps_item
          collection = ["a", "b", "c"]
          proxy = proxy(collection)

          result = proxy.shift
          assert(result.is_a?(Thing))
          assert_equal("a", result.value)
          assert_equal(["b", "c"], collection)
        end

        def test_unshift__mutates_underlying_collection
          collection = ["b", "c"]
          proxy = proxy(collection)

          proxy.unshift(Thing.new("a"))
          assert_equal(["a", "b", "c"], collection)
        end

        def test_index_assignment__mutates_underlying_collection
          collection = ["a", "b", "c"]
          proxy = proxy(collection)

          proxy[1] = Thing.new("x")
          assert_equal(["a", "x", "c"], collection)
        end

        def test_delete__removes_from_underlying_collection
          collection = ["a", "b", "c"]
          proxy = proxy(collection)

          result = proxy.delete(Thing.new("b"))
          assert(result.is_a?(Thing))
          assert_equal("b", result.value)
          assert_equal(["a", "c"], collection)
        end

        def test_delete_at__removes_from_underlying_collection
          collection = ["a", "b", "c"]
          proxy = proxy(collection)

          result = proxy.delete_at(1)
          assert(result.is_a?(Thing))
          assert_equal("b", result.value)
          assert_equal(["a", "c"], collection)
        end

        def test_clear__empties_underlying_collection
          collection = ["a", "b", "c"]
          proxy = proxy(collection)

          proxy.clear
          assert_equal([], collection)
          assert(proxy.empty?)
        end

        def test_insert__mutates_underlying_collection
          collection = ["a", "c"]
          proxy = proxy(collection)

          proxy.insert(1, Thing.new("b"))
          assert_equal(["a", "b", "c"], collection)
        end

        def test_concat__mutates_underlying_collection
          collection = ["a"]
          proxy = proxy(collection)

          proxy.concat(
            [Thing.new("b"), Thing.new("c")]
          )
          assert_equal(["a", "b", "c"], collection)
        end

        def test_replace__replaces_underlying_collection
          collection = ["a", "b"]
          proxy = proxy(collection)

          proxy.replace(
            [Thing.new("x"), Thing.new("y")]
          )
          assert_equal(["x", "y"], collection)
        end

        def test_take__returns_proxy_with_wrapped_items
          proxy = proxy(["a", "b", "c", "d"])

          result = proxy.take(2)
          assert(result.is_a?(CollectionProxy))
          assert_equal(2, result.size)
          assert_equal("a", result.first.value)
          assert_equal("b", result.last.value)
        end

        def test_drop__returns_proxy_with_wrapped_items
          proxy = proxy(["a", "b", "c", "d"])

          result = proxy.drop(2)
          assert(result.is_a?(CollectionProxy))
          assert_equal(2, result.size)
          assert_equal("c", result.first.value)
          assert_equal("d", result.last.value)
        end

        def test_reverse__returns_proxy_with_wrapped_items
          proxy = proxy(["a", "b", "c"])

          result = proxy.reverse
          assert(result.is_a?(CollectionProxy))
          assert_equal(3, result.size)
          assert_equal("c", result.first.value)
          assert_equal("a", result.last.value)
        end

        def test_sort__returns_proxy_with_wrapped_items
          proxy = proxy(["c", "a", "b"])

          result = proxy.sort { _1.value <=> _2.value }
          assert(result.is_a?(CollectionProxy))
          assert_equal(
            ["a", "b", "c"],
            result.map(&:value)
          )
        end

        def test_sort_by__returns_proxy_with_wrapped_items
          proxy = proxy(["banana", "a", "apple"])

          result = proxy.sort_by { _1.value.length }
          assert(result.is_a?(CollectionProxy))
          assert_equal(
            ["a", "apple", "banana"],
            result.map(&:value)
          )
        end

        def test_uniq__returns_proxy_with_wrapped_items
          proxy = proxy(["a", "b", "a", "c", "b"])

          result = proxy.uniq
          assert(result.is_a?(CollectionProxy))
          assert_equal(3, result.size)
          assert_equal(
            ["a", "b", "c"],
            result.map(&:value)
          )
        end

        def test_compact__returns_proxy_without_nils
          collection = ["a", nil, "b", nil, "c"]
          proxy = proxy(collection)

          result = proxy.compact
          assert(result.is_a?(CollectionProxy))
          assert_equal(3, result.size)
          assert_equal(
            ["a", "b", "c"],
            result.map(&:value)
          )
        end

        def test_slice__with_range_returns_proxy
          proxy = proxy(["a", "b", "c", "d"])

          result = proxy.slice(1..2)
          assert(result.is_a?(CollectionProxy))
          assert_equal(2, result.size)
          assert_equal("b", result.first.value)
          assert_equal("c", result.last.value)
        end

        def test_slice__with_index_returns_wrapped_item
          proxy = proxy(["a", "b", "c"])

          result = proxy.slice(1)
          assert(result.is_a?(Thing))
          assert_equal("b", result.value)
        end

        def test_take_while__returns_proxy
          proxy = proxy(["a", "aa", "aaa", "b", "bb"])

          result = proxy.take_while { _1.value.start_with?("a") }
          assert(result.is_a?(CollectionProxy))
          assert_equal(3, result.size)
          assert_equal(
            ["a", "aa", "aaa"],
            result.map(&:value)
          )
        end

        def test_drop_while__returns_proxy
          proxy = proxy(["a", "aa", "aaa", "b", "bb"])

          result = proxy.drop_while { _1.value.start_with?("a") }
          assert(result.is_a?(CollectionProxy))
          assert_equal(2, result.size)
          assert_equal(
            ["b", "bb"],
            result.map(&:value)
          )
        end
      end
    end
  end
end
