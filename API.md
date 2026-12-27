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

## Booking details and job progress
`POST /orders` also sends `issue`, `emergency`, `lat`, `lng`, `landmark`. When
`emergency` is true, `scheduledAt` is now. Any user may book a worker except
themselves.

`POST /orders/{id}/stage` (the booked worker only): `stage` is `on_the_way`,
`arrived` or `more_days` (needs `nextVisitAt`; `note` optional). `status` stays
`accepted`. Order fields: `stage`, `onTheWayAt`, `arrivedAt`, `nextVisitAt`,
`visitNote`.

A user's `/orders` list can hold both roles. An item with `customerName` means
the caller is the worker: check that before allowing status, stage or tracking.
Send `lat`/`lng` to the worker only while the job is accepted.

## Completion code and bill
`completed` is no longer accepted by `/orders/{id}/status`.

| Booked worker only | Body | Result |
|---|---|---|
| POST /orders/{id}/status | status: accepted, lat?, lng? | saves the start point |
| POST /orders/{id}/finish (arrived) | | stage `otp`; code goes to the customer only |
| POST /orders/{id}/otp | code | stage `billing`; 5 wrong tries locks for 10 min |
| POST /orders/{id}/bill (billing) | labour, parts[{name,price}], other, otherNote?, distanceKm? | completed |

The server computes distance (straight line from the start point to the
customer's pin; `distanceKm` is used only if either is missing), travel at
Rs 18 per 10 km, and the total. Customer orders get `completionOtp` during
`otp`; worker orders get `distanceKm` and `ratePer10Km` during `billing`; both
get `bill` when completed. Never send the start point to anyone.

## Payments (Cashfree Payment Links + Easy Split, `payments.js`)
| Who | Method and path | Notes |
|---|---|---|
| worker | GET, POST /payout-account | name, pan, and upi or accountNumber+ifsc; creates the Easy Split vendor |
| booked worker | POST /orders/{id}/payment | link for the bill total; returns url, qr, workerAmount, commission; 428 = no payout account |
| both | GET /orders/{id}/payment | status `due`/`paid`; only the worker also gets the link |
| Cashfree | POST /cashfree/webhook | signature checked, then status re-read from Cashfree |

Environment: `CASHFREE_APP_ID`, `CASHFREE_SECRET`, `CASHFREE_ENV`
(`sandbox`/`production`), `COMMISSION_PERCENT` (default 10), `PUBLIC_URL`
(https, for the webhook). Never put the keys in the app.

## Privacy rules the real backend must enforce
- Check on **every** request and frame that the user is one of the two parties of the booking.
- Chat and calls only for `accepted` and `completed` bookings; nothing for cancelled ones.
  Consider closing completed bookings after a few days.
- Never send phone, email, address or internal user ids in these payloads.
- Calls: issue short-lived TURN credentials and `relayOnly: true`, so peers never learn
  each other's IP. The app assumes relay-only unless the server sends `false`.
- Call audio is encrypted phone to phone (DTLS-SRTP). Chat is encrypted in transit (TLS)
  but readable by the server: encrypt it at rest and never log message text or SDP.
- Push payloads carry no names, message text, codes, amounts or addresses.

Icon keys: plumbing, electrical, ac, carpentry, painting, cleaning, masonry, appliance, tiling, roofing, waterproofing, welding, pest, gardening, security, interior, moving

Test it with `mock_server/` (see its README).

Server must: use TLS 1.2+, hash passwords (Argon2), rate-limit auth, rotate and
revoke refresh tokens, validate all input and check authorization on every request.

## Worker details and reviews (mock: `mock_server/work.js`)
| Who | Method and path | Body | Returns |
|---|---|---|---|
| worker | GET /profile/details | | about, price, languages[], experience[], photos[], rating, reviewCount, reviews[] |
| worker | PUT /profile/details | about, price?, languages[], experience[{title, place, fromYear, toYear?, description}] | details |
| worker | POST /profile/work-photos | multipart: photo, description | details |
| worker | PATCH, DELETE /profile/work-photos/{id} | description | details |
| customer of the booking | POST /orders/{id}/review | rating 1-5, comment? | myRating |
| public | GET /workers/{id} | | existing fields plus the details above |
| public | GET /media/{id} | | the image |

Photo `url` is `/media/{id}` (loaded through the API client) or an https URL.
Customer order items carry `canReview` and `myRating`. The server must allow one
review per completed booking, only by its customer, and compute rating,
reviewCount and jobsDone itself. Never expose the reviewer's full name or contacts.

## Live tracking
| Frame / endpoint | Who | Data |
|---|---|---|
| frame `location` (client) | booked worker | bookingId, lat, lng, heading?, accuracy? |
| frame `location` (server) | that booking's customer | the same plus at |
| GET /orders/:id/location | that booking's customer | position: {lat, lng, heading, accuracy, at} or null; 404 when tracking is off |

Accept positions only while the booking is accepted and `trackingEnabled`; limit the
rate (mock: one per 2 s). `stage: on_the_way` switches tracking on; `arrived`,
`more_days`, cancel and completion switch it off. Do not store a location history
unless users are told.

## Push notifications
| Endpoint | Request | Notes |
|---|---|---|
| POST /devices (auth) | token | FCM token of this phone; a token belongs to the last user who registered it |
| POST /devices/remove (auth) | token | on logout |

Send with FCM HTTP v1: `notification{title, body}`, `data{type, bookingId}` where
type is booking, message, call or review, `android.priority` HIGH and
`android.notification.channel_id` bookings, messages or calls. Calls: ttl about 35 s,
tag `call-<bookingId>` so "Missed call" replaces "Incoming call". Drop tokens that
FCM reports as UNREGISTERED. While a call rings, hold the offer and ICE candidates
and send them when the callee's socket connects. See `mock_server/push.js`.

Setup: put `google-services.json` in `android/app/` (the build works without it, with
push off).

## Scan to pay
| Endpoint | Request | Response |
|---|---|---|
| POST /orders/:id/payment (worker) | | now also `code`: `<public base>/pay/<token>`, shown by the app as the QR |
| POST /payments/scan (auth) | token | orderId, service, workerName, amount, url (https checkout), test, simulated |
| GET /pay/:token (public) | | redirect to the checkout |

`token`: 24 URL-safe characters, random, per payment link. `/payments/scan` must
check that the caller is that booking's customer (404 otherwise), 409 if paid, 410
if expired. The public base must have the same host and port as `API_BASE_URL`; the
app rejects any other QR. Never mark a booking paid from what the app or the page
says. See `mock_server/payments.js`.

