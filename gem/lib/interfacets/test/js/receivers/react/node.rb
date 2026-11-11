# frozen_string_literal: true

require("nokogiri")

module Interfacets
  module Test
    module Js
      module Receivers
        class React
          class Node
            def self.parse(json:, dispatch:, validation_engine:)
              new(
                xml: XmlParser.new(json, validation_engine:).call,
                dispatch:,
                validation_engine:,
                parent: nil,
              )
            end

            Error = Class.new(StandardError)
            NoMatchesError = Class.new(Error)
            MultipleMatchesError = Class.new(Error)
            StaleNodeError = Class.new(Error) do
              def initialize
                super(
                  <<~TXT
                    This node is stale and cannot be used. This occurs when the facet \
                    has been updated and you are using a reference to an out-of-date \
                    node. Re-fetch the node using `page.dom` rather than storing a \
                    reference to the node.
                  TXT
                )
              end
            end

            attr_reader(
              :xml,
              :dispatch,
              :parent,
              :validation_engine
            )
            def initialize(xml:, dispatch:, parent:, validation_engine:)
              @xml = xml
              @dispatch = dispatch
              @parent = parent
              @validation_engine = validation_engine
            end

            def stale!
              @stale = true
            end

            def stale?
              @stale || parent&.stale?
            end

            def component_name
              raise(StaleNodeError) if stale?

              xml.name
            end

            def props
              raise(StaleNodeError) if stale?

              xml.attributes.transform_values do |attr|
                attr
                  .value
                  .then {
                    begin
                              JSON.parse(_1)
                            rescue
                              _1
                            end
                  }
                  .then { captured_to_nodes(_1) }
              end
            end

            def content
              raise(StaleNodeError) if stale?

              xml.content
            end

            def one(...)
              raise(StaleNodeError) if stale?

              all(...)
                .tap {
                  if _1.count == 0
                    raise(NoMatchesError)
                  elsif _1.count > 1
                    raise(
                      MultipleMatchesError.new(_1.map(&:content).join(", "))
                    )
                  end
                }
                .first
            end

            EMPTY_ARG = Object.new

            def all(*a, content: EMPTY_ARG, **p)
              raise(StaleNodeError) if stale?

              xml
                .css(*a, **p)
                .map {
                  Node.new(
                    xml: _1,
                    dispatch:,
                    parent: self,
                    validation_engine:
                  )
                }
                .select {
                  (
                    content == EMPTY_ARG || (
                      if content.is_a?(Regexp)
                        _1.content.match?(content)
                      else
                        _1.content == content
                      end
                    )
                  )
                }

            end

            def attribute(name)
              raise(StaleNodeError) if stale?

              xml
                .attribute(name)
                &.value
                &.then {
                  begin
                             JSON.parse(_1)
                           rescue
                             _1
                           end
                }
                &.then { captured_to_nodes(_1) }
            end

            def trigger(name, data = {})
              raise(StaleNodeError) if stale?

              validation_engine&.validate_event(xml.name, name, data)

              value = attribute(name.to_s)
              raise(
                "No event handler registered for: #{name}"
              ) unless value

              value["payload"]["event"] = data
              dispatch.(value)
            end

            private

            # Captured elements (`c.capture { ... }`) are passed as props; expose them as Nodes.
            def captured_to_nodes(value)
              if XmlParser.element_node?(value)
                build_child(value)
              elsif value.is_a?(Array) && value.any? && value.all? { XmlParser.element_node?(_1) }
                value.map { build_child(_1) }
              else
                value
              end
            end

            def build_child(raw)
              Node.new(
                xml: XmlParser.parse_node(raw),
                dispatch:,
                parent: self,
                validation_engine:
              )
            end
          end
        end
      end
    end
  end
end
