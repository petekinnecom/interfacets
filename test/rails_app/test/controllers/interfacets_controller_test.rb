# frozen_string_literal: true

require("test_helper")

class InterfacetsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = User.create!(name: "Initial User")
  end

  def test_show__escapes_json_in_script_tags
    xss_user = User.create!(
      name: "XSS User </script><script>alert('xss')</script>"
    )

    get("/ui/users/#{xss_user.id}")

    assert_response(:success)
    refute_includes(
      @response.body,
      "</script><script>alert('xss')</script>"
    )
    assert_includes(
      @response.body,

      '\u003c/script\u003e\u003cscript\u003ealert(\'xss\')\u003c/script\u003e'
    )
  end

  def test_update__raises_key_error_without_event
    assert_raises(KeyError) do
      put(
        "/ui/users/#{@user.id}",
        params: {},
        as: :json
      )
    end
  end

  def test_update__raises_key_error_without_payload
    assert_raises(KeyError) do
      put(
        "/ui/users/#{@user.id}",
        params: { event: {} },
        as: :json
      )
    end
  end

  def test_update__raises_key_error_with_nil_payload
    assert_raises(KeyError) do
      put(
        "/ui/users/#{@user.id}",
        params: { event: { payload: nil } },
        as: :json
      )
    end
  end

  def test_secret_key_base__falls_back_without_credentials
    fallback = "test-secret-key-base-for-interfacets-development-and-test"
    assert_equal(
      fallback,

      Rails
        .application
        .config
        .secret_key_base
    ) if Rails
           .application
           .credentials
           .secret_key_base
           .nil?
    assert_not_nil(
      Rails
        .application
        .config
        .secret_key_base
    )
  end
end
