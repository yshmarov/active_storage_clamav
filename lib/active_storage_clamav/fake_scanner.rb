# frozen_string_literal: true

module ActiveStorageClamav
  # For tests and for development machines without ClamAV:
  #   ActiveStorageClamav.scanner = ActiveStorageClamav::FakeScanner.new(status: :clean)
  class FakeScanner
    def initialize(status: :clean, error: nil)
      @result = Result.new(status:, error:)
    end

    def scan(_path)
      @result
    end
  end
end
