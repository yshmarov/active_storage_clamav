# frozen_string_literal: true

module ActiveStorageClamav
  # Extended into every Active Record model:
  #
  #   class Report < ApplicationRecord
  #     has_many_attached :files
  #     scans_for_viruses :files
  #   end
  module Model
    def scans_for_viruses(*names)
      unless respond_to?(:virus_scanned_attachments)
        class_attribute :virus_scanned_attachments, instance_writer: false, default: []
        after_commit :enqueue_virus_scans, on: %i[create update]
        include InstanceMethods
      end

      self.virus_scanned_attachments = (virus_scanned_attachments + names.map(&:to_s)).uniq.freeze
    end

    module InstanceMethods
      private

      def enqueue_virus_scans
        virus_scanned_attachments.each do |name|
          attached = public_send(name)
          next unless attached.attached?

          attachments = attached.respond_to?(:attachments) ? attached.attachments : [attached.attachment]
          attachments.each { |attachment| ActiveStorageClamav.enqueue_scan(attachment.blob) }
        end
      end
    end
  end
end
