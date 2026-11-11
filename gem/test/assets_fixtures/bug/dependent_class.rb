# frozen_string_literal: true

class DependentClass
  def self.value
    BaseClass::MY_VALUE
  end
end
