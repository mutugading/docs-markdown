# CEISA 4.0 OpenAPI portal (openapi.beacukai.go.id)

Pulled 2026-12-14 from the public API portal `https://openapi.beacukai.go.id/portal/`
(Software AG API Portal). The API list and the OpenAPI 3 exports need no login. The raw specs
are saved in `portal-specs/` next to this file.

**What's different from `ceisa-h2h.md`:** every call needs an **API key header** as well as the
bearer token, the gateway paths are versioned (`/v2/openapi/...`), and `/status` takes a
**NITKU**, not an NPWP.

## Auth: two things on every call

| Header | Where it comes from |
|---|---|
| `beacukai-api-key: <key>` | Issued when you register for Host to Host in the **Portal Pengguna Jasa** (CEISA user portal). The portal policy also accepts it as a query param `?APIKey=<key>`; use the header. |
| `Authorization: Bearer <access_token>` | From the login call below. Lasts about 15 min (Keycloak JWT). |

The spec marks both headers as `required` on each call that documents its parameters (status,
document, respon, tarif-hs). Calling `/v2/openapi/status/...` with neither header returns
`401 {"Exception":" Unauthorized application request"}`, which is the gateway rejecting the
missing API key.

### Login

Login does **not** need the API key: an empty login POST with no key got past the gateway.

```http
POST https://apis-gw.beacukai.go.id/v1/openapi-auth/user/login
Content-Type: application/json

{"username": "...", "password": "..."}
```

The response field to read is `access_token` (the `/respon/cetak-formulir` docs say: *"bearer token
yang didapat dari hasil login di elemen access_token"*).

Both login paths answer on prod (probed with an empty body, no credentials):

| Path | Empty-body reply |
|---|---|
| `/v1/openapi-auth/user/login` (the portal's documented path) | `401 {"Exception":" Native service provider error. Code : 401"}` |
| `/nle-oauth/v1/user/login` (the slides' path) | `401 {"status":"login error","message":"User Not Found","userName":null,"email":null,"idUser":null,"flagBlokir":null,"flagAktivasi":null}` |

The second one looks like the backend that the first proxies to. Use the portal path; fall back
to `nle-oauth` if it fails.

### Refresh

```http
POST https://apis-gw.beacukai.go.id/v1/openapi-auth/user/update-token
```

The endpoint exists (it returns 401 to an empty body), but the spec has **no request or response
schema**. It is probably `refresh_token` → new `access_token`, but that's unconfirmed. Until
someone with an account checks it, just log in again when the token runs out (cache it about
14 min, log in again on a 401).

### Hosts

| | Gateway |
|---|---|
| Prod | `https://apis-gw.beacukai.go.id` (the only host listed in the portal) |
| Dev | `https://apisdev-gw.beacukai.go.id` (from the slides; **timed out** from here, probably limited to allowed IPs) |

## The APIs on the portal

| API | Base URL | What it is | For us? |
|---|---|---|---|
| `openapi` v2 | `/v2/openapi` | Customs documents (PIB/PEB/TPB), status, respon, referensi, CN/PIBK, e-monitoring | **Yes** |
| `openapi-auth` v1 | `/v1/openapi-auth` | Login and token refresh | **Yes** |
| `openapi-manifes` v1 | `/v1/openapi-manifes` | NVOCC manifest, BC 1.1 lookup | Maybe (BC 1.1 lookup) |
| `openapi-tps` v1 | `/v1/openapi-tpsonline` | TPS (temporary storage) operators: SPPB, PLP, coarri/codeco | No, that's for TPS operators |
| `openapi-cukai` v1 | `/v1/openapi-cukai` | Excise: machines, production, GPS | No |
| `openapi-xray-upload` v1 | `/v1/openapi-xray-upload` | X-ray image upload for TPS | No |

## `openapi` v2: the calls we care about

Base: `https://apis-gw.beacukai.go.id/v2/openapi`. Every call needs both auth headers.

### Status and respon

**`GET /status/{nomorAju}`**: status history and responses for one document. *"Hanya dapat
mengambil dokumen yang statusnya Host to Host"*: it only returns documents that were **submitted
through H2H**. So a PIB the EMKL filed through its own channel may not show up for our login. Test
that before building on it.

```json
{
  "dataStatus": [{
    "nomorAju": "", "kodeStatus": "", "nomorDaftar": "", "tanggalDaftar": "",
    "waktuStatus": "", "keterangan": ""
  }],
  "dataRespon": [{
    "nomorAju": "", "kodeRespon": "", "nomorDaftar": "", "tanggalDaftar": "",
    "nomorRespon": "", "tanggalRespon": "", "waktuRespon": "", "waktuStatus": "",
    "keterangan": "", "pesan": [["uraian1", "uraian2"]],
    "Pdf": "<base64 PDF>"
  }]
}
```

**`GET /status?idPerusahaan={NITKU}`**: status and responses for every document **not yet
picked up**, by the company's NITKU (the 22-digit NPWP-16 + branch code, not the old 15-digit
NPWP). It reads like a queue: once a document is fetched, it presumably stops showing up. The
response schema is `{}` in the spec.

| Call | Purpose |
|---|---|
| `GET /download-respon?path=...` | Download a response PDF, using the `path` returned by a status call |
| `GET /respon/pdf` | Response PDF (no params documented) |
| `GET /respon/billing` | Billing PDF (no params documented) |
| `GET /respon/cetak-formulir?nomorAju=` | Customs form PDF for a registered document |
| `GET /respon/cetak-formulir/draft` | Form PDF while still a draft |
| `GET /respon/cetak-formulir/final?nomorAju=` | Form PDF after registration |

### Sending documents

**`POST /document?isFinal=false&isRevision=false`**: submit a customs document (BC 2.0, 3.0,
TPB, ...). The body is *"Sesuai JSON Schema Dokumen Pabean"*: the schema is **not** in this spec
either (still only in the PIA GitBook).
- `isFinal`: `true` sends it straight away, `false` (the default) saves it as a draft.
- `isRevision`: `true` marks it as a correction (BCF), for BC 3.0 and TPB only.

```json
200 {"status": "OK", "message": "Sukses, Data Berhasil Ditambahkan", "idHeader": "fbb63046-..."}
400 {"status": "FAILED", "message": "Gagal, Npwp Perusahaan/ PPJK Berbeda.", "nomorAju": "000020..."}
```

**`POST /document/check`**: checks the body against the JSON schema without submitting it.
`200 {"status":"success","message":"JSON Schema Valid"}`. Useful as a dry run.

**`GET /document/detail/{jenisDokumen}/{nomorAju}/{kodeKantor}`**: only for BC 2.3, 2.7 and 3.3.

Also listed: `POST /file/dokumen`, `POST /file/barang`, `POST /file/upload-dokap-npd` (attachment
upload) and `GET /generate-pungutan/20/{nomorAju}` (duty calculation for BC 2.0). None of their
params are documented.

### Referensi

| Call | Notes |
|---|---|
| `GET /kurs/{kodeValuta}` | `{"status":"true","message":"success","data":[{"nilaiKurs":"12719.35"}]}` |
| `GET /referensi/kurs/valuta` | Every currency with its rate: `{status, message, total, data:[{kodeValuta, namaValuta, nilaiKurs}]}` |
| `GET /tarif-hs?kodeHs=12345678&tanggal=YYYY-MM-DD` | Import duty (BM MFN) and import taxes (PDRI) for an 8-digit HS code: `{status, message, posTarif:[{kodeJenisPungutan, kodeJenisTarif, tarif, ...}], hargaEkspor}` |
| `GET /manifes-bc11` | BC 1.1 manifest lookup (params not in the spec; the Postman collection uses `noHostBl`, `tglHostBl` as DD-MM-YYYY, `kodeKantor`, `nama`) |
| `GET /referensi/satuan-barang` | Units; `page`, `size`, `sort`, `kodeSatuanBarang` |
| `GET /referensi/pelabuhan-dalam-negeri/{kodeKantor}` | Domestic ports |
| `GET /referensi/pelabuhan-luar-negeri/{kata}` | Foreign ports by search word |
| `GET /referensi/tps-gudang/{kodeKantor}` | TPS / warehouses for a customs office |
| `GET /v1/Npwp16/perusahaan/cek-jenis-kegiatan` | Company activity type by NPWP-16 (no params documented) |

### The rest of `openapi` v2 (not for us)

- `/cnpibk/*`: consignment notes and PIBK for couriers and PT Pos.
- `/gate/*`: gate-in/out for bonded zones (TPB Mandiri).
- `/e-monitoring/*`: inventory and goods-movement reports for bonded zones.
- `/consumer-webhook/check-log`.

## Still unknown

1. The `update-token` request and response.
2. The full login response (`expires_in`? `refresh_token`?).
3. Whether `/status/{nomorAju}` returns a document **the EMKL** filed, given the "Host to Host only"
   note. This decides whether status sync works at all.
4. The NITKU for PT Mutu Gading (22 digits), needed for `/status?idPerusahaan=`.
5. The document JSON schema (PIA GitBook, behind a login).
6. How to get the API key: register for H2H in the Portal Pengguna Jasa and wait for the approval
   email (per the portal's policy text).

## Fetching it again

```bash
# list of APIs (id, name, base URL)
curl -s https://openapi.beacukai.go.id/portal/rest/v1/apis
# OpenAPI 3 export of one API
curl -s https://openapi.beacukai.go.id/portal/rest/v1/apis/<id>/export
```

IDs: openapi `3e2ab2ad-31bc-4bb3-be29-5086bd49d3af`, openapi-auth
`5b212cfd-e7d7-48d8-9fd6-0012863c9cb0`, openapi-manifes `60f76364-9668-42da-b801-0c95527b9069`,
openapi-tps `92505fb1-951c-4eff-ba36-2df4dd91cc42`, openapi-cukai
`f74ab8c3-258a-4195-971a-a5f408c57bf6`, openapi-xray-upload `54e39783-35a1-4b2e-8d30-5ca663b78a2f`.
