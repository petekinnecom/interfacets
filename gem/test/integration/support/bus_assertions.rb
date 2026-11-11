# frozen_string_literal: true

module Interfacets
  # Assertions for facet tests that run on both the inline bus and the mruby (Nodo) bus.
  module BusAssertions
    def inline?
      Test::UiSimulator.default_type == :inline
    end

    # Asserts the error the block raises.
    #
    # On the inline bus it is the original exception: `inline: [ErrorClass, "message"]`.
    # Under NODO the client runs in mruby and the error reaches CRuby as a RuntimeError whose
    # message is "<mruby exception class>\n<mruby message>\n<backtrace>", so the first two lines
    # are compared: `nodo: ["ErrorClass", "message"]`. Object addresses (0x...) are normalised.
    def assert_bus_error(inline:, nodo: inline.then { [_1.name, _2] })
      if inline?
        error = assert_raises(inline.first) { yield }
        assert_equal(inline.last, error.message)
      else
        error = assert_raises(RuntimeError) { yield }
        lines = (
          error
            .message
            .lines
            .map { _1.chomp.gsub(/0x\h+/, "0xXXXXXX") }
        )
        lines.shift if lines.first == "ruby initialized." # boot log is prepended to the first error
        assert_equal(nodo, lines.first(2))
      end
    end
  end
end
