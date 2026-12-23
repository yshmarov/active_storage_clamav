# frozen_string_literal: true

module ActiveStorageClamav
  # Refuses a pending or failed file with 403. Files nothing scans pass through.
  module DownloadGuard
    extend ActiveSupport::Concern

    included do
      before_action :reject_unscanned_blob
      # Rails generates the variant in this callback; declaring it again moves
      # it behind the guard.
      before_action :set_representation if private_method_defined?(:set_representation)
    end

    private

    def reject_unscanned_blob
      head :forbidden unless ActiveStorageClamav.servable?(@blob)
    end
  end
end
