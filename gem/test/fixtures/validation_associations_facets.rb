# frozen_string_literal: true

module Interfacets
  module Test
    # Facet for facet_validation_associations_test. It lives in a fixture (an asset path) so the
    # same facet runs on the inline bus and in mruby.
    module ValidationAssociations
      class << self
        # Server-side record set by the test before visiting.
        attr_accessor(:record)
      end

      Address = Struct.new(:city)
      Phone = Struct.new(:id, :number)
      Billing = Struct.new(:code)
      Note = Struct.new(:text)

      module NoteFacet
        include(Interfacets::Shared::Facet)

        entity_base do
          accessor(:text)
          validates(:text, presence: true)
        end
      end

      module PersonFacet
        include(Interfacets::Shared::Facet)
        include(
          Interfacets::Shared::BasicRoutable
        )

        mount(
          facet: NoteFacet,
          as: :note,
          type: :reference
        )
        mount(
          facet: NoteFacet,
          as: :memo,
          type: :reference,
          validated: true
        )

        view do |person|
          render_to(:dom) do |c|
            c.span(id: "person-valid") { c.str(person.valid?.to_s) }
            c.span(id: "person-errors") do
              c.str(

                person
                  .errors
                  .to_h
                  .inspect

              )
            end
            c.span(id: "person-name-errors") { c.str(person.errors[:name].join("|")) }

            if person.address
              c.input(
                id: "city-input",
                value: person.address.city,
                onChange: ->(val) { person.address.city = val },
                onBlur: -> { person.address.touch!(:city) },
              )
              c.span(id: "city-valid") do
                c.str(

                  person
                    .address
                    .valid?
                    .to_s

                )
              end
              c.span(id: "city-all") do
                c.str(
                  person.address.errors[:city].join("|")
                )
              end
              c.span(id: "city-visible") do
                c.str(

                  person
                    .address
                    .errors
                    .visible_errors_for(:city)
                    .join("|")

                )
              end
            end

            person.phones.each_with_index do |phone, i|
              c.input(
                id: "phone-#{i}-input",
                value: phone.number,
                onChange: ->(val) { phone.number = val },
              )
              c.span(id: "phone-#{i}-valid") { c.str(phone.valid?.to_s) }
              c.span(id: "phone-#{i}-all") do
                c.str(
                  phone.errors[:number].join("|")
                )
              end
              c.span(id: "phone-#{i}-visible") do
                c.str(

                  phone
                    .errors
                    .visible_errors_for(:number)
                    .join("|")

                )
              end
            end

            c.button(
              "touch_person",
              onClick: -> { person.touch! }
            )
            c.button(
              "submit_person",
              onClick: -> { person.submitted! }
            )
            c.button(
              "save",
              onClick: -> { person.save }
            )
          end
        end

        entity_base do
          accessor(:name)
          validates(:name, presence: true)

          reference(:address) do
            accessor(:city)
            validates(
              :city,
              presence: true,
              length: { minimum: 3 }
            )
          end

          # Opted out: an invalid billing does not make the person invalid.
          reference(:billing, validated: false) do
            accessor(:code)
            validates(:code, presence: true)
          end

          collection(:phones) do
            accessor(:id)
            accessor(:number)
            validates(
              :number,
              format: { with: /\A\d+\z/ }
            )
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
              Interfacets::Test::ValidationAssociations.record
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
