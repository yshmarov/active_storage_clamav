# frozen_string_literal: true

require_relative "lib/active_storage_clamav/version"

Gem::Specification.new do |spec|
  spec.name = "active_storage_clamav"
  spec.version = ActiveStorageClamav::VERSION
  spec.authors = ["Yaroslav Shmarov"]
  spec.email = ["yashm@outlook.com"]

  spec.summary = "Scan Rails uploads with ClamAV before Active Storage serves them."
  spec.description = <<~DESCRIPTION
    Add background malware scanning to selected Active Storage attachments.
    The Rails download guard blocks those files until ClamAV returns a clean
    result. Active Job handles scanning, signature refreshes, and recovery of
    missed jobs. Malware detections purge attachments, while scanner outages
    leave files pending for retry. The host app runs ClamAV on its own workers.
    Extracted from EthicsPortal's upload pipeline.
  DESCRIPTION
  spec.homepage = "https://github.com/yshmarov/active_storage_clamav"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 3.2"

  spec.metadata["homepage_uri"] = spec.homepage
  spec.metadata["source_code_uri"] = "#{spec.homepage}/tree/main"
  spec.metadata["changelog_uri"] = "#{spec.homepage}/blob/main/CHANGELOG.md"
  spec.metadata["documentation_uri"] = "#{spec.homepage}#readme"
  spec.metadata["bug_tracker_uri"] = "#{spec.homepage}/issues"
  spec.metadata["rubygems_mfa_required"] = "true"

  spec.files = Dir["app/**/*", "lib/**/*", "CHANGELOG.md", "MIT-LICENSE", "README.md", "SECURITY.md"]
  spec.require_paths = ["lib"]

  spec.add_dependency "activejob", ">= 7.2", "< 9"
  spec.add_dependency "activestorage", ">= 7.2", "< 9"
  spec.add_dependency "railties", ">= 7.2", "< 9"
end
