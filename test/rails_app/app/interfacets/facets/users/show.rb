# frozen_string_literal: true

module Facets
  module Users
    class Show < ApplicationFacet
      view do |user|
        render_to(:url) do |url|
          url.path(user.api_path) if user.api_path
        end

        render_to(:dom) do |d|
          d.p("User ID: #{user.id.inspect}")
          d.div(
            "Preview: #{user.name}",
            id: "name-preview"
          )

          if user.changed?
            d.span(
              "Unsaved changes",
              id: "dirty-indicator"
            )
            d.button(
              "Revert",
              id: "revert-btn",
              onClick: -> { user.revert! }
            )
          end

          d.div do
            d.label("Name:")
            d.input(
              id: "user-name",
              value: user.name,
              onChange: ->(val) { user.name = val },

            )
          end

          d.div do
            if user.address
              d.label("Address.city:")
              d.input(
                id: "address-city",
                value: user.address.city,
                onChange: ->(value) { user.address.city = value},
              )

              d.button(
                "Delete Address",
                onClick: -> { user.address = nil }
              )
            else
              d.button(
                "Add Address",
                onClick: -> { user.association(:address).build }
              )
            end
          end

          user.phone_numbers.each_with_index do |phone_number, i|
            d.div do
              d.label("Phone number: #{i+1}")
              d.input(
                value: phone_number.value,
                onChange: ->(val) { phone_number.value = val }
              )
              d.button(
                "Remove Phone Number",
                onClick: -> { user.phone_numbers.delete(phone_number) }
              )
            end
          end

          d.button(
            "Add Phone Number",
            onClick: -> { user.association(:phone_numbers).build }
          )

          d.div do
            d.label("Bio:")
            d.textarea(
              id: "user-bio",
              defaultValue: user.bio,
              onChange: ->(data) { user.bio = data["value"] }
            )
          end

          d.div do
            d.Button(
              label: "Save",
              onClick: -> { user.save }
            )
          end
        end
      end

      client_entity do
      end

      entity_base do
        accessor(:id, accepted_by: :client)
        accessor(:name)
        accessor(:bio)

        reference(:address) do
          accessor(:id, accepted_by: :client)
          accessor(:city)
        end

        collection(:phone_numbers) do
          accessor(:id, accepted_by: :client)
          accessor(:value)
        end

        server_action(:save)
      end

      server_entity do
        find do |id, query:|
          user = (
            if id == "new"
              User.new
            else
              User.find(id)
            end
          )

          build(self, user)
        end
      end
    end
  end
end
