# frozen_string_literal: true

require_relative("../test_helper")
require_relative("../fixtures/user_form_facet")
require("ostruct")

module Interfacets
  class FacetValidationsIntegrationTest < InterfacetsTest
    UserRecord = Interfacets::Test::UserRecord
    UserFormFacet = Interfacets::Test::UserFormFacet

    def setup
      super
      @db = {
        # Initial user with blank username (invalid model, but untouched)
        "1" => UserRecord.new(
          "1",
          "",
          "valid@example.com",
          25,
          false
        ),
        # Initial user with valid data
        "2" => UserRecord.new(
          "2",
          "Alice",
          "valid@example.com",
          25,
          false
        ),
      }
      UserFormFacet.db = @db
    end

    def test_pristine_invalid_field__hides_error_until_touched_or_edited
      server_bus = Server::Bus.new(
        root_url: "root_url",
        asset_paths: [File.expand_path("../fixtures", __dir__)],
      )
      router = Server::BasicRouter.new(
        bus: server_bus,
        paths: { "/users" => UserFormFacet }
      )
      ui = Test::UiSimulator.new(
        bus: server_bus,
        router: router
      )

      ui.visit("/users/1")

      # 1. On initial render, username is blank, but NOT touched or changed yet:
      # Error span must NOT be rendered!
      assert_empty(ui.dom.all("#username-error"))

      # 2. When the field is blurred / touched:
      ui
        .dom
        .one(
          "button",
          content: "blur_username"
        )
        .trigger("onClick")
      # Error should now appear!
      refute_empty(ui.dom.all("#username-error"))
      assert_includes(
        ui
          .dom
          .one("#username-error")
          .content,
        "can't be blank"
      )
    end

    def test_editing_field__shows_error
      server_bus = Server::Bus.new(
        root_url: "root_url",
        asset_paths: [File.expand_path("../fixtures", __dir__)],
      )
      router = Server::BasicRouter.new(
        bus: server_bus,
        paths: { "/users" => UserFormFacet }
      )
      ui = Test::UiSimulator.new(
        bus: server_bus,
        router: router
      )

      ui.visit("/users/2")

      # Initially valid: no errors
      assert_empty(ui.dom.all("#username-error"))

      # Edit username to empty:
      ui
        .dom
        .one(
          "button",
          content: "edit_username_empty"
        )
        .trigger("onClick")

      # Field is now changed/dirty, so error must be visible:
      refute_empty(ui.dom.all("#username-error"))
      assert_includes(
        ui
          .dom
          .one("#username-error")
          .content,
        "can't be blank"
      )
    end

    def test_server_only_validation_error__is_immediately_visible_on_client
      server_bus = Server::Bus.new(
        root_url: "root_url",
        asset_paths: [File.expand_path("../fixtures", __dir__)],
      )
      router = Server::BasicRouter.new(
        bus: server_bus,
        paths: { "/users" => UserFormFacet }
      )
      ui = Test::UiSimulator.new(
        bus: server_bus,
        router: router
      )

      # User 2 has valid data, but email is set to taken@example.com in DB
      @db.fetch("2").email = "taken@example.com"
      ui.visit("/users/2")

      # Prior to submit: email is untouched, no error
      assert_empty(ui.dom.all("#email-error"))

      # Click save: triggers server_action :save
      ui
        .dom
        .one("button", content: "save")
        .trigger("onClick")

      # Server rejected with uniqueness error. Record not saved:
      refute(@db.fetch("2").saved)

      # CRITICAL TEST: Email error was returned from server, so it MUST be visible immediately
      # even if email input was never touched/blurred on the client!
      error_node = ui.dom.one("#email-error")
      assert_equal(
        "has already been taken",
        error_node.content
      )

      # When email is corrected by the user, the server error disappears:
      ui
        .dom
        .one(
          "button",
          content: "change_email"
        )
        .trigger("onClick")
      assert_empty(ui.dom.all("#email-error"))

      # Form can now be saved successfully without deadlock:
      ui
        .dom
        .one("button", content: "save")
        .trigger("onClick")
      assert(@db.fetch("2").saved)
    end

    def test_format_validation__runs_on_client
      server_bus = Server::Bus.new(
        root_url: "root_url",
        asset_paths: [File.expand_path("../fixtures", __dir__)],
      )
      router = Server::BasicRouter.new(
        bus: server_bus,
        paths: { "/users" => UserFormFacet }
      )
      ui = Test::UiSimulator.new(
        bus: server_bus,
        router: router
      )

      ui.visit("/users/2")
      assert_empty(ui.dom.all("#email-error"))

      ui
        .dom
        .one(
          "button",
          content: "edit_email_invalid_format"
        )
        .trigger("onClick")
      refute_empty(ui.dom.all("#email-error"))
      assert_includes(
        ui
          .dom
          .one("#email-error")
          .content,
        "is invalid"
      )
    end

    def test_numericality_validation__runs_on_client
      server_bus = Server::Bus.new(
        root_url: "root_url",
        asset_paths: [File.expand_path("../fixtures", __dir__)],
      )
      router = Server::BasicRouter.new(
        bus: server_bus,
        paths: { "/users" => UserFormFacet }
      )
      ui = Test::UiSimulator.new(
        bus: server_bus,
        router: router
      )

      ui.visit("/users/2")
      assert_empty(ui.dom.all("#age-error"))

      # Non-numeric string should trigger :not_an_integer error
      ui
        .dom
        .one(
          "button",
          content: "edit_age_non_numeric"
        )
        .trigger("onClick")
      refute_empty(ui.dom.all("#age-error"))
      assert_includes(
        ui
          .dom
          .one("#age-error")
          .content,
        "must be an integer"
      )

      # Too young (< 18) should trigger :greater_than_or_equal_to error
      ui
        .dom
        .one(
          "button",
          content: "edit_age_too_young"
        )
        .trigger("onClick")
      refute_empty(ui.dom.all("#age-error"))
      assert_includes(
        ui
          .dom
          .one("#age-error")
          .content,
        "must be greater than or equal to 18"
      )

      # Valid age clears errors
      ui
        .dom
        .one(
          "button",
          content: "edit_age_valid"
        )
        .trigger("onClick")
      assert_empty(ui.dom.all("#age-error"))
    end

    def test_view__automatically_validates_entity_without_explicit_validate
      server_bus = Server::Bus.new(
        root_url: "root_url",
        asset_paths: [File.expand_path("../fixtures", __dir__)],
      )
      router = Server::BasicRouter.new(
        bus: server_bus,
        paths: { "/users" => UserFormFacet }
      )
      ui = Test::UiSimulator.new(
        bus: server_bus,
        router: router
      )

      # User 1 has blank username. The view has NO explicit user.validate or widget.validate call.
      ui.visit("/users/1")

      # Automatic validation populates errors on the entity
      refute_empty(
        ui.dom.all("#username-has-errors")
      )
      assert_equal(
        "has-errors",
        ui
          .dom
          .one("#username-has-errors")
          .content
      )

      # User 2 has valid username: no errors initially
      ui.visit("/users/2")
      assert_empty(
        ui.dom.all("#username-has-errors")
      )

      # Editing to empty causes validation error without explicit validate call in view
      ui
        .dom
        .one(
          "button",
          content: "edit_username_empty"
        )
        .trigger("onClick")
      refute_empty(
        ui.dom.all("#username-has-errors")
      )
    end

    def test_revert_all__resets_form_validation_and_visibility
      server_bus = Server::Bus.new(
        root_url: "root_url",
        asset_paths: [File.expand_path("../fixtures", __dir__)],
      )
      router = Server::BasicRouter.new(
        bus: server_bus,
        paths: { "/users" => UserFormFacet }
      )
      ui = Test::UiSimulator.new(
        bus: server_bus,
        router: router
      )

      ui.visit("/users/2")
      assert_empty(ui.dom.all("#username-error"))
      assert_empty(ui.dom.all("#email-error"))

      # Edit username to empty and email to invalid format
      ui
        .dom
        .one(
          "button",
          content: "edit_username_empty"
        )
        .trigger("onClick")
      ui
        .dom
        .one(
          "button",
          content: "edit_email_invalid_format"
        )
        .trigger("onClick")
      ui
        .dom
        .one(
          "button",
          content: "submit_form"
        )
        .trigger("onClick")

      refute_empty(ui.dom.all("#username-error"))
      refute_empty(ui.dom.all("#email-error"))

      # Revert all
      ui
        .dom
        .one(
          "button",
          content: "revert_all"
        )
        .trigger("onClick")

      assert_empty(ui.dom.all("#username-error"))
      assert_empty(ui.dom.all("#email-error"))
      assert_equal(
        "Alice",
        ui
          .dom
          .one("#username-input")
          .attribute("value")
      )
      assert_equal(
        "valid@example.com",
        ui
          .dom
          .one("#email-input")
          .attribute("value")
      )
    end

    def test_revert_single_attribute__resets_only_that_attribute
      server_bus = Server::Bus.new(
        root_url: "root_url",
        asset_paths: [File.expand_path("../fixtures", __dir__)],
      )
      router = Server::BasicRouter.new(
        bus: server_bus,
        paths: { "/users" => UserFormFacet }
      )
      ui = Test::UiSimulator.new(
        bus: server_bus,
        router: router
      )

      ui.visit("/users/2")
      assert_empty(ui.dom.all("#username-error"))
      assert_empty(ui.dom.all("#email-error"))

      # Edit username to empty and email to invalid format
      ui
        .dom
        .one(
          "button",
          content: "edit_username_empty"
        )
        .trigger("onClick")
      ui
        .dom
        .one(
          "button",
          content: "edit_email_invalid_format"
        )
        .trigger("onClick")

      refute_empty(ui.dom.all("#username-error"))
      refute_empty(ui.dom.all("#email-error"))

      # Revert only username
      ui
        .dom
        .one(
          "button",
          content: "revert_username"
        )
        .trigger("onClick")

      assert_empty(ui.dom.all("#username-error"))
      assert_equal(
        "Alice",
        ui
          .dom
          .one("#username-input")
          .attribute("value")
      )

      # Email error remains visible
      refute_empty(ui.dom.all("#email-error"))
      assert_includes(
        ui
          .dom
          .one("#email-error")
          .content,
        "is invalid"
      )
    end

    def test_revert_all__on_pristine_invalid_user_clears_visibility
      server_bus = Server::Bus.new(
        root_url: "root_url",
        asset_paths: [File.expand_path("../fixtures", __dir__)],
      )
      router = Server::BasicRouter.new(
        bus: server_bus,
        paths: { "/users" => UserFormFacet }
      )
      ui = Test::UiSimulator.new(
        bus: server_bus,
        router: router
      )

      # User 1 has blank username initially
      ui.visit("/users/1")
      assert_empty(ui.dom.all("#username-error"))

      # Touch username field to make error visible
      ui
        .dom
        .one(
          "button",
          content: "blur_username"
        )
        .trigger("onClick")
      refute_empty(ui.dom.all("#username-error"))

      # Revert all resets touched state, so error becomes invisible again
      ui
        .dom
        .one(
          "button",
          content: "revert_all"
        )
        .trigger("onClick")
      assert_empty(ui.dom.all("#username-error"))
    end

    def test_merge_record_errors__via_record_model_in_server_entity
      server_bus = Server::Bus.new(
        root_url: "root_url",
        asset_paths: [File.expand_path("../fixtures", __dir__)],
      )
      router = Server::BasicRouter.new(
        bus: server_bus,
        paths: { "/users" => UserFormFacet }
      )
      ui = Test::UiSimulator.new(
        bus: server_bus,
        router: router
      )

      # User 3 is wrapped in a proxy wrapper whose .model has .errors
      model = Struct.new(
        :id,
        :username,
        :email,
        :age,
        :saved,
        :errors
      ).new(
        "3",
        "Charlie",
        "model_error@example.com",
        30,
        false,
        { email: ["has already been taken in database model"] },
      )
      wrapper = Struct.new(
        :id,
        :username,
        :email,
        :age,
        :saved,
        :model
      ).new(
        "3",
        "Charlie",
        "model_error@example.com",
        30,
        false,
        model,
      )
      @db["3"] = wrapper

      ui.visit("/users/3")
      assert_empty(ui.dom.all("#email-error"))

      # Click save_via_record: triggers server_action :save_via_record
      # Inside server_entity, merge_record_errors is called without arguments,
      # unwrapping self.record.model and merging its errors.
      ui
        .dom
        .one(
          "button",
          content: "save_via_record"
        )
        .trigger("onClick")

      refute_empty(ui.dom.all("#email-error"))
      assert_equal(
        "has already been taken in database model",
        ui
          .dom
          .one("#email-error")
          .content,
      )

      # Editing email clears the server error
      ui
        .dom
        .one(
          "button",
          content: "change_email"
        )
        .trigger("onClick")
      assert_empty(ui.dom.all("#email-error"))
    end

    def test_merge_record_errors__via_wrapper_argument_in_server_entity
      server_bus = Server::Bus.new(
        root_url: "root_url",
        asset_paths: [File.expand_path("../fixtures", __dir__)],
      )
      router = Server::BasicRouter.new(
        bus: server_bus,
        paths: { "/users" => UserFormFacet }
      )
      ui = Test::UiSimulator.new(
        bus: server_bus,
        router: router
      )

      ui.visit("/users/2")
      assert_empty(ui.dom.all("#email-error"))

      # Click save_with_wrapper_arg: passes a wrapper object with .model to merge_record_errors
      ui
        .dom
        .one(
          "button",
          content: "save_with_wrapper_arg"
        )
        .trigger("onClick")

      refute_empty(ui.dom.all("#email-error"))
      assert_equal(
        "has already been taken in argument wrapper",
        ui
          .dom
          .one("#email-error")
          .content,
      )
    end
  end
end
