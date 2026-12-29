require "test_helper"

class PageLockTest < ActiveSupport::TestCase
  setup do
    @page = pages(:home)
    @page.fields.create!(name: "Keywords", content: "trees")
    @page.reload.save! # so that nothing worked out on a first save is left to change
  end

  test "changing, adding or removing only a part or a field saves the page too" do
    part = page_parts(:home_body)
    field = @page.fields.first
    {
      "a part changed" => { parts_attributes: [{ id: part.id, content: "New words" }] },
      "a part added" => { parts_attributes: [{ name: "notes", content: "More" }] },
      "a part removed" => { parts_attributes: [{ id: part.id, _destroy: "1" }] },
      "a field changed" => { fields_attributes: [{ id: field.id, content: "timber" }] },
      "a field added" => { fields_attributes: [{ name: "Description", content: "About us" }] },
      "a field removed" => { fields_attributes: [{ id: field.id, _destroy: "1" }] }
    }.each do |what, attributes|
      Page.where(id: @page.id).update_all(updated_at: 1.day.ago)
      page = Page.find(@page.id)
      assert_difference -> { @page.reload.lock_version }, 1, what do
        page.update!(attributes)
      end
      assert_equal @page.lock_version, page.lock_version, what
      assert_in_delta Time.current, @page.updated_at, 60, what
    end
  end

  test "saves in the same moment each raise the lock version" do
    freeze_time do
      assert_difference -> { @page.reload.lock_version }, 2 do
        %w[one two].each { |words| Page.find(@page.id).update!(parts_attributes: [{ id: page_parts(:home_body).id, content: words }]) }
      end
    end
  end

  test "the title and a part together raise it by one" do
    assert_difference -> { @page.reload.lock_version }, 1 do
      Page.find(@page.id).update!(title: "Welcome", parts_attributes: [{ id: page_parts(:home_body).id, content: "New words" }])
    end
  end

  test "saving a page with nothing changed leaves it as it was" do
    part = page_parts(:home_body)
    assert_no_difference -> { @page.reload.lock_version } do
      assert_no_changes -> { @page.reload.updated_at } do
        Page.find(@page.id).update!(title: @page.title, parts_attributes: [{ id: part.id, name: part.name, content: part.content }])
      end
    end
  end

  test "a page's words loaded before someone else changed them can't replace theirs" do
    part = page_parts(:home_body)
    mine, theirs = Page.find(@page.id), Page.find(@page.id)
    theirs.update!(parts_attributes: [{ id: part.id, content: "Theirs" }])
    assert_raises(ActiveRecord::StaleObjectError) do
      mine.update!(parts_attributes: [{ id: part.id, content: "Mine" }])
    end
    assert_equal "Theirs", part.reload.content
  end
end
