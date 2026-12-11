# Changelog

## 0.1.0 - Unreleased

- First release, extracted from EthicsPortal: `scans_for_viruses` for models,
  `ActiveStorageClamav::ScanJob`, `SweepJob` and `UpdateSignaturesJob`, a
  ClamAV scanner run without a shell under a hard deadline, and a guard that
  refuses pending and failed files on Active Storage's serving routes.
