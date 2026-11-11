# frozen_string_literal: true

module Interfacets
  module Shared
    class View
      class Evaluator
        # rubocop:disable Style/ArgumentsForwarding
        def self.call(**opts)
          new(**opts).call
        end
        # rubocop:enable Style/ArgumentsForwarding

        attr_reader(
          :entity,
          :channels,
          :block,
          :props,
          :template_block,
          :data
        )
        def initialize(entity:, channels:, block:, props: {}, template_block: nil)
          @entity = entity
          @channels = channels
          @block = block
          @props = props
          @template_block = template_block
          @data = Hash.new { |h, k| h[k] = { streams: {} } }
        end

        def call
          entity.validate if entity.respond_to?(:validate)
          instance_exec(entity, &block)
        end

        def render(target, **props, &block)
          if target.is_a?(Class) && target.respond_to?(:render) && target < Interfacets::Client::Template
            target.render(
              self,
              @current_builder,
              **props,
              &block
            )
          else
            target
              .class
              .view
              .render(
                entity: target,
                channels: channels,
                props: props,
                block: block
              )
          end
        end

        # rubocop:disable Style/ArgumentsForwarding
        def render_to(channel_id, stream: "default", slots: [], **_opts, &block)
          channel_id = channel_id.to_s

          builder = (
            channels
              .fetch(channel_id)
              .builder(stream.to_s)
          )

          @current_builder = builder

          if props.any? || template_block
            slots_obj = Interfacets::Client::Template.create(
              self,
              builder,
              slots: slots,
              &template_block
            )
            instance_exec(
              builder,
              args: props, slots: slots_obj,
              &block
            )
          else
            instance_exec(builder, &block)
          end
        end
        # rubocop:enable Style/ArgumentsForwarding

        def channel(name, stream: "default", &block)
          ch = channels.fetch(name.to_s)
          target = ch.respond_to?(:builder) ? ch.builder(stream.to_s) : ch
          instance_exec(target, &block) if block
          target
        end
      end

      class << self
        def view(&block)
          @view = block if block_given?
          @view
        end

        # rubocop:disable Style/ArgumentsForwarding
        def render(**opts)
          new.render(**opts)
        end
        # rubocop:enable Style/ArgumentsForwarding
      end

      def render(entity:, channels:, props: {}, block: nil)
        return unless self.class.view

        Evaluator.call(
          entity: entity,
          channels: channels,
          block: self.class.view,
          props: props,
          template_block: block
        )
      end
    end
  end
end
