# Changelog

## [1.0.2](https://rubygems.org/gems/active_storage_clamav/versions/1.0.2)

- Documentation only. The README now warns that existing uploads return 403
  until they are scanned, and shows a rollout in two deploys that avoids it.

## [1.0.1](https://rubygems.org/gems/active_storage_clamav/versions/1.0.1)

- Variants and previews of a pending or failed file are no longer generated.
  Rails generated them before the guard ran, so the response was a 403 but the
  image or PDF library had already opened the file.

## [1.0.0](https://rubygems.org/gems/active_storage_clamav/versions/1.0.0)

- First stable release, with the same API as 0.1.0. From now on, a breaking
  change comes only in a major version.
- Document worker setup, scan outcomes, download coverage, and private vulnerability reporting.

## [0.1.0](https://rubygems.org/gems/active_storage_clamav/versions/0.1.0)

- First release, extracted from EthicsPortal: `scans_for_viruses` for models,
  `ActiveStorageClamav::ScanJob`, `SweepJob` and `UpdateSignaturesJob`, a
  ClamAV scanner run without a shell under a hard deadline, and a guard that
  refuses pending and failed files on Active Storage's serving routes.
