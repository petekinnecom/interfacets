# frozen_string_literal: true

module Interfacets
  module Test
    # Facets for facet_reversed_test.
    module Reversed
      User = Struct.new(
        :id,
        :name,
        :email,
        :saved,
        :profile
      )
      Profile = Struct.new(:bio)

      class << self
        # { "1" => User } on the server side; set by the test.
        attr_accessor(:db)
      end

      class ReverseTestFacet
        include(Interfacets::Shared::Facet)
        include(
          Interfacets::Shared::BasicRoutable
        )

        # 1. View defined first
        view do |user|
          render_to(:dom) do |c|
            c.div(id: "user-name") do
              c.str(user.name)
            end

            c.div(id: "user-bio") do
              c.str(user.profile.bio)
            end

            c.button(
              "save",
              onClick: -> { user.save }
            )
            c.button(
              "update_bio",
              onClick: -> { user.profile.bio = "New Bio" }
            )

            if user.errors[:email].any?
              c.span(id: "email-error") do
                c.str(user.errors[:email].join(", "))
              end
            end
          end

          render_to(:url) do |c|
            c.path(user.api_path)
          end
        end

        # 2. Client entity defined second
        client_entity do
          entity_role("client")

          # Test that we can define methods here that use accessors from entity_base (defined later)
          def shout_name
            self.name.upcase + "!"
          end
        end

        # 3. Server entity defined third
        server_entity do
          find do |id, query:|
            build(
              self,
              Interfacets::Test::Reversed.db.fetch(id)
            )
          end

          entity_role("server")

          def save
            validate
            if valid?
              store.saved = true
            end
          end
        end

        # 4. Entity base defined LAST
        entity_base do
          accessor(:id)
          accessor(:name)
          accessor(:email)

          reference(
            :profile,
            getter: -> { record.profile }
          ) do
            accessor(:bio)
          end

          server_action(:save)

          validate do
            errors.add(:email, "must be valid") if email && !email.include?("@")
          end
        end
      end
    end
  end
end
