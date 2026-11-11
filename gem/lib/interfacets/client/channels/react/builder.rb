# frozen_string_literal: true

module Interfacets
  module Client
    module Channels
      module React
        class Builder
          attr_reader(
            :nodes,
            :callbacks,
            :entity,
            :stack
          )
          def initialize(entity)
            @entity = entity
            @nodes = []
            @callbacks = {}
            @stack = []
          end

          def __reset__
            @nodes = []
            @stack = []
          end

          def apply(new_nodes)
            new_nodes.each { nodes << _1 }
          end

          def capture
            raise(ArgumentError) unless block_given?

            original_nodes = nodes
            @nodes = []
            yield
            captured_nodes = nodes
            @nodes = original_nodes
            captured_nodes
          end

          def string(val)
            string_node(val)
          end

          # rubocop:disable Style/ArgumentsForwarding, Naming/BlockForwarding
          def str(*args, **opts, &block)
            string(*args, **opts, &block)
          end
          # rubocop:enable Style/ArgumentsForwarding, Naming/BlockForwarding

          # Need to override ruby's "p" methods (ie, puts)
          # rubocop:disable Style/ArgumentsForwarding, Naming/BlockForwarding
          def p(*args, **opts, &block)
            add_node("p", *args, **opts, &block)
          end
          # rubocop:enable Style/ArgumentsForwarding, Naming/BlockForwarding

          def f(id, callback = nil, &block)
            register_handler(
              id: id.to_json,
              callback: callback || block
            )
          end

          def prop(path)
            paths = (
              if path.is_a?(String)
                path.split(".")
              elsif path.is_a?(Symbol)
                [path.to_s]
              else
                path
              end
            )

            {
              type: "interfacets:react-dom:prop",
              payload: { path: paths },
            }
          end

          # rubocop:disable Style/ArgumentsForwarding, Naming/BlockForwarding
          def function(*args, **opts, &block)
            f(*args, **opts, &block)
          end
          # rubocop:enable Style/ArgumentsForwarding, Naming/BlockForwarding

          def respond_to_missing?(_name, _include_private = false)
            true
          end

          # rubocop:disable Style/ArgumentsForwarding, Naming/BlockForwarding
          def method_missing(meth, *args, **opts, &block)
            raise if meth.to_s == "name"
            add_node(meth, *args, **opts, &block)
          end
          # rubocop:enable Style/ArgumentsForwarding, Naming/BlockForwarding

          private

          def string_node(str)
            nodes << {
              type: "interfacets:string-node",
              attributes: { value: str },
            }
          end

          def register_handler(id:, callback:)
            callbacks[id] = callback

            {
              type: "interfacets:react-dom:memoized-action",
              payload: { id: },

            }
          end

          def add_node(element, str = nil, **attrs)
            raise(
              "cannot pass both a block and a string"
            ) if str && block_given?
            raise if element == :entity

            new_element = {
              type: "interfacets:react-dom:element",
              element:,
              children: [],
              attributes: (
                attrs
                  .transform_values { transform_attr(_1) }
              ),
            }

            if block_given? || str
              # recurse
              original_nodes = nodes
              @nodes = new_element[:children]
              begin
                yield if block_given?
                string_node(str) if str
              ensure
                @nodes = original_nodes
              end
            end

            nodes << new_element
            new_element
          end

          def transform_attr(value)
            if value.is_a?(Proc)
              register_handler(
                id: value.object_id.to_s,
                callback: value,
              )

              {
                type: "interfacets:react-dom:action",
                payload: { id: value.object_id.to_s },
              }
            elsif value.is_a?(Array)
              value.map { transform_attr(_1) }
            elsif value.is_a?(Hash)
              value.transform_values { transform_attr(_1) }
            else
              value
            end
          end
        end
      end
    end
  end
end
