require "test_helper"

# Radius tags that gave an error or the wrong answer.
class TagFaultsTest < ActiveSupport::TestCase
  setup { @page = pages(:home) }

  def render_tag(content, page = @page)
    page = Page.find(page.id)
    page.parts.find_or_create_by!(name: "body").update!(content: content)
    prepare_page_for_render(Page.find(page.id)).render_part(:body)
  end

  def hash_of(email) = Digest::MD5.hexdigest(email)

  # r:gravatar

  test "r:gravatar gives the address of the author's Gravatar" do
    user = users(:admin)
    user.update_columns(email: " Admin@Example.com ")
    @page.update_columns(created_by_id: user.id)
    url = render_tag("<r:gravatar />")
    assert_match %r{\A//gravatar\.com/avatar/#{hash_of("admin@example.com")}\?rating=G&size=32&default=http%3A%2F%2Ftest\.host%2F\S+avatar_32x32\S*\.png\z}, url
    assert_equal url.sub("rating=G", "rating=X"), render_tag(%(<r:gravatar name="#{user.name}" rating="X" />))
  end

  test "r:gravatar without an author, or whose user has no email, gives the default picture" do
    @page.update_columns(created_by_id: nil)
    assert_match %r{\A/assets/admin/avatar_32x32\S*\.png\z}, render_tag("<r:gravatar />")
    assert_match %r{\A/assets/admin/avatar_32x32\S*\.png\z}, render_tag('<r:gravatar name="Nobody" />')
    users(:admin).update_columns(email: "")
    assert_match %r{\A/assets/admin/avatar_96x96\S*\.png\z}, render_tag(%(<r:gravatar name="#{users(:admin).name}" size="96px" />))
  end

  test "r:gravatar takes sizes the default picture doesn't come in" do
    { "20" => "32x32", "40px" => "64x64", "200" => "96x96" }.each do |size, picture|
      assert_includes render_tag(%(<r:gravatar name="Nobody" size="#{size}" />)), "avatar_#{picture}", size
    end
  end

  # r:status

  test "r:status is the current page's in a list" do
    assert_equal "Published Draft ", render_tag(%(<r:find path="/"><r:status /> </r:find><r:children:each status="draft" limit="1"><r:status /> </r:children:each>))
    assert_equal "draft", render_tag(%(<r:children:each status="draft" limit="1"><r:status downcase="true" /></r:children:each>))
  end

  # r:if_first and r:if_last

  test "r:if_first and r:if_last are right for the children of each aggregated page" do
    list = %(<r:children:each by="title"><r:if_first>[</r:if_first><r:unless_first>,</r:unless_first><r:slug /><r:if_last>]</r:if_last></r:children:each>)
    expected = [:home, :parent].map { |name| "[#{pages(name).children.where(status_id: 100, virtual: false).order(:title).pluck(:slug).join(",")}]" }.join
    assert_equal expected, render_tag(%(<r:aggregate paths="/; /parent"><r:each>#{list}</r:each></r:aggregate>))
  end

  # r:navigation

  test "r:navigation takes the old urls attribute and r:url" do
    content = '<r:navigation %s="Home: / | First: /first"><r:normal><r:%s /></r:normal></r:navigation>'
    assert_equal "/ /first", render_tag(content % %w[paths path])
    assert_equal "/ /first", render_tag(content % %w[urls url])
  end

  # r:cycle

  test "r:cycle counts on from 0 after a reset" do
    assert_equal "0 1 0 1 2", render_tag('<r:cycle /> <r:cycle /> <r:cycle reset="true" /> <r:cycle /> <r:cycle />')
    assert_equal "a b a b", render_tag('<r:cycle values="a,b" /> <r:cycle values="a,b" /> <r:cycle values="a,b" reset="true" /> <r:cycle values="a,b" />')
  end

  test "r:cycle starts with the first value if start isn't one of them" do
    assert_equal "b a", render_tag('<r:cycle values="a, b" start="b" /> <r:cycle values="a, b" start="b" />')
    assert_equal "a b", render_tag('<r:cycle values="a, b" start="c" /> <r:cycle values="a, b" start="c" />')
  end

  # r:children

  test "r:children quotes or qualifies virtual, a reserved word in MySQL" do
    queries = []
    ActiveSupport::Notifications.subscribed(->(*, sql) { queries << sql[:sql] }, "sql.active_record") do
      render_tag('<r:children:each><r:title /></r:children:each><r:children:each status="all"><r:title /></r:children:each>')
    end
    listing = queries.grep(/\bvirtual\b.*ORDER BY/)
    assert_operator listing.size, :>=, 2
    assert_empty listing.grep(/(?<![.\w"`])virtual\b/)
  end

  # r:meta

  test "r:meta leaves out fields the page doesn't have" do
    assert_equal "", render_tag('<r:meta /><r:meta:description /><r:meta:keywords tag="false" />')
    @page.fields.create!(name: "description", content: "Trees & birds")
    assert_equal '<meta name="description" content="Trees &amp; birds" />', render_tag("<r:meta />")
    @page.fields.create!(name: "keywords", content: nil)
    assert_equal '<meta name="keywords" content="" />', render_tag("<r:meta:keywords />")
  end
end
