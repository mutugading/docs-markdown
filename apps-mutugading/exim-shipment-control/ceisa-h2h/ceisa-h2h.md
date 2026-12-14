# CEISA 4.0 Host to Host (H2H) — reference for Shipment Control

Scraped 2026-12-14 from <https://linktr.ee/ceisa_h2h> ("Dokumentasi Ceisa H2H yang dikelola oleh
Direktorat Jenderal Bea dan Cukai"), plus the public Google Slides and Postman collection it links to.
Checked against the DJBC slide deck "CEISA 4.0 API Collaboration Extended Ver ID" (November 2024, PDF)
and the raw Postman collection JSON.

> **Corrected the same day against the official API portal** (`ceisa-openapi-portal.md`, specs in
> `portal-specs/`). The slides and the Postman collection miss the **API key header**, use
> unversioned paths, and call the company id an NPWP. The fixes are folded in below; where this file
> and the portal doc still differ, the portal doc wins.

## Source links

| # | Title | URL | Scraped? |
|---|---|---|---|
| 1 | Slide Pengenalan Ceisa Host to Host | https://docs.google.com/presentation/d/1WDJ1OwJUqsi27JFyF1EiQSk8tO2dvIl9gSLTK5sjgFI/edit?usp=sharing | Yes, summarised below |
| 2 | Dokumentasi Integrasi API (PIA) | https://ceisa40.gitbook.io/pia-ceisa40/ | **No**, it redirects to a GitBook login |
| 3 | Postman Collection | https://docs.google.com/document/d/1wqMKfYWAtuIB4Bkmh8VVdA5foonatUm_9icI-eTnfLg/edit?usp=sharing | Yes, endpoints below |
| 4 | Kuesioner Layanan Ceisa Host to Host | https://forms.office.com/r/CCt1ZR9M8J | Survey only |
| 5 | Dokumentasi TechDay (YouTube) | https://youtu.be/VcRuvtI4des | Video |
| 6 | Dokumentasi FAQ | https://nlehub-portal.kemenkeu.go.id/#default/dukungan | JS app, not scraped |
| 7 | CEISA OpenAPI portal (not on the linktree) | https://openapi.beacukai.go.id/portal/ | Yes, full OpenAPI 3 specs, see `ceisa-openapi-portal.md` |

Also mentioned in the slides:
- Portal user registration walkthrough (video): https://www.youtube.com/watch?v=hCtapUS6HHY&t=8144s
- API Collaboration / PIA intro: https://nlehub-portal.kemenkeu.go.id/#default/ceisa-introduction

## What H2H is

H2H lets the company's own system send customs documents (PIB/BC 2.0, PEB/BC 3.0, TPB, FTZ)
straight to CEISA 4.0 by API, instead of retyping or uploading them on the CEISA Portal.

| | Host to Host | Portal |
|---|---|---|
| Speed | Faster, data is sent straight from the internal system | Data is retyped or uploaded |
| Flexibility | Our own UI, users and roles | One generic portal for everyone |
| Data quality | No retyping, fewer mistakes | Typing/upload mistakes possible |
| Extra value | Can be combined with other APIs (private or government) | Only send data and pull responses |

Open APIs offered: **Kurs** (exchange rate), **Manifes** (BC 1.1 manifest), **Pos Tarif** (HS tariff),
**Lartas** (restrictions), **Status & Respon**. CEISA is passive: we call it, it does not call us.

Adoption (1 Jan – 11 Nov 2024): 612 companies, 2,063,379 documents sent via H2H (41.12 %).

## Environments

| | Development (testing) | Production (real data) |
|---|---|---|
| Portal (register users) | portal-dev.beacukai.go.id | portal.beacukai.go.id |
| API gateway | `https://apisdev-gw.beacukai.go.id` | `https://apis-gw.beacukai.go.id` |

Dev and prod have **separate user accounts**; a dev login does not work on prod.
The Postman collection also uses `https://nlehub-dev.kemenkeu.go.id` as a dev host for several calls.
The portal lists only the prod gateway. `apisdev-gw` timed out from our network on 2026-12-14
(probably limited to allowed IPs).

## Getting connected

1. Register a user on the CEISA 4.0 Portal (dev and/or prod).
2. Register for Host to Host in the Portal Pengguna Jasa to get an **API key**; the approval comes
   by email. (Not in the slides; it's in the portal's "Identify & Authorize" policy.)
3. Log in to get a token (below).
4. Send every other request with **both** headers:
   `beacukai-api-key: <key>` and `Authorization: Bearer <access_token>`. A call without the key gets
   `401 {"Exception":" Unauthorized application request"}`.
5. Build the document JSON following the PIA (GitBook) examples and POST it.
   A `200 OK` means the document was accepted; a format error returns a `failed` response
   with the details in the body.

### Login

```http
POST https://apis-gw.beacukai.go.id/v1/openapi-auth/user/login
Content-Type: application/json

{"username": "username_anda", "password": "password_anda"}
```

The `access_token` in the response is the bearer token. Login does not need the API key.

That's the portal's path. The slides and Postman use `{gateway}/nle-oauth/v1/user/login` (Postman on
`nlehub-dev.kemenkeu.go.id`). Both paths answer on prod; the `nle-oauth` one looks like the backend the
portal path proxies to. Use the portal path, fall back to `nle-oauth`.

Refresh: the portal lists `POST /v1/openapi-auth/user/update-token`, with no request/response
documented. Until that's confirmed, log in again instead.

The token is a Keycloak JWT (realm `master`, client `smart_custom`, issued by
`bc-sso.apps.dev.customs.go.id` on dev and `account.beacukai.go.id` on prod). The sample tokens in
the collection last **15 minutes** (some 60), so log in again before it runs out rather
than keeping one token for the whole day.

The slides for "Kirim Data" and "Validator" show the login URL again, a copy-paste slip in the
deck. The real send address is `/v2/openapi/document` (below).

## Endpoints (from the Postman collection "CEISA 4.0 Host To Host")

URLs below are as they appear in the collection; it mixes dev and prod hosts. **The portal's real
addresses** are `https://apis-gw.beacukai.go.id/v2/openapi/<path>`, e.g.
`/openapi/status/{nomorAju}` → `/v2/openapi/status/{nomorAju}`.

The collection sends Status calls with no auth and the rest with only a bearer token. The portal
spec marks **both** the API key and the bearer token as required on all of them.

### Status & Respon

| Method | URL | Purpose |
|---|---|---|
| GET | `https://apis-gw.beacukai.go.id/openapi/status/{nomorAju}` | Status and response of one document by its Nomor Aju. Portal: only documents **sent through H2H** |
| GET | `https://nlehub-dev.kemenkeu.go.id/openapi/status?idPerusahaan={nitku}` | Status and responses not yet picked up, for the company. Portal: `idPerusahaan` is the 22-digit **NITKU**, not the NPWP the collection's name suggests |

Response shapes are in `ceisa-openapi-portal.md`.

### Referensi

| Method | URL | Purpose |
|---|---|---|
| GET | `https://apisdev-gw.beacukai.go.id/openapi/kurs/{currency}` e.g. `/kurs/USD` | Current customs exchange rate |
| GET | `https://nlehub-dev.kemenkeu.go.id/openapi/tarif-hs?kodeHs=36069020&tanggal=2022-07-20` | HS tariff on a date |
| GET | `https://nlehub-dev.kemenkeu.go.id/openapi/hs-lartas?kodeHs=01012100` | Import/export restrictions (lartas) for an HS code |
| GET | `https://nlehub-dev.kemenkeu.go.id/openapi/manifes-bc11?noHostBl=AFW0232224&tglHostBl=20-08-2022&kodeKantor=040300&nama=PT` | BC 1.1 manifest lookup by house B/L |

Note the date formats differ: `tarif-hs` uses `YYYY-MM-DD`, `manifes-bc11` uses `DD-MM-YYYY`.

The kurs entry contradicts itself: its URL is `apisdev-gw.beacukai.go.id/openapi/kurs/USD`, but its
saved host and path are `nlehub-dev.kemenkeu.go.id/openapi/referensi/kurs/USD`. **Settled by the
portal:** `/v2/openapi/kurs/{kodeValuta}` gives one rate, and `/v2/openapi/referensi/kurs/valuta` gives
every currency in one call.

`hs-lartas` is **not** in the portal spec; it may be retired or exposed elsewhere. `manifes-bc11` is
there, but without params documented.

### Kirim Dokumen Pabean

| Method | URL | Body (sample in collection) |
|---|---|---|
| POST | `https://nlehub-dev.kemenkeu.go.id/openapi/document` | BC 2.0 (import, PIB): `{"asalData":"S","kodeDokumen":"20"}` |
| POST | `https://nlehub-dev.kemenkeu.go.id/openapi/document` | BC 3.0 (export, PEB): `{"asalData":"S","kodeDokumen":"30"}` |

The collection only carries these stub bodies. The full document JSON schema is in the PIA GitBook,
which needs a login (the portal spec doesn't carry it either).

From the portal: query flags `isFinal` (`true` = send now, default `false` = save as draft) and
`isRevision` (BCF correction, BC 3.0 and TPB only). `POST /v2/openapi/document/check` checks the JSON
against the schema without sending it.

## Nomor Aju format

26 digits, sent as a string. The collection's sample `00003001234520210412300255` splits as:

| Part | Digits | Example |
|---|---|---|
| Customs office code (kode kantor) | 4 | `0000` |
| Customs document code (kode dokumen) | 2 | `30` (BC 3.0) / `20` (BC 2.0) |
| Company unique code | 6 | `012345` |
| Submission date `YYYYMMDD` | 8 | `20210412` |
| Sequence number | 6 | `300255` |

## Gaps

- The PIA GitBook (full payload schemas, response codes) is behind a login. Someone with a CEISA
  account should export it before we build document submission.
- The `update-token` request/response and the full login response (`expires_in`?
  `refresh_token`?) are undocumented.
- Whether `/status/{nomorAju}` returns a PIB the EMKL filed outside H2H. Test this first.
