# frozen_string_literal: true

module Interfacets
  module Test
    # Templates and facets for template_integration_test. One facet per scenario, all rendering a
    # Thing.
    module TemplateIntegration
      class CardTemplate < Interfacets::Client::Template
        slot(:header)
        slot(:footer)

        def call(c, slots:, title:)
          c.div(class: "card") do
            if slots.has?(:header)
              c.div(class: "card-header") do
                slots.render(:header, title)
              end
            end

            c.div(class: "card-body") do
              slots.render(:main)
            end

            if slots.has?(:footer)
              c.div(class: "card-footer") do
                slots.render(:footer)
              end
            end
          end
        end
      end

      class LayoutTemplate < Interfacets::Client::Template
        def call(c, slots:)
          c.div(class: "layout") do
            slots.render(:main)
          end
        end
      end

      class PersonTemplate < Interfacets::Client::Template
        def call(c, slots:, avatar:)
          c.div(class: "avatar-wrapper") do
            render(avatar)
          end
        end
      end

      class AvatarView < Interfacets::Shared::View
        view do |avatar|
          render_to(:dom) do |c|
            c.span(
              avatar.name,
              class: "avatar-name"
            )
          end
        end
      end

      Avatar = Struct.new(:name) do
        def self.view
          Interfacets::Test::TemplateIntegration::AvatarView
        end
      end

      module FullCard
        include(Interfacets::Test::ThingFacet)
        view do |person|
          render_to(:dom) do |c|
            render(
              Interfacets::Test::TemplateIntegration::CardTemplate,
              title: person.name
            ) do |s|
              s.header do |title|
                c.h1("Title: #{title}")
              end

              c.p("Main Content")

              s.footer do
                c.button("Footer Action")
              end
            end
          end
        end
      end

      module ImplicitMainOnly
        include(Interfacets::Test::ThingFacet)
        view do |person|
          render_to(:dom) do |c|
            render(
              Interfacets::Test::TemplateIntegration::CardTemplate,
              title: "Simple"
            ) do
              c.p("Only Body")
            end
          end
        end
      end

      module NestedTemplates
        include(Interfacets::Test::ThingFacet)
        view do |person|
          render_to(:dom) do |c|
            render(
              Interfacets::Test::TemplateIntegration::LayoutTemplate
            ) do
              render(
                Interfacets::Test::TemplateIntegration::CardTemplate,
                title: "Nested"
              ) do
                c.p("Inside Nested Card")
              end
            end
          end
        end
      end

      module ExplicitMain
        include(Interfacets::Test::ThingFacet)
        view do |person|
          render_to(:dom) do |c|
            render(
              Interfacets::Test::TemplateIntegration::CardTemplate,
              title: "Explicit"
            ) do |s|
              s.main do
                c.p("Explicit Main Content")
              end
            end
          end
        end
      end

      module MixedSlots
        include(Interfacets::Test::ThingFacet)
        view do |person|
          render_to(:dom) do |c|
            render(
              Interfacets::Test::TemplateIntegration::CardTemplate,
              title: "Mixed"
            ) do |s|
              s.header { |t| c.h1(t) }
              c.p("Implicit Main")
              s.footer { c.button("Action") }
            end
          end
        end
      end

      module EntityInTemplate
        include(Interfacets::Test::ThingFacet)
        view do |person|
          render_to(:dom) do |c|
            render(

              Interfacets::Test::TemplateIntegration::PersonTemplate,
              avatar: Interfacets::Test::TemplateIntegration::Avatar.new(person.name)

            )
          end
        end
      end
    end
  end
end
