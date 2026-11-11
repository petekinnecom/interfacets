# frozen_string_literal: true

module Interfacets
  module Shared
    module Facet
      extend(ActiveSupport::Concern)

      class_methods do
        attr_accessor(:shared, :entity, :store)

        def mount(as:, type: nil, polymorphic_key: :type, facet: nil, on_missing: nil,
          validated: false, &block)
          if block
            parent_facet = facet
            facet = Module.new do
              include(Interfacets::Shared::Facet)

              server_entity do
                include(
                  parent_facet.server_entity_module
                )
              end

              entity_base do
                include(
                  parent_facet.entity_base_module
                )
              end

              client_entity do
                include(
                  parent_facet.client_entity_module
                )
              end

              view_class.view(&parent_facet.view_class.view) if parent_facet.view_class.view

              class_exec(&block)
            end
          end

          as_path = Array(as)
          define_nested_association = ->(klass, path, target_mod, target_type) do
            assoc_opts = { type: target_type }
            assoc_opts[:validated] = validated if path.size == 1
            assoc_opts[:polymorphic_key] = polymorphic_key if polymorphic_key
            assoc_opts[:on_missing] = on_missing if on_missing

            if path.size == 1
              klass.association(
                path.first,
                target_mod,
                **assoc_opts
              )
            else
              head, *tail = path
              klass.association(head) do
                define_nested_association.call(
                  self,
                  tail,
                  target_mod,
                  target_type
                )
              end
            end
          end

          server_entity do
            target_mod = (
              facet.is_a?(Hash) ?
                facet.transform_values(&:server_entity_module) :
                facet.server_entity_module
            )
            define_nested_association.call(
              self,
              as_path,
              target_mod,
              type
            )
          end

          client_entity do
            target_mod = (
              facet.is_a?(Hash) ?
                facet.transform_values(&:client_entity_module) :
                facet.client_entity_module
            )
            define_nested_association.call(
              self,
              as_path,
              target_mod,
              type
            )
          end

          entity_base do
            target_mod = (
              facet.is_a?(Hash) ?
                facet.transform_values(&:entity_base_module) :
                facet.entity_base_module
            )
            define_nested_association.call(
              self,
              as_path,
              target_mod,
              type
            )
          end
        end

        # rubocop:disable Style/ArgumentsForwarding, Naming/BlockForwarding
        def view(&block)
          view_class.view(&block)
        end
        # rubocop:enable Style/ArgumentsForwarding, Naming/BlockForwarding

        def view_class
          @view_class ||= Class.new(Interfacets::Shared::View)
        end

        def client_entity(&block)
          clients << block
        end

        def clients
          @clients ||= []
        end

        def client_entity_module
          @client_entity_module ||= (
            facet = self
            Module
              .new {
                extend(ActiveSupport::Concern)
                include(facet.entity_base_module)

                included do
                  define_singleton_method(:view) do
                    facet.view_class
                  end

                  entity_role("client")
                  facet.clients.each { class_exec(&_1) }
                end
              }
          )
        end

        def client_entity_class
          @client_entity_class ||= (
            facet = self
            Class
              .new(entity_base_class)
              .tap { |k|
                k.class_exec do
                  include(facet.client_entity_module)

                  define_singleton_method(:store) do
                    @store ||= (
                      ::Interfacets::Shared::GeneratedStore
                        .construct(self)
                        .tap { self.const_set("Store", _1) }
                    )
                  end

                  self.manifest = facet.entity_base_class

                  def channel(name, stream: "default", &block)
                    ch = Interfacets::Client::System.current_bus.channel(name)
                    target = ch.respond_to?(:builder) ? ch.builder(stream.to_s) : ch
                    instance_exec(target, &block) if block
                    target
                  end
                end
              }
          )
        end

        def entity_base(&block)
          bases << block
        end

        def bases
          @bases ||= []
        end

        def entity_base_module
          @entity_base_module ||= (
            facet = self
            Module
              .new {
                extend(ActiveSupport::Concern)
                include(Interfacets::Shared::EntityDsl)
                included do
                  facet.bases.each { class_exec(&_1) }
                end
              }
          )
        end

        def entity_base_class
          @entity_base_class ||= (
            facet = self

            Class
              .new(Shared::Entity)
              .tap { _1.include(facet.entity_base_module) }
              .tap { facet.const_set("EntityBase", _1) }
          )
        end

        def server_entity_module
          @server_entity_module ||= (
            facet = self
            Module
              .new {
                extend(ActiveSupport::Concern)
                include(facet.entity_base_module)
                included do
                  entity_role("server")
                  facet.servers.each { class_exec(&_1) }
                end
              }
          )
        end

        def server_entity_class
          @server_entity_class ||= (
            facet = self

            Class
              .new(entity_base_class) {
                include(facet.server_entity_module)

                attr_reader(:channel)
                def initialize(*a, channel:, **p, &b)
                  @channel = channel
                  super(*a, **p, &b)
                end

                self.manifest = facet.entity_base_class
              }
          ).tap { facet.const_set("ServerBase", _1) }
        end

        def server_entity(unshift: false, &block)
          if unshift
            servers.unshift(block)
          else
            servers << block
          end
        end

        def servers
          @servers ||= []
        end
      end
    end
  end
end
