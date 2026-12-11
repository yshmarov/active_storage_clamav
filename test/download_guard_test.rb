# frozen_string_literal: true

require "test_helper"

class DownloadGuardTest < ActionDispatch::IntegrationTest
  setup do
    @report = Report.create!
    @blob = ActiveStorage::Blob.create_and_upload!(io: StringIO.new("hello"), filename: "a.txt",
                                                   content_type: "text/plain")
    ActiveStorage::Attachment.create!(record: @report, name: "files", blob: @blob)
  end

  test "refuses a scanned file until it comes back clean" do
    get rails_blob_path(@blob)

    assert_response :forbidden

    ActiveStorageClamav.update_scan_status!(@blob, "clean")
    get rails_blob_path(@blob)

    assert_response :redirect
  end

  test "refuses pending and failed files on every serving route" do
    %w[pending failed].each do |status|
      ActiveStorageClamav.update_scan_status!(@blob, status)

      get rails_storage_redirect_path(@blob)

      assert_response :forbidden

      get rails_storage_proxy_path(@blob)

      assert_response :forbidden
    end
  end

  test "serves files nothing scans" do
    user = User.create!
    user.avatar.attach(io: StringIO.new("hello"), filename: "a.txt", content_type: "text/plain")

    get rails_blob_path(user.avatar.blob)

    assert_response :redirect
  end
end
