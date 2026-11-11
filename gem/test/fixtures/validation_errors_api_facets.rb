# frozen_string_literal: true

module Interfacets
  module Test
    # Facet for facet_validation_errors_api_test. It lives in a fixture (an asset path) so the same
    # facet runs on the inline bus and in mruby.
    module ValidationErrorsApi
      class << self
        # Server-side state set by the test before visiting.
        attr_accessor(:record)
      end

      module ErrorsFacet
        include(Interfacets::Shared::Facet)
        include(
          Interfacets::Shared::BasicRoutable
        )

        view do |form|
          render_to(:dom) do |c|
            form.validate
            e = form.errors
            c.input(
              id: "name-input",
              value: form.name,
              onChange: ->(val) { form.name = val },
            )
            c.span(id: "full") { c.str(e.full_messages.join("|")) }
            c.span(id: "full-name") do
              c.str(
                e.full_messages_for(:name).join("|")
              )
            end
            c.span(id: "to-h") { c.str(e.to_h.inspect) }
            c.span(id: "count") { c.str(e.count.to_s) }
            c.span(id: "size") { c.str(e.size.to_s) }
            c.span(id: "empty") { c.str(e.empty?.to_s) }
            c.span(id: "include-name") { c.str(e.include?(:name).to_s) }
            c.span(id: "key-email") { c.str(e.key?(:email).to_s) }
            c.span(id: "any-name") { c.str(e.any?(:name).to_s) }
            c.span(id: "any") { c.str(e.any?.to_s) }
            c.span(id: "each") do
              c.str(

                e
                  .each
                  .map { |a, m| "#{a}=#{m}" }
                  .join("|")

              )
            end
            c.span(id: "if-changed") do
              c.str(
                form.errors_if_changed(:name).inspect
              )
            end
            c.span(id: "visible") do
              c.str(
                e.visible_errors_for(:name).join("|")
              )
            end
            c.span(id: "server") do
              c.str(

                e
                  .server_errors
                  .map(&:message)
                  .join("|")

              )
            end
            c.span(id: "client") do
              c.str(

                e
                  .client_errors
                  .map(&:message)
                  .join("|")

              )
            end
            c.span(id: "probe") { c.str(form.probe.to_s) }
            c.span(id: "for-name") do
              c.str(

                e
                  .for(:name)
                  .map {
                    "#{_1.type}/#{_1.origin}"
                  }
                  .join("|")

              )
            end

            c.button(
              "server_error",
              onClick: -> { form.add_server_error }
            )
            c.button(
              "probe_visibility",
              onClick: -> { form.probe_visibility }
            )
            c.button(
              "delete_name",
              onClick: -> { form.errors.delete(:name) }
            )
            c.button(
              "save_hash",
              onClick: -> { form.save_hash }
            )
            c.button(
              "save_pairs",
              onClick: -> { form.save_pairs }
            )
            c.button(
              "save_objects",
              onClick: -> { form.save_objects }
            )
            c.button(
              "save_to_h",
              onClick: -> { form.save_to_h }
            )
            c.button(
              "save_to_hash_only",
              onClick: -> { form.save_to_hash_only }
            )
            c.button(
              "save_blank_record",
              onClick: -> { form.save_blank_record }
            )
          end
        end

        entity_base do
          accessor(:name)
          accessor(:email)
          accessor(:scenario)
          accessor(:probe)

          validate do
            case scenario
            when "duplicates"
              errors.add(:name, "twice")
              errors.add(:name, "twice")
            when "symbols"
              errors.add(:name, :blank)
              errors.add(:name, :too_short, count: 9)
              errors.add(:name, :inclusion)
              errors.add(:name, :exclusion)
              errors.add(
                :name,
                :confirmation,
                attribute: :email
              )
              errors.add(:name, :invalid)
            when "unknown_type"
              errors.add(:name, :something_unknown)
            when "unknown_type_with_message"
              errors.add(
                :name,
                :something_unknown,
                message: "is odd"
              )
              errors.add(:name, :invalid)
            when "server_replaces_client"
              errors.add(:name, "same")
              errors.add(:name, "same", origin: :server)
            when "base"
              errors.add(:base, "whole form is off")
              errors.add(:email, "is weird")
            end
          end

          server_action(:save_hash)
          server_action(:save_pairs)
          server_action(:save_objects)
          server_action(:save_to_h)
          server_action(:save_to_hash_only)
          server_action(:save_blank_record)
          action(
            :server_error,
            accepted_by: :client
          )
          action(
            :add_server_error,
            accepted_by: :client
          )
          action(
            :probe_visibility,
            accepted_by: :client
          )
        end

        client_entity do
          entity_role("client")

          # Adds a server-origin error on the client, as if it came back from the server.
          def add_server_error
            errors.add(
              :name,
              "already taken",
              origin: :server
            )
          end

          # Reads server-error visibility from a handler, i.e. between an edit and the next
          # validate.
          def probe_visibility
            errors.add(
              :name,
              "already taken",
              origin: :server
            )
            before = errors.visible_for?(:name)
            self.name = "#{name}-edited"
            self.probe = "#{before}/#{errors.visible_for?(:name)}"
          end
        end

        server_entity do
          entity_role("server")

          find do |_id, _query = nil|
            build(
              self,
              Interfacets::Test::ValidationErrorsApi.record
            )
          end

          def save_hash
            merge_record_errors(

              OpenStruct.new(

                errors: { name: ["bad one", "bad two"],
                          email: "bad mail" }

              )

            )
          end

          def save_pairs
            # An enumerable of [attribute, messages] pairs, without #attribute/#message
            merge_record_errors(

              OpenStruct.new(

                errors: [[:name, ["pair bad"]],
                  [:email, "pair mail"]]

              )

            )
          end

          def save_objects
            err = Struct.new(:attribute, :message)
            merge_record_errors(
              OpenStruct.new(
                errors: [err.new(:name, "object bad")]
              )
            )
          end

          def save_to_h
            # Only responds to to_h (not each / to_hash)
            holder = Class.new do
              def to_h
                { name: ["to_h bad"] }
              end
            end
            merge_record_errors(
              OpenStruct.new(errors: holder.new)
            )
          end

          def save_to_hash_only
            holder = Class.new do
              def to_hash
                { name: "hash only bad" }
              end
            end
            merge_record_errors(
              OpenStruct.new(errors: holder.new)
            )
          end

          def save_blank_record
            merge_record_errors(nil)
            merge_record_errors(OpenStruct.new)
            store.saved = true
          end
        end
      end
    end
  end
end
