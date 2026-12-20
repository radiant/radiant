require "test_helper"

class GrandchildrenTagsTest < ActiveSupport::TestCase
  # Home's grandchildren are the children of :parent (child, child-2,
  # child-3, published 2006) and of :news (article, published 2000, and
  # article-2, published 2001).

  def render_tag(content, fixture = :home)
    page = prepare_page_for_render(fixture)
    page.parts.find_or_create_by!(name: "body").update!(content: content)
    page.render_part(:body)
  end

  test "grandchildren:each lists the children of every child" do
    assert_equal %w[article article-2 child child-2 child-3],
      render_tag('<r:grandchildren:each by="title"><r:slug /> </r:grandchildren:each>').split
  end

  test "grandchildren are listed by published_at by default" do
    assert_equal %w[article article-2],
      render_tag('<r:grandchildren:each limit="2"><r:slug /> </r:grandchildren:each>').split
  end

  test "grandchildren:each takes order, limit and offset" do
    assert_equal %w[child-2 child],
      render_tag('<r:grandchildren:each by="title" order="desc" offset="1" limit="2"><r:slug /> </r:grandchildren:each>').split
  end

  test "the nested form works too" do
    assert_equal %w[article article-2 child child-2 child-3],
      render_tag('<r:grandchildren><r:each by="title"><r:slug /> </r:each></r:grandchildren>').split
  end

  test "grandchildren:count counts published grandchildren, or all with status" do
    pages(:child_2).update!(status_id: Status[:draft].id)
    assert_equal "4", render_tag("<r:grandchildren:count />")
    assert_equal "5", render_tag('<r:grandchildren:count status="all" />')
  end

  test "grandchildren:first and grandchildren:last" do
    assert_equal "article", render_tag('<r:grandchildren:first by="title"><r:slug /></r:grandchildren:first>')
    assert_equal "child-3", render_tag('<r:grandchildren:last by="title"><r:slug /></r:grandchildren:last>')
  end

  test "the children:each helper tags work inside grandchildren:each" do
    result = render_tag(<<~RADIUS.squish)
      <r:grandchildren:each by="title">
        <r:if_first>[</r:if_first><r:child><r:slug /></r:child><r:unless_last>,</r:unless_last><r:if_last>]</r:if_last>
      </r:grandchildren:each>
    RADIUS
    assert_equal "[article, article-2, child, child-2, child-3]", result.squish
  end

  test "header inside grandchildren:each only renders when it changes" do
    result = render_tag('<r:grandchildren:each by="title"><r:header><r:parent><r:slug /></r:parent>:</r:header><r:slug /> </r:grandchildren:each>')
    assert_equal "news:article article-2 parent:child child-2 child-3", result.squish
  end

  test "a page without grandchildren renders nothing" do
    assert_equal "", render_tag("<r:grandchildren:each><r:slug /></r:grandchildren:each>", :first)
    assert_equal "0", render_tag("<r:grandchildren:count />", :first)
  end

  test "if_grandchildren and unless_grandchildren" do
    assert_equal "yes", render_tag("<r:if_grandchildren>yes</r:if_grandchildren>")
    assert_equal "", render_tag("<r:unless_grandchildren>yes</r:unless_grandchildren>")
    assert_equal "", render_tag("<r:if_grandchildren>yes</r:if_grandchildren>", :first)
    assert_equal "yes", render_tag("<r:unless_grandchildren>yes</r:unless_grandchildren>", :first)
  end

  test "if_grandchildren takes status" do
    # :parent's only grandchild is :grandchild (under :child).
    assert_equal "yes", render_tag("<r:if_grandchildren>yes</r:if_grandchildren>", :parent)
    pages(:grandchild).update!(status_id: Status[:draft].id)
    assert_equal "", render_tag("<r:if_grandchildren>yes</r:if_grandchildren>", :parent)
    assert_equal "yes", render_tag('<r:if_grandchildren status="all">yes</r:if_grandchildren>', :parent)
    assert_equal "yes", render_tag("<r:unless_grandchildren>yes</r:unless_grandchildren>", :parent)
  end
end
