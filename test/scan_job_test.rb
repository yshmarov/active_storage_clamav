# frozen_string_literal: true

require "test_helper"

class ScanJobTest < ActiveStorageClamavTestCase
  setup do
    @report = Report.create!
    @blob = attach_unscanned(@report)
  end

  test "a clean file is marked clean and handed to after_clean" do
    scanner_returns(:clean)
    cleaned = []

    with_config(after_clean: ->(blob) { cleaned << blob }) do
      ActiveStorageClamav::ScanJob.perform_now(@blob)
    end

    assert_equal "clean", ActiveStorageClamav.scan_status(@blob.reload)
    assert_equal [@blob], cleaned
  end

  test "an infected file is purged and reported" do
    scanner_returns(:infected)
    events = []
    subscriber = ActiveSupport::Notifications.subscribe("infected.active_storage_clamav") { |*args| events << args }

    ActiveStorageClamav::ScanJob.perform_now(@blob)

    assert_not @report.reload.files.attached?
    assert_equal 1, events.size
  ensure
    ActiveSupport::Notifications.unsubscribe(subscriber)
  end

  test "a scan queued behind a recorded verdict leaves the file alone" do
    ActiveStorageClamav.update_scan_status!(@blob, "clean")
    scanner_returns(:infected)

    ActiveStorageClamav::ScanJob.perform_now(@blob)

    assert_predicate @report.reload.files, :attached?
  end

  test "a scanner outage leaves the file pending and retries" do
    scanner_returns(:unavailable)
    ActiveStorageClamav.update_scan_status!(@blob, "pending")

    assert_enqueued_with(job: ActiveStorageClamav::ScanJob) { ActiveStorageClamav::ScanJob.perform_now(@blob) }
    assert_equal "pending", ActiveStorageClamav.scan_status(@blob.reload)
  end

  test "an outage that outlasts its retries still leaves the file pending for the sweep" do
    scanner_returns(:unavailable)
    ActiveStorageClamav.update_scan_status!(@blob, "pending")

    perform_enqueued_jobs { ActiveStorageClamav::ScanJob.perform_later(@blob) }

    assert_equal "pending", ActiveStorageClamav.scan_status(@blob.reload)
    assert_predicate @report.reload.files, :attached?
  end

  test "a scan that keeps ending without a verdict marks the file failed but keeps it" do
    scanner_returns(:error, error: StandardError.new("client failure"))

    perform_enqueued_jobs { ActiveStorageClamav::ScanJob.perform_later(@blob) }

    assert_equal "failed", ActiveStorageClamav.scan_status(@blob.reload)
    assert_predicate @report.reload.files, :attached?
  end

  test "a duplicate that runs out of retries does not overturn a clean verdict" do
    ActiveStorageClamav.update_scan_status!(@blob, "clean")

    ActiveStorageClamav::ScanJob.mark_failed(ActiveStorageClamav::ScanJob.new(@blob), StandardError.new("hiccup"))

    assert_equal "clean", ActiveStorageClamav.scan_status(@blob.reload)
  end

  test "a file deleted before its scan runs is dropped quietly" do
    ActiveStorageClamav::ScanJob.perform_later(@blob)
    @report.files.purge

    assert_nothing_raised { perform_enqueued_jobs(only: ActiveStorageClamav::ScanJob) }
    assert_no_enqueued_jobs(only: ActiveStorageClamav::ScanJob)
  end

  test "runs on the configured queue" do
    with_config(queue: :antivirus) do
      assert_equal "antivirus", ActiveStorageClamav::ScanJob.new(@blob).queue_name
    end
  end
end
