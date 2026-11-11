# frozen_string_literal: true

module Facets
  module WasmLab
    class AudioFacet < ApplicationFacet
      view do |lab|
        render_to(:dom) do |d|
          d.div(id: "audio-lab") do
            d.div(
              "status: #{lab.status}",
              id: "status"
            )
            d.div(
              "recorded: #{lab.recorded}",
              id: "recorded"
            )
            d.button(
              "Load",
              id: "load-btn",
              onClick: -> {
                channel(:audio).load_audios(
                  [{ id: "beep", data: lab.wav, offset: 0 }]
                ) do
                  self.status = "loaded"
                end
              },
            )
            d.button(
              "Play",
              id: "play-btn",
              onClick: -> {
                channel(:audio).play(
                  [{ id: "beep", volume: 0.5, offset: 0.25 },
                    { id: "beep", volume: 0, offset: 1 }]
                )
                lab.status = "play requested"
              },
            )
            d.button(
              "Play Reset",
              id: "play-reset-btn",
              onClick: -> {
                channel(:audio).play(
                  [{ id: "beep", volume: 0.5, offset: 0.25 }],

                  reset_offset: true
                )
                lab.status = "play reset requested"
              },
            )
            d.button(
              "Request Mic",
              id: "mic-btn",
              onClick: -> {
                channel(:audio).request_mic { |payload|
                  self.status = "mic ready (#{payload['id'].length} char id)"
                }
              },
            )
            d.button(
              "Start Recording",
              id: "start-rec-btn",
              onClick: -> {
                channel(:audio).start_recording { |_payload|
                  self.status = "recording"
                }
              },
            )
            d.button(
              "Stop Recording",
              id: "stop-rec-btn",
              onClick: -> {
                channel(:audio).stop_recording do |payload|
                  self.status = "stopped"
                  self.recorded = [
                    "#{payload['data'].length > 100}",
                    "#{payload['offset'].is_a?(Numeric)}",
                    "#{payload['amplifier'] > 0}"
                  ].join("/")
                end
              },
            )
          end
        end
      end

      entity_base do
        accessor(:status)
        accessor(:recorded)
        accessor(:wav, accepted_by: :client)
      end

      server_entity do
        find do |_id, **|
          build(
            self,
            Struct.new(:status, :recorded, :wav).new("idle", "none", Tone.wav)
          )
        end
      end
    end
  end
end
