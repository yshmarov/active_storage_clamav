# frozen_string_literal: true

require "test_helper"

class StatusTest < ActiveStorageClamavTestCase
  test "recording a status keeps the rest of the metadata" do
    blob = ActiveStorage::Blob.create_and_upload!(**file, metadata: { "existing" => true })

    ActiveStorageClamav.update_scan_status!(blob, "clean")

    assert_equal "clean", ActiveStorageClamav.scan_status(blob.reload)
    assert blob.metadata["existing"]
  end

  test "a scanned file with no recorded status is pending, not exempt" do
    blob = attach_unscanned

    assert_equal "pending", ActiveStorageClamav.scan_status(blob)
    assert_not ActiveStorageClamav.servable?(blob)
  end

  test "an unknown status is refused" do
    assert_raises(ArgumentError) { ActiveStorageClamav.update_scan_status!(blob, "infected") }
  end
end
