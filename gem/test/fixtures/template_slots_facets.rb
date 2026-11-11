# frozen_string_literal: true

module Interfacets
  module Test
    # Templates and facets for facet_template_slots_test: one facet per scenario, each rendering a
    # Thing (Alice) through BoxTemplate (or a facet used as a template).
    module TemplateSlots
      class BoxTemplate < Interfacets::Client::Template
        slot(:header)
        slot(:footer)

        def call(c, slots:, label: "box")
          c.div(class: label) do
            c.span(
              slots.has?(:header).inspect,
              class: "has-header"
            )
            c.span(
              slots.has?(:main).inspect,
              class: "has-main"
            )
            c.span(
              slots.has?(:footer).inspect,
              class: "has-footer"
            )
            c.span(
              slots.has?(:nope).inspect,
              class: "has-nope"
            )
            c.div(class: "h") { slots.render(:header, "arg1", suffix: "kw") }
            c.div(class: "m") { slots.render(:main) }
            c.div(class: "f") { slots.render(:footer) }
            c.div(class: "str") { slots.render("footer") }
          end
        end
      end

      class TypoTemplate < Interfacets::Client::Template
        slot(:sidebar)

        def call(c, slots:)
          c.div { slots.render(:sidbar) }
        end
      end

      class NoCallTemplate < Interfacets::Client::Template
      end

      class TitleTemplate < Interfacets::Client::Template
        def call(c, slots:, title:)
          c.h1(title)
        end
      end

      module NoBlock
        include(Interfacets::Test::ThingFacet)
        view { |rec|
          render_to(:dom) { |c|
            render(
              Interfacets::Test::TemplateSlots::BoxTemplate
            )
          }
        }
      end

      module EmptyBlock
        include(Interfacets::Test::ThingFacet)
        view { |rec|
          render_to(:dom) { |c|
            render(
              Interfacets::Test::TemplateSlots::BoxTemplate
            ) { }
          }
        }
      end

      module SlotArgs
        include(Interfacets::Test::ThingFacet)
        view do |rec|
          render_to(:dom) do |c|
            render(
              Interfacets::Test::TemplateSlots::BoxTemplate
            ) do |s|
              s.header { |a, suffix:| c.b("#{a}-#{suffix}") }
            end
          end
        end
      end

      module UnfilledSlot
        include(Interfacets::Test::ThingFacet)
        view do |rec|
          render_to(:dom) do |c|
            render(
              Interfacets::Test::TemplateSlots::BoxTemplate
            ) { |s| s.header { |*, **| c.b("H") } }
          end
        end
      end

      module RenderUndeclaredSlot
        include(Interfacets::Test::ThingFacet)
        view { |rec|
          render_to(:dom) { |c|
            render(
              Interfacets::Test::TemplateSlots::TypoTemplate
            )
          }
        }
      end

      module FooterOnly
        include(Interfacets::Test::ThingFacet)
        view do |rec|
          render_to(:dom) do |c|
            render(
              Interfacets::Test::TemplateSlots::BoxTemplate
            ) { |s| s.footer { c.b("F") } }
          end
        end
      end

      module ExplicitMainWins
        include(Interfacets::Test::ThingFacet)
        view do |rec|
          render_to(:dom) do |c|
            render(
              Interfacets::Test::TemplateSlots::BoxTemplate
            ) do |s|
              c.p("implicit")
              s.main { c.p("explicit") }
            end
          end
        end
      end

      module ImplicitCaptured
        include(Interfacets::Test::ThingFacet)
        view do |rec|
          render_to(:dom) do |c|
            c.p("before")
            render(
              Interfacets::Test::TemplateSlots::BoxTemplate
            ) { c.p("inside") }
            c.p("after")
          end
        end
      end

      module TwoInstances
        include(Interfacets::Test::ThingFacet)
        view do |rec|
          render_to(:dom) do |c|
            render(
              Interfacets::Test::TemplateSlots::BoxTemplate,
              label: "one"
            ) { |s| s.footer { c.b("one-footer") } }
            render(
              Interfacets::Test::TemplateSlots::BoxTemplate,
              label: "two"
            ) { c.p("two-main") }
          end
        end
      end

      module NestedInItself
        include(Interfacets::Test::ThingFacet)
        view do |rec|
          render_to(:dom) do |c|
            render(
              Interfacets::Test::TemplateSlots::BoxTemplate,
              label: "outer"
            ) do |s|
              s.header { |*, **| c.b("outer-h") }
              render(
                Interfacets::Test::TemplateSlots::BoxTemplate,
                label: "inner"
              ) { c.p("deep") }
            end
          end
        end
      end

      module ClosureValues
        include(Interfacets::Test::ThingFacet)
        view do |rec|
          render_to(:dom) do |c|
            render(
              Interfacets::Test::TemplateSlots::BoxTemplate
            ) { |s| s.footer { c.b(rec.name) } }
          end
        end
      end

      module UndeclaredSlot
        include(Interfacets::Test::ThingFacet)
        view do |rec|
          render_to(:dom) do |c|
            render(
              Interfacets::Test::TemplateSlots::BoxTemplate
            ) { |s| s.sidebar { c.b("x") } }
          end
        end
      end

      module NoCall
        include(Interfacets::Test::ThingFacet)
        view do |rec|
          render_to(:dom) do |c|
            render(
              Interfacets::Test::TemplateSlots::NoCallTemplate
            ) { c.p("x") }
          end
        end
      end

      module MissingKeyword
        include(Interfacets::Test::ThingFacet)
        view { |rec|
          render_to(:dom) { |c|
            render(
              Interfacets::Test::TemplateSlots::TitleTemplate
            )
          }
        }
      end

      module UnknownKeyword
        include(Interfacets::Test::ThingFacet)
        view do |rec|
          render_to(:dom) { |c|
            render(
              Interfacets::Test::TemplateSlots::BoxTemplate,
              bogus: 1
            )
          }
        end
      end

      module HeaderCard
        include(Interfacets::Shared::Facet)
        entity_base { accessor(:id) }
        view do |_e|
          render_to(:dom, slots: [:header]) do |c, args:, slots:|
            c.div(class: "card") do
              c.span(
                slots.has?(:main).inspect,
                class: "has-main"
              )
              [:header].each do |n|
                c.span(
                  slots.has?(n).inspect,
                  class: "has-#{n}"
                )
                c.div(class: n.to_s) { slots.render(n, args[:title]) }
              end
              c.div(class: "main") { slots.render(:main) }
            end
          end
        end
      end

      module CallCard
        include(Interfacets::Shared::Facet)
        entity_base { accessor(:id) }
        view do |_e|
          render_to(:dom, slots: [:call]) do |c, args:, slots:|
            c.div(class: "card") do
              c.span(
                slots.has?(:main).inspect,
                class: "has-main"
              )
              [:call].each do |n|
                c.span(
                  slots.has?(n).inspect,
                  class: "has-#{n}"
                )
                c.div(class: n.to_s) { slots.render(n, args[:title]) }
              end
              c.div(class: "main") { slots.render(:main) }
            end
          end
        end
      end

      module PageNoBlock
        include(Interfacets::Shared::Facet)
        include(
          Interfacets::Shared::BasicRoutable
        )
        mount(
          facet: Interfacets::Test::TemplateSlots::HeaderCard,
          as: :card,
          type: :reference
        )
        entity_base { accessor(:id) }
        view { |p| render_to(:dom) { |c| render(p.card, title: "T") } }
        server_entity do
          find { |id, query:|
            build(
              self,
              id: id,
              card: { id: "c1" }
            )
          }
        end
      end

      module PageArgsAndMain
        include(Interfacets::Shared::Facet)
        include(
          Interfacets::Shared::BasicRoutable
        )
        mount(
          facet: Interfacets::Test::TemplateSlots::HeaderCard,
          as: :card,
          type: :reference
        )
        entity_base { accessor(:id) }
        view do |p|
          render_to(:dom) do |c|
            render(p.card, title: "Hello") do |s|
              s.header { |t| c.b("H:#{t}") }
              c.i("body")
            end
          end
        end
        server_entity do
          find { |id, query:|
            build(
              self,
              id: id,
              card: { id: "c1" }
            )
          }
        end
      end

      module PageUndeclaredSlot
        include(Interfacets::Shared::Facet)
        include(
          Interfacets::Shared::BasicRoutable
        )
        mount(
          facet: Interfacets::Test::TemplateSlots::HeaderCard,
          as: :card,
          type: :reference
        )
        entity_base { accessor(:id) }
        view do |p|
          render_to(:dom) do |c|
            render(p.card, title: "x") { |s| s.footer { c.b("F") } }
          end
        end
        server_entity do
          find { |id, query:|
            build(
              self,
              id: id,
              card: { id: "c1" }
            )
          }
        end
      end

      module PageReservedSlot
        include(Interfacets::Shared::Facet)
        include(
          Interfacets::Shared::BasicRoutable
        )
        mount(
          facet: Interfacets::Test::TemplateSlots::CallCard,
          as: :card,
          type: :reference
        )
        entity_base { accessor(:id) }
        view { |p| render_to(:dom) { |c| render(p.card, title: "x") } }
        server_entity do
          find { |id, query:|
            build(
              self,
              id: id,
              card: { id: "c1" }
            )
          }
        end
      end
    end
  end
end
