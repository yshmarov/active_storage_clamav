# frozen_string_literal: true

require "open3"

module ActiveStorageClamav
  # Refreshes the signature database with freshclam. Schedule it, e.g. every
  # few hours, on the machine that runs the scans.
  class UpdateSignaturesJob < ActiveJob::Base
    class UpdateFailedError < StandardError; end

    queue_as :default

    retry_on UpdateFailedError, wait: :polynomially_longer, attempts: 3

    def perform
      output, status = Open3.capture2e("freshclam", "--quiet")
      raise UpdateFailedError, "freshclam failed: #{output.strip}" unless status.success?
    rescue Errno::ENOENT
      raise UpdateFailedError, "freshclam is not installed"
    end
  end
end
