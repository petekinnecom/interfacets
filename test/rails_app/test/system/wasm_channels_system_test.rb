# frozen_string_literal: true

require("application_system_test_case")

# Channels whose Ruby half only exists in the mruby client (page visibility,
# audio) driven through real facets under /ui/wasm_lab/*.
class WasmChannelsSystemTest < ApplicationSystemTestCase
  def test_audio__load_audios_callback_and_play_schedules_sources
    visit("/ui/wasm_lab/audio")
    assert_selector(
      "#status",
      text: "status: idle"
    )

    page.execute_script(<<~JS)
      window.__starts = []
      const origStart = AudioBufferSourceNode.prototype.start
      AudioBufferSourceNode.prototype.start = function(when, offset) {
        window.__starts.push({ when: when, offset: offset, duration: this.buffer.duration })
        return origStart.apply(this, arguments)
      }
    JS

    click_button("Load")
    assert_selector(
      "#status",
      text: "status: loaded"
    )

    click_button("Play")
    assert_selector(
      "#status",
      text: "status: play requested"
    )

    starts = page.evaluate_script("window.__starts")
    # volume: 0 sound is skipped; the audible one starts at startTime + 0.25
    assert_equal(1, starts.length)
    assert_in_delta(
      0.2,
      starts.first["duration"],
      0.001
    )
    assert_operator(
      starts.first["when"],
      :>=,
      0.25
    )
    assert_equal(0, starts.first["offset"])
  end

  def test_audio__play_sends_reset_offset_only_when_requested
    visit("/ui/wasm_lab/audio")
    click_button("Load")
    assert_selector(
      "#status",
      text: "status: loaded"
    )

    click_button("Play")
    assert_selector(
      "#status",
      text: "status: play requested"
    )
    click_button("Play Reset")
    assert_selector(
      "#status",
      text: "status: play reset requested"
    )

    plays = page.evaluate_script("window.__audioEvents").select { _1["type"] == "play" }
    assert_equal(
      [false, true],
      plays.map { _1.dig("payload", "resetOffset") }
    )
    assert_equal(
      [{ "id" => "beep", "volume" => 0.5, "offset" => 0.25 }],
      plays.last.dig("payload", "sounds"),
    )
  end

  def test_audio__mic_recording_round_trip
    visit("/ui/wasm_lab/audio")
    assert_selector(
      "#status",
      text: "status: idle"
    )

    page.execute_script(<<~JS)
      window.__micRequests = 0
      navigator.mediaDevices.getUserMedia = (constraints) => {
        window.__micRequests += 1
        window.__micConstraints = JSON.stringify(constraints)
        return Promise.resolve({ fake: true })
      }
      window.__recorder = null
      window.MediaRecorder = class {
        constructor(stream) { this.stream = stream; this.mimeType = "audio/wav"; window.__recorder = this }
        start() { this.started = true }
        stop() {
          // hand over a real, decodable WAV so JS-side offset/amplifier analysis runs
          const bytes = Uint8Array.from(atob("#{Facets::WasmLab::Tone.wav}"), c => c.charCodeAt(0))
          this.ondataavailable({ data: new Blob([bytes], { type: "audio/wav" }) })
          this.onstop({})
        }
      }
    JS

    click_button("Request Mic")
    assert_selector(
      "#status",
      text: /\Astatus: mic ready \(36 char id\)\z/
    )
    assert_equal(
      1,
      page.evaluate_script("window.__micRequests")
    )
    assert_equal(
      '{"audio":true}',
      page.evaluate_script("window.__micConstraints")
    )

    click_button("Start Recording")
    assert_selector(
      "#status",
      text: "status: recording"
    )
    assert_equal(
      true,
      page.evaluate_script("window.__recorder.started")
    )

    click_button("Stop Recording")
    assert_selector(
      "#status",
      text: "status: stopped"
    )
    assert_selector(
      "#recorded",
      text: "recorded: true/true/true"
    )
  end

  def test_url_channel__path_prefixes_root_url_and_encodes_query
    visit("/ui/wasm_lab/url")
    assert_selector(
      "#api-path",
      text: "api_path: /wasm_lab/url"
    )
    assert_current_path("/ui/wasm_lab/url")

    click_button("Push query")
    assert_selector(
      "#pushed",
      text: "pushed: /wasm_lab/url/q"
    )

    # This app configures root_url "/ui", which is not a full URL (root_url must be one, see
    # tutorial 7). Bus#url_for strips the leading slash ("ui/wasm_lab/url/q"), so history.pushState
    # resolves it relative to the current URL. (The navigation test facets re-add "/".) Query params
    # are encoded with %20 for spaces and `key[]=` for arrays by the JS url handler.
    assert_current_path(
      "/ui/wasm_lab/ui/wasm_lab/url/q?a=1%202&tags[]=x&tags[]=y"
    )
  end

  def test_url_channel__path_without_slashes_is_normalized
    visit("/ui/wasm_lab/url")
    click_button("Push no slash")
    assert_selector(
      "#pushed",
      text: "pushed: wasm_lab/url/noslash/"
    )
    # trailing slash is stripped by Bus#url_for; leading slash absent either way (see above:
    # root_url is not a full URL here)
    assert_current_path(
      "/ui/wasm_lab/ui/wasm_lab/url/noslash"
    )
  end
end
