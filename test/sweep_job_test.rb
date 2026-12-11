# frozen_string_literal: true

require "test_helper"

class SweepJobTest < ActiveStorageClamavTestCase
  test "queues a scan for a file whose scan was never queued" do
    blob = attach_unscanned

    travel ActiveStorageClamav.sweep_grace_period + 1.minute do
      assert_enqueued_with(job: ActiveStorageClamav::ScanJob, args: [blob]) do
        ActiveStorageClamav::SweepJob.perform_now
      end
    end

    assert_equal "pending", ActiveStorageClamav.recorded_scan_status(blob.reload)
  end

  test "queues again a scan left pending without a job" do
    blob = attach_unscanned
    ActiveStorageClamav.update_scan_status!(blob, "pending")

    travel ActiveStorageClamav.sweep_grace_period + 1.minute do
      assert_enqueued_with(job: ActiveStorageClamav::ScanJob, args: [blob]) do
        ActiveStorageClamav::SweepJob.perform_now
      end
    end
  end

  test "leaves files with a verdict alone" do
    %w[clean failed].each { |status| ActiveStorageClamav.update_scan_status!(attach_unscanned, status) }

    travel ActiveStorageClamav.sweep_grace_period + 1.minute do
      assert_no_enqueued_jobs(only: ActiveStorageClamav::ScanJob) { ActiveStorageClamav::SweepJob.perform_now }
    end
  end

  test "leaves uploads still in flight to their own enqueue" do
    attach_unscanned

    assert_no_enqueued_jobs(only: ActiveStorageClamav::ScanJob) { ActiveStorageClamav::SweepJob.perform_now }
  end

  test "runs outside the scan queue, so a backlog can't hold it up" do
    with_config(queue: :virus_scan) do
      assert_equal "default", ActiveStorageClamav::SweepJob.new.queue_name
    end
  end

  test "leaves files nothing scans alone" do
    User.create!.avatar.attach(file)

    travel ActiveStorageClamav.sweep_grace_period + 1.minute do
      assert_no_enqueued_jobs(only: ActiveStorageClamav::ScanJob) { ActiveStorageClamav::SweepJob.perform_now }
    end
  end
end
