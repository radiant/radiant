require "test_helper"

# The help under Available Tags, written beside each tag.
class TagHelpTest < ActiveSupport::TestCase
  def render_on(fixture, content)
    page = Page.find(pages(fixture).id)
    page.parts.find_or_create_by!(name: "body").update!(content: content)
    prepare_page_for_render(Page.find(page.id)).render_part(:body)
  end

  test "every tag is described, apart from deprecated ones" do
    deprecated = Radiant::Taggable.tag_deprecations.keys + ["navigation:url"]
    [Page, FileNotFoundPage].each do |type|
      assert_empty type.new.tags - type.tag_descriptions.keys - deprecated
    end
  end

  test "children:each can sort by every attribute its help lists" do
    fields = Page.tag_descriptions["children:each"][/\[by="([^"]+)"\]/, 1].split("|")
    assert_includes fields, "title"
    fields.each do |field|
      assert_includes render_on(:parent, %(<r:children:each by="#{field}"><r:title /> </r:children:each>)), "Child", field
    end
  end

  test "unless_content renders if any part is missing, or with find any, if all are" do
    { "body" => "|", "body, none" => "in|", "none, other" => "in|in" }.each do |parts, expected|
      content = %(<r:unless_content part="#{parts}">in</r:unless_content>|<r:unless_content part="#{parts}" find="any">in</r:unless_content>)
      assert_equal expected, render_on(:child, content), parts
    end
  end
end
