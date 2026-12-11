# frozen_string_literal: true

require_relative "lib/active_storage_clamav/version"

Gem::Specification.new do |spec|
  spec.name = "active_storage_clamav"
  spec.version = ActiveStorageClamav::VERSION
  spec.authors = ["Yaroslav Shmarov"]
  spec.email = ["yashm@outlook.com"]

  spec.summary = "Scan Active Storage uploads with ClamAV, and refuse to serve them until they come back clean."
  spec.description = <<~DESCRIPTION
    Background malware scanning for Active Storage. Each upload is marked
    pending, scanned with ClamAV in a job and served only once it comes back
    clean; infected files are purged. Fails closed: a scanner outage leaves the
    file pending and a scan that ends without a verdict marks it failed, never
    clean. Runs ClamAV without a shell, with a hard deadline that kills the
    whole process group and bounded resource limits. In production at
    EthicsPortal.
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

  spec.files = Dir["app/**/*", "lib/**/*", "CHANGELOG.md", "MIT-LICENSE", "README.md"]
  spec.require_paths = ["lib"]

  spec.add_dependency "activejob", ">= 7.2", "< 9"
  spec.add_dependency "activestorage", ">= 7.2", "< 9"
  spec.add_dependency "railties", ">= 7.2", "< 9"
end
