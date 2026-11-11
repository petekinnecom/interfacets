# frozen_string_literal: true

module Interfacets
  module Test
    # Facets for facet_merge_rules_test.
    module MergeRules
      Item = Struct.new(:id, :title)
      Doc = Struct.new(
        :id,
        :a,
        :b,
        :c,
        :items,
        :d,
        :e
      )

      # Server-side record served by DocFacet.
      class << self
        attr_accessor(:record)
      end

      module DocFacet
        include(Interfacets::Shared::Facet)
        include(
          Interfacets::Shared::BasicRoutable
        )
        include(
          Interfacets::Shared::Refreshable
        )

        view do |doc|
          channel(:pubsub).listen("doc")
          render_to(:dom) do |c|
            c.p("a=#{doc.a}", id: "a")
            c.p("b=#{doc.b}", id: "b")
            c.p("c=#{doc.c}", id: "c")
            c.p("d=#{doc.d}", id: "d")
            c.p("e=#{doc.e}", id: "e")
            c.button(
              "edit_a",
              onClick: -> { doc.a = "local-a" }
            )
            c.button(
              "save",
              onClick: -> { doc.save }
            )
            c.button(
              "add",
              onClick: -> { doc.items.build(id: nil, title: "Draft") }
            )
            doc.items.each { |i|
              c.div(
                "#{i.id.inspect}:#{i.title}",
                class: "item"
              )
            }
          end
        end

        entity_base do
          accessor(:id)
          accessor(:a)
          accessor(:b)
          accessor(:c)
          accessor(:d)
          accessor(:e)

          # no event given: the rule is the fallback for every event
          merge(:a) { |entity, val| entity.a = "fallback(#{val})" }
          # event-specific rule wins over the fallback for patches only
          merge(:b) { |entity, val| entity.b = "fallback(#{val})" }
          merge(:b, :patch) { |entity, val| entity.b = "patch(#{val})" }
          # a rule bound to several events
          merge(:c, :patch) { |entity, val| entity.c = "multi(#{val})" }
          merge(:c, :save, reply: true) { |entity, val| entity.c = "multi(#{val})" }

          collection(:items) do
            accessor(:id)
            accessor(:title)
          end

          server_action(:save)
        end

        # role-specific rules (B2-13): a rule declared in client_entity or
        # server_entity runs on that side only
        client_entity do
          merge(:d) { |entity, val| entity.d = "client(#{val})" }
        end

        server_entity do
          merge(:e) { |entity, val| entity.e = "server(#{val})" }

          find do |id, **|
            build(
              self,
              Interfacets::Test::MergeRules.record
            )
          end

          def save
          end
        end
      end
    end
  end
end
