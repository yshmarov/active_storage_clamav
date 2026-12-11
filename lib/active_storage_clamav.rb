# frozen_string_literal: true

require "active_support"
require "active_support/core_ext/numeric/time"
require "active_storage_clamav/version"

# Scans Active Storage uploads with ClamAV in a background job and refuses to
# serve a file until its scan comes back clean. See README.md.
module ActiveStorageClamav
  STATUS_KEY = "virus_scan_status"
  STATUSES = %w[pending clean failed].freeze
  VERDICTS = %w[clean failed].freeze

  autoload :Result, "active_storage_clamav/result"
  autoload :CommandRunner, "active_storage_clamav/command_runner"
  autoload :Scanner, "active_storage_clamav/scanner"
  autoload :FakeScanner, "active_storage_clamav/fake_scanner"
  autoload :Model, "active_storage_clamav/model"
  autoload :DownloadGuard, "active_storage_clamav/download_guard"

  # Where clamscan finds its signature database.
  mattr_accessor :database_dir, default: "/var/lib/clamav"
  # Scan through a running clamd (clamdscan) instead of loading the database
  # in every job (clamscan). The limits below are then clamd.conf's to set.
  mattr_accessor :daemonize, default: false
  mattr_accessor :config_file, default: nil
  # A hard wall-clock limit. ClamAV's own --max-scantime reports content it ran
  # out of time on as clean, so the process group is killed instead.
  mattr_accessor :scan_timeout, default: 120
  mattr_accessor :max_file_size, default: "100M"
  mattr_accessor :max_scan_size, default: "200M"
  mattr_accessor :max_files, default: 1_000
  mattr_accessor :max_recursion, default: 10

  mattr_accessor :queue, default: :virus_scan
  # How old an upload has to be before the sweep treats its scan as lost.
  mattr_accessor :sweep_grace_period, default: 1.hour
  # Called with each blob that comes back clean, e.g. to queue its variants
  # now that they are safe to generate.
  mattr_accessor :after_clean, default: ->(_blob) {}
  # Refuse to serve pending and failed files from Active Storage's own controllers.
  mattr_accessor :guard_downloads, default: true

  class << self
    # Anything that answers #scan(path) with a Result. Tests swap in a FakeScanner.
    attr_writer :scanner

    def configure
      yield self
    end

    def scanner
      @scanner ||= Scanner.new
    end

    # nil for a file nothing scans (an avatar, an export). A scanned file with
    # no recorded status missed its enqueue, so it is pending, not exempt.
    def scan_status(blob)
      recorded_scan_status(blob) || ("pending" if blob.attachments.any? { |attachment| covers?(attachment) })
    end

    def servable?(blob)
      [nil, "clean"].include?(scan_status(blob))
    end

    def recorded_scan_status(blob)
      blob.metadata[STATUS_KEY]
    end

    def update_scan_status!(blob, status)
      raise ArgumentError, "Unknown virus scan status: #{status}" unless STATUSES.include?(status)

      blob.with_lock do
        blob.update!(metadata: blob.metadata.merge(STATUS_KEY => status))
      end
    end

    # Marks the blob pending and queues its scan, once.
    def enqueue_scan(blob)
      enqueue = blob.with_lock do
        next false if recorded_scan_status(blob).present?

        blob.update!(metadata: blob.metadata.merge(STATUS_KEY => "pending"))
        true
      end

      ScanJob.perform_later(blob) if enqueue
    end

    def covers?(attachment)
      model = attachment.record_type.safe_constantize
      model.respond_to?(:virus_scanned_attachments) && model.virus_scanned_attachments.include?(attachment.name)
    end

    def scanned_models
      ActiveRecord::Base.descendants.select do |model|
        model.respond_to?(:virus_scanned_attachments) && model.virus_scanned_attachments.any?
      end
    end

    def install!
      return unless guard_downloads

      serving_controllers.each { |controller| controller.include(DownloadGuard) }
    end

    # The controllers that serve blob bytes or redirect to them.
    def serving_controllers
      [
        ActiveStorage::Blobs::RedirectController,
        ActiveStorage::Blobs::ProxyController,
        ActiveStorage::Representations::RedirectController,
        ActiveStorage::Representations::ProxyController
      ]
    end
  end
end

require "active_storage_clamav/engine" if defined?(Rails::Engine)
