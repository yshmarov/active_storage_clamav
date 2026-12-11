# frozen_string_literal: true

module ActiveStorageClamav
  STATUSES_OF_RESULT = %i[clean infected unavailable error].freeze

  # A scanner's answer. Only :infected says anything bad about the file:
  # :unavailable is an outage and :error is a scan that ended without a verdict.
  Result = Data.define(:status, :error) do
    def initialize(status:, error: nil)
      raise ArgumentError, "Unknown scan result: #{status}" unless STATUSES_OF_RESULT.include?(status)

      super
    end

    def self.clean = new(status: :clean)
    def self.infected = new(status: :infected)
    def self.unavailable(error = nil) = new(status: :unavailable, error:)
    def self.error(error = nil) = new(status: :error, error:)
  end
end
