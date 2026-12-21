# Backend contract (HTTPS only, JSON)
Build: `flutter build apk --dart-define=API_BASE_URL=https://...`
Optional pinning: `--dart-define=API_CA_PEM_B64=<base64 of CA PEM>`

| Endpoint | Request | Response |
|---|---|---|
| POST /auth/login | email, password | accessToken (JWT), refreshToken |
| POST /auth/signup | JSON, or multipart with `photo` | tokens (optional) |
| POST /auth/refresh | refreshToken | accessToken, refreshToken |
| POST /auth/logout | refreshToken | 2xx |
| POST /auth/forgot-password | see login screen | 2xx |
| GET /me (auth) | | name |
| GET /notifications/unread-count (auth) | | count (int) |
| GET /services | | items: name, icon, color "#RRGGBB", keywords, featured |
| POST /workers/nearby | latitude?, longitude? | items (best first): id, name, trade, rating, available, distanceKm?, photoUrl? |
| GET /home/banner | | tagline, title, highlight |
| GET /terms?role=customer\|professional | | version, text |

Icon keys: plumbing, electrical, ac, carpentry, painting, cleaning, masonry, appliance, tiling, roofing, waterproofing, welding, pest, gardening, security, interior, moving

Server must: use TLS 1.2+, hash passwords (Argon2), rate-limit auth, rotate and
revoke refresh tokens, validate all input and check authorization on every request.
