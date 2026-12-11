# frozen_string_literal: true

require "test_helper"

class ScannerTest < ActiveSupport::TestCase
  class Runner
    def initialize(result = nil, raises: nil)
      @result = result
      @raises = raises
      @calls = []
    end

    attr_reader :calls

    def call(*command, timeout:)
      @calls << [command, timeout]
      raise @raises if @raises

      @result
    end
  end

  test "exit status zero is clean and one is infected" do
    assert_equal :clean, scan(exit_status: 0).status
    assert_equal :infected, scan(exit_status: 1, output: "file: Win.Test.EICAR FOUND").status
  end

  test "any other exit status is an error, not a verdict" do
    result = scan(exit_status: 2)

    assert_equal :error, result.status
    assert_instance_of ActiveStorageClamav::Scanner::CommandFailedError, result.error
  end

  test "a safety-limit alert is an error, not an infection" do
    result = scan(exit_status: 1, output: "file: Heuristics.Limits.Exceeded.MaxScanSize FOUND")

    assert_equal :error, result.status
    assert_instance_of ActiveStorageClamav::Scanner::LimitExceededError, result.error
  end

  test "a timeout or runaway output is an error" do
    [ActiveStorageClamav::CommandRunner::TimeoutError, ActiveStorageClamav::CommandRunner::OutputLimitExceededError]
      .each { |error| assert_equal :error, scanner(Runner.new(raises: error)).scan("/tmp/file").status }
  end

  test "a missing executable is an outage" do
    result = scanner(Runner.new(raises: ActiveStorageClamav::CommandRunner::UnavailableError)).scan("/tmp/file")

    assert_equal :unavailable, result.status
  end

  test "nothing runs while ClamAV is not installed" do
    runner = Runner.new
    scanner = ActiveStorageClamav::Scanner.new(command_runner: runner)
    scanner.define_singleton_method(:available?) { false }

    assert_equal :unavailable, scanner.scan("/tmp/file").status
    assert_empty runner.calls
  end

  test "bounds what a local scan may expand, and never uses ClamAV's own scan-time limit" do
    command = ActiveStorageClamav::Scanner.new.scan_command("/tmp/file")

    assert_equal "clamscan", command.first
    assert_includes command, "--alert-exceeds-max=yes"
    assert_includes command, "--max-filesize=100M"
    assert_includes command, "--database=/var/lib/clamav"
    assert_equal "/tmp/file", command.last
    assert(command.none? { |argument| argument.start_with?("--max-scantime") })
  end

  test "hands the limits to clamd when daemonized" do
    previous = [ActiveStorageClamav.daemonize, ActiveStorageClamav.config_file]
    ActiveStorageClamav.daemonize = true
    ActiveStorageClamav.config_file = "/etc/clamd.conf"

    command = ActiveStorageClamav::Scanner.new.scan_command("/tmp/file")

    assert_equal ["clamdscan", "--no-summary", "--stdout", "--config-file=/etc/clamd.conf", "/tmp/file"], command
  ensure
    ActiveStorageClamav.daemonize, ActiveStorageClamav.config_file = previous
  end

  test "the configured timeout reaches the command" do
    runner = Runner.new(ActiveStorageClamav::CommandRunner::Result.new(exit_status: 0, output: ""))
    scanner(runner).scan("/tmp/file")

    assert_equal ActiveStorageClamav.scan_timeout, runner.calls.first.last
  end

  private

  def scan(exit_status:, output: "")
    scanner(Runner.new(ActiveStorageClamav::CommandRunner::Result.new(exit_status:, output:))).scan("/tmp/file")
  end

  def scanner(runner)
    ActiveStorageClamav::Scanner.new(command_runner: runner).tap do |scanner|
      scanner.define_singleton_method(:available?) { true }
    end
  end
end
