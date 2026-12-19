# Security

## Reporting a vulnerability

Please report security issues privately through GitHub's **Report a
vulnerability** feature on the repository's Security tab, or by opening a
minimal issue that asks for a private contact channel without including
exploit details. Include the affected version (`1.1.2`), platform (Android or
Windows), and steps to reproduce. Please give the maintainers a reasonable
window to fix the problem before public disclosure.

## Scope and known limits

- The profile PIN is an app-level lock, not database or disk encryption.
  Anyone with access to the device's app data or exported backup JSON can read
  them.
- Backups exported from the app are plaintext JSON; treat them as sensitive.
- AnimediaBrah does not host content or bypass DRM, paywalls, or logins. Do
  not report issues about third-party site content here.
- No secrets, signing keys, or service credentials belong in this repository.
