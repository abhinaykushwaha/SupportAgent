require "test_helper"

class HomeControllerTest < ActionDispatch::IntegrationTest
  test "renders public architectural home page without requiring login" do
    App.create!(name: "Example Social", slug: "example-social", active: true)

    get root_url
    assert_response :success
    assert_includes response.body, "SupportDesk"
    assert_includes response.body, "Sign In"
    assert_includes response.body, "Contact Us"
    assert_not_includes response.body, "/help/example-social"
    assert_not_includes response.body, "/support/example-social"
  end
end
