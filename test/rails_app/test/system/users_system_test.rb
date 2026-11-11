# frozen_string_literal: true

require("application_system_test_case")

class UsersSystemTest < ApplicationSystemTestCase
  def test_users_index__renders_page
    User.create!(name: "Alice")

    visit("/ui/users/index")

    assert_selector("h1", text: "Users")
    assert_selector("a", text: "Create New")
    assert_selector("li a", text: "Alice")
  end
end

