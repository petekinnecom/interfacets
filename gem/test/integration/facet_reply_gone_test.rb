# frozen_string_literal: true

require_relative("../test_helper")
require("fixtures/reply_gone_facet")

# A reply is only processed while the entity that sent the request still exists.
module Interfacets
  class FacetReplyGoneTest < InterfacetsTest
    Facet = Test::ReplyGoneFacet

    def setup
      super
      Facet.record = Test::ReplyGoneRecord.new(
        "1",
        [Test::ReplyGoneEntry.new("a", "A")],
        nil
      )
      bus = Server::Bus.new(
        root_url: "root_url",

        asset_paths: [File.expand_path("../fixtures", __dir__)]
      )
      router = Server::BasicRouter.new(
        bus:,
        paths: { "/list" => Facet }
      )
      @ui = Test::UiSimulator.new(bus:, router:)
      @ui.visit("/list/1")
    end

    def click(label)
      @ui
        .dom
        .one("button", content: label)
        .trigger("onClick")
    end

    def replies
      @ui
        .dom
        .one("p#replies")
        .content
    end

    # Holds replies back so that the page can change while a request is in flight.
    def hold_replies
      receiver = (
        @ui
          .send(:js)
          .receiver_index
          .fetch("interfacets:api")
      )
      held = []
      receiver.define_singleton_method(:flush_responses) { held.concat(super()); [] }
      yield
      receiver.singleton_class.remove_method(:flush_responses)
      held
    end

    def test_reply__runs_hooks_when_entity_exists
      held = hold_replies { click("save A") }
      held.each { @ui.dispatch("interfacets:api", _1) }
      assert_equal("replies=1", replies)
    end

    def test_reply__runs_no_hooks_when_entity_is_gone
      held = hold_replies {
        click("save A")
        click("remove A")
      }
      assert_equal(1, held.size)
      held.each { @ui.dispatch("interfacets:api", _1) }
      assert_equal("replies=0", replies)
      assert_empty(@ui.dom.all("button"))
    end
  end
end
