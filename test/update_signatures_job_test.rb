# frozen_string_literal: true

require "test_helper"

class UpdateSignaturesJobTest < ActiveStorageClamavTestCase
  test "a missing freshclam is a failure, not a silent success" do
    with_path(Dir.mktmpdir) do
      assert_raises(ActiveStorageClamav::UpdateSignaturesJob::UpdateFailedError) do
        ActiveStorageClamav::UpdateSignaturesJob.new.perform
      end
    end
  end

  test "a failing freshclam raises with its output" do
    with_fake_freshclam("echo 'database locked'; exit 1") do
      error = assert_raises(ActiveStorageClamav::UpdateSignaturesJob::UpdateFailedError) do
        ActiveStorageClamav::UpdateSignaturesJob.new.perform
      end

      assert_match "database locked", error.message
    end
  end

  test "a successful freshclam succeeds" do
    with_fake_freshclam("exit 0") do
      assert_nothing_raised { ActiveStorageClamav::UpdateSignaturesJob.new.perform }
    end
  end

  private

  def with_fake_freshclam(script, &)
    Dir.mktmpdir do |dir|
      path = File.join(dir, "freshclam")
      File.write(path, "#!/bin/sh\n#{script}\n")
      File.chmod(0o755, path)
      with_path(dir, &)
    end
  end

  def with_path(path)
    previous = ENV.fetch("PATH", nil)
    ENV["PATH"] = path
    yield
  ensure
    ENV["PATH"] = previous
  end
end
