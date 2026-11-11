# frozen_string_literal: true

class User < ApplicationRecord
  has_one(:address, autosave: true)
  has_many(:phone_numbers, autosave: true)
end
