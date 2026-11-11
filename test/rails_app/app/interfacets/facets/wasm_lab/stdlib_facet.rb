# frozen_string_literal: true

module Facets
  module WasmLab
    # Exercises the mruby-only patched stdlib: Hash#fetch, blank?/present?,
    # index_by, SecureRandom.
    class StdlibFacet < ApplicationFacet
      Row = Struct.new(:id, :name)

      view do |lab|
        render_to(:dom) do |d|
          d.div(id: "stdlib-lab") do
            h = { "a" => 1, "nil_val" => nil }
            d.div(
              "fetch: #{h.fetch('a')}/#{h.fetch('zzz', 'dflt')}/#{h.fetch('zzz') {
                'blk'
              }}/#{h.fetch('nil_val', 'x').inspect}/#{h.fetch('zzz', nil).inspect}",
              id: "fetch"
            )
            d.div(
              "fetch_block_wins: #{h.fetch('a') { 'blk' }}/#{h.fetch('zzz') {
                'blk'
              }}",
              id: "fetch-block-wins"
            )

            fetch_error = (
              begin
              h.fetch("missing")
            rescue StandardError => e
              "#{e.class}|#{e.message}"
            end
            )
            d.div(
              "fetch_error: #{fetch_error}",
              id: "fetch-error"
            )

            blanks = (
              [nil, false, "", "  \t", [], {}, "a", 0, true, [nil], { "k" => 1 }, :sym]
                .map {
                  _1.blank? ? "B" : "P"
                }
                .join
            )
            d.div(
              "blank: #{blanks}",
              id: "blank"
            )
            presents = [nil, "x", "", [1], 0].map { _1.present? ? "P" : "-" }.join
            d.div(
              "present: #{presents}",
              id: "present"
            )

            rows = [Row.new(3, "c"), Row.new(1, "a"), Row.new(2, "b")]
            indexed = rows.index_by(&:id)
            d.div(

              "index_by: #{indexed.keys.join(',')}/#{indexed[1].name}/#{indexed.fetch(3).name}",
              id: "index-by"
            )
            index_err = (
              begin
              rows.index_by
            rescue ArgumentError
              "ArgumentError"
            end
            )
            d.div(
              "index_by_no_block: #{index_err}",
              id: "index-by-no-block"
            )

            uuid = SecureRandom.uuid
            hex = SecureRandom.hex(8)
            d.div(

              "uuid_format: #{!!uuid.match(
                /\A[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}\z/
              )}",
              id: "uuid-format"
            )
            many = (1..300).map { SecureRandom.uuid }
            d.div(
              "uuid_many: #{many.count {
                _1.match(
                  /\A[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}\z/
                )
              }}/#{many.uniq.length}",
              id: "uuid-many"
            )
            hexes = (1..100).map { SecureRandom.hex(8).length }
            d.div(
              "hex_lengths_sane: #{hexes.all? { _1 >= 16 && _1.even? }}",
              id: "hex-lengths"
            )
            d.div(
              "uuid_unique: #{uuid != SecureRandom.uuid}",
              id: "uuid-unique"
            )
            d.div(
              "hex: #{hex.length >= 16}/#{!!hex.match(/\A[0-9a-f]+\z/)}",
              id: "hex"
            )
            base64_str = SecureRandom.base64(6)
            d.div(
              "base64: #{base64_str.length}",
              id: "base64"
            )
            d.div(lab.draft_id, id: "draft-id")
            d.button(
              "New Draft",
              id: "new-draft-btn",
              onClick: -> { lab.regenerate_draft! }
            )
          end
        end
      end

      client_entity do
        def regenerate_draft!
          self.draft_id = "draft-#{SecureRandom.uuid}"
        end
      end

      entity_base do
        accessor(:draft_id)
      end

      server_entity do
        find do |_id, **|
          build(
            self,
            Struct.new(:draft_id).new("draft-initial")
          )
        end
      end
    end
  end
end
