# frozen_string_literal: true

module ActiveStorageClamav
  # Scans a file with clamscan, or with clamdscan when daemonize is on.
  class Scanner
    class LimitExceededError < StandardError; end
    class CommandFailedError < StandardError; end

    LIMIT_ALERT_PATTERN = /Heuristics\.Limits\.Exceeded/i

    def initialize(command_runner: CommandRunner.new)
      @command_runner = command_runner
    end

    def available?
      executable_installed? && (ActiveStorageClamav.daemonize || signature_database_present?)
    end

    def scan(path)
      return Result.unavailable unless available?

      command_result = @command_runner.call(*scan_command(path), timeout: ActiveStorageClamav.scan_timeout)
      # A file too large or too deeply nested to scan in full is not known to
      # be clean, and nothing says it is infected either.
      if command_result.output.match?(LIMIT_ALERT_PATTERN)
        return Result.error(LimitExceededError.new("ClamAV safety limit exceeded"))
      end

      verdict(command_result.exit_status)
    rescue CommandRunner::UnavailableError => e
      Result.unavailable(e)
    rescue CommandRunner::TimeoutError, CommandRunner::OutputLimitExceededError => e
      Result.error(e)
    end

    def scan_command(path)
      [executable, "--no-summary", "--stdout", *options, path]
    end

    private

    def verdict(exit_status)
      case exit_status
      when 0 then Result.clean
      when 1 then Result.infected
      else Result.error(CommandFailedError.new("ClamAV exited without a verdict (status #{exit_status.inspect})"))
      end
    end

    def executable
      ActiveStorageClamav.daemonize ? "clamdscan" : "clamscan"
    end

    def options
      if ActiveStorageClamav.daemonize
        ActiveStorageClamav.config_file ? ["--config-file=#{ActiveStorageClamav.config_file}"] : []
      else
        [
          "--alert-exceeds-max=yes",
          "--max-filesize=#{ActiveStorageClamav.max_file_size}",
          "--max-scansize=#{ActiveStorageClamav.max_scan_size}",
          "--max-files=#{ActiveStorageClamav.max_files}",
          "--max-recursion=#{ActiveStorageClamav.max_recursion}",
          "--database=#{ActiveStorageClamav.database_dir}"
        ]
      end
    end

    def executable_installed?
      ENV.fetch("PATH", "").split(File::PATH_SEPARATOR).any? do |directory|
        File.executable?(File.join(directory, executable))
      end
    end

    def signature_database_present?
      Dir.glob(File.join(ActiveStorageClamav.database_dir, "{main,daily,bytecode}.{cvd,cld}")).any?
    end
  end
end
