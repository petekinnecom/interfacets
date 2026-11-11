# frozen_string_literal: true

module Interfacets
  module Test
    module H
      def self.j(hash)
        JSON.parse(hash.to_json)
      end
    end
  end
end
