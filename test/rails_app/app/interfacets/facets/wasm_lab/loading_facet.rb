# frozen_string_literal: true

module Facets
  module WasmLab
    # Exercises the client-side asset loader: constants spread over many files,
    # inheritance chains, module hooks, concerns, cross-file constant refs.
    class LoadingFacet < ApplicationFacet
      view do |lab|
        render_to(:dom) do |d|
          d.div(id: "loading-lab") do
            car = Car.new
            sports = SportsCar.new
            d.div(
              "sports: #{Summarizer.call(sports)}",
              id: "sports-summary"
            )
            d.div(
              "car: #{Summarizer.call(car)}",
              id: "car-summary"
            )
            d.div(
              "horns: #{car.horn}/#{sports.horn}",
              id: "horns"
            )
            d.div(
              "top speeds: #{sports.top_speed}/#{TopSpeed.for(Car)}",
              id: "top-speeds"
            )
            d.div(
              "reader: #{AReader.read}",
              id: "reader"
            )
            d.div(
              "class_methods: #{SportsCar.audit_label}|#{SportsCar.stamp_prefix}",

              id: "class-methods"
            )
            d.div(
              "prepend: #{Speaker.new.speak}",
              id: "prepend"
            )
            d.div(
              "extend: #{Speaker.counted_label}",
              id: "extend"
            )
            d.div(
              "ancestors: #{SportsCar
                              .ancestors
                              .first(5)
                              .map {
                                _1
                                  .name
                                  .to_s
                                  .split('::')
                                  .last
                              }
                              .join(',')}",
              id: "ancestors"
            )
            d.div(
              "is_a: #{sports.is_a?(Vehicle)}/#{SportsCar < Vehicle}/#{Auditable === sports}",

              id: "is-a"
            )
            d.div(
              "label: #{lab.label}",
              id: "entity-label"
            )
            d.div(id: "hook-log") do
              HookLog
                .events
                .sort
                .each do |event|
                  d.div(event, className: "hook-event")
                end
            end
          end
        end
      end

      client_entity do
        def label
          "#{name} via #{Summarizer.call(SportsCar.new)}"
        end
      end

      entity_base do
        accessor(:name, accepted_by: :client)
      end

      server_entity do
        find do |_id, **|
          build(
            self,
            Struct.new(:name).new("lab")
          )
        end
      end
    end
  end
end
