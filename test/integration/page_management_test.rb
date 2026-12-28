require "test_helper"

class PageManagementTest < ActionDispatch::IntegrationTest
  setup do
    login_as :existing
  end

  test "view sitemap" do
    get admin_pages_path
    assert_response :success
    assert_select "tr[id^=page_]"
  end

  test "view new page form" do
    get new_admin_page_child_path(page_id: pages(:home))
    assert_response :success
    assert_select 'form[data-controller~="page-editor"]' do
      assert_select '#page_title[autofocus][data-action="input->page-editor#updateTitleFields"]'
      assert_select '#page_slug'
      assert_select '#page_breadcrumb'
    end
  end

  test "invalid page creation retains submitted metadata and title action" do
    post admin_pages_path, params: {
      page: { title: "Summer News", slug: "custom-path", breadcrumb: "Custom label", parent_id: pages(:home).id, status_id: "" }
    }

    assert_response :unprocessable_entity
    assert_select '#page_title[data-action="input->page-editor#updateTitleFields"][value="Summer News"]'
    assert_select '#page_slug[value="custom-path"]'
    assert_select '#page_breadcrumb[value="Custom label"]'
  end

  test "a part removed in the editor is deleted when the page is saved" do
    page = pages(:first)
    page.parts.create!(name: "sidebar", content: "Aside")
    get edit_admin_page_path(page)
    assert_select "#tab_control[data-tab-control-remove-label-value='Remove Tab'][data-tab-control-remove-image-value*='tab_close'][data-tab-control-confirm-value*='%{name}']"
    assert_select "#pages > .page[data-tab-control-target=page]", 2

    removed = { "0" => { id: page.part(:body).id, name: "body", content: "Kept" }, "1" => { id: page.part(:sidebar).id, name: "sidebar", content: "Aside", _destroy: "1" } }
    put admin_page_path(page), params: { page: { title: "", parts_attributes: removed } }
    assert_response :unprocessable_entity
    assert_select "#pages > .page[data-tab-control-target=page]", 1
    assert_select "#pages > .page:not([data-tab-control-target])[style='display: none'] .delete_input[value=true]", 1
    assert page.reload.has_part?(:sidebar)

    put admin_page_path(page), params: { page: { title: "First", parts_attributes: removed } }
    assert_redirected_to admin_pages_path
    assert_equal ["body"], page.reload.parts.map(&:name)
  end

  test "edit existing page" do
    get edit_admin_page_path(pages(:first))
    assert_response :success
    assert_select '#page_title[autofocus]', count: 0
  end

  test "renders a localized publish date and falls back for Radiant timestamps" do
    Radiant::Config["defaults.locale"] = "fr"

    get edit_admin_page_path(pages(:home))

    assert_response :success
    assert_select 'input[name="page[published_at]"][value="1 janvier 2006"]'
    assert_select ".updated_line", /Last Updated at 12:00 AM on janvier 01, 2006/
  end

  test "prefers the user language, then the saved default, legacy default, and English" do
    page_path = edit_admin_page_path(pages(:first))
    user = users(:existing)

    Radiant::Config["defaults.locale"] = "fr"
    Radiant::Config["default_locale"] = "de"
    user.update!(locale: "es")
    get page_path
    assert_response :success
    assert_select 'input[name="page[published_at]"][value="1 de enero de 2006"]'

    user.update!(locale: "")
    get page_path
    assert_response :success
    assert_select 'input[name="page[published_at]"][value="1 janvier 2006"]'

    Radiant::Config["defaults.locale"] = ""
    get page_path
    assert_response :success
    assert_select 'input[name="page[published_at]"][value=" 1. Januar 2006"]'

    Radiant::Config["default_locale"] = ""
    get page_path
    assert_response :success
    assert_select 'input[name="page[published_at]"][value="January  1, 2006"]'
  end

  test "delete page" do
    page = Page.create!(title: "Removable", slug: "removable", breadcrumb: "Removable", status_id: 1, parent: pages(:home))
    assert_difference "Page.count", -1 do
      delete admin_page_path(page)
    end
  end
end
