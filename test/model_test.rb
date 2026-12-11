# frozen_string_literal: true

require "test_helper"

class ModelTest < ActiveStorageClamavTestCase
  test "a scanned attachment is marked pending and queued once saved" do
    report = Report.new
    report.files.attach(file)

    assert_enqueued_with(job: ActiveStorageClamav::ScanJob) { report.save! }
    assert_equal "pending", ActiveStorageClamav.recorded_scan_status(report.files.first.blob.reload)
  end

  test "a has_one_attached is scanned too" do
    report = Report.create!

    assert_enqueued_with(job: ActiveStorageClamav::ScanJob) { report.cover.attach(file) }
  end

  test "an attachment the model didn't name is left alone" do
    report = Report.create!

    assert_no_enqueued_jobs(only: ActiveStorageClamav::ScanJob) { report.logo.attach(file) }
    assert_nil ActiveStorageClamav.scan_status(report.logo.blob)
  end

  test "a file already scanned is not queued again when the record changes" do
    report = Report.create!
    report.files.attach(file)
    ActiveStorageClamav.update_scan_status!(report.files.first.blob, "clean")

    assert_no_enqueued_jobs(only: ActiveStorageClamav::ScanJob) { report.touch }
  end

  test "a model that scans nothing has no status" do
    user = User.create!
    user.avatar.attach(file)

    assert_nil ActiveStorageClamav.scan_status(user.avatar.blob)
    assert ActiveStorageClamav.servable?(user.avatar.blob)
  end
end
