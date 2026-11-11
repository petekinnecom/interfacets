# frozen_string_literal: true

module Interfacets
  module Test
    ProxyListRecord = Struct.new(:id, :result, :items)
    ProxyItemRecord = Struct.new(:id, :label, :rank)

    # A facet whose buttons each run one CollectionProxy (Array-like) call from
    # the view and publish the outcome in a "result" div, alongside the
    # rendered list and its changeset state.
    module CollectionProxyFacet
      include(Interfacets::Shared::Facet)
      include(
        Interfacets::Shared::BasicRoutable
      )

      class << self
        attr_accessor(:db)
      end

      view do |list|
        render_to(:dom) do |c|
          items = list.items
          fmt = ->(proxy) { proxy.map { "#{_1.label}#{_1.rank}" }.join(",") }
          one = ->(i) { i.nil? ? "nil" : "#{i.label}#{i.rank}" }

          c.div(fmt.call(items), id: "items")
          c.div(items.size.to_s, id: "size")
          c.div(
            items.changed?.to_s,
            id: "changed"
          )
          c.div(

            items
              .changeset
              .order_changed?
              .to_s,

            id: "order-changed"

          )
          c.div(

            items
              .changeset
              .added
              .map(&:label)
              .join(","),

            id: "added"

          )
          c.div(

            items
              .changeset
              .removed
              .map(&:label)
              .join(","),

            id: "removed"

          )
          c.div(

            items
              .changeset
              .modified
              .map(&:label)
              .join(","),

            id: "modified"

          )
          c.div(list.result.to_s, id: "result")

          ops = {
            "first" => -> { list.result = one.call(items.first) },
            "last" => -> { list.result = one.call(items.last) },
            "index" => -> { list.result = one.call(items[1]) },
            "index out of range" => -> { list.result = one.call(items[99]) },
            "at" => -> { list.result = one.call(items.at(2)) },
            "size/length/count/empty?" => -> {
              list.result = [items.size, items.length, items.count, items.empty?].join("/")
            },
            "enumerable" => -> {
              list.result = [
                items.map(&:label).join,
                items.select { _1.rank > 1 }.size,
                items.find { _1.label == "c" }.rank,
                items.include?(items.first),
                items
                  .each_with_index
                  .map { |i, n| "#{i.label}#{n}" }
                  .join,
                items.min_by(&:rank).label,
              ].join("|")
            },
            "build" => -> { items.build(id: "n1", label: "n", rank: 9) },
            "build draft without id" => -> { items.build(id: nil, label: "d", rank: 5) },
            "push" => -> { items.push(items.shift) },
            "append" => -> { items << items.shift },
            "pop" => -> { list.result = one.call(items.pop) },
            "shift" => -> { list.result = one.call(items.shift) },
            "unshift" => -> { items.unshift(items.pop) },
            "insert" => -> { items.insert(1, items.pop) },
            "index assign" => -> {
              items[0] = items.last
            },
            "delete" => -> {
              list.result = one.call(items.delete(items[1]))
            },
            "delete_at" => -> { list.result = one.call(items.delete_at(0)) },
            "clear" => -> { items.clear },
            "concat" => -> {
              items.concat([items.first])
            },
            "replace reversed" => -> { items.replace(items.reverse.to_a) },
            "select" => -> {
              sel = items.select { _1.rank > 1 }
              list.result = "#{sel
                                 .class
                                 .name
                                 .split("::")
                                 .last}:#{fmt.call(sel)}"
            },
            "reject" => -> {
              list.result = fmt.call(
                items.reject { _1.rank > 1 }
              )
            },
            "take/drop" => -> {
              list.result = [fmt.call(items.take(2)), fmt.call(items.drop(2))].join("|")
            },
            "take_while/drop_while" => -> {
              list.result = [
                fmt.call(
                  items.take_while { _1.rank < 3 }
                ),
                fmt.call(
                  items.drop_while { _1.rank < 3 }
                ),
              ].join("|")
            },
            "reverse" => -> { list.result = fmt.call(items.reverse) },
            "sort_by" => -> { list.result = fmt.call(items.sort_by { -_1.rank }) },
            "sort block" => -> {
              list.result = fmt.call(
                items.sort { |a, b| b.label <=> a.label }
              )
            },
            "uniq" => -> {
              list.result = fmt.call(items.uniq { _1.rank > 1 })
            },
            "uniq plain" => -> {
              list.result = fmt.call(
                items.concat([items.first]).uniq
              )
            },
            "sort plain" => -> {
              begin
                list.result = fmt.call(items.sort)
              rescue => e
                list.result = "raised:#{e.class}"
              end
            },
            "compact" => -> { list.result = fmt.call(items.compact) },
            "slice" => -> {
              list.result = [fmt.call(items.slice(0, 2)), one.call(items.slice(2))].join("|")
            },
            "derived proxy changes" => -> {
              derived = items.take(3)
              before = derived.changed?
              derived.pop
              after = derived.changed?
              derived.revert!
              list.result = [before, after, derived.changed?, fmt.call(derived)].join("|")
            },
            "build on derived proxy" => -> {
              begin
                items.take(1).build(id: "x", label: "x", rank: 0)
                list.result = "built"
              rescue => e
                list.result = "raised:#{e.message}"
              end
            },
            "edit first" => -> { items.first.label = "A" },
            "revert proxy" => -> { items.revert! },
            "revert changeset" => -> { items.changeset.revert! },
            "revert via entity" => -> { list.revert! },
          }
          ops.each { |name, fn| c.button(name, onClick: fn) }
        end
      end

      entity_base do
        accessor(:id)
        accessor(:result)

        collection(:items) do
          accessor(:id)
          accessor(:label)
          accessor(:rank)
        end
      end

      server_entity do
        find do |id, **|
          build(
            self,
            CollectionProxyFacet.db.fetch(id)
          )
        end
      end
    end
  end
end
