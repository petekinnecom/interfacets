# frozen_string_literal: true

module Interfacets
  module Test
    # Facet for facet_validation_breadth_test. It lives in a fixture (an asset path) so the same
    # facet runs on the inline bus and in mruby.
    module ValidationBreadth
      class << self
        # Server-side state set by the test before visiting.
        attr_accessor(:record)
      end

      FIELDS = %i[
        len_min len_max len_is len_in len_msg
        color color_bare reserved reserved_msg
        password password_confirmation pin pin_again pin_msg pin_msg_again
        gt gte lt lte eq int num_msg
        nil_ok blank_ok both_ok name
        mode_a mode_b
        flag adult minor_note
        customized
      ]

      module ValidatorsFacet
        include(Interfacets::Shared::Facet)
        include(
          Interfacets::Shared::BasicRoutable
        )

        view do |form|
          render_to(:dom) do |c|
            FIELDS.each do |f|
              c.input(
                id: "#{f}-input",
                value: form.send(f),
                onChange: ->(val) { form.send(:"#{f}=", val) },
                onBlur: -> { form.touch!(f) },
              )
              c.span(id: "#{f}-all") { c.str(form.errors[f].join("|")) }
              c.span(id: "#{f}-visible") {
                c.str(

                  form
                    .errors
                    .visible_errors_for(f)
                    .join("|")

                )
              }
            end
            c.span(id: "base-all") { c.str(form.errors[:base].join("|")) }
            c.span(id: "valid") { c.str(form.valid?.to_s) }
            c.span(id: "submitted") { c.str(form.submitted?.to_s) }
            c.button(
              "submit",
              onClick: -> { form.submitted! }
            )
            c.button(
              "reset_submission",
              onClick: -> { form.reset_submission! }
            )
            c.button(
              "untouched_all",
              onClick: -> { form.untouched! }
            )
            c.button(
              "untouched_two",
              onClick: -> { form.untouched!(:len_min, :len_max) }
            )
            c.button(
              "touch_all",
              onClick: -> { form.touch! }
            )
            c.button(
              "revert",
              onClick: -> { form.revert! }
            )
            c.button(
              "save",
              onClick: -> { form.save }
            )
          end
        end

        entity_base do
          FIELDS.each { |f| accessor(f) }

          validates(
            :len_min,
            length: { minimum: 3 }
          )
          validates(
            :len_max,
            length: { maximum: 5 }
          )
          validates(:len_is, length: { is: 4 })
          validates(:len_in, length: { in: 2..4 })
          validates(
            :len_msg,
            length: { minimum: 3, message: "tiny!" }
          )

          validates(
            :color,
            inclusion: { in: %w[red green] }
          )
          validates(
            :color_bare,
            inclusion: %w[red green]
          )
          validates(
            :reserved,
            exclusion: { in: %w[admin root] }
          )
          validates(
            :reserved_msg,
            exclusion: { in: %w[admin root], message: "taken" }
          )

          validates(:password, confirmation: true)
          validates(
            :pin,
            confirmation: { case_sensitive: false, attribute: :pin_again }
          )
          validates(
            :pin_msg,
            confirmation: { attribute: :pin_msg_again, message: "pins differ" }
          )

          validates(
            :gt,
            numericality: { greater_than: 5 }
          )
          validates(
            :gte,
            numericality: { greater_than_or_equal_to: 5 }
          )
          validates(
            :lt,
            numericality: { less_than: 5 }
          )
          validates(
            :lte,
            numericality: { less_than_or_equal_to: 5 }
          )
          validates(
            :eq,
            numericality: { equal_to: 5 }
          )
          validates(
            :int,
            numericality: { only_integer: true }
          )
          validates(
            :num_msg,
            numericality: { greater_than: 0, message: "nope" }
          )

          validates(
            :nil_ok,
            length: { minimum: 3 },
            allow_nil: true
          )
          validates(
            :blank_ok,
            length: { minimum: 3 },
            allow_blank: true
          )
          validates(
            :both_ok,
            presence: true,
            allow_nil: true
          )

          # several validators on one field accumulate errors
          validates(
            :name,
            presence: true,
            length: { minimum: 3 },
            format: { with: /\A[a-z]+\z/ }
          )

          validates(
            :mode_a,
            presence: true,
            if: :flagged?
          )
          validates(
            :mode_b,
            presence: true,
            unless: :flagged?
          )
          validates(
            :adult,
            presence: true,
            if: ->(e) { e.flag == "adult" }
          )
          validates(
            :minor_note,
            presence: true,
            unless: -> { flag == "adult" }
          )


          validate(:customized_must_be_ok)
          validate(
            :customized_base_check,
            if: :flagged?
          )
          validate do
            errors.add(:customized, "block says no") if customized == "blockbad"
            errors.add(:base, "base blew up") if customized == "base"
          end

          def flagged?
            flag == "on"
          end

          def customized_must_be_ok
            errors.add(:customized, "must not be bad") if customized == "bad"
          end

          def customized_base_check
            errors.add(:base, "flag is on") if customized == "flagbase"
          end

          server_action(:save)
        end

        client_entity do
          entity_role("client")
        end

        server_entity do
          entity_role("server")

          find do |_id, _query = nil|
            build(
              self,
              Interfacets::Test::ValidationBreadth.record
            )
          end

          def save
            store.saved = true
          end
        end
      end
    end
  end
end
