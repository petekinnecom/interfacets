# frozen_string_literal: true

module Facets
  module WasmLab
    # Deliberate failures inside the mruby client.
    class ErrorsFacet < ApplicationFacet
      view do |lab|
        render_to(:dom) do |d|
          d.div(id: "errors-lab") do
            d.div(
              "count: #{lab.count}",
              id: "count"
            )
            d.button(
              "Increment",
              id: "inc-btn",
              onClick: -> { lab.count += 1 }
            )
            d.button(
              "Boom",
              id: "boom-btn",
              onClick: -> { raise("kaboom from facet") }
            )
            d.button(
              "Boom Custom",
              id: "boom-custom-btn",
              onClick: -> {
                raise(
                  ArgumentError.new("custom argument problem")
                )
              },
            )
            d.button(
              "Boom NoMethod",
              id: "boom-nomethod-btn",
              onClick: -> { lab.does_not_exist }
            )
          end
        end
      end

      entity_base do
        accessor(:count)
      end

      server_entity do
        find do |_id, **|
          build(
            self,
            OpenStruct.new(count: 0)
          )
        end
      end
    end
  end
end
