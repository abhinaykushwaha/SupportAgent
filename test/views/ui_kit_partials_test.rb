require "test_helper"

class UiKitPartialsTest < ActionView::TestCase
  test "renders all custom ui kit partials on paper and obsidian surfaces" do
    %w[paper obsidian].each do |surface|
      select_html = render(partial: "shared/ui/select", locals: {
        name: "issue_type",
        label: "Issue Type",
        value: "hacked",
        options: [["Hacked Account", "hacked"], ["Billing", "billing"]],
        searchable: true,
        surface: surface
      })
      assert_includes select_html, 'data-controller="select"'
      assert_includes select_html, 'name="issue_type"'
      assert_includes select_html, 'value="hacked"'

      input_html = render(partial: "shared/ui/input", locals: {
        name: "email",
        label: "Email",
        type: "email",
        icon: "search",
        surface: surface
      })
      assert_includes input_html, 'name="email"'

      textarea_html = render(partial: "shared/ui/textarea", locals: {
        name: "body",
        label: "Message",
        maxlength: 500,
        surface: surface
      })
      assert_includes textarea_html, 'data-controller="textarea"'
      assert_includes textarea_html, "0 / 500"

      toggle_html = render(partial: "shared/ui/toggle", locals: {
        name: "ai_enabled",
        label: "AI Assistant",
        checked: true,
        surface: surface
      })
      assert_includes toggle_html, 'type="checkbox"'

      radio_html = render(partial: "shared/ui/radio_card", locals: {
        name: "platform",
        value: "ios",
        title: "iOS",
        surface: surface
      })
      assert_includes radio_html, 'type="radio"'

      dropzone_html = render(partial: "shared/ui/dropzone", locals: {
        name: "attachment",
        surface: surface
      })
      assert_includes dropzone_html, 'data-controller="dropzone"'

      modal_html = render(layout: "shared/ui/modal", locals: {
        id: "cmd_modal",
        title: "Quick Actions",
        shortcut: "k",
        surface: surface
      }) { "Palette body" }
      assert_includes modal_html, 'data-controller="modal"'
      assert_includes modal_html, "Palette body"
    end
  end
end
