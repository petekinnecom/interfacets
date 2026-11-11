# frozen_string_literal: true

module Interfacets
  module Test
    # Facets for facet_array_mount_test, facet_mount_test and facet_nested_mount_test.
    module Mount
      Grandchild = Struct.new(:id, :name)
      Child = Struct.new(:grandchild)
      Person = Struct.new(:id, :name)
      Header = Struct.new(:title)

      # Server-side data the tests set.
      class << self
        attr_accessor(:grandchild_data, :persons)
      end

      module GrandchildFacet
        include(Interfacets::Shared::Facet)

        view do |grandchild|
          render_to(:dom) do |c|
            c.div(
              grandchild.name_with_title,
              class: "grandchild-name"
            )
          end
        end

        client_entity do
          def name_with_title
            "#{title} #{name}"
          end
        end

        entity_base do
          accessor(:id, accepted_by: :client)
          accessor(:name)
          accessor(:title, accepted_by: :client)
        end

        server_entity do
          def title
            "Sir/Madam"
          end
        end
      end

      module ArrayParentFacet
        include(Interfacets::Shared::Facet)
        include(
          Interfacets::Shared::BasicRoutable
        )

        mount(

          facet: Interfacets::Test::Mount::GrandchildFacet,

          as: [:child, :grandchild],
          type: :reference

        )

        entity_base do
          association(:child, type: :reference)
        end

        view do |parent|
          render_to(:dom) do |c|
            c.div(class: "parent-container") do
              render(parent.child.grandchild)
            end
          end
        end

        server_entity do
          find do |id, query:|
            build(
              self,
              id: nil,
              child: Interfacets::Test::Mount::Child.new(
                Interfacets::Test::Mount.grandchild_data
              )
            )
          end
        end
      end

      module HeaderFacet
        include(Interfacets::Shared::Facet)

        view do |header|
          render_to(:dom) do |c|
            c.h1(header.title)
          end
        end

        entity_base do
          accessor(:title, accepted_by: :client)
        end
      end

      module PersonFacet
        include(Interfacets::Shared::Facet)

        view do |person|
          render_to(:url) do |c|
            c.path("nope")
          end

          render_to(:dom) do |c|
            c.div(person.name_with_title)
          end
        end

        client_entity do
          def name_with_title
            "#{title} #{name}"
          end
        end

        entity_base do
          accessor(:id, accepted_by: :client)
          accessor(:name)
          accessor(:title, accepted_by: :client)
        end

        server_entity do
          def title
            "Sir/Madam"
          end
        end
      end

      module ListFacet
        include(Interfacets::Shared::Facet)
        include(
          Interfacets::Shared::BasicRoutable
        )

        mount(
          facet: Interfacets::Test::Mount::HeaderFacet,
          as: :header,
          type: :reference
        )
        mount(
          facet: Interfacets::Test::Mount::PersonFacet,
          as: :persons,
          type: :collection
        )

        view do |list|
          render_to(:dom) do |c|
            render(list.header)

            list.persons.each do |person|
              render(person)
            end
          end
        end

        server_entity do
          find do |id, query:|
            build(
              self,
              id: nil,
              header: Interfacets::Test::Mount::Header.new("People List"),
              persons: Interfacets::Test::Mount.persons
            )
          end
        end
      end

      module NamedPersonFacet
        include(Interfacets::Shared::Facet)

        view do |person|
          render_to(:dom) do |c|
            c.div(
              person.name,
              class: "person-name"
            )
          end
        end

        entity_base do
          accessor(:id, accepted_by: :client)
          accessor(:name)
        end
      end

      module LayoutFacet
        include(Interfacets::Shared::Facet)

        view do |layout|
          render_to(:dom) do |c|
            c.div(class: "layout-container") do
              render(layout.content)
            end
          end
        end
      end

      module PersonShowFacet
        include(Interfacets::Shared::Facet)
        include(
          Interfacets::Shared::BasicRoutable
        )

        mount(
          facet: Interfacets::Test::Mount::LayoutFacet,
          as: :layout,
          type: :reference
        ) do
          mount(
            facet: Interfacets::Test::Mount::NamedPersonFacet,
            as: :content,
            type: :reference
          )
        end

        view do |page|
          render_to(:dom) do |c|
            render(page.layout)
          end
        end

        server_entity do
          find do |id, query:|
            person = Interfacets::Test::Mount::Person.new(
              id: id.to_i,
              name: "pete #{id}"
            )
            build(
              self,
              layout: OpenStruct.new(content: person)
            )
          end
        end
      end
    end
  end
end
