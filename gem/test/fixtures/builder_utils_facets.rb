# frozen_string_literal: true

module Interfacets
  module Test
    # Facets for facet_builder_utils_test. Anything a test observes is rendered into the DOM.
    module PermissiveExec
      module HandlerArity
        include(Interfacets::Test::ThingFacet)
        entity_base do
          accessor(:tags, accepted_by: :client)
        end
        view do |thing|
          render_to(:dom) do |c|
            seen = ->(value) {
              thing.tags = (
                          thing
                            .tags
                            .dup
                            .push(value)
                        )
            }
            c.span(thing.name)
            c.div(

              thing
                .tags
                .map(&:inspect)
                .join("|"),

              id: "seen"

            )
            c.button(
              "none",
              onClick: -> { seen.call(:none) }
            )
            c.button(
              "one",
              onClick: ->(e) { seen.call(e) }
            )
            c.button(
              "proc",
              onClick: proc { seen.call(:proc) }
            )
            c.button(
              "proc-arg",
              onClick: proc { |e| seen.call([:proc, e]) }
            )
            c.button(
              "splat",
              onClick: ->(*args) { seen.call(args) }
            )
          end
        end
      end

      module EntityScopedCallback
        include(Interfacets::Test::ThingFacet)
        view do |thing|
          render_to(:dom) do |c|
            c.span(thing.name)
            c.button(

              "go",

              onClick: -> {
                channel(:timer) { |t|
                  t.callback(in_ms: 1.0) {
                    self.name = "timed"
                  }
                }
              }

            )
          end
        end
      end

      module PresenceValidation
        include(Interfacets::Test::ThingFacet)
        entity_base do
          accessor(:tag, accepted_by: :client)
          validates(:tag, presence: true)
        end
        view do |thing|
          render_to(:dom) do |c|
            c.span(thing.errors[:tag].join(","))
            {
              "nil" => nil, "empty" => "", "spaces" => "  \t", "text" => "x",
              "zero" => 0, "false" => false, "true" => true,
              "empty-array" => [], "array" => [1], "empty-hash" => {}, "hash" => { a: 1 },
            }.each do |label, value|
              c.button(
                label,
                onClick: -> { thing.tag = value }
              )
            end
          end
        end
      end

      module AllowBlank
        include(Interfacets::Test::ThingFacet)
        entity_base do
          accessor(:tag, accepted_by: :client)
          validates(
            :tag,
            format: { with: /\Aok\z/ },
            allow_blank: true
          )
        end
        view do |thing|
          render_to(:dom) do |c|
            c.span(thing.errors[:tag].join(","))
            ["ok", "no", "", "  "].each do |v|
              c.button(
                "v:#{v}",
                onClick: -> { thing.tag = v }
              )
            end
          end
        end
      end

      module DeepDup
        include(Interfacets::Test::ThingFacet)
        entity_base do
          accessor(:tags, accepted_by: :client)
          accessor(:meta, accepted_by: :client)
        end
        view do |thing|
          render_to(:dom) do |c|
            c.span(
              thing.changed? ? "dirty" : "clean"
            )
            c.div(
              thing.tags.join(",") + "|" + thing.meta.to_json
            )
            c.button(
              "push",
              onClick: -> { thing.tags << "b" }
            )
            c.button(
              "deep",
              onClick: -> { thing.meta["k"] << "w" }
            )
            c.button(
              "revert",
              onClick: -> { thing.changeset.revert! }
            )
          end
        end
      end
    end
  end
end
