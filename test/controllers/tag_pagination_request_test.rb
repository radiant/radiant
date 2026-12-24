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

  test "grandchildren paginate across parents and their navigation links work" do
    pages(:home).parts.find_by!(name: "body").update!(content: <<~RADIUS)
      <div id="grandchildren">
        <r:grandchildren:each by="title" paginated="true" per_page="3">
          <p><r:slug /></p>
        </r:grandchildren:each>
      </div>
    RADIUS

    get "/"
    assert_response :success
    assert_equal %w[article article-2 child], css_select("#grandchildren p").map(&:text)
    assert_select ".pagination em.current", text: "1"
    next_link = css_select(".pagination a.next_page").sole
    assert_equal "/?page=2", next_link["href"]

    get next_link["href"]
    assert_response :success
    assert_equal %w[child-2 child-3], css_select("#grandchildren p").map(&:text)
    assert_select ".pagination em.current", text: "2"
    previous_link = css_select(".pagination a.previous_page").sole
    assert_equal "/?page=1", previous_link["href"]

    get previous_link["href"]
    assert_response :success
    assert_equal %w[article article-2 child], css_select("#grandchildren p").map(&:text)
  end

  test "per_page in the request doesn't override the tag" do
    get "/parent/", params: {per_page: 10}
    assert_not_includes response.body, "[child-3]"
  end
end
