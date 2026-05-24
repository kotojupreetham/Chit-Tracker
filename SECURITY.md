# Security Policy

## Supported Versions

Only the latest release version of **Chit-Tracker** is actively supported for security patches. 

| Version | Supported          |
| ------- | ------------------ |
| v1.0.x  | :white_check_mark: |
| < v1.0  | :x:                |

---

## Reporting a Vulnerability

> [!IMPORTANT]
> **Please do NOT report security vulnerabilities via public GitHub issues.** 

If you discover a security vulnerability (such as a database credential leak, a way to bypass Firestore security rules, or local encryption weaknesses), please report it responsibly by contacting the project team directly:

* **Direct Email**: security@chit-tracker.com
* **Response SLA**: The security response team will acknowledge receipt of your vulnerability report within **48 hours** and coordinate a patch schedule.

Please include the following information in your security report:
1. A detailed description of the vulnerability.
2. Steps to reproduce the issue (including any proof-of-concept scripts or API payloads).
3. The potential impact of the exploit (e.g., unauthorized data modification, billing abuse).

---

## Security Practices
We enforce the following standards to protect user balances and credentials:
* **No Hardcoded Secrets**: All keys, backend configurations, and endpoints are excluded from the repository.
* **App Check Verification**: Only authentic app builds originating from official package signatures can access production databases.
* **Granular Database Rule Guards**: Client queries are verified on server-side rules checking authentication and document-level ownership.
