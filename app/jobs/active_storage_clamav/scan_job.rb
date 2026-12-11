# frozen_string_literal: true

module ActiveStorageClamav
  class ScanJob < ActiveJob::Base
    class ScannerUnavailableError < StandardError; end
    class ScannerError < StandardError; end

    queue_as { ActiveStorageClamav.queue }

    # One waiting scan per blob: the sweep re-queues every blob still pending,
    # which under a backlog is every blob already in the queue.
    if defined?(GoodJob::ActiveJobExtensions::Concurrency)
      include GoodJob::ActiveJobExtensions::Concurrency

      good_job_concurrency_rule label: -> { "active_storage_clamav_blob_#{arguments.first.id}" },
                                apply_label: true, enqueue_limit: 1
    end

    def self.mark_failed(job, error)
      blob = job.arguments.first
      # A duplicate that errored must not overturn the verdict another scan recorded.
      return if VERDICTS.include?(ActiveStorageClamav.recorded_scan_status(blob.reload))

      Rails.error.report(error, handled: true, severity: :warning, context: { blob_id: blob.id },
                                source: "active_storage_clamav")
      ActiveStorageClamav.update_scan_status!(blob, "failed")
    rescue ActiveRecord::RecordNotFound
      nil
    end

    # A scan that keeps ending without a verdict marks the file failed: it stays
    # unservable but is kept, because nothing showed it is malware.
    retry_on StandardError, wait: :polynomially_longer, attempts: 3 do |job, error|
      mark_failed(job, error)
    end
    # An outage says nothing about the file, so it stays pending and the sweep
    # queues the scan again until the scanner is back.
    retry_on ScannerUnavailableError, wait: 5.minutes, attempts: 5 do |job, error|
      Rails.error.report(error, handled: true, severity: :error, context: { blob_id: job.arguments.first.id },
                                source: "active_storage_clamav")
    end
    # Declared after the catch-all retry so it outranks it: a file deleted
    # before its scan ran has nothing left to scan.
    discard_on ActiveRecord::RecordNotFound, ActiveJob::DeserializationError

    def perform(blob)
      return if VERDICTS.include?(ActiveStorageClamav.recorded_scan_status(blob))

      result = blob.open { |file| ActiveStorageClamav.scanner.scan(file.path) }

      case result.status
      when :clean
        ActiveStorageClamav.update_scan_status!(blob, "clean")
        ActiveStorageClamav.after_clean.call(blob)
      when :infected
        Rails.logger.warn("[ActiveStorageClamav] Infected file purged: blob##{blob.id}")
        ActiveSupport::Notifications.instrument("infected.active_storage_clamav", blob:) do
          blob.attachments.each(&:purge)
        end
      when :unavailable
        raise ScannerUnavailableError, "Antivirus scanner unavailable for blob##{blob.id}", cause: result.error
      when :error
        raise ScannerError, "Antivirus scan failed for blob##{blob.id}", cause: result.error
      end
    end
  end
end
