# frozen_string_literal: true

require_relative("../test_helper")
require(
  "fixtures/server_actions_facets"
)

# Characterization tests for server actions (inventory rows A3, A7, A9, D3-D6).
module Interfacets
  class FacetServerActionsTest < InterfacetsTest
    Rec = Test::ServerActions::Rec
    ActionsFacet = Test::ServerActions::ActionsFacet

    def setup
      super
      @rec = Rec.new(
        "1",
        "orig",
        "orig-secret",
        0,
        nil
      )
      ActionsFacet.db = { "1" => @rec }
      ActionsFacet.finds = []

      @bus = Server::Bus.new(

        root_url: "root_url",
        asset_paths: [File.expand_path("../fixtures", __dir__)]

      )
      @router = Server::BasicRouter.new(
        bus: @bus,
        paths: { "/rec" => ActionsFacet }
      )
      @ui = Test::UiSimulator.new(bus: @bus, router: @router)
    end

    def text(id)
      @ui
        .dom
        .one("p##{id}")
        .content
    end

    def click(label)
      @ui
        .dom
        .one("button", content: label)
        .trigger("onClick")
    end

    def test_find__receives_id_from_url_and_empty_query
      @ui.visit("/rec/1")
      assert_equal(
        [["1", {}]],
        ActionsFacet.finds
      )
      assert_equal("name=orig", text("name"))
    end

    def test_find__receives_query_from_router
      @router.call(
        "/rec/1",
        query: { "a" => "b" }
      )
      assert_equal(
        [["1", { "a" => "b" }]],
        ActionsFacet.finds
      )
    end

    def test_find__is_called_for_each_server_round_trip
      @ui.visit("/rec/1")
      click("save")
      # one for the initial render, one for the PUT
      assert_equal(
        %w[1 1],
        ActionsFacet.finds.map(&:first)
      )
    end

    def test_accepted_by__client_field_is_applied_on_server_action
      @ui.visit("/rec/1")
      click("rename")
      assert_equal(
        "name=client-name",
        text("name")
      )
      # not persisted until an action is sent
      assert_equal("orig", @rec.name)

      click("save")
      assert_equal("client-name", @rec.saved_name)
    end

    def test_accepted_by__fields_not_accepted_from_client_are_ignored_by_server
      @ui.visit("/rec/1")
      click("tamper")
      # client state is changed locally
      assert_equal(
        "secret=client-secret",
        text("secret")
      )
      assert_equal("count=999", text("count"))

      click("save")

      # server saw its own values, not the client's
      assert_equal(
        "server-secret-orig-secret",
        @rec.secret
      )
      assert_equal(1, @rec.count)
    end

    def test_accepted_by__server_fields_flow_back_to_client_after_action
      @ui.visit("/rec/1")
      click("tamper")
      click("save")

      assert_equal(
        "secret=server-secret-orig-secret",
        text("secret")
      )
      assert_equal("count=1", text("count"))
    end

    def test_after_action__runs_when_response_arrives
      @ui.visit("/rec/1")
      assert_equal("after=nil", text("after"))
      click("save")
      assert_equal("after=1", text("after"))
      click("save")
      assert_equal("after=2", text("after"))
    end

    # The page load is a request too: its reply is a `hydrate` event with in_reply_to
    def test_after_hydrate__runs_once_on_the_initial_render
      @ui.visit("/rec/1")
      assert_equal("loaded=1", text("loaded"))
      click("save")
      assert_equal("loaded=1", text("loaded"))
    end

    # the client only processes a reply that answers a request it sent
    def test_reply__unknown_request_is_ignored
      @ui.visit("/rec/1")
      @ui.dispatch(
        "interfacets:api",
        {
          "facet" => "Interfacets::Test::ServerActions::ActionsFacet",
          "action" => "save",
          "in_reply_to" => "never-sent",
          "nesting" => ["root"],
          "payload" => { "attributes" => {} },
        },
      )
      assert_equal("after=nil", text("after"))
      click("save")
      assert_equal("after=1", text("after"))
    end

    def test_hydrate_request__client_cannot_send_one
      api = @router.call("/rec/1")
      event = {
        "id" => "x", "from" => "client", "to" => "server",
        "nesting" => ["root"], "action" => "hydrate",
        "payload" => { "attributes" => {} }
      }
      assert_raises(
        Shared::Entities::Bus::InvalidAction
      ) { api.handle(event) }
    end

    def test_after_blocks__stack_in_definition_order
      @ui.visit("/rec/1")
      click("save")
      click("save")
      assert_equal('trail="bb"', text("trail"))
    end

    # replies are found by in_reply_to, not by an `after_<action>` method name
    def test_after_method__is_not_called_on_reply
      @ui.visit("/rec/1")
      click("save_twice")
      assert_equal("trail=nil", text("trail"))
    end

    # a name that is not a declared server action is rejected
    def test_after__unknown_server_action_raises
      error = assert_raises(ArgumentError) {
        Class.new(Interfacets::Shared::Entity) { after(:sav) {} }
      }
      assert_match(/after\(:sav\)/, error.message)
    end

    def test_after_action__defaults_to_noop_when_not_defined
      @ui.visit("/rec/1")
      click("save_twice")
      assert_equal(1, @rec.saves)
      click("save_twice")
      assert_equal(2, @rec.saves)
      assert_equal("after=nil", text("after"))
    end

    def test_server_action__returns_data_via_entity_attributes
      @ui.visit("/rec/1")
      assert_equal("message=", text("message"))
      click("save")
      assert_equal(
        "message=Saved orig!",
        text("message")
      )
    end

    def test_client_override__runs_and_super_submits_to_server
      @ui.visit("/rec/1")
      click("save_marked")
      assert_equal("marked:orig", @rec.saved_name)
      # no after_save_marked is defined on the client, so it is a no-op
      assert_equal("after=nil", text("after"))
    end

    # CURRENT BEHAVIOR (possible bug): plain instance variables / attr_accessors
    # on a client entity (e.g. @saving, as in the tutorial) live only for a
    # single event dispatch. The entity is rebuilt from store attributes for
    # each event, so ivars set in a click handler are gone by the time the
    # server response arrives. Only accessor(...) attributes persist.
    def test_client_instance_variables__do_not_survive_between_events
      @ui.visit("/rec/1")
      click("save")
      assert_equal(
        "after_ivar=1",
        text("after_ivar")
      )
      click("save")
      # would be 2 if ivars persisted
      assert_equal(
        "after_ivar=1",
        text("after_ivar")
      )
      # accessor-backed state does persist
      assert_equal("after=2", text("after"))
    end

    # The supported way to keep client-only state across server round trips
    def test_client_entity_accessor__survives_server_actions
      @ui.visit("/rec/1")
      assert_equal(
        "saving_flag=nil",
        text("saving_flag")
      )
      click("flag_and_save")
      assert_equal(
        "saving_flag=true",
        text("saving_flag")
      )
      click("save")
      assert_equal(
        "saving_flag=true",
        text("saving_flag")
      )
    end

    def test_client_ivar__set_before_super_submit_is_not_visible_after_response
      @ui.visit("/rec/1")
      click("save_marked")
      assert_equal(
        "client_note=nil",
        text("client_note")
      )
    end

    # accepted_by: :server means the client never applies server-sent values
    def test_accepted_by_server__server_sent_value_is_not_applied_on_client
      @ui.visit("/rec/1")
      click("set_draft")
      assert_equal(
        "draft=client-draft",
        text("draft")
      )
      click("save")
      assert_equal("server-draft", @rec.draft)
      assert_equal(
        "draft=client-draft",
        text("draft")
      )
    end

    # Forged requests: only declared server actions from a client role are
    # executed. (Not reachable via the DOM, so this talks to the router.)
    def test_forged_event__client_only_action_is_rejected
      api = @router.call("/rec/1")
      event = {
        "id" => "x", "from" => "client", "to" => "server",
        "nesting" => ["root"], "action" => "after_load",
        "payload" => { "attributes" => {} }
      }
      assert_raises(
        Shared::Entities::Bus::InvalidAction
      ) { api.handle(event) }
    end

    # A reply is only accepted by the client: a client may not send one.
    def test_forged_reply__from_client_is_rejected
      api = @router.call("/rec/1")
      event = {
        "id" => "x", "from" => "client", "to" => "server", "in_reply_to" => "y",
        "nesting" => ["root"], "action" => "save",
        "payload" => { "attributes" => {} }
      }
      assert_raises(
        Shared::Entities::Bus::InvalidAction
      ) { api.handle(event) }
    end

    def test_forged_event__undeclared_action_is_rejected
      api = @router.call("/rec/1")
      event = {
        "id" => "x", "from" => "client", "to" => "server",
        "nesting" => ["root"], "action" => "destroy_everything",
        "payload" => { "attributes" => {} }
      }
      assert_raises(
        Shared::Entities::Bus::InvalidAction
      ) { api.handle(event) }
    end

    def test_forged_event__wrong_role_is_rejected
      api = @router.call("/rec/1")
      event = {
        "id" => "x", "from" => "client", "to" => "client",
        "nesting" => ["root"], "action" => "save",
        "payload" => { "attributes" => {} }
      }
      assert_raises(
        Shared::Entities::Bus::InvalidReceiver
      ) { api.handle(event) }
    end

    def test_forged_event__cannot_set_server_only_field
      api = @router.call("/rec/1")
      event = {
        "id" => "x", "from" => "client", "to" => "server",
        "nesting" => ["root"], "action" => "touch",
        "payload" => { "attributes" => { "secret" => "evil", "name" => "ok" } }
      }
      api.handle(event)
      assert_equal("orig-secret", @rec.secret)
      assert_equal(1, @rec.saves)
    end
  end
end
