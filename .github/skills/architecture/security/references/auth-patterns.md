# Authentication & Authorization Patterns

## Passwords
- Hash with Argon2id (preferred), bcrypt (cost >= 12) or scrypt; the library stores a
  unique salt in the hash string. Never SHA-*/MD5: too fast to resist brute force.
- Store only `password_hash`; verify with the library's constant-time `verify`.
- Minimum 8 characters (12+ recommended), allow at least 64, check against breached or
  common password lists, rate-limit login attempts.

## JWT
- Payload claims: `sub`, `roles`/`scope`, `iss`, `aud`, `iat`, `exp`.
- Validate signature, `exp`, `iss`, `aud`, and pin the expected `alg` (reject `none`
  and algorithm switching). RS256/ES256 across services; HS256 only with a vault-held key.
- Access tokens 15-60 minutes; refresh tokens for long sessions; revoke on logout
  (denylist or short TTL plus refresh rotation).

## Authorization
- RBAC: roles map to permissions such as `users:create|read|update|delete`
  (Admin: `users:*`, `posts:*`; Editor: `posts:create|update|read`; Viewer: `posts:read`).
- Check the permission on the server for every request; missing -> 403.
- ABAC/ownership:

```
function canEdit(user, post):
    return post.authorId == user.id or "Admin" in user.roles
```
