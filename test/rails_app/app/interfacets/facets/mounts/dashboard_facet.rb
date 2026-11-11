# frozen_string_literal: true

module Facets
  module Mounts
    module HeaderFacet
      include(Interfacets::Shared::Facet)

      view do |header|
        render_to(:dom) do |d|
          d.header(id: "dashboard-header") do
            d.h1(
              header.formatted_title,
              id: "header-title"
            )
            d.p(
              "Subtitle: #{header.subtitle}",
              id: "header-subtitle"
            )
          end
        end
      end

      client_entity do
        def formatted_title
          "#{prefix}: #{title}"
        end
      end

      entity_base do
        accessor(:title, accepted_by: :client)
        accessor(
          :subtitle,
          accepted_by: :client
        )
        accessor(:prefix, accepted_by: :client)
      end

      server_entity do
        def prefix
          "Dashboard"
        end
      end
    end

    module StatsFacet
      include(Interfacets::Shared::Facet)

      view do |stats|
        render_to(:dom) do |d|
          d.div(id: "nested-stats") do
            d.span(
              stats.summary_label,
              id: "stats-summary"
            )
          end
        end
      end

      client_entity do
        def summary_label
          "Active Projects: #{project_count} (#{region})"
        end
      end

      entity_base do
        accessor(
          :project_count,
          accepted_by: :client
        )
        accessor(:region, accepted_by: :client)
      end

      server_entity do
        def region
          "US-East"
        end
      end
    end

    module SidebarLayoutFacet
      include(Interfacets::Shared::Facet)

      view do |sidebar|
        render_to(:dom) do |d|
          d.aside(id: "sidebar-layout") do
            d.h2(
              sidebar.heading,
              id: "sidebar-heading"
            )
            render(sidebar.content)
          end
        end
      end

      entity_base do
        accessor(:heading, accepted_by: :client)
      end
    end

    module TaskFacet
      include(Interfacets::Shared::Facet)

      view do |task|
        render_to(:dom) do |d|
          d.div(
            id: "task-#{task.id}",
            className: "task-item"
          ) do
            d.span(
              task.display_label,
              id: "task-#{task.id}-label"
            )
            d.button(
              task.expanded ? "Hide Details" : "Show Details",
              id: "task-#{task.id}-toggle-btn",
              onClick: -> { task.toggle_details! }
            )
            if task.expanded
              d.p(
                task.details,
                id: "task-#{task.id}-details"
              )
            end
            unless task.completed
              d.button(
                "Complete Task",
                id: "task-#{task.id}-complete-btn",
                onClick: -> { task.complete! }
              )
            end
          end
        end
      end

      client_entity do
        def display_label
          status = completed ? "[DONE]" : "[TODO]"
          "#{status} #{name}"
        end

        def toggle_details!
          self.expanded = !expanded
        end
      end

      entity_base do
        accessor(:id, accepted_by: :client)
        accessor(:name, accepted_by: :client)
        accessor(:details, accepted_by: :client)
        accessor(
          :completed,
          accepted_by: :client
        )
        accessor(:expanded)

        server_action(:complete!)
      end

      server_entity do
        def complete!
          record.completed = true
          record.name = "#{record.name} (Verified)"
        end
      end
    end

    module TextWidgetFacet
      include(Interfacets::Shared::Facet)

      view do |widget|
        render_to(:dom) do |d|
          d.div(
            id: "widget-#{widget.id}",
            className: "widget-text"
          ) do
            d.h3(
              "Text Widget",
              className: "widget-kind"
            )
            d.p(
              widget.formatted_body,
              id: "widget-#{widget.id}-body"
            )
          end
        end
      end

      client_entity do
        def formatted_body
          "Note: #{body}"
        end
      end

      entity_base do
        accessor(:id, accepted_by: :client)
        accessor(
          :widget_type,
          accepted_by: :client
        )
        accessor(:body, accepted_by: :client)
      end
    end

    module CounterWidgetFacet
      include(Interfacets::Shared::Facet)

      view do |widget|
        render_to(:dom) do |d|
          d.div(
            id: "widget-#{widget.id}",
            className: "widget-counter"
          ) do
            d.h3(
              "Counter Widget",
              className: "widget-kind"
            )
            d.span(
              "#{widget.label}: #{widget.count} (local bonus: #{widget.local_bonus.to_i})",
              id: "widget-#{widget.id}-display"
            )
            d.button(
              "+1 Local",
              id: "widget-#{widget.id}-local-btn",
              onClick: -> { widget.add_local_bonus! }
            )
            d.button(
              "+1 Server",
              id: "widget-#{widget.id}-server-btn",
              onClick: -> { widget.increment_on_server! }
            )
          end
        end
      end

      client_entity do
        def add_local_bonus!
          self.local_bonus = local_bonus.to_i + 1
        end
      end

      entity_base do
        accessor(:id, accepted_by: :client)
        accessor(
          :widget_type,
          accepted_by: :client
        )
        accessor(:label, accepted_by: :client)
        accessor(
          :count,
          accepted_by: :client
        )
        accessor(:local_bonus)

        server_action(:increment_on_server!)
      end

      server_entity do
        def increment_on_server!
          record.count += 1
        end
      end
    end

    class DashboardFacet < ApplicationFacet
      HeaderRecord = Struct.new(:title, :subtitle)
      StatsRecord = Struct.new(:project_count)
      SidebarRecord = Struct.new(:heading, :content)
      TaskRecord = Struct.new(
        :id,
        :name,
        :details,
        :completed
      )
      TextWidgetRecord = Struct.new(:id, :widget_type, :body) do
        def attributes
          { "widget_type" => widget_type }
        end
      end
      class CounterWidgetRecord
        attr_accessor(
          :id,
          :widget_type,
          :label,
          :count
        )

        def initialize(id, widget_type, label, count)
          @id = id
          @widget_type = widget_type
          @label = label
          @count = count
        end

        def attributes
          { "widget_type" => widget_type }
        end
      end

      class << self
        def state
          @state ||= default_state
        end

        def reset_state!
          @state = default_state
        end

        def default_state
          {
            header: HeaderRecord.new(
              "Operations Center",
              "Mount System Suite"
            ),
            sidebar: SidebarRecord.new(
              "System Overview",
              StatsRecord.new(7)
            ),
            tasks: [
              TaskRecord.new(
                1,
                "Deploy Worker",
                "Compile MRuby WASM bundle",
                false
              ),
              TaskRecord.new(
                2,
                "Verify Mounts",
                "Check polymorphic and nested mounts",
                false
              ),
            ],
            widgets: [
              TextWidgetRecord.new(
                101,
                "text",
                "All systems operational"
              ),
              CounterWidgetRecord.new(
                102,
                "counter",
                "Deploys Today",
                3
              ),
            ],
          }
        end
      end

      mount(
        facet: HeaderFacet,
        as: :header,
        type: :reference
      )

      mount(
        facet: SidebarLayoutFacet,
        as: :sidebar,
        type: :reference
      ) do
        mount(
          facet: StatsFacet,
          as: :content,
          type: :reference
        )
      end

      mount(
        facet: TaskFacet,
        as: :tasks,
        type: :collection
      )

      mount(
        facet: {
          "text" => TextWidgetFacet,
          "counter" => CounterWidgetFacet,
        },
        as: :widgets,
        type: :collection,
        polymorphic_key: :widget_type
      )

      view do |dashboard|
        render_to(:url) do |url|
          url.path(dashboard.api_path) if dashboard.api_path
        end

        render_to(:dom) do |d|
          d.div(id: "mounts-dashboard") do
            render(dashboard.header)
            render(dashboard.sidebar)

            d.section(id: "tasks-section") do
              d.h2("Tasks")
              dashboard.tasks.each do |task|
                render(task)
              end
            end

            d.section(id: "widgets-section") do
              d.h2("Polymorphic Widgets")
              dashboard.widgets.each do |widget|
                render(widget)
              end
            end
          end
        end
      end

      server_entity do
        find do |_id, query:|
          current = DashboardFacet.state
          build(
            self,
            header: current[:header],
            sidebar: current[:sidebar],
            tasks: current[:tasks],
            widgets: current[:widgets]
          )
        end
      end
    end
  end
end
