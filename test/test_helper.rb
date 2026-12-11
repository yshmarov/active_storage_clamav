# frozen_string_literal: true

ENV["RAILS_ENV"] = "test"
ENV["DATABASE_URL"] = "sqlite3::memory:"

require "tmpdir"
require "rails"
require "active_record/railtie"
require "action_controller/railtie"
require "active_job/railtie"
require "active_storage/engine"
require "active_storage_clamav"

class Dummy < Rails::Application
  config.root = __dir__
  config.eager_load = false
  config.logger = Logger.new(nil)
  config.secret_key_base = "test"
  config.hosts.clear
  config.active_job.queue_adapter = :test
  config.active_storage.service = :test
  config.active_storage.service_configurations = { test: { service: "Disk", root: Dir.mktmpdir } }
  config.active_storage.analyzers = []
  config.action_controller.allow_forgery_protection = false
end
Rails.application.initialize!
Rails.application.reload_routes!
require "rails/test_help"

ActiveRecord::Schema.verbose = false
ActiveRecord::Schema.define do
  create_table(:reports)
  create_table(:users)

  create_table :active_storage_blobs do |t|
    t.string :key, null: false
    t.string :filename, null: false
    t.string :content_type
    t.text :metadata
    t.string :service_name, null: false
    t.bigint :byte_size, null: false
    t.string :checksum
    t.datetime :created_at, null: false
    t.index :key, unique: true
  end

  create_table :active_storage_attachments do |t|
    t.string :name, null: false
    t.references :record, null: false, polymorphic: true, index: false
    t.references :blob, null: false
    t.datetime :created_at, null: false
  end

  create_table :active_storage_variant_records do |t|
    t.belongs_to :blob, null: false, index: false
    t.string :variation_digest, null: false
  end
end

class Report < ActiveRecord::Base
  has_many_attached :files
  has_one_attached :cover
  has_one_attached :logo
  scans_for_viruses :files, :cover
end

class User < ActiveRecord::Base
  has_one_attached :avatar
end

class ActiveStorageClamavTestCase < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  teardown { ActiveStorageClamav.scanner = nil }

  private

  def file(name = "evidence.txt")
    { io: StringIO.new("hello"), filename: name, content_type: "text/plain" }
  end

  def blob
    ActiveStorage::Blob.create_and_upload!(**file)
  end

  def scanner_returns(status, error: nil)
    ActiveStorageClamav.scanner = ActiveStorageClamav::FakeScanner.new(status:, error:)
  end

  # Attaches without the model's after-commit enqueue, as when that enqueue
  # failed: the sweep and the guard have to cope with such a file.
  def attach_unscanned(report = Report.create!)
    blob = self.blob
    ActiveStorage::Attachment.create!(record: report, name: "files", blob:)
    blob
  end

  def with_config(**settings)
    previous = settings.keys.index_with { |key| ActiveStorageClamav.public_send(key) }
    settings.each { |key, value| ActiveStorageClamav.public_send(:"#{key}=", value) }
    yield
  ensure
    previous.each { |key, value| ActiveStorageClamav.public_send(:"#{key}=", value) }
  end
end
