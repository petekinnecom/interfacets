# frozen_string_literal: true

module Facets
  module Validations
    class Record
      attr_accessor(
        :id,
        :username,
        :email,
        :age,
        :saved
      )

      def initialize(id:, username:, email:, age:, saved: false)
        @id = id
        @username = username
        @email = email
        @age = age
        @saved = saved
      end
    end

    class FormFacet < ApplicationFacet
      class << self
        def db
          @db ||= default_db
        end

        def reset_db!
          @db = default_db
        end

        def default_db
          {
            "1" => Record.new(

              id: "1",

              username: "",

              email: "valid@example.com",

              age: "25",
              saved: false

            ),
            "2" => Record.new(

              id: "2",

              username: "Alice",

              email: "valid@example.com",

              age: "25",
              saved: false

            ),
            "3" => Record.new(

              id: "3",

              username: "Bob",

              email: "taken@example.com",

              age: "30",
              saved: false

            ),
          }
        end
      end

      view do |user|
        render_to(:url) do |url|
          url.path(user.api_path) if user.api_path
        end

        render_to(:dom) do |c|
          c.div(id: "validations-form") do
            c.h1("User Validation Form")

            if user.saved
              c.div(
                "Saved!",
                id: "save-status",
                "data-testid": "save-status"
              )
            end

            c.div(id: "username-field") do
              c.label(
                "Username:",
                htmlFor: "username-input"
              )
              c.input(
                id: "username-input",
                value: user.username || "",
                onChange: ->(val) { user.username = val },
                onBlur: -> { user.touch!(:username) }
              )
              if user.errors[:username].any?
                c.span(
                  "has-errors",
                  id: "username-has-errors"
                )
              end
              if user.errors.visible_for?(:username)
                c.span(
                  user.errors[:username].first,
                  id: "username-error"
                )
              end
            end

            c.div(id: "email-field") do
              c.label(
                "Email:",
                htmlFor: "email-input"
              )
              c.input(
                id: "email-input",
                value: user.email || "",
                onChange: ->(val) { user.email = val },
                onBlur: -> { user.touch!(:email) }
              )
              if user.errors.visible_for?(:email)
                c.span(
                  user.errors[:email].first,
                  id: "email-error"
                )
              end
            end

            c.div(id: "age-field") do
              c.label("Age:", htmlFor: "age-input")
              c.input(
                id: "age-input",
                value: (user.age || "").to_s,
                onChange: ->(val) { user.age = val },
                onBlur: -> { user.touch!(:age) }
              )
              if user.errors.visible_for?(:age)
                c.span(
                  user.errors[:age].first,
                  id: "age-error"
                )
              end
            end

            c.div(id: "form-actions") do
              c.button(
                "Submit Check",
                id: "submit-check-btn",
                onClick: -> { user.submitted! }
              )
              c.button(
                "Save",
                id: "save-btn",
                onClick: -> { user.attempt_save }
              )
              c.button(
                "Revert",
                id: "revert-btn",
                onClick: -> { user.revert! }
              )
              c.button(
                "Revert Username",
                id: "revert-username-btn",
                onClick: -> { user.revert!(:username) }
              )
            end
          end
        end
      end

      entity_base do
        accessor(:id, accepted_by: :client)
        accessor(:username)
        accessor(:email)
        accessor(:age)
        accessor(:saved, accepted_by: :client)

        validates(
          :username,
          presence: true,
          length: { minimum: 3 }
        )
        validates(:email, format: { with: /@/ })
        validates(
          :age,
          numericality: { only_integer: true, greater_than_or_equal_to: 18 },
          allow_nil: true,
          allow_blank: true
        )

        server_action(:save, only_if_valid: true)
      end

      client_entity do
        def attempt_save
          submitted!
          save if valid?
        end
      end

      server_entity do
        find do |id, query:|
          record = FormFacet.db.fetch(id || "1")
          build(self, record)
        end

        def save
          if email == "taken@example.com"
            errors.add(
              :email,
              "has already been taken",
              origin: :server
            )
            store.saved = false
            return false
          end

          if email == "model_taken@example.com"
            err_wrapper = OpenStruct.new(
              model: OpenStruct.new(
                errors: { email: ["has already been taken in model"] }
              )
            )
            merge_record_errors(err_wrapper)
            store.saved = false
            return false
          end

          store.username = username
          store.email = email
          store.age = age
          store.saved = true
        end
      end
    end
  end
end
