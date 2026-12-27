# active_storage_clamav

[![Gem version](https://img.shields.io/gem/v/active_storage_clamav)](https://rubygems.org/gems/active_storage_clamav)
[![Downloads](https://img.shields.io/gem/dt/active_storage_clamav)](https://rubygems.org/gems/active_storage_clamav)
[![CI](https://github.com/yshmarov/active_storage_clamav/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/yshmarov/active_storage_clamav/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue)](MIT-LICENSE)

**Keep Rails uploads behind a malware scan.** Choose which Active Storage
attachments to scan. An Active Job worker runs ClamAV after the upload, and
Active Storage's download and representation routes block the file until its
scan returns clean.

Use it for files other people will open, such as support attachments,
submissions, and shared documents. Extracted from
[EthicsPortal](https://ethicsportal.eu)'s upload pipeline.

## Install

Requires Ruby 3.2+, Rails 7.2–8.x with Active Storage, and an Active Job
worker. CI covers Rails 7.2, 8.0, and 8.1.

```bash
bundle add active_storage_clamav
```

Install [ClamAV](https://docs.clamav.net/manual/Installing.html) on the workers,
fetch signatures with `freshclam`, and make the signature directory readable to
the worker. The default `clamscan` mode looks in `/var/lib/clamav`. Point
`config.database_dir` at your installation if it uses a different path.

Opt in after declaring the attachments:

```ruby
class Submission < ApplicationRecord
  has_many_attached :documents
  scans_for_viruses :documents
end
```

Run a worker that consumes `virus_scan` and `default`. The latter runs the
maintenance jobs. On the worker, use
`bin/rails runner 'puts ActiveStorageClamav.scanner.available?'` to check that
the default scanner can find the executable and a signature database.

For a full setup with Docker, Kamal, and Solid Queue or GoodJob, see
[Virus scanning for Active Storage](https://blog.superails.com/active-storage-clamav-kamal).

### If your app already has uploads

A file with no recorded scan status counts as pending. Once you opt in an
attachment, **its existing files return 403 until they are scanned**. Roll out
in two deploys:

1. Set `config.guard_downloads = false` in the initializer and deploy. Files are
   scanned and nothing is blocked yet. The scheduled sweep queues the existing
   files.
2. When no file is pending, remove that line and deploy again. To count them:

   ```ruby
   ActiveStorage::Attachment.where(record_type: "Submission", name: "documents")
     .includes(:blob).to_a.count { |file| ActiveStorageClamav.scan_status(file.blob) == "pending" }
   ```

Infected files are deleted in both steps, including existing ones.

## What happens to an upload

| State | Download through Active Storage | What happens next |
| --- | --- | --- |
| `pending` | 403 | The worker scans it. A scanner outage leaves it pending for retry and sweep. |
| `clean` | Allowed by this guard | Your usual authorization rules still apply. |
| `failed` | 403 | The file is kept after repeated scan errors for you to investigate. |
| Malware detected | Blocked while pending | The job purges the attachments and emits `infected.active_storage_clamav`. |

Use `ActiveStorageClamav.scan_status(blob)` to show status in the UI and
`ActiveStorageClamav.servable?(blob)` to check it in your own download or
export code. Blobs outside the opted-in attachments return `nil` for their
scan status. The status is stored in existing Active Storage blob metadata.

## Keep scans running

Schedule signature updates and recover uploads whose jobs went missing. This
example adds entries to an existing GoodJob configuration:

```ruby
config.good_job.cron = (config.good_job.cron || {}).merge(
  sweep_upload_scans: { cron: "15 * * * *", class: "ActiveStorageClamav::SweepJob" },
  refresh_virus_signatures: { cron: "0 */4 * * *", class: "ActiveStorageClamav::UpdateSignaturesJob" }
)
```

The sweep considers pending or unrecorded opted-in uploads at least one hour
old by default. With GoodJob, one scan per blob can wait in the queue.
`Rails.error` reports scanner outages and exhausted scan retries under the
source `active_storage_clamav`.

Configure the gem in a Rails initializer:

```ruby
ActiveStorageClamav.configure do |config|
  config.database_dir = "/var/lib/clamav"
  config.queue = :virus_scan
  config.scan_timeout = 120
end
```

The default local scanner sets a 100M file limit, a 200M scan limit, a
1,000-file limit per container, and a recursion limit of 10. The gem runs
ClamAV without a shell and enforces a wall-clock deadline. Use
`config.after_clean` to queue work that should wait for a clean verdict.

For daemon mode, set `config.daemonize = true` and configure the limits in
`clamd.conf`. Enable [`AlertExceedsMax`](https://github.com/Cisco-Talos/clamav/blob/main/etc/clamd.conf.sample)
there so the gem receives alerts for size or recursion limits the daemon
would otherwise silently skip.

## Security and integration

Keep object storage private and serve downloads through the guarded routes.
Check scan status before generating a storage URL, serving from a custom
controller, or including bytes in an export. Pair this gem with
[active_storage_authorization](https://rubygems.org/gems/active_storage_authorization)
for access control, and
[active_storage_metadata_stripper](https://rubygems.org/gems/active_storage_metadata_stripper)
if uploads also need privacy metadata removed.

See [Security](SECURITY.md) for the routes the guard covers, scan limits, and
private reporting. See the [changelog](CHANGELOG.md) for release history.

## Development

```bash
bundle install
bundle exec rake test
bundle exec rubocop
```

Use `ActiveStorageClamav::FakeScanner.new(status: :clean)` as the scanner in
your app's tests. It also supports `:infected`, `:unavailable`, and `:error`.

## License

[MIT](MIT-LICENSE). Maintained by [Yaroslav Shmarov](https://github.com/yshmarov).
