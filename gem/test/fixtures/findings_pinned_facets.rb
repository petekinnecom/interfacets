# frozen_string_literal: true

module Interfacets
  module Test
    # Facets and records for facet_findings_pinned_test. They live in a fixture
    # (an asset path) so the same facets run on the inline bus and in mruby.
    module Findings
      class << self
        # Server-side state the tests set before visiting.
        attr_accessor(:item_class, :page_rec, :rec)
      end

      # Polymorphic collection of Hashes / OpenStructs

      module HashPoly
        module TextWidget
          include(Interfacets::Shared::Facet)
          view { |w| render_to(:dom) { |c| c.p("text:#{w.content}") } }
          entity_base { accessor(:content); accessor(:_type) }
        end

        module ImageWidget
          include(Interfacets::Shared::Facet)
          view { |w| render_to(:dom) { |c| c.p("image:#{w.url}") } }
          entity_base { accessor(:url); accessor(:_type) }
        end

        module Page
          include(Interfacets::Shared::Facet)
          include(
            Interfacets::Shared::BasicRoutable
          )
          mount(

            facet: { text: TextWidget, image: ImageWidget },

            as: :widgets,

            type: :collection,
            polymorphic_key: :_type

          )
          server_entity do
            find do |_id, **|
              build(
                self,
                widgets: [
                  Findings.item_class.call(
                    _type: "text",
                    content: "Hello World"
                  ),
                  Findings.item_class.call(_type: "image", url: "u.png"),
                              ]
              )
            end
          end
          view { |page| render_to(:dom) { |c| page.widgets.each { |w| render(w) } } }
        end
      end

      # polymorphic key not declared on the sub-facets

      Block = Struct.new(:id, :content, :_type)
      Pic = Struct.new(:id, :url, :_type)
      PageRec = Struct.new(:id, :blocks)

      module NoKeyText
        include(Interfacets::Shared::Facet)
        view { |b| render_to(:dom) { |c| c.p("text:#{b.content}") } }
        entity_base { accessor(:id); accessor(:content) } # no _type accessor
      end

      module NoKeyImage
        include(Interfacets::Shared::Facet)
        view { |b| render_to(:dom) { |c| c.p("image:#{b.url}") } }
        entity_base { accessor(:id); accessor(:url) }
      end

      module NoKeyPage
        include(Interfacets::Shared::Facet)
        include(
          Interfacets::Shared::BasicRoutable
        )
        mount(

          facet: { "text" => NoKeyText, "image" => NoKeyImage },

          as: :blocks,
          type: :collection,

          polymorphic_key: :_type

        )
        view { |p| render_to(:dom) { |c| p.blocks.each { |b| render(b) } } }
        entity_base { accessor(:id) }
        server_entity do
          find { |_id, **| build(self, Findings.page_rec) }
          collection(
            :blocks,
            builder: -> { Object.new }
          )
        end
      end

      # root accessor defaults, Struct stores

      Rec = Struct.new(:id, :name, :nick, :items)

      module RootDefaults
        include(Interfacets::Shared::Facet)
        include(
          Interfacets::Shared::BasicRoutable
        )
        view do |u|
          render_to(:dom) do |c|
            c.p("nick=#{u.nick}", id: "n")
            u.items.each { |i| c.p("item=#{i.label}", class: "i") }
            c.button("save", onClick: -> { u.save })
            c.button(
              "add",
              onClick: -> { u.items.build(label: "new") }
            )
          end
        end
        entity_base do
          accessor(:id)
          accessor(:name)
          accessor(:nick)
          server_action(:save)
          collection(:items) { accessor(:id); accessor(:label) }
        end
        server_entity do
          find { |_id, **| build(self, Findings.rec) }
          def save; end
        end
      end

      # accessor named role

      RoleRec = Struct.new(:id, :role)

      module RoleFacet
        include(Interfacets::Shared::Facet)
        include(
          Interfacets::Shared::BasicRoutable
        )
        view { |u| render_to(:dom) { |c| c.p("role=#{u.role}") } }
        entity_base { accessor(:id); accessor(:role) }
        server_entity { find { |_id, **| build(self, RoleRec.new(1, "admin")) } }
      end

      # patch nesting

      NameRec = Struct.new(:id, :name)

      module NameSpanFacet
        include(Interfacets::Shared::Facet)
        include(
          Interfacets::Shared::BasicRoutable
        )
        view { |t| render_to(:dom) { |c| c.span(t.name) } }
        entity_base { accessor(:id, accepted_by: :client); accessor(:name, accepted_by: :client) }
        server_entity {
          find { |_id, **|
            build(
              self,
              NameRec.new("1", "alice")
            )
          }
        }
      end
    end
  end
end
