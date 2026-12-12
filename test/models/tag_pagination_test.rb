require "test_helper"

# :parent has three published children: child, child-2 and child-3.
class TagPaginationTest < ActiveSupport::TestCase
  def render_tag(content, page: 1)
    page_record = prepare_page_for_render(:parent)
    page_record.pagination_parameters = {page: page}
    page_record.parts.find_or_create_by!(name: "body").update!(content: content)
    page_record.render_part(:body)
  end

  def list(attrs = "", page: 1)
    render_tag(%(<r:children:each by="title" paginated="true" per_page="2"#{attrs}><r:slug /> </r:children:each>), page: page)
  end

  def html(fragment)
    Nokogiri::HTML::DocumentFragment.parse(fragment)
  end

  test "children:each shows one page of children" do
    assert_match(/\Achild child-2 /, list)
    assert_no_match(/child-3/, list.sub(%r{<div.*}m, ""))
    assert_match(/\Achild-3 /, list(page: 2))
  end

  test "pagination links point at the page's own path" do
    links = html(list).css("div.pagination a").map { |a| a["href"] }
    assert_includes links, "/parent/?page=2"
  end

  test "the current page is marked" do
    current = html(list(page: 2)).at_css("div.pagination em.current")
    assert_equal "2", current.text
    assert_equal "page", current["aria-current"]
  end

  test "no pagination links when everything fits on one page" do
    result = render_tag('<r:children:each paginated="true" per_page="5"><r:slug /> </r:children:each>')
    assert_no_match(/pagination/, result)
    assert_equal 3, result.split.size
  end

  test "tag attributes set the labels, class, separator and container" do
    result = list(' previous_label="Back" next_label="More" class="pages" separator=" | "', page: 2)
    container = html(result).at_css("div.pages")
    assert container
    assert_equal "Back", container.at_css("a.previous_page").text
    assert_includes container.inner_html, " | "
    assert_no_match(/<div/, list(' container="false"'))
  end

  test "per_page doesn't leak into the HTML" do
    assert_no_match(/per_page=/, list)
  end

  test "limit and offset are ignored when paginating" do
    result = render_tag('<r:children:each by="title" paginated="true" per_page="2" limit="1" offset="1"><r:slug /> </r:children:each>')
    assert_match(/\Achild child-2 /, result)
  end

  test "aggregated children paginate too" do
    content = '<r:aggregate paths="/parent; /news"><r:children:each by="title" paginated="true" per_page="2"><r:slug /> </r:children:each></r:aggregate>'
    assert_match(/\Aarticle article-2 /, render_tag(content))
    assert_match(/\Achild child-2 /, render_tag(content, page: 2))
    assert_match(/\Achild-3 /, render_tag(content, page: 3))
  end

  test "a page number past the end shows nothing" do
    assert_no_match(/child/, list(page: 9).sub(%r{<div.*}m, ""))
  end
end
