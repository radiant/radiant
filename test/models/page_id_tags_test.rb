require "test_helper"

class PageIdTagsTest < ActiveSupport::TestCase
  def render_tag(content, fixture = :home)
    page = prepare_page_for_render(fixture)
    page.parts.find_or_create_by!(name: "body").update!(content: content)
    page.render_part(:body)
  end

  def id_of(fixture)
    pages(fixture).id
  end

  # r:id

  test "r:id renders the current page's id" do
    assert_equal id_of(:home).to_s, render_tag("<r:id />")
    assert_equal id_of(:first).to_s, render_tag('<r:find path="/first"><r:id /></r:find>')
  end

  # r:find id

  test "r:find finds a page by id" do
    assert_equal "First", render_tag(%(<r:find id="#{id_of(:first)}"><r:title /></r:find>))
  end

  test "r:find id takes precedence over path" do
    assert_equal "First", render_tag(%(<r:find id="#{id_of(:first)}" path="/another"><r:title /></r:find>))
  end

  test "r:find by path still works" do
    assert_equal "Another", render_tag('<r:find path="/another"><r:title /></r:find>')
  end

  test "r:find renders nothing for a missing id" do
    assert_equal "", render_tag('<r:find id="999999999"><r:title /></r:find>')
  end

  test "r:find renders nothing for pages a path lookup wouldn't find" do
    %i[draft hidden virtual].each do |fixture|
      assert_equal "", render_tag(%(<r:find id="#{id_of(fixture)}"><r:title /></r:find>)), fixture
    end
  end

  # As stylesheet pages are: left out of listings, but served at their path.
  class ServedVirtualPage < Page
    def virtual? = true
    def find_by_path(path, live = true, clean = true) = (self if path == self.path && (!live || published?))
  end

  test "r:find finds a virtual page that a path lookup would find" do
    sheet = ServedVirtualPage.create!(title: "Reset", slug: "reset", breadcrumb: "Reset", status_id: Status[:published].id, parent: pages(:home))
    sheet.parts.create!(name: "body", content: "margin: 0")
    assert sheet.reload.virtual
    assert_equal "margin: 0", render_tag(%(<r:find id="#{sheet.id}"><r:content /></r:find>))
    sheet.update_columns(status_id: Status[:draft].id)
    assert_equal "", render_tag(%(<r:find id="#{sheet.id}"><r:content /></r:find>))
  end

  test "r:find rejects an id that isn't a single whole number" do
    ["abc", "1.5", "4, 6", ""].each do |value|
      assert_raises(StandardTags::TagError, value) { render_tag(%(<r:find id="#{value}"><r:title /></r:find>)) }
    end
  end

  # r:aggregate ids

  test "r:aggregate takes ids" do
    result = render_tag(%(<r:aggregate ids="#{id_of(:parent)}; #{id_of(:news)}"><r:children:each by="title"><r:slug /> </r:children:each></r:aggregate>))
    assert_equal %w[article article-2 child child-2 child-3], result.split
  end

  test "r:aggregate leaves out missing and unpublished pages" do
    result = render_tag(%(<r:aggregate ids="#{id_of(:news)}; 999999999; #{id_of(:draft)}"><r:each><r:slug /> </r:each></r:aggregate>))
    assert_equal %w[news], result.split
  end

  test "r:aggregate leaves out paths that aren't found" do
    result = render_tag('<r:aggregate paths="/news; /no-such-page"><r:each><r:slug /> </r:each></r:aggregate>')
    assert_equal %w[news], result.split
  end

  test "r:aggregate rejects ids that aren't whole numbers" do
    assert_raises(StandardTags::TagError) { render_tag('<r:aggregate ids="4; six"><r:each /></r:aggregate>') }
  end

  # r:aggregate:each order

  test "r:aggregate:each keeps the order the ids were given in" do
    result = render_tag(%(<r:aggregate ids="#{id_of(:parent)}; #{id_of(:news)}; #{id_of(:another)}"><r:each><r:slug /> </r:each></r:aggregate>))
    assert_equal %w[parent news another], result.split
  end

  test "r:aggregate:each keeps the order the paths were given in" do
    result = render_tag('<r:aggregate paths="/parent; /another; /news"><r:each><r:slug /> </r:each></r:aggregate>')
    assert_equal %w[parent another news], result.split
  end

  test "r:aggregate:each sorts by by and order when given" do
    result = render_tag('<r:aggregate paths="/parent; /another; /news"><r:each by="title" order="desc"><r:slug /> </r:each></r:aggregate>')
    assert_equal %w[parent news another], result.split
    asc = render_tag('<r:aggregate paths="/parent; /another; /news"><r:each by="title"><r:slug /> </r:each></r:aggregate>')
    assert_equal %w[another news parent], asc.split
  end

  # r:if_id and r:unless_id

  test "r:if_id renders when the page's id is listed" do
    assert_equal "yes", render_tag(%(<r:if_id in="#{id_of(:first)}, #{id_of(:home)}">yes</r:if_id>))
    assert_equal "", render_tag(%(<r:if_id in="#{id_of(:first)}">yes</r:if_id>))
  end

  test "r:unless_id renders when the page's id isn't listed" do
    assert_equal "", render_tag(%(<r:unless_id in="#{id_of(:home)}">yes</r:unless_id>))
    assert_equal "yes", render_tag(%(<r:unless_id in="#{id_of(:first)}">yes</r:unless_id>))
  end

  test "r:if_id accepts semicolons and spaces" do
    assert_equal "yes", render_tag(%(<r:if_id in=" #{id_of(:first)} ; #{id_of(:home)} ">yes</r:if_id>))
  end

  test "r:if_id and r:unless_id need an in attribute of ids" do
    ['<r:if_id>yes</r:if_id>', '<r:unless_id in="">yes</r:unless_id>', '<r:if_id in="home">yes</r:if_id>'].each do |content|
      error = assert_raises(StandardTags::TagError, content) { render_tag(content) }
      assert_match(/`in' attribute/, error.message)
    end
  end
end
