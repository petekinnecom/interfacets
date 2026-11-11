# frozen_string_literal: true

class BaseClass
  include(MyModule)

  def self.inherited(subclass)
    subclass.instance_variable_set(:@inherited_hook_fired, true)
    super
  end

  def base_method
    "from base"
  end
end
