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
| GET /profile (auth) | | id, name, email, phone, role; workers also trade, available, rating, jobsDone, serviceRadiusKm |
| PATCH /profile (auth) | name? , available? (workers) | profile |
| POST /profile/email, /profile/phone (auth) | email or phone, password | profile (403 wrong password, 409 in use) |
| POST /profile/password (auth) | currentPassword, newPassword | {} |
| GET/POST /addresses, PUT/DELETE /addresses/:id (auth) | label, line1, city, pincode, isDefault? | items: id, label, line1, city, pincode, isDefault |
| GET /orders (auth) | | items: id, service, status (pending/accepted/completed/cancelled), scheduledAt, address, price, workerName or customerName |
| POST /orders/:id/cancel (customer) | | order |
| POST /orders/:id/status (worker) | status: accepted/declined/completed | order |
| POST /orders/:id/tracking (worker, accepted only) | enabled (bool) | order |
| GET/POST /tickets, GET /tickets/:id, POST /tickets/:id/messages (auth) | subject, message / text | tickets with messages: from (user/support), text, at |
| GET /support | | phone, email, hours |
| GET /services | | items: name, icon, color "#RRGGBB", keywords, featured |
| POST /workers/nearby | latitude?, longitude? | items (best first): id, name, trade, rating, available, distanceKm?, photoUrl? |
| GET /home/banner | | tagline, title, highlight |
| GET /terms?role=customer\|professional | | version, text |
| GET /connections (auth) | | current[], previous[]: bookingId, name, role (worker/customer), trade?, rating?, jobsDone?, service, status, scheduledAt, price?, canConnect |
| GET /connections/:bookingId/messages (auth) | | items: id, mine, text, at, clientId? (own only) |
| GET /calls/config (auth) | | iceServers[] (urls, username?, credential?), relayOnly |
| WSS /ws | see below | |

## Realtime (`wss://<host>/ws`, JSON text frames)
First frame must be `{type:"auth", token}`; resend it whenever the access token is renewed.
Close with code 4001 for a missing, invalid or expired token. Server replies `{type:"ready"}`.

| Frame | Client sends | Server sends |
|---|---|---|
| chat | type "chat", bookingId, clientId, text (max 1000) | type "message", bookingId, message{id, mine, text, at, clientId?} to both parties; same clientId = same message |
| call | type "call", action offer/answer/ice/end, bookingId, callId, sdp?, candidate? | same, plus action "ringing", peerName on offer, reason on end (ended/declined/busy/unavailable/disconnected/answered_elsewhere) |
| call (during) | action hold (on, reason user/phone), record (on), record_ack; end may carry reason "busy" | forwarded to the other side; "missed" (peerName) to someone who is already on a call |
| auth (reconnect) | callId of the call still in progress | server reattaches it; a talking call is kept for 30 s after a socket drop, else "end" |
| error | | type "error", message, clientId?, callId? |

## Booking page
Optional fields on each `/orders` item. The app hides what is missing.
- `createdAt`, `acceptedAt`, `completedAt`, `cancelledAt` (ISO 8601)
- `cancelledBy` (`worker`/`customer`): `worker` shows as "Rejected"
- `trade`, `rating`, `jobsDone` of the worker (customer's view only)
- `trackingEnabled` (bool): `true` shows "Track worker" to the customer; present
  (true or false) shows the worker the on/off switch. Reset it when the job ends.

On any booking change, send `{type:"booking", bookingId}` over `/ws` to both
parties. Without it the app still refreshes every 20 s while the page is open.

## Worker page
| Method and path | Body | Returns |
|---|---|---|
| GET /workers/{id} (public) | | about, area, price (per visit), jobsDone, gallery (https URLs); all optional |
| POST /orders (customer) | workerId, addressId, scheduledAt | the pending order |

`id` in `/workers/nearby` must be the worker's account id. The server sets the
price, checks the address belongs to the caller, and returns a readable
`message` on refusal. Never return the worker's phone or email.

## Privacy rules the real backend must enforce
- Check on **every** request and frame that the user is one of the two parties of the booking.
- Chat and calls only for `accepted` and `completed` bookings; nothing for cancelled ones.
  Consider closing completed bookings after a few days.
- Never send phone, email, address or internal user ids in these payloads.
- Calls: issue short-lived TURN credentials and `relayOnly: true`, so peers never learn
  each other's IP. The app assumes relay-only unless the server sends `false`.
- Call audio is encrypted phone to phone (DTLS-SRTP). Chat is encrypted in transit (TLS)
  but readable by the server: encrypt it at rest and never log message text or SDP.
- Incoming calls and messages while the app is closed need push (FCM); not built yet.

Icon keys: plumbing, electrical, ac, carpentry, painting, cleaning, masonry, appliance, tiling, roofing, waterproofing, welding, pest, gardening, security, interior, moving

Test it with `mock_server/` (see its README).

Server must: use TLS 1.2+, hash passwords (Argon2), rate-limit auth, rotate and
revoke refresh tokens, validate all input and check authorization on every request.
