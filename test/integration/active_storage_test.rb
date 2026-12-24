require "test_helper"

# Radiant loads Active Storage, so extensions can attach uploaded files to
# their records. Its file addresses must reach Active Storage, not the page
# catch-all route.
class ActiveStorageTest < ActionDispatch::IntegrationTest
  test "stores an upload in the test service" do
    blob = ActiveStorage::Blob.create_and_upload!(io: StringIO.new("hello"), filename: "hello.txt",
                                                  content_type: "text/plain")
    assert_equal :test, Rails.application.config.active_storage.service
    assert_equal "hello", blob.download
    assert blob.service.path_for(blob.key).start_with?(Rails.root.join("tmp/storage").to_s)
  end

  test "serves a stored file at its Active Storage address" do
    blob = ActiveStorage::Blob.create_and_upload!(io: StringIO.new("hello"), filename: "hello.txt",
                                                  content_type: "text/plain")
    get Rails.application.routes.url_helpers.rails_blob_path(blob, only_path: true)
    assert_response :redirect
    follow_redirect!
    assert_response :success
    assert_equal "hello", response.body
  end

  test "still serves pages, and Radiant's 404, everywhere else" do
    get "/first"
    assert_response :success
    get "/rails/some-page"
    assert_response :not_found
    assert_includes response.body, "File not found", "Radiant's own 404 page: a site can still have a page called rails"
  end
end
