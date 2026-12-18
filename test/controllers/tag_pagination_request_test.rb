require "test_helper"

class TagPaginationRequestTest < ActionDispatch::IntegrationTest
  setup do
    pages(:parent).parts.find_or_create_by!(name: "body").update!(
      content: '<r:children:each by="title" paginated="true" per_page="2">[<r:slug />]</r:children:each>'
    )
  end

  test "the page number comes from the request" do
    get "/parent/"
    assert_response :success
    assert_includes response.body, "[child][child-2]"
    assert_not_includes response.body, "[child-3]"

    get "/parent/", params: {page: 2}
    assert_response :success
    assert_includes response.body, "[child-3]"
    assert_not_includes response.body, "[child]"
    assert_select "div.pagination a[href='/parent/?page=1']"
  end

  test "per_page in the request doesn't override the tag" do
    get "/parent/", params: {per_page: 10}
    assert_not_includes response.body, "[child-3]"
  end
end
