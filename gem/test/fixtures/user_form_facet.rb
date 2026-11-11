# frozen_string_literal: true

module Interfacets
  module Test
    UserRecord = Struct.new(
      :id,
      :username,
      :email,
      :age,
      :saved
    )

    class UserFormFacet
      include(Interfacets::Shared::Facet)
      include(
        Interfacets::Shared::BasicRoutable
      )

      class << self
        attr_accessor(:db)
      end

      view do |user|
        render_to(:dom) do |c|
          c.div(id: "username-field") do
            c.input(
              id: "username-input",
              value: user.username,
              onChange: ->(val) { user.username = val },
              onBlur: -> { user.touch!(:username) },
            )
            if user.errors[:username].any?
              c.span(id: "username-has-errors") do
                c.str("has-errors")
              end
            end
            if user.errors.visible_for?(:username)
              c.span(id: "username-error") do
                c.str(user.errors[:username].first)
              end
            end
          end

          c.div(id: "email-field") do
            c.input(
              id: "email-input",
              value: user.email,
              onChange: ->(val) { user.email = val },
              onBlur: -> { user.touch!(:email) },
            )
            # Backend errors (like uniqueness) should be visible here immediately
            if user.errors.visible_for?(:email)
              c.span(id: "email-error") do
                c.str(user.errors[:email].first)
              end
            end
          end

          c.div(id: "age-field") do
            c.input(
              id: "age-input",
              value: user.age,
              onChange: ->(val) { user.age = val },
              onBlur: -> { user.touch!(:age) },
            )
            if user.errors.visible_for?(:age)
              c.span(id: "age-error") do
                c.str(user.errors[:age].first)
              end
            end
          end

          c.button(
            "blur_username",
            onClick: -> { user.blur_username }
          )
          c.button(
            "edit_username_empty",
            onClick: -> { user.edit_username_empty }
          )
          c.button(
            "edit_email_invalid_format",
            onClick: -> { user.edit_email_invalid_format }
          )
          c.button(
            "edit_age_non_numeric",
            onClick: -> { user.edit_age_non_numeric }
          )
          c.button(
            "edit_age_too_young",
            onClick: -> { user.edit_age_too_young }
          )
          c.button(
            "edit_age_valid",
            onClick: -> { user.edit_age_valid }
          )
          c.button(
            "change_email",
            onClick: -> { user.change_email }
          )
          c.button(
            "revert_all",
            onClick: -> { user.revert_all }
          )
          c.button(
            "revert_username",
            onClick: -> { user.revert_username }
          )
          c.button(
            "submit_form",
            onClick: -> { user.submit_form }
          )
          c.button(
            "save",
            onClick: -> { user.save }
          )
          c.button(
            "save_via_record",
            onClick: -> { user.save_via_record }
          )
          c.button(
            "save_with_wrapper_arg",
            onClick: -> { user.save_with_wrapper_arg }
          )
        end
      end

      entity_base do
        accessor(:id)
        accessor(:username)
        accessor(:email)
        accessor(:age)

        validates(
          :username,
          presence: true,
          length: { minimum: 3 }
        )
        validates(:email, format: { with: /@/ })
        validates(

          :age,
          numericality: { only_integer: true, greater_than_or_equal_to: 18 },
          allow_nil: true

        )
        server_action(:save)
        server_action(:save_via_record)
        server_action(:save_with_wrapper_arg)
        action(
          :blur_username,
          accepted_by: :client
        )
        action(
          :edit_username_empty,
          accepted_by: :client
        )
        action(
          :edit_email_invalid_format,
          accepted_by: :client
        )
        action(
          :edit_age_non_numeric,
          accepted_by: :client
        )
        action(
          :edit_age_too_young,
          accepted_by: :client
        )
        action(
          :edit_age_valid,
          accepted_by: :client
        )
        action(
          :change_email,
          accepted_by: :client
        )
        action(
          :revert_all,
          accepted_by: :client
        )
        action(
          :revert_username,
          accepted_by: :client
        )
        action(
          :submit_form,
          accepted_by: :client
        )
      end

      client_entity do
        entity_role("client")

        def blur_username
          touch!(:username)
        end

        def edit_username_empty
          self.username = ""
        end

        def edit_email_invalid_format
          self.email = "bad_format"
        end

        def edit_age_non_numeric
          self.age = "not_a_number"
        end

        def edit_age_too_young
          self.age = "16"
        end

        def edit_age_valid
          self.age = "25"
        end

        def change_email
          self.email = "unique@example.com"
        end

        def revert_all
          revert!
        end

        def revert_username
          revert!(:username)
        end

        def submit_form
          submitted!
        end
      end

      server_entity do
        entity_role("server")

        find do |id, _query = nil|
          build(
            self,
            UserFormFacet.db.fetch(id)
          )
        end

        def save
          return false unless valid?

          if email == "taken@example.com"
            errors.add(
              :email,
              "has already been taken",
              origin: :server
            )
            return false
          end

          store.username = username
          store.email = email
          store.saved = true
        end

        def save_via_record
          return false unless valid?

          if record.respond_to?(:model) && record.model && record.model.respond_to?(:errors)
            merge_record_errors
            return false
          end

          store.username = username
          store.email = email
          store.saved = true
        end

        def save_with_wrapper_arg
          return false unless valid?

          err_wrapper = Struct.new(:model).new(
            Struct.new(:errors).new(
              { email: ["has already been taken in argument wrapper"] }
            ),
          )
          merge_record_errors(err_wrapper)
        end
      end
    end
  end
end
