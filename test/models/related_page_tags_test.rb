require "test_helper"

class RelatedPageTagsTest < ActiveSupport::TestCase
  def render_on(fixture, content)
    page = prepare_page_for_render(fixture)
    page.parts.find_or_create_by!(name: "body").update!(content: content)
    page.render_part(:body)
  end

  # Each page, from the top down to the great grandchild: "in" when the tag
  # shows its contents for it, on the child page.
  def shown_for(tag)
    %w[/ /parent /parent/child /parent/child/grandchild /parent/child-2].map do |path|
      render_on(:child, %(<r:find path="#{path}"><r:#{tag}>in</r:#{tag}></r:find>))
    end
  end

  test "if_descendant_or_self is for the actual page and those below it" do
    assert_equal ["", "", "in", "in", ""], shown_for("if_descendant_or_self")
  end

  test "unless_descendant_or_self is the opposite" do
    assert_equal ["in", "in", "", "", "in"], shown_for("unless_descendant_or_self")
  end

  test "child_with_corresponding_slug finds the child with the actual page's slug" do
    mirror = Page.create!(title: "Mirror", slug: "mirror", breadcrumb: "Mirror", status_id: 100, parent: pages(:home))
    twin = Page.create!(title: "Twin", slug: "child", breadcrumb: "Twin", status_id: 100, parent: mirror)
    content = '<r:find path="/mirror"><r:child_with_corresponding_slug><r:title /></r:child_with_corresponding_slug></r:find>'
    assert_equal "Twin", render_on(:child, content)
    assert_equal "", render_on(:child_2, content)

    twin.update!(status_id: Status[:draft].id)
    assert_equal "", render_on(:child, content), "a draft isn't shown"
  end
end
