# frozen_string_literal: true

module Interfacets
  module Shared
    module Validations
      extend(ActiveSupport::Concern)

      class Error
        NOT_GIVEN = Object.new

        attr_reader(
          :attribute,
          :message,
          :type,
          :origin,
          :value,
          :value_captured
        )
        def initialize(
          attribute:,
          message:,
          type: nil,
          origin: :client,
          value: NOT_GIVEN,
          value_captured: NOT_GIVEN
        )
          @attribute = attribute.to_sym
          @message = message.to_s
          @type = type || :custom
          @origin = origin.to_sym
          @value = value.equal?(NOT_GIVEN) ? nil : value
          @value_captured = (
            if value_captured.equal?(NOT_GIVEN)
              !value.equal?(NOT_GIVEN)
            else
              value_captured ? true : false
            end
          )
        end

        def value_captured?
          value_captured
        end

        def server?
          origin == :server
        end

        def client?
          origin == :client
        end

        def to_s
          message
        end

        def ==(other)
          if other.is_a?(Error)
            attribute == other.attribute && message == other.message && origin == other.origin
          else
            message == other.to_s
          end
        end
      end

      class Errors
        include(Enumerable)

        attr_reader(:entity, :errors)
        def initialize(entity = nil)
          @entity = entity
          @errors = {}
        end

        def add(attribute, message_or_type = :invalid, **options)
          attr_sym = attribute.to_sym
          origin = (options[:origin] || :client).to_sym
          type = options[:type] || (message_or_type.is_a?(Symbol) ? message_or_type : :custom)
          message = (
            if message_or_type.is_a?(Symbol)
              options[:message] || default_message_for(
                attr_sym,
                message_or_type,
                options
              )
            else
              message_or_type.to_s
            end
          )

          has_value = options.key?(:value) || (entity&.respond_to?(attr_sym))
          val = (
            if options.key?(:value)
              options[:value]
            elsif entity.respond_to?(attr_sym)
              entity.send(attr_sym)
            end
          )
          val = Utils.deep_dup(val) if has_value

          error_kwargs = {
            attribute: attr_sym,
            message: message,
            type: type,
            origin: origin,
            value_captured: has_value,
          }
          error_kwargs[:value] = val if has_value

          list = (errors[attr_sym] ||= [])
          existing_idx = list.find_index { |e| e.message == message }
          if existing_idx
            if origin == :server
              error = Error.new(**error_kwargs)
              list[existing_idx] = error
              return error
            end
            return list[existing_idx]
          end

          error = Error.new(**error_kwargs)
          list << error
          error
        end

        def clear
          errors.clear
        end

        def [](attribute)
          messages_for(attribute)
        end

        def for(attribute)
          errors[attribute.to_sym] || []
        end

        def messages_for(attribute)
          (errors[attribute.to_sym] || []).map(&:message)
        end

        def full_messages
          messages = []
          errors.each do |attr, err_list|
            err_list.each do |err|
              messages << full_message(attr, err.message)
            end
          end
          messages
        end

        def full_messages_for(attribute)
          (errors[attribute.to_sym] || []).map do |err|
            full_message(attribute, err.message)
          end
        end

        def full_message(attribute, message)
          return message if attribute.to_sym == :base

          "#{human_attribute_name(attribute)} #{message}".strip
        end

        def each(&block)
          if block
            errors.each do |attr, err_list|
              err_list.each do |err|
                yield(attr, err.message)
              end
            end
          else
            to_enum(:each)
          end
        end

        def to_h
          res = {}
          errors.each do |k, v|
            next if v.empty?

            res[k] = v.map(&:message)
          end
          res
        end
        alias_method(:to_hash, :to_h)

        def server_errors
          errors
            .values
            .flatten
            .select(&:server?)
        end

        def client_errors
          errors
            .values
            .flatten
            .select(&:client?)
        end

        def empty?
          errors.empty? || errors.values.all?(&:empty?)
        end

        def include?(attribute)
          attr_sym = attribute.to_sym
          errors.key?(attr_sym) && !errors[attr_sym].empty?
        end
        alias_method(:key?, :include?)
        alias_method(:has_key?, :include?)

        def any?(attribute = nil)
          if attribute
            include?(attribute)
          else
            !empty?
          end
        end

        def count
          errors.values.reduce(0) { |acc, errs| acc + errs.size }
        end
        alias_method(:size, :count)

        def delete(attribute)
          errors.delete(attribute.to_sym)
        end

        def visible_for?(attribute)
          attr_sym = attribute.to_sym
          errs = errors[attr_sym]
          return false if errs.nil? || errs.empty?

          errs.any? { |err| visible_error?(err) }
        end

        def visible_errors_for(attribute)
          attr_sym = attribute.to_sym
          errs = errors[attr_sym]
          return [] if errs.nil? || errs.empty?

          errs.select { |err| visible_error?(err) }.map(&:message)
        end

        private

        def visible_error?(error)
          if error.server?
            if entity.respond_to?(error.attribute)
              current_val = entity.send(error.attribute)
              error.value_captured? ? (error.value == current_val) : true
            else
              true
            end
          else
            return false unless entity
            return true if entity.respond_to?(:submitted?) && entity.submitted?
            return true if entity.respond_to?(:touched?) && entity.touched?(error.attribute)
            return true if entity.respond_to?(:changed?) && entity.changed?(error.attribute)

            false
          end
        end

        def human_attribute_name(attribute)
          attribute
            .to_s
            .tr("_", " ")
            .capitalize
        end

        def default_message_for(attribute, type, options = {})
          case type
          when :blank
            "can't be blank"
          when :too_short
            "is too short (minimum is #{options[:count]})"
          when :too_long
            "is too long (maximum is #{options[:count]})"
          when :wrong_length
            "is the wrong length (should be #{options[:count]} characters)"
          when :not_a_number
            "is not a number"
          when :greater_than
            "must be greater than #{options[:count]}"
          when :greater_than_or_equal_to
            "must be greater than or equal to #{options[:count]}"
          when :less_than
            "must be less than #{options[:count]}"
          when :less_than_or_equal_to
            "must be less than or equal to #{options[:count]}"
          when :equal_to
            "must be equal to #{options[:count]}"
          when :not_an_integer
            "must be an integer"
          when :inclusion
            "is not included in the list"
          when :exclusion
            "is reserved"
          when :confirmation
            "doesn't match #{human_attribute_name(
              options[:attribute] || attribute
            )}"
          when :invalid
            "is invalid"
          else
            raise(
              ArgumentError.new(
                "Unknown error type #{type.inspect} for #{attribute.inspect}: " \
                "pass message: or a String message to add a custom error"
              )
            )
          end
        end
      end

      class ValidatorRule
        attr_reader(:type)
        attr_reader(:attributes, :options, :block)
        def initialize(attributes, options = {}, &block)
          @attributes = Array(attributes).map(&:to_sym)
          @options = options
          @block = block
        end

        def validate(entity)
          return if condition_skips?(entity)

          if block
            Utils.permissive_exec(entity, entity, &block)
          else
            attributes.each do |attr|
              val = entity.respond_to?(attr) ? entity.send(attr) : nil
              validate_attribute(entity, attr, val)
            end
          end
        end

        private

        def condition_skips?(entity)
          return true if options[:if] && !condition_result(entity, options[:if])
          return true if options[:unless] && condition_result(entity, options[:unless])

          false
        end

        def condition_result(entity, cond)
          if cond.is_a?(Proc)
            Utils.permissive_exec(entity, entity, &cond)
          else
            entity.send(cond)
          end
        end

        def validate_attribute(entity, attr, val)
          return if options[:allow_nil] && val.nil?
          return if options[:allow_blank] && Utils.blank?(val)

          validate_rules(entity, attr, val)
        end

        def validate_rules(entity, attr, val)
          validate_presence(entity, attr, val)
          validate_format(entity, attr, val)
          validate_length(entity, attr, val)
          validate_inclusion(entity, attr, val)
          validate_exclusion(entity, attr, val)

          if options[:confirmation]
            opts = options[:confirmation].is_a?(Hash) ? options[:confirmation] : {}
            validate_confirmation(entity, attr, val, opts)
          end

          if options[:numericality]
            opts = options[:numericality].is_a?(Hash) ? options[:numericality] : {}
            validate_numericality(entity, attr, val, opts)
          end
        end

        def validate_presence(entity, attr, val)
          return unless options[:presence] && Utils.blank?(val)

          msg = options[:presence].is_a?(Hash) ? options[:presence][:message] : nil
          entity.errors.add(attr, :blank, message: msg)
        end

        def validate_format(entity, attr, val)
          return unless options[:format]

          opts = options[:format].is_a?(Hash) ? options[:format] : { with: options[:format] }
          val_str = val.to_s
          invalid = (opts[:with] && !opts[:with].match(val_str)) ||
            (opts[:without]&.match(val_str))
          entity.errors.add(
            attr,
            :invalid,
            message: opts[:message]
          ) if invalid
        end

        def validate_length(entity, attr, val)
          return unless options[:length]

          opts = options[:length]
          len = val ? val.to_s.length : 0
          if opts[:minimum] && len < opts[:minimum]
            entity.errors.add(
              attr,
              :too_short,
              count: opts[:minimum],
              message: opts[:message]
            )
          elsif opts[:maximum] && len > opts[:maximum]
            entity.errors.add(
              attr,
              :too_long,
              count: opts[:maximum],
              message: opts[:message]
            )
          elsif opts[:is] && len != opts[:is]
            entity.errors.add(
              attr,
              :wrong_length,
              count: opts[:is],
              message: opts[:message]
            )
          elsif opts[:in] && !opts[:in].include?(len)
            if len < opts[:in].min
              entity.errors.add(
                attr,
                :too_short,
                count: opts[:in].min,
                message: opts[:message]
              )
            else
              entity.errors.add(
                attr,
                :too_long,
                count: opts[:in].max,
                message: opts[:message]
              )
            end
          end
        end

        def validate_inclusion(entity, attr, val)
          return unless options[:inclusion]

          raw_inc = options[:inclusion]
          opts = raw_inc.is_a?(Hash) ? raw_inc : { in: raw_inc }
          list = opts[:in]
          entity.errors.add(
            attr,
            :inclusion,

            message: opts[:message]
          ) if list && !list.include?(val)
        end

        def validate_exclusion(entity, attr, val)
          return unless options[:exclusion]

          raw_exc = options[:exclusion]
          opts = raw_exc.is_a?(Hash) ? raw_exc : { in: raw_exc }
          list = opts[:in]
          entity.errors.add(
            attr,
            :exclusion,
            message: opts[:message]
          ) if list&.include?(val)
        end

        def validate_confirmation(entity, attr, val, opts)
          confirmed_attr = (opts[:attribute] || :"#{attr}_confirmation").to_sym
          return unless entity.respond_to?(confirmed_attr)

          confirm_val = entity.send(confirmed_attr)
          return if confirm_val.nil?

          matches = (
            if opts[:case_sensitive] == false && val.is_a?(String)
              val.casecmp(confirm_val.to_s).zero?
            else
              val == confirm_val
            end
          )

          return if matches

          entity.errors.add(
            attr,
            :confirmation,
            attribute: confirmed_attr,
            message: opts[:message] || options[:message],
          )
        end

        def validate_numericality(entity, attr, val, opts)
          raw = val.to_s.strip
          num = (
            begin
              if opts[:only_integer]
                Integer(raw)
              else
                Float(raw)
              end
            rescue ArgumentError, TypeError
              nil
            end
          )

          if num.nil?
            entity.errors.add(
              attr,
              opts[:only_integer] ? :not_an_integer : :not_a_number,
              message: opts[:message],
            )
            return
          end

          if opts[:greater_than] && num <= opts[:greater_than]
            entity.errors.add(
              attr,
              :greater_than,
              count: opts[:greater_than],
              message: opts[:message],
            )
          end
          if opts[:greater_than_or_equal_to] && num < opts[:greater_than_or_equal_to]
            entity.errors.add(
              attr,
              :greater_than_or_equal_to,
              count: opts[:greater_than_or_equal_to],
              message: opts[:message],
            )
          end
          if opts[:less_than] && num >= opts[:less_than]
            entity.errors.add(
              attr,
              :less_than,
              count: opts[:less_than],
              message: opts[:message]
            )
          end
          if opts[:less_than_or_equal_to] && num > opts[:less_than_or_equal_to]
            entity.errors.add(
              attr,
              :less_than_or_equal_to,
              count: opts[:less_than_or_equal_to],
              message: opts[:message],
            )
          end
          if opts[:equal_to] && num != opts[:equal_to]
            entity.errors.add(
              attr,
              :equal_to,
              count: opts[:equal_to],
              message: opts[:message]
            )
          end
        end
      end

      included do
        def self.validators
          @validators ||= []
        end

        def self.reject_unsupported_validator_options!(options)
          return unless options.key?(:on)

          raise(
            ArgumentError.new(
              "The `on:` validator option is not supported (entities have no validation contexts)"
            )
          )
        end

        def self.validate(*args, &block)
          options = args.last.is_a?(Hash) ? args.pop : {}
          reject_unsupported_validator_options!(options)
          if block
            validators << ValidatorRule.new(nil, options, &block)
          else
            args.each do |method_name|
              validators << ValidatorRule.new(nil, options) do
                send(method_name)
              end
            end
          end
        end

        def self.validates(*attributes, **options)
          raise(
            ArgumentError.new(
              "At least one attribute must be specified"
            )
          ) if attributes.empty?

          reject_unsupported_validator_options!(options)
          validators << ValidatorRule.new(attributes, options)
        end

        def errors
          @errors ||= Errors.new(self)
        end

        def touched?(attribute)
          @touched_attributes ||= {}
          @touched_attributes.key?(attribute.to_sym)
        end

        def touch!(*attributes)
          @touched_attributes ||= {}
          validated_children.each(&:touch!) if attributes.empty?
          if attributes.empty?
            attrs = (
              if self.class.respond_to?(:attributes)
                self.class.attributes
              elsif self.class.respond_to?(:accessors)
                self.class.accessors
              else
                {}
              end
            )
            attrs.each_key { |acc| @touched_attributes[acc.to_sym] = true }
          else
            attributes.each { |attr| @touched_attributes[attr.to_sym] = true }
          end
          self
        end

        def untouched!(*attributes)
          @touched_attributes ||= {}
          validated_children.each(&:untouched!) if attributes.empty?
          if attributes.empty?
            @touched_attributes.clear
          else
            attributes.each { |attr| @touched_attributes.delete(attr.to_sym) }
          end
          self
        end

        def submitted?
          @submitted == true
        end

        def submitted!
          @submitted = true
          validated_children.each(&:submitted!)
          self
        end

        def reset_submission!
          @submitted = false
          validated_children.each(&:reset_submission!)
          self
        end

        def errors_if_changed(attr)
          errors.visible_for?(attr) ? errors[attr] : nil
        end

        def valid?
          validate
        end

        # Entities of the loaded children of every `validated` association.
        def validated_children
          self
            .class
            .associations
            .each_value
            .select(&:validated?)
            .flat_map do |spec|
              handler = association(spec.name)
              handler.collection? ? handler.get.to_a : [handler.get].compact
            end
        end

        def validate
          preserved_server_errors = (
            if errors.respond_to?(:server_errors)
              errors.server_errors.select do |err|
                if respond_to?(err.attribute)
                  current_val = send(err.attribute)
                  err.value_captured? ? (err.value == current_val) : true
                else
                  true
                end
              end
            else
              []
            end
          )

          errors.clear

          preserved_server_errors.each do |err|
            opts = {
              origin: :server,
              type: err.type,
            }
            opts[:value] = err.value if err.value_captured?
            errors.add(
              err.attribute,
              err.message,
              **opts,
            )
          end

          self
            .class
            .validators
            .each do |rule|
              rule.validate(self)
            end

          children_valid = validated_children.map(&:validate).all?

          errors.empty? && children_valid
        end

        def merge_record_errors(rec = nil)
          rec ||= (respond_to?(:record) ? record : nil)
          return if rec.nil?

          if rec.respond_to?(:model) && rec.model && rec.model.respond_to?(:errors)
            rec_errors_empty = (
              if rec.respond_to?(:errors) && rec.errors.respond_to?(:empty?)
                rec.errors.empty?
              else
                false
              end
            )
            model_has_errors = (
              rec
                .model
                .errors
                .respond_to?(:empty?) ? !rec
                                           .model
                                           .errors
                                           .empty? : true
            )
            if !rec.respond_to?(:errors) || rec_errors_empty || model_has_errors
              rec = rec.model
            end
          end

          return if rec.nil? || !rec.respond_to?(:errors)

          rec_errors = rec.errors
          if rec_errors.respond_to?(:each)
            rec_errors.each do |error|
              if error.respond_to?(:attribute) && error.respond_to?(:message)
                opts = { origin: :server }
                opts[:value] = send(error.attribute) if respond_to?(error.attribute)
                errors.add(
                  error.attribute,
                  error.message,
                  **opts
                )
              elsif error.is_a?(Array)
                attr, msgs = error
                opts = { origin: :server }
                opts[:value] = send(attr) if respond_to?(attr)
                Array(msgs).each do |msg|
                  errors.add(attr, msg, **opts)
                end
              end
            end
          elsif rec_errors.respond_to?(:to_hash)
            rec_errors.to_hash.each do |attr, messages|
              opts = { origin: :server }
              opts[:value] = send(attr) if respond_to?(attr)
              Array(messages).each do |msg|
                errors.add(attr, msg, **opts)
              end
            end
          elsif rec_errors.respond_to?(:to_h)
            rec_errors.to_h.each do |attr, messages|
              opts = { origin: :server }
              opts[:value] = send(attr) if respond_to?(attr)
              Array(messages).each do |msg|
                errors.add(attr, msg, **opts)
              end
            end
          end
        end
      end

    end
  end
end
