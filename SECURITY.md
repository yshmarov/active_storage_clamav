# Security policy

## Reporting a vulnerability

Use [GitHub private vulnerability reporting](https://github.com/yshmarov/active_storage_clamav/security/advisories/new)
or email the [maintainer](mailto:yashm@outlook.com). Include the gem version,
environment, impact, and a reproduction with synthetic data. Keep security
reports in the private channel and omit credentials, customer files, and
production data.

## Security boundary

- The gem guards Rails Active Storage's blob and representation redirect and
  proxy controllers for opted-in attachments. Apply the same scan-status check
  to custom controllers, export jobs, and any code that creates storage URLs.
  Keep the storage bucket private and use your app's authorization rules.
- With the default local ClamAV scanner, a reported limit violation is treated
  as a scan error. Scan coverage depends on the ClamAV version, signatures,
  formats the scanner can inspect, and its limits. For daemon mode, enable
  `AlertExceedsMax` and configure the scanner limits in `clamd.conf`.
- An outage keeps an opted-in file pending. Repeated scan errors mark it
  failed. Malware detections purge attachments. Keep any incident retention
  or quarantine requirements in mind when choosing that policy.
- Scan status is saved in blob metadata. The scanner reads a local copy of
  the blob on the worker. Your app controls object storage, background jobs,
  backups, file access, and any notification subscribers.
