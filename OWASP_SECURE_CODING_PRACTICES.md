# OWASP Top 10 Secure Coding Practices for Banking Backend

This checklist complements the middleware examples in owasp_security_examples.js.

## 1) SQL Injection Prevention
- Use parameterized queries only.
- Never concatenate untrusted input into SQL.
- Use least-privilege DB accounts per service.
- Deny dangerous SQL operations from app role when not needed.

## 2) XSS Protection
- Treat all user content as untrusted.
- Sanitize rich text on input and encode output by context.
- Apply strict Content Security Policy.
- Avoid rendering raw HTML in admin dashboards unless sanitized.

## 3) CSRF Protection
- For cookie/session authentication, use CSRF tokens.
- Set cookies with HttpOnly, Secure, SameSite=Strict/Lax.
- Validate origin and referer on state-changing endpoints.

## 4) Authentication Security
- Add MFA for privileged users (Owner, Manager, Finance Director).
- Enforce account lockout and progressive delays after failed logins.
- Rotate session IDs on login and privilege changes.
- Use short-lived access tokens and revocable refresh tokens.

## 5) Secure Password Hashing
- Use bcrypt with cost factor 12 or higher (tune by latency budget).
- Add server-side pepper from environment/secret vault.
- Never log plaintext passwords or hashes.

## 6) Rate Limiting
- Global request limit plus strict limit on /auth endpoints.
- Add IP and account-based throttling for login and OTP verification.
- Return generic error messages to avoid account enumeration.

## 7) Input Validation
- Validate all request inputs with a schema validator.
- Apply allowlists for enums, account formats, currencies, and IDs.
- Reject oversized payloads and unknown fields.

## 8) Secure Headers
- Use helmet or equivalent.
- Enforce HSTS, CSP, X-Content-Type-Options, Referrer-Policy.
- Disable x-powered-by header.

## 9) Logging and Monitoring
- Use structured logs with request and user correlation IDs.
- Log auth failures, privilege changes, high-value transfers, fraud checks.
- Keep tamper-evident audit logs and central SIEM alerts.
- Never log sensitive data (passwords, full PAN/account numbers).

## 10) Data Encryption
- Enforce TLS 1.2+ in transit.
- Encrypt sensitive fields at rest (AES-256-GCM or KMS-managed encryption).
- Rotate keys and maintain key version metadata.
- Store keys in managed secret stores, not source code.

## Additional Banking Controls
- Implement maker-checker approval flow for high-value transfers.
- Re-verify identity for risky actions (step-up authentication).
- Add fraud scoring and anomaly detection on transaction behavior.
- Perform periodic dependency and SAST/DAST scans in CI/CD.
