# frozen_string_literal: true

require "test_helper"

class CommandRunnerTest < ActiveSupport::TestCase
  test "captures the verdict without a shell" do
    result = ActiveStorageClamav::CommandRunner.new.call(RbConfig.ruby, "-e", "STDOUT.write('clean')", timeout: 5)

    assert_equal 0, result.exit_status
    assert_equal "clean", result.output
  end

  test "kills a command that runs past its deadline" do
    elapsed = measure do
      assert_raises(ActiveStorageClamav::CommandRunner::TimeoutError) do
        ActiveStorageClamav::CommandRunner.new.call(RbConfig.ruby, "-e", "sleep 10", timeout: 0.2)
      end
    end

    assert_operator elapsed, :<, 3
  end

  test "kills a command as soon as its output passes the cap" do
    limit = ActiveStorageClamav::CommandRunner::OUTPUT_LIMIT
    elapsed = measure do
      assert_raises(ActiveStorageClamav::CommandRunner::OutputLimitExceededError) do
        ActiveStorageClamav::CommandRunner.new.call(
          RbConfig.ruby, "-e", "STDOUT.write('x' * #{limit + 1}); STDOUT.flush; sleep 10", timeout: 5
        )
      end
    end

    assert_operator elapsed, :<, 3
  end

  test "a missing executable is unavailable" do
    assert_raises(ActiveStorageClamav::CommandRunner::UnavailableError) do
      ActiveStorageClamav::CommandRunner.new.call("/nonexistent/clamscan", timeout: 1)
    end
  end

  private

  def measure
    started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    yield
    Process.clock_gettime(Process::CLOCK_MONOTONIC) - started
  end
end
