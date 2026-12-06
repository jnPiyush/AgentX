# Input Validation & Injection Prevention

## Validation
Validate at the API boundary before processing; reject with field-level errors.

```yaml
email:    { required: true, format: email, max_length: 255 }
username: { required: true, min_length: 3, max_length: 20, pattern: "^[a-zA-Z0-9_]+$" }
age:      { required: true, minimum: 13, maximum: 120 }
url:      { format: url, allowed_protocols: ["https"] }
```

Libraries: .NET FluentValidation/DataAnnotations; Python Pydantic; Node.js Zod/Joi;
Java Bean Validation.

## HTML sanitization
Allowlist tags (`p`, `br`, `strong`, `em`, `a`) and attributes; strip `<script>`,
inline event handlers, `javascript:` URLs and (unless needed) `data:` URLs.
Libraries: .NET HtmlSanitizer (Ganss.Xss); Python nh3 or bleach; Node.js DOMPurify,
sanitize-html; Java OWASP Java HTML Sanitizer.

## Injection

| Sink | Vulnerable | Safe |
|------|------------|------|
| SQL | `"... WHERE email = '" + input + "'"` | Parameters: `WHERE email = @email` bound to `input`; ORM query builders; stored procedures that never concatenate |
| NoSQL (MongoDB) | `find({username: input})` where input is `{$gt: ""}` | Coerce and compare: `{username: {$eq: String(input)}}` |
| Shell | `system("ping -c 1 " + input)` | No shell: argument arrays (`subprocess.run(["ping", "-c", "1", host])`) plus an allowlist |
