# frozen_string_literal: true

module Interfacets
  module Test
    # Facet for facet_audio_channel_test: asks the audio channel for each kind of request and shows
    # the outcome of the browser's answers in the DOM.
    module Audio
      module AudioFacet
        include(Interfacets::Test::ThingFacet)
        view do |thing|
          render_to(:dom) do |c|
            c.span(thing.name)
            c.button(
              "play",
              onClick: -> {
                channel(:audio) { |a|
                  a.play(
                    ["beep", "boop"],
                    reset_offset: true
                  )
                }
              }
            )
            c.button(
              "load",
              onClick: -> {
                channel(:audio) { |a|
                  a.load_audios(["a.mp3"]) {
                    self.name = "loaded"
                  }
                }
              }
            )
            c.button(
              "mic",
              onClick: -> {
                channel(:audio) { |a|
                  a.request_mic {
                    self.name = "mic ready"
                  }
                }
              }
            )
            c.button(
              "record",
              onClick: -> {
                channel(:audio) { |a|
                  a.start_recording { |info|
                    self.name = "recording #{info["token"]}"
                  }
                }
              }
            )
          end
        end
      end
    end
  end
end
