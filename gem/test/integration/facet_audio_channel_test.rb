# frozen_string_literal: true

require_relative("support/facet_ui_harness")
require("fixtures/audio_facets")

module Interfacets
  # The simulated browser audio channel (UiSimulator#audio): records the requests a facet makes and
  # lets a test answer them the way the browser would. Runs on both the inline and the mruby bus.
  class FacetAudioChannelTest < InterfacetsTest
    include(FacetUiHarness)

    A = Test::Audio

    def test_audio__nothing_is_requested_until_the_facet_asks
      ui = build_ui(A::AudioFacet)

      assert_empty(ui.audio.events)
      assert_nil(ui.audio.last)
    end

    def test_audio_play__is_recorded_with_its_sounds
      ui = build_ui(A::AudioFacet)

      ui
        .dom
        .one("button", content: "play")
        .trigger("onClick")

      assert_equal(
        [{ "type" => "play",
           "payload" => { "sounds" => ["beep", "boop"], "resetOffset" => true } }],
        ui.audio.events,
      )
    end

    def test_audio_load__answered_by_the_browser_runs_the_callback
      ui = build_ui(A::AudioFacet)

      ui
        .dom
        .one("button", content: "load")
        .trigger("onClick")
      request = ui.audio.last
      assert_equal("load", request.fetch("type"))
      assert_equal(
        ["a.mp3"],
        request.fetch("payload")
      )
      assert_equal(

        "alice",

        ui
          .dom
          .one("span")
          .content

      )

      ui.audio.respond_to(request, "loaded")
      assert_equal(

        "loaded",

        ui
          .dom
          .one("span")
          .content

      )
    end

    def test_audio_mic__callback_runs_when_the_mic_is_ready
      ui = build_ui(A::AudioFacet)

      ui
        .dom
        .one("button", content: "mic")
        .trigger("onClick")
      assert_equal(

        "request-mic",

        ui
          .audio
          .last
          .fetch("type")

      )

      ui.audio.respond_to(ui.audio.last, "mic-ready")
      assert_equal(

        "mic ready",

        ui
          .dom
          .one("span")
          .content

      )
    end

    def test_audio_recording__callback_receives_the_browsers_payload
      ui = build_ui(A::AudioFacet)

      ui
        .dom
        .one("button", content: "record")
        .trigger("onClick")
      assert_equal(

        "start-record",

        ui
          .audio
          .last
          .fetch("type")

      )

      ui.audio.respond_to(
        ui.audio.last,
        "recording-started",
        { "token" => "t1" }
      )
      assert_equal(

        "recording t1",

        ui
          .dom
          .one("span")
          .content

      )
    end

    def test_audio_response__is_only_delivered_once
      ui = build_ui(A::AudioFacet)

      ui
        .dom
        .one("button", content: "load")
        .trigger("onClick")
      request = ui.audio.last
      ui.audio.respond_to(request, "loaded")
      ui
        .dom
        .one("button", content: "mic")
        .trigger("onClick")
      ui.audio.respond_to(request, "loaded") # callback already consumed

      assert_equal(

        "loaded",

        ui
          .dom
          .one("span")
          .content

      )
    end

    def test_audio_clear__forgets_recorded_requests
      ui = build_ui(A::AudioFacet)
      ui
        .dom
        .one("button", content: "play")
        .trigger("onClick")

      ui.audio.clear

      assert_empty(ui.audio.events)
    end
  end
end
