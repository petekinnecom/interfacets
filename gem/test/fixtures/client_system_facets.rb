# frozen_string_literal: true

module Interfacets
  module Test
    # Facets for facet_client_system_test.
    module ClientSystem
      Rec = Struct.new(:id, :name, :note)

      class << self
        # { "1" => Rec } on the server side; set by the test.
        attr_accessor(:db)
      end

      module SysFacet
        include(Interfacets::Shared::Facet)
        include(
          Interfacets::Shared::BasicRoutable
        )

        view do |rec|
          render_to(:dom) do |c|
            c.p("name=#{rec.name}", id: "name")
            c.p("note=#{rec.note}", id: "note")
            c.button(
              "rename",
              onClick: -> { rec.name = "edited" }
            )
            c.button(
              "note",
              onClick: -> { rec.note = "n1" }
            )
            c.button(
              "audio",
              onClick: -> { channel(:audio) }
            )
            c.button(
              "nonesuch",
              onClick: -> { channel(:nonesuch) }
            )
            c.button(
              "url_alias",
              onClick: -> { channel("interfacets:url").render("/sys/2") }
            )
            c.button(

              "timer",

              onClick: -> {
                channel(:timer).callback(in_ms: 5.0) {
                  self.note = "ticked"
                }
              }

            )
          end
        end

        entity_base do
          accessor(:id)
          accessor(:name)
          accessor(:note)
        end

        server_entity do
          find { |id, **|
            build(
              self,
              Interfacets::Test::ClientSystem.db.fetch(id)
            )
          }
        end
      end
    end
  end
end
