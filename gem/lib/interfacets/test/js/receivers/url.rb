# frozen_string_literal: true

require('uri')

module Interfacets
  module Test
    module Js
      module Receivers
        class Url
          class Stream
            attr_reader(:state)
            def initialize(state)
              @state = state || {}
            end

            def url
              url_spec = state["urlSpec"]
              return unless url_spec

              base_url = url_spec["url"]
              query_params = url_spec["queryParams"]

              return base_url if query_params.nil? || query_params.empty?

              uri = URI(base_url)
              uri.query = URI.encode_www_form(query_params)
              uri.to_s
            end

            def redirected_url
              state["redirectSpec"] || state["redirectUrlSpec"]
            end

            def rendered_url
              render_spec = state["renderUrlSpec"] || state["navigateUrlSpec"]
              return unless render_spec

              base_url = render_spec["url"]
              query_params = render_spec["queryParams"]

              return base_url if query_params.nil? || query_params.empty?

              uri = URI(base_url)
              uri.query = URI.encode_www_form(query_params)
              uri.to_s
            end
            alias_method(:navigated_url, :rendered_url)
          end

          attr_reader(:server)
          attr_reader(
            :name,
            :router,
            :response_queue
          )
          def initialize(name:, router: nil)
            @name = name
            @router = router
            @response_queue = []
          end

          def receive(payload:, dispatch:)
            @dispatch = dispatch

            return if payload.nil?
            return if payload.empty?
            return if payload.dig("streams", "default").nil?
            return if payload.dig("streams", "default").empty?

            default_stream = payload.dig("streams", "default")
            @handler = Stream.new(default_stream)

            render_spec = default_stream["renderUrlSpec"] || default_stream["navigateUrlSpec"]
            return unless render_spec && router

            url = render_spec["url"]
            query_params = render_spec["queryParams"]
            if query_params && !query_params.empty?
              uri = URI(url)
              uri.query = URI.encode_www_form(query_params)
              url = uri.to_s
            end

            response_queue << router.call(url).render
          end

          attr_reader(:handler)

          def flush_responses
            response_queue.tap { @response_queue = [] }
          end
        end
      end
    end
  end
end
