# Custom product pages, through the App Store Connect API — plan

Not started. Written 21 Dec 2026 so the next session can begin at step 1
instead of rediscovering all of this.

**The goal:** one script, `tools/upload_custom_page.py`, that turns a folder of
finished store media into a custom product page in App Store Connect, in
English and Hindi, as a **draft**. A human submits it for review, or the script
does it when explicitly asked to (`--submit`).

**Not the goal:** making the art. That is `tools/make_appstore_media.py` and the
`appstore-creative` skill. This script only uploads what they made.

---

## 0. What a custom product page is (and is not)

- Up to **70 per app** (raised from 35 in Oct 2025).
- It changes **screenshots, app previews and promotional text** only. The name,
  subtitle, description and icon are always the main page's.
- **Per language, not per country.** Every page carries every localization the
  app has (here `en-*` and `hi`). A country can only be targeted by where its
  `?ppid=` link is used, such as a country-targeted Apple Ads campaign.
- **Images and video only.** PNG/JPEG screenshots and `.mov`/`.mp4`/`.m4v`
  previews at Apple's exact sizes. **No HTML**: anything designed in HTML has to
  be rendered to PNG first.
- **iPhone and iPad.** The Mac store is not known to show custom product pages.
  Check before building a Mac set for one.
- Needs App Review, but **no new build**. Assigning keywords to a page alone
  does not need review.

---

## 1. Prerequisite: an API key (the user does this, once)

There is no key on this Mac as of 21 Dec 2026.

1. App Store Connect, then **Users and Access → Integrations → App Store Connect API**.
   Generate a **Team key** with the **App Manager** role.
2. Download `AuthKey_<KEYID>.p8`. **It can be downloaded only once.**
3. Store it **outside the repository**: `~/.appstoreconnect/AuthKey_<KEYID>.p8`, `chmod 600`.
4. Note the **Key ID** and the **Issuer ID** from the same page.

The script reads three environment variables and never takes them as
arguments, so they stay out of shell history and out of the repository:

```
ASC_KEY_ID=XXXXXXXXXX
ASC_ISSUER_ID=xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx
ASC_KEY_PATH=~/.appstoreconnect/AuthKey_XXXXXXXXXX.p8
```

Add `*.p8` to `.gitignore` anyway.

---

## 2. Auth: a JWT, signed ES256

- Header: `{"alg": "ES256", "kid": ASC_KEY_ID, "typ": "JWT"}`
- Payload: `{"iss": ASC_ISSUER_ID, "iat": now, "exp": now + 1200, "aud": "appstoreconnect-v1"}`
  Lifetime at most 20 minutes, so mint a new one per run (or per 15 minutes on a long upload).
- Sent as `Authorization: Bearer <token>` to `https://api.appstoreconnect.apple.com/v1/…`

Python: `.venv/bin/pip install pyjwt cryptography requests` (the repo's venv;
never `--break-system-packages`). None of the three is installed yet.

**First call, as a smoke test:** `GET /v1/apps?filter[bundleId]=com.varunpant.Gita`.
It gives the app's id, which every later call needs. A 401 here means the key,
the IDs or the clock is wrong.

---

## 3. The resource tree

Check every name below against the current API reference before writing
code. These are from memory of the API as of 2025, and Apple adds fields.

```
app
└── appCustomProductPages                  name (internal), visible
    └── appCustomProductPageVersions       state (draft / in review / approved)
        └── appCustomProductPageLocalizations   locale, promotionalText
            ├── appScreenshotSets          screenshotDisplayType
            │   └── appScreenshots         the files, in order
            └── appPreviewSets             previewType
                └── appPreviews            the videos
```

The screenshot sets and preview sets are the **same resource types the main
product page uses**. They hang off a custom page's localization instead of an
`appStoreVersionLocalization`. Uploading is identical, so code written for one
works for the other.

### Display types for our sets

| Our folder | Size | `screenshotDisplayType` / `previewType` (verify) |
| --- | --- | --- |
| `iphone-6.9/` or `release-*/iphone/` | 1290×2796 / 1206×2622 | `APP_IPHONE_67` / `IPHONE_67` |
| `iphone-6.5/` | 1284×2778 | `APP_IPHONE_65` / `IPHONE_65` |
| `release-*/ipad/` | 2064×2752 | `APP_IPAD_PRO_3GEN_129` / `IPAD_PRO_3GEN_129` |
| `release-*/duo/` | 2007×2853 | unknown: the iPhone Duo slot is new (iOS 27.1). Read its enum from the API reference |
| `release-*/mac/` | 1440×900 | `APP_DESKTOP` / `DESKTOP` (main page only, see §0) |

The 6.3" iPhone panels (1206×2622) are what `release-1.2/iphone/` holds. Check
which display type takes that size: the memory note about the 6.5" row
rejecting 6.9" files is a warning that the wrong row gives a misleading
"invalid image" error.

---

## 4. The calls, in order

1. **Find the app.** `GET /v1/apps?filter[bundleId]=com.varunpant.Gita` gives `appId`.
2. **Find or create the page.** `GET /v1/apps/{appId}/appCustomProductPages`. Match
   by `name` so a rerun updates the page rather than making a second one.
   Otherwise `POST /v1/appCustomProductPages` with the `app` relationship and the
   name. Creation can include the first version and its localizations inline.
   See the reference for the `included` shape.
3. **The editable version.** The page's latest version whose state is still
   editable. An approved version cannot be changed, so make a new version for
   changes.
4. **Localizations.** For each locale folder (`en`, `hi`), find or
   `POST /v1/appCustomProductPageLocalizations` (`locale`, `promotionalText`,
   relationship to the version). Map our folder names to App Store locale codes:
   `en` → the app's English locale (check whether it is `en-US` or `en-GB`), `hi` → `hi`.
5. **Screenshot sets.** For each device folder, find or `POST /v1/appScreenshotSets`
   with `screenshotDisplayType` and the `appCustomProductPageLocalization`
   relationship. **Delete the screenshots already in the set** before uploading,
   so a rerun replaces rather than appends. A set holds at most 10.
6. **Upload each screenshot** (the asset upload flow, the same for every asset type):
   1. **Reserve:** `POST /v1/appScreenshots` with `fileName`, `fileSize` and the set
      relationship. The response carries `uploadOperations`: one or more
      `{method, url, offset, length, requestHeaders}`.
   2. **Upload:** for each operation, send that byte range of the file to `url`
      with exactly those headers. No auth header: the URL is pre-signed.
   3. **Commit:** `PATCH /v1/appScreenshots/{id}` with `uploaded: true` and
      `sourceFileChecksum` = the file's **MD5**.
   4. **Poll** `GET /v1/appScreenshots/{id}` until `assetDeliveryState.state` is
      `COMPLETE`, or stop on `FAILED` and print its `errors`. That is where a
      wrong size shows up.
7. **Order.** `PATCH /v1/appScreenshotSets/{id}/relationships/appScreenshots`
   with the ids in filename order (`1-…`, `2-…`). Upload order is not
   guaranteed to stick.
8. **Previews.** The same flow with `appPreviewSets` / `appPreviews`.
   Optionally set `previewFrameTimeCode`, the poster frame. Previews take much
   longer to process than screenshots: poll for minutes, not seconds.
9. **Keywords** (optional): the newer feature that lets a page show for chosen
   searches. Find its endpoint in the current reference. Each keyword
   combination can belong to only one page. It does not need review.
10. **Submit** (only with `--submit`): `POST /v1/reviewSubmissions` (`platform: IOS`,
    the app relationship), then `POST /v1/reviewSubmissionItems` pointing at the
    `appCustomProductPageVersion`, then `PATCH /v1/reviewSubmissions/{id}` with
    `submitted: true`. **Outward-facing: confirm with the user before running it.**
11. **The link.** After approval the page has a URL, the app's App Store link
    with `?ppid=<page id>`. Print it.

---

## 5. The script's shape

```
.venv/bin/python tools/upload_custom_page.py \
    --name "Read it in Sanskrit" \
    --media app/design/appstore/custom/sanskrit \   # <locale>/<device>/*.png, video/*.mp4
    --promo-en "…" --promo-hi "…" \
    [--dry-run] [--submit]
```

- **`--dry-run` first, always.** Print every call it would make, and check
  every file's pixel size against its display type before touching the API,
  so a wrong-size file fails here rather than as an upload stuck in `FAILED`.
- **Idempotent.** Find the page by name, the localizations by locale and the
  sets by display type, then replace their contents. A second run must give the
  same page, not two.
- **Never silent** (repository rule). Print a line per call and a progress
  line per file. Poll with a visible countdown.
- **Errors.** The API returns `{"errors": [{"status", "code", "title", "detail"}]}`.
  Print `detail`, which is the useful one. Retry 429 and 5xx with backoff. Never
  retry a 409: it means the state is wrong (for example a version not editable).
- **Secrets.** Read the key from `ASC_KEY_PATH`. Never print the token, never
  write it to disk, never put the key or IDs in the repository.

---

## 6. Order of work, next session

1. User makes the API key (§1). Install the three packages in `.venv`.
2. Smoke test: auth plus `GET /v1/apps?filter[bundleId]=…`. Stop and fix until it returns the app.
3. Read the current API reference for the custom-page resources, the display
   type enums (above all the Duo's) and keywords. Correct §3 and §4 of this file.
4. Write the script with `--dry-run`, then run it against **one** locale and
   **one** device set to make a draft page. Check it in App Store Connect by eye.
5. Then both locales, all devices, previews.
6. Submit only when the user says so.

## 7. Which page first

Ideas from 21 Dec 2026, none chosen yet. Each is built from captures the
pipeline already makes:

- **"Read it in Sanskrit"**: Devanagari first, Hindi captions, for Hindi speakers.
- **"Learn word by word"**: word-by-word and transliteration panels, for students.
- **"One verse a day"**: daily verse, streak and Progress, for the habit-minded.

Their media would live in `app/design/appstore/custom/<page>/<locale>/<device>/`,
made by `make_appstore_media.py` like every other set.

## References

- [Custom Product Pages – Apple Developer](https://developer.apple.com/app-store/custom-product-pages/)
- [Configure multiple product page versions – App Store Connect Help](https://developer.apple.com/help/app-store-connect/create-custom-product-pages/configure-multiple-product-page-versions/)
- [70 custom product pages, keywords – Apple Developer News, Oct 2025](https://developer.apple.com/news/?id=gf6mgrs6)
- App Store Connect API reference: developer.apple.com/documentation/appstoreconnectapi
  (sections: App Custom Product Pages, App Screenshot Sets, App Screenshots,
  Uploading Assets to App Store Connect, Review Submissions)
