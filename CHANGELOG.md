# Changelog

## Unreleased

- Document worker setup, scan outcomes, download coverage, and private vulnerability reporting.

## [0.1.0](https://rubygems.org/gems/active_storage_clamav/versions/0.1.0)

- First release, extracted from EthicsPortal: `scans_for_viruses` for models,
  `ActiveStorageClamav::ScanJob`, `SweepJob` and `UpdateSignaturesJob`, a
  ClamAV scanner run without a shell under a hard deadline, and a guard that
  refuses pending and failed files on Active Storage's serving routes.
