# frozen_string_literal: true

module ActiveStorageClamav
  # Scans uploads whose scan never ran: the after-commit enqueue failed before
  # recording a status, or after recording "pending" but before queuing the job.
  # Until then the download guard refuses them. Schedule it, e.g. hourly.
  class SweepJob < ActiveJob::Base
    # Not the scan queue: under a backlog the sweep would wait behind the very
    # scans it is meant to recover.
    queue_as :default

    # Matched as text, so it works on any database, and because Postgres refuses
    # to parse JSON holding a \u0000 escape, which an audio file's tags can put
    # into the metadata.
    RECORDED = %("#{STATUS_KEY}":%).freeze
    PENDING = %("#{STATUS_KEY}":"pending"%).freeze

    def perform
      Rails.application.eager_load! unless Rails.application.config.eager_load

      unscanned_attachments.find_each do |attachment|
        next unless ActiveStorageClamav.covers?(attachment)

        if ActiveStorageClamav.recorded_scan_status(attachment.blob)
          ScanJob.perform_later(attachment.blob)
        else
          ActiveStorageClamav.enqueue_scan(attachment.blob)
        end
      rescue ActiveRecord::RecordNotFound
        next
      end
    end

    private

    # Plain SQL: Arel would cast the patterns through metadata's JSON coder.
    def unscanned_attachments
      ActiveStorage::Attachment
        .where(name: ActiveStorageClamav.scanned_models.flat_map(&:virus_scanned_attachments).uniq)
        .joins(:blob).includes(:blob)
        .where(active_storage_blobs: { created_at: ...ActiveStorageClamav.sweep_grace_period.ago })
        .where("active_storage_blobs.metadata IS NULL OR active_storage_blobs.metadata NOT LIKE ? " \
               "OR active_storage_blobs.metadata LIKE ?", "%#{RECORDED}", "%#{PENDING}")
    end
  end
end
