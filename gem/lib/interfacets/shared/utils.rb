# frozen_string_literal: true

module Interfacets
  module Shared
    module Utils
      # rubocop:disable Style/ArgumentsForwarding
      def self.permissive_exec(receiver, *args, &lambda)
        if lambda.arity.zero?
          receiver.instance_exec(&lambda)
        else
          receiver.instance_exec(*args, &lambda)
        end
      end
      # rubocop:enable Style/ArgumentsForwarding

      def self.blank?(obj)
        return true if obj.nil? || obj == false
        return false if obj == true || obj.is_a?(Numeric)
        return obj.empty? if obj.is_a?(Array) || obj.is_a?(Hash)
        return !obj.match(/\S/) if obj.is_a?(String)
        return obj.empty? if obj.respond_to?(:empty?)

        false
      end

      def self.present?(str)
        !blank?(str)
      end

      def self.presence(obj)
        present?(obj) ? obj : nil
      end

      def self.deep_dup(obj)
        case obj
        when Hash
          result = {}
          obj.each do |k, v|
            result[deep_dup(k)] = deep_dup(v)
          end
          result
        when Array
          obj.map { deep_dup(_1) }
        when String
          obj.dup
        when Numeric, Symbol, TrueClass, FalseClass, NilClass
          obj
        else
          begin
            obj.dup
          rescue TypeError
            obj
          end
        end
      end
    end
  end
end
