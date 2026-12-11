# frozen_string_literal: true

module ActiveStorageClamav
  # Refuses a pending or failed file with 403. Files nothing scans pass through.
  module DownloadGuard
    extend ActiveSupport::Concern

    included do
      before_action :reject_unscanned_blob
    end

    private

    def reject_unscanned_blob
      head :forbidden unless ActiveStorageClamav.servable?(@blob)
    end
  end
end
