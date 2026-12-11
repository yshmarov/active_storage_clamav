# ActiveStorageClamav

Scan Active Storage uploads with [ClamAV](https://www.clamav.net) in a
background job, and refuse to serve them until they come back clean.

- **Fails closed.** A new upload is `pending` and returns `403` until its scan
  says `clean`. A scanner outage leaves it pending; a scan that keeps ending
  without a verdict marks it `failed`. Neither is ever treated as clean.
- **Purges only on a real detection.** Infected files are deleted. A file ClamAV
  could not scan in full (too large, too deeply nested) is an error, not an
  infection, so it is kept but never served.
- **Bounded.** ClamAV runs without a shell, with a hard wall-clock deadline that
  kills its whole process group, capped output and explicit size, file-count
  and recursion limits. ClamAV's own `--max-scantime` is not used: it reports
  content it ran out of time on as clean.
- **Self-healing.** A sweep job finds uploads whose scan was never queued (a
  crash between commit and enqueue) and queues them.

Files on models that don't opt in (avatars, exports) are served as before.

## Installation

Install ClamAV on the machine that runs your jobs (`apt-get install clamav`,
`brew install clamav`) and keep its signatures fresh. Then:

```ruby
gem "active_storage_clamav"
```

## Usage

Opt a model's attachments in:

```ruby
class Report < ApplicationRecord
  has_many_attached :files
  has_one_attached :cover

  scans_for_viruses :files, :cover
end
```

After each commit that attaches a file, its blob is marked `pending` and an
`ActiveStorageClamav::ScanJob` is queued. Until the scan comes back clean,
Active Storage's blob and representation routes answer `403`.

Schedule the two maintenance jobs, for example with GoodJob's cron:

```ruby
config.good_job.cron = {
  virus_scan_sweep: { cron: "0 * * * *", class: "ActiveStorageClamav::SweepJob" },
  clamav_signatures: { cron: "0 */4 * * *", class: "ActiveStorageClamav::UpdateSignaturesJob" }
}
```

Show the status in your own views and exports:

```ruby
ActiveStorageClamav.scan_status(blob) # => "pending", "clean", "failed", or nil if nothing scans it
ActiveStorageClamav.servable?(blob)   # => true for "clean" and for files nothing scans
```

## Configuration

```ruby
# config/initializers/active_storage_clamav.rb
ActiveStorageClamav.configure do |config|
  config.database_dir = ENV.fetch("CLAMAV_DATABASE_DIR", "/var/lib/clamav")
  config.scan_timeout = 120          # seconds, then the scan is killed and retried
  config.max_file_size = "100M"
  config.max_scan_size = "200M"
  config.max_files = 1_000
  config.max_recursion = 10

  config.queue = :virus_scan         # for scans; give it its own worker so a backlog can't stall mail
  config.sweep_grace_period = 1.hour # how old a pending upload must be before the sweep re-queues it

  # Runs once a file is clean, e.g. to generate the variants it was too risky to make before.
  config.after_clean = ->(blob) { ActiveStorage::TransformJob.perform_later(blob, resize_to_limit: [400, 400]) if blob.variable? }

  # Use a running clamd instead of loading the database in every job.
  # The limits above are then clamd.conf's to set.
  config.daemonize = false
  config.config_file = nil

  # Set to false to guard downloads yourself, e.g. with ActiveStorageClamav.servable?.
  config.guard_downloads = true
end
```

Infected files are purged inside an `infected.active_storage_clamav`
notification, so you can alert on them:

```ruby
ActiveSupport::Notifications.subscribe("infected.active_storage_clamav") do |event|
  Rails.logger.warn("Malware purged: blob #{event.payload[:blob].id}")
end
```

Outages and failed scans are reported through `Rails.error` with the source
`active_storage_clamav`.

### Duplicate scans

With [GoodJob](https://github.com/bensheldon/good_job), `ScanJob` keeps at
most one waiting scan per blob. With other adapters a blob can be queued twice
under a backlog; the second scan sees the first verdict and does nothing.

## Testing

Swap the scanner in tests, and in development if ClamAV isn't installed:

```ruby
ActiveStorageClamav.scanner = ActiveStorageClamav::FakeScanner.new(status: :clean)
# :clean, :infected, :unavailable or :error
```

## Works well with

[active_storage_authorization](https://github.com/yshmarov/active_storage_authorization)
decides *who* may download a file; this gem decides whether the file is safe
to serve to anyone yet.

## Development

```bash
bundle install
bundle exec rake test
bundle exec rubocop
```

## License

MIT. Extracted from [EthicsPortal](https://ethicsportal.eu).
