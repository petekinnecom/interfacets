# frozen_string_literal: true

module Facets
  module WasmLab
    # Server-only helper: a 0.2s 440Hz 16-bit mono 8kHz tone as a base64 WAV.
    module Tone
      def self.wav
        rate = 8000
        samples = (0...1600).map { (Math.sin(2 * Math::PI * 440 * _1 / rate) * 12_000).to_i }
        data = samples.pack("s<*")
        header = (
          ["RIFF", 36 + data.bytesize, "WAVE", "fmt ", 16, 1, 1, rate, rate * 2, 2, 16,
            "data", data.bytesize]
            .pack("a4Va4a4VvvVVvva4V")
        )
        [header + data].pack("m0")
      end
    end
  end
end
