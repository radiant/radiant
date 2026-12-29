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

  test "words saved over someone else's are refused, and shown again" do
    page, part = pages(:first), page_parts(:first_body)
    page.save! # so that nothing worked out on a first save is left to change
    save = ->(version, words) do
      patch admin_page_path(page), params: { page: { lock_version: version, parts_attributes: { "0" => { id: part.id, name: "body", content: words } } } }
    end
    get edit_admin_page_path(page)
    opened = css_select("input[name='page[lock_version]']").first["value"]
    2.times { |n| save.(page.reload.lock_version, "Theirs #{n}") }
    assert_response :see_other

    save.(opened, "Mine")
    assert_response :conflict
    assert_equal "Theirs 1", part.reload.content
    assert_select "#error", /modified since it was last loaded/
    assert_select "textarea", text: /Mine/
  end

  test "delete page" do
    page = Page.create!(title: "Removable", slug: "removable", breadcrumb: "Removable", status_id: 1, parent: pages(:home))
    assert_difference "Page.count", -1 do
      delete admin_page_path(page)
    end
  end
end
