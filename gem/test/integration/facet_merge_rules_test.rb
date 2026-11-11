# frozen_string_literal: true

require_relative("../test_helper")
require("fixtures/merge_rules_facets")

module Interfacets
  # Custom `merge` rules (tutorial 9) beyond the event-specific `:patch` rule,
  # plus patch/refresh reconciliation edge cases.
  class FacetMergeRulesTest < InterfacetsTest
    Item = Test::MergeRules::Item
    Doc = Test::MergeRules::Doc
    DocFacet = Test::MergeRules::DocFacet

    def setup
      super
      @record = Doc.new(
        "1",
        "A",
        "B",
        "C",
        [],
        "D",
        "E"
      )
      Test::MergeRules.record = @record
      bus = Server::Bus.new(

        root_url: "root_url",
        asset_paths: [File.expand_path("../fixtures", __dir__)]

      )
      router = Server::BasicRouter.new(
        bus: bus,
        paths: { "/doc" => DocFacet }
      )
      @ui = Test::UiSimulator.new(bus: bus, router: router)
      @ui.visit("/doc/1")
    end

    def text(id)
      @ui
        .dom
        .one("p##{id}")
        .content
    end

    def test_fallback_rule__also_runs_on_hydration_but_event_specific_rules_do_not
      # INTENDED (B2-12): a `merge(attr) { }` rule with no event is the default
      # for every merge, hydration included. The fixture rule transforms the value
      # only to make each application visible; real rules choose between the
      # current and the incoming value.
      assert_equal("a=fallback(A)", text("a"))
      assert_equal("b=fallback(B)", text("b")) # b's :patch rule is not used on hydrate
      assert_equal("c=C", text("c"))           # c only has :patch/save-reply rules
    end

    def test_rule_without_event__is_the_fallback_for_patches
      @ui.patch({ "a" => "X" })
      assert_equal("a=fallback(X)", text("a"))
    end

    def test_event_specific_rule__wins_over_the_fallback
      @ui.patch({ "b" => "X" })
      assert_equal("b=patch(X)", text("b"))
    end

    def test_rule_bound_to_multiple_events__applies_to_a_patch_and_a_server_action_reply
      @ui.patch({ "c" => "P" })
      assert_equal("c=multi(P)", text("c"))

      @ui
        .dom
        .one("button", content: "save")
        .trigger("onClick")
      # INTENDED (B2-12, fixture transforms to show each application): the client sends "multi(P)"
      # and the reply carries it back; the :after_save rule wraps it once more. The
      # server stores the client value as is (its rule is only for :patch/save-reply).
      assert_equal("c=multi(multi(P))", text("c"))
      assert_equal("multi(P)", @record.c)
    end

    def test_fallback_rule__runs_on_the_server_for_incoming_client_values_and_again_on_the_reply
      # INTENDED (B2-12; rules in entity_base run on every side.
      # The fixture rule wraps to make that visible. Hydration wraps A once ("fallback(A)"); sending
      # it back through a server action wraps it on the server (stored in the record) and the
      # reply wraps it a third time on the client.
      @ui
        .dom
        .one("button", content: "save")
        .trigger("onClick")
      assert_equal(
        "fallback(fallback(A))",
        @record.a
      )
      assert_equal(
        "a=fallback(fallback(fallback(A)))",
        text("a")
      )
    end

    def test_rules_in_client_or_server_entity__run_on_that_side_only
      # INTENDED (B2-13): `entity_base` rules run on both sides; a rule in
      # `client_entity` / `server_entity` runs only there.
      assert_equal("d=client(D)", text("d")) # client rule runs on hydration
      assert_equal("e=E", text("e"))         # server rule does not run on the client

      @ui
        .dom
        .one("button", content: "save")
        .trigger("onClick")
      assert_equal("client(D)", @record.d)   # the server has no rule for d
      assert_equal("server(E)", @record.e)   # the server rule ran on the incoming value
      assert_equal(
        "d=client(client(D))",
        text("d")
      )
      assert_equal("e=server(E)", text("e")) # the client has no rule for e
    end

    def test_fallback_rule__applies_to_refresh_even_over_local_edit
      @ui
        .dom
        .one("button", content: "edit_a")
        .trigger("onClick")
      assert_equal("a=local-a", text("a"))
      @record.a = "Server2"
      assert(
        @ui.pubsub.notify(
          "doc",
          { "action" => "refresh" }
        )
      )
      # the rule decides: nothing protects the locally edited field
      assert_equal(
        "a=fallback(Server2)",
        text("a")
      )
    end

    def test_lone_draft__survives_a_refresh_when_the_server_list_is_empty
      @ui
        .dom
        .one("button", content: "add")
        .trigger("onClick")
      assert_equal(

        ["nil:Draft"],

        @ui
          .dom
          .all("div.item")
          .map(&:content)

      )
      assert(
        @ui.pubsub.notify(
          "doc",
          { "action" => "refresh" }
        )
      )
      assert_equal(

        ["nil:Draft"],

        @ui
          .dom
          .all("div.item")
          .map(&:content)

      )
    end

    def test_lone_draft__is_kept_alongside_new_server_items_after_refresh
      @ui
        .dom
        .one("button", content: "add")
        .trigger("onClick")
      @record.items << Item.new("5", "Srv")
      assert(
        @ui.pubsub.notify(
          "doc",
          { "action" => "refresh" }
        )
      )
      assert_equal(

        ['"5":Srv', "nil:Draft"],

        @ui
          .dom
          .all("div.item")
          .map(&:content)

      )
    end
  end
end
