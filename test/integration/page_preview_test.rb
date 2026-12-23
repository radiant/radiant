require "test_helper"

class PagePreviewTest < ActionDispatch::IntegrationTest
  class ShoutingPage < Page
    def render = super.upcase
  end

  setup do
    login_as :designer
    @page = pages(:first)
    @page.parts.destroy_all
    @page.fields.destroy_all
    @page.update!(layout_id: nil)
    @body = @page.parts.create!(name: "body", content: "Saved")
    @field = @page.fields.create!(name: "Keywords", content: "saved")
  end

  def preview(from: "/admin/pages/#{@page.id}/edit", token: nil, **attributes)
    attributes = { title: "First", slug: "first", breadcrumb: "First", status_id: Status[:published].id, class_name: "" }.merge(attributes)
    post preview_admin_pages_path, params: { page: attributes, authenticity_token: token }.compact, headers: { "Referer" => "http://www.example.com#{from}" }
  end

  test "it shows the page as it's filled in, and saves nothing" do
    preview title: "Changed",
            parts_attributes: { "0" => { id: @body.id, name: "body", content: "<r:title /> <r:content part='extra' /> <r:field name='keywords' />" },
                                "1" => { name: "extra", content: "Added" } },
            fields_attributes: { "0" => { id: @field.id, name: "Keywords", content: "edited" } }
    assert_response :success
    assert_equal "text/html", response.media_type
    assert_equal "Changed Added edited", response.body
    @page.reload
    assert_equal ["First", ["body"], "Saved", "saved"], [@page.title, @page.parts.map(&:name), @body.reload.content, @field.reload.content]
  end

  test "a changed part shows without any new ones" do
    preview parts_attributes: { "0" => { id: @body.id, name: "body", content: "Edited" } }
    assert_equal "Edited", response.body
  end

  test "a removed part is left out" do
    extra = @page.parts.create!(name: "extra", content: "Extra")
    preview parts_attributes: { "0" => { id: @body.id, name: "body", content: "Body<r:content part='extra' />" },
                                "1" => { id: extra.id, name: "extra", _destroy: "1" } }
    assert_equal "Body", response.body
  end

  test "a new page is shown under its parent" do
    assert_no_difference -> { Page.count } do
      preview title: "New", slug: "new", parts_attributes: { "0" => { name: "body", content: "<r:title /> <r:path /> <r:parent:title />" } },
              from: "/admin/pages/#{@page.id}/children/new"
    end
    assert_response :success
    assert_equal "New /first/new/ First", response.body
  end

  test "it uses the page type chosen in the form" do
    preview class_name: ShoutingPage.name, parts_attributes: { "0" => { id: @body.id, name: "body", content: "loud" } }
    assert_equal "LOUD", response.body
  end

  # The one in the form is only good for saving, so the script sends this one.
  test "the token in the page's head is accepted" do
    forgery_protection = ActionController::Base.allow_forgery_protection
    ActionController::Base.allow_forgery_protection = true
    get edit_admin_page_path(@page)
    preview token: css_select("meta[name=csrf-token]").first["content"], parts_attributes: { "0" => { id: @body.id, name: "body", content: "Edited" } }
    assert_equal "Edited", response.body
  ensure
    ActionController::Base.allow_forgery_protection = forgery_protection
  end
end
