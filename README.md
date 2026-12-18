# PCBuilder — Smart PC Building Assistant

A Flutter mobile app that helps students, gamers, programmers and first-time builders
**choose PC components, check their compatibility, stay within a budget (₸ KZT) and
generate a full build automatically** with a transparent, rule-based algorithm.

> University final project (Flutter & Dart, Material 3, Provider, REST API, local storage).
> All prices are **demonstration values in KZT**, not verified market prices.

| Home | Catalog | Details | My Build | Budget optimizer |
|---|---|---|---|---|
| ![](docs/screenshots/home_light.jpg) | ![](docs/screenshots/catalog.jpg) | ![](docs/screenshots/compatibility_details.jpg) | ![](docs/screenshots/my_build.jpg) | ![](docs/screenshots/budget_optimizer.jpg) |

---

## Main features

| Feature | Where |
|---|---|
| **Smart Compatibility Checker** – socket, chipset (+ BIOS-update warning), DDR4/DDR5, RAM slots & max capacity, form factor, GPU length, cooler socket/height/radiator/cooling capacity, storage interface, PSU wattage and GPU power connectors. Green / yellow / red with explanation + suggested fix. Missing data → **warning, never "compatible"**. | `lib/services/compatibility_service.dart` |
| **Smart Budget Builder** – purpose + budget + brand preferences → best fully compatible build, or a clear explanation of why nothing fits (with the cheapest possible price). | `lib/services/smart_builder_service.dart` |
| **Registration** – the app opens on a register / log in page; the account is stored only on the device, the password only as a salted hash in secure storage. Log out in Settings. | `lib/screens/auth_screen.dart`, `lib/providers/auth_provider.dart` |
| **Game Builder** – pick games (Steam artwork), resolution, quality and budget; shows the **official** minimum/recommended requirements next to a build that meets PCBuilder's **estimated** targets. | `lib/services/game_builder_service.dart`, `lib/data/game_catalog.dart` |
| **Budget Optimizer** – Economy / Balanced / Performance plans with before/after prices, money saved and the reason for every replacement; apply in one tap. | `lib/services/budget_optimizer_service.dart` |
| **Compare builds** – aligned rows, better values highlighted, "show only differences". | `lib/screens/compare_builds_screen.dart` |
| **Screens** – Registration, 4 tabs (Home, Catalog, My Build, Saved) + Component details, Smart Builder, Game Builder, Budget optimizer, Compare, Favorites, Settings. | `lib/screens/` |
| **Service center** – send a saved build to a technician, follow the status, open the **Digital PC Passport** with test results and warranty. Works together with the PCService app. | `lib/screens/service_screen.dart`, `lib/providers/service_provider.dart`, `lib/services/service_center_api.dart` |
| **REST API** with loading / success / error+Retry states, timeout & HTTP error handling, Pull-to-Refresh. | `lib/services/api_service.dart`, `lib/providers/product_provider.dart` |
| **Offline mode** – last catalog is cached; when offline the cache is shown with an "Offline" banner. | `ProductProvider.init()` |
| **Persistence** – theme (loaded before `runApp`), favorites, current build, saved builds, budget, catalog cache. | `lib/services/storage_service.dart` |
| **Three languages** – English, Russian and Kazakh, also in compatibility messages and Smart Builder explanations. The app starts in the phone's language; *Settings → Language* changes it at once. | `lib/l10n/`, `lib/providers/language_provider.dart` |
| **Bonus**: secure PIN (flutter_secure_storage), deep links `narxoz://store/product/<id>`, 400 ms search debounce, custom icon & native splash. | see *Bonus features* |

## Technologies

Flutter 3.47 · Dart 3.13 (sound null safety) · Material 3 · `provider` (ChangeNotifier) ·
`go_router` · `http` · `shared_preferences` · `flutter_secure_storage` · `flutter_localizations` · `crypto` ·
`flutter_native_splash` · `flutter_launcher_icons`

## Architecture

```
lib/
├── main.dart                 # init binding, load theme BEFORE runApp, splash
├── app.dart                  # MultiProvider + MaterialApp.router, language
├── l10n/                     # tr() and the Russian and Kazakh texts
├── models/                   # Product, PcBuild, CompatibilityResult, UserPreferences, UserAccount
├── providers/                # ChangeNotifiers: auth, product, build, saved builds, favorites, theme, security
├── services/                 # api, storage, compatibility, smart builder, game builder, optimizer (pure Dart logic)
├── screens/                  # one file per screen (UI only)
├── widgets/                  # reusable UI: ui.dart kit, product card/row, component slot, status, loading/error states
├── routes/app_router.dart    # GoRouter: bottom-nav shell + deep links
├── themes/app_theme.dart     # design system: palette, AppTokens (ThemeExtension), spacing, radii, type
├── data/game_catalog.dart    # official game requirements (Steam store pages)
└── utils/                    # constants (colors, API URL, keys), formatters (₸, W, specs)
api/products.json             # the catalog served by the REST endpoint (64 components)
supabase/seed.sql             # optional: same catalog as a Supabase table
tool/build_catalog.py         # generates api/products.json + supabase/seed.sql
tool/make_icons.ps1           # draws the microchip icon & splash logo
test/                         # unit + widget tests
```

**Data flow:** `Screen → context.read<Provider>().action()` → provider calls a *service* →
updates state → `notifyListeners()` → every `context.watch<Provider>()` rebuilds.
Business logic (compatibility, scoring) lives in services and has **no Flutter UI code**, so it is unit-tested directly.

### Design system

* **Palette:** neutral surfaces with one accent (light `#315CF5`, dark `#6485FF`). Green / amber /
  red are used **only** for real statuses (compatibility, budget). No gradients, glows or glass.
* **Tokens:** `Insets` (4-point scale, 16 px screen padding), `Radii` (8 / 10 / 12 / 20),
  `Motion` (150–250 ms), `AppTokens` theme extension (border, secondary surface/text, status colors).
* **Type:** platform sans-serif (Roboto / SF) — screen title 26, section 17–20, product 15,
  body 14–16, supporting 12–13; prices and specs use **tabular figures**.
* **Components** (`lib/widgets/`): `Panel`, `SectionHeader`, `KeyValueRow`, `StatusLabel`, `Metric`,
  `ThinBar`, `StickyActionBar`, `LoadingWidget`, `ProductCard` / `ProductListTile`, `ComponentCard`.
* **Navigation:** bottom bar with Home · Catalog · My Build · Saved (rail on tablets);
  Favorites and Settings are secondary screens from the top bars.

### State management (Provider)

| Provider | Holds | Persisted |
|---|---|---|
| `ProductProvider` | catalog, `LoadState` (loading/success/error), offline flag | catalog cache |
| `BuildProvider` | current build, compatibility results, power estimate, budget | ✔ |
| `SavedBuildsProvider` | saved configurations (save/rename/duplicate/delete/undo) | ✔ |
| `FavoritesProvider` | bookmarked products | ✔ |
| `ThemeProvider` | dark / light | ✔ (read before `runApp`) |
| `AuthProvider` | account, logged in / out | secure storage (session flag in prefs) |
| `SecurityProvider` | optional PIN lock for Saved Builds | secure storage |

Real-time sync examples: tapping *Add to Build* on any card updates the **My Build badge** in the
navigation bar, the current build on Home and the totals immediately; toggling a heart updates
the **Favorites badge** on Home; the theme switch rebuilds the whole app.
`context.watch` is used inside `build()`, `context.read` inside callbacks.

## REST API

The app downloads the catalog from a cloud-hosted JSON endpoint.

* **Default:** `api/products.json` of this public GitHub repo via
  `https://raw.githubusercontent.com/nurba-git/pcbuilder/main/api/products.json`
  (set `ApiConfig.githubUser` in `lib/utils/constants.dart`).
* **Override without code changes:**
  `flutter run --dart-define=API_URL=https://your-host/products.json`
* **Supabase (optional):** run `supabase/seed.sql` in the SQL editor, then
  `flutter run --dart-define=API_URL=https://<project>.supabase.co/rest/v1/products?select=* --dart-define=SUPABASE_ANON_KEY=<anon key>`.
  The anon key is public (protected by row-level security); never put a `service_role` key in the app.

**`GET <API_URL>` → `200 OK`, JSON array:**

```json
{
  "id": "cpu_001",
  "name": "AMD Ryzen 5 7600",
  "category": "CPU",
  "brand": "AMD",
  "price": 95000,
  "isDemoPrice": true,
  "imageUrl": "images/photos/cpu_001.jpg",
  "images": ["images/cpu_001_specs.png"],
  "description": "6-core Zen 4 desktop processor ...",
  "specifications": {
    "socket": "AM5", "cores": 6, "threads": 12, "tdp": 65, "maxPower": 88,
    "memoryType": ["DDR5"], "integratedGraphics": true, "includesCooler": true,
    "supportedChipsets": ["A620", "B650", "..."], "biosUpdateChipsets": [], "tier": 6
  }
}
```

Categories: `CPU, GPU, Motherboard, RAM, Storage, PSU, Case, Cooler`.
Key specs per category: see `tool/build_catalog.py`. `tier` (1–10) is an editorial relative
performance tier used **only for ranking**; it is not a benchmark.

Parsing is type-safe (`Product.fromJson` with `(json['price'] as num).toDouble()`); a broken
record is skipped instead of crashing the catalog. Errors: timeout (10 s), no connection,
HTTP ≠ 200, invalid JSON, empty list → friendly message + **Retry**.

## Service center (PCService)

PCService is a separate app for technicians. Both apps use the same Supabase project and the same product ids.

| Request followed by the customer | PC Passport |
|---|---|
| ![](docs/screenshots/service_request.jpg) | ![](docs/screenshots/pc_passport.jpg) |

1. **Saved → build → Request assembly** sends the product ids (`POST /rest/v1/rpc/create_service_request`).
2. The technician accepts the order, builds and tests the computer in PCService.
3. **Settings → Service center** shows the status. It is updated every 20 seconds while the screen is open.
4. A finished computer has a passport. Its link is `narxoz://service/passport/<code>`.
5. **Pickup or Delivery** is chosen when sending. For delivery the customer enters an address, a phone and a
   convenient time. The status then shows *On the way to you*, and after the handover *Delivered* with the
   courier's photo (`GET /storage/v1/object/authenticated/evidence/<path>`, readable only by this customer).

The service center has its own online account, because the PCBuilder account exists only on the phone.
The feature is hidden until the project address is given:

```bash
cp config/service.example.json config/service.local.json   # fill in the project URL and the anon key
flutter run --dart-define-from-file=config/service.local.json
```

`config/service_dev.json` connects to the local development backend of PCService
(`adb reverse tcp:54321 tcp:54321` for a phone). Never put a `service_role` key in these files.

## Compatibility algorithm

`CompatibilityService.check(build)` runs each rule on the selected pair of parts and returns a
list of `CompatibilityResult(code, status, title, description, solution)`.

| Rule | Red (incompatible) | Yellow (warning) |
|---|---|---|
| CPU ↔ board socket | sockets differ (AM5 CPU on AM4 board) | socket unknown |
| Chipset | chipset not in CPU's supported list | BIOS update may be needed / list unknown |
| Board ↔ RAM | DDR4 vs DDR5; more modules than slots; capacity > board max | data missing |
| Board ↔ case | form factor not supported | data missing |
| GPU ↔ case | GPU longer than clearance | < 10 mm spare, or clearance unknown |
| Cooler | socket not supported; too tall; radiator too large | rated below CPU max power |
| No cooler | CPU sold without cooler | — |
| No GPU | CPU without integrated graphics | — |
| Storage | no M.2 slot / SATA port for the drive | data missing |
| PSU capacity | wattage < estimated draw | wattage < recommended |
| PSU connectors | too few 8-pin cables | 16-pin GPU needs an adapter |
| Incomplete build | — | any essential part missing |

**Power estimate** = CPU max power (or TDP) + GPU board power + 50 W (board, fans, USB)
+ 5 W per RAM module + 8 W storage. **Recommended PSU** = estimate × **1.35** (35 % safety
margin for transient spikes and efficient load), rounded up to 50 W, or the GPU maker's
recommendation if higher. All power numbers are labelled as estimates in the UI.

## Smart Builder algorithm

1. Filter the catalog by brand preferences (Intel/AMD → CPU, NVIDIA → GPU) and keep only parts
   with complete specifications.
2. Enumerate CPU × motherboard × RAM × storage × GPU (or "no GPU" if the CPU has graphics and the
   purpose allows it), skipping pairs that are already incompatible and RAM below the purpose minimum.
3. Complete each combination with the cheapest compatible cooler (boxed cooler kept for light use),
   the cheapest case that fits board/GPU/cooler, and the cheapest PSU ≥ recommended wattage with the right cables.
4. Reject builds over budget or with any red result.
5. Score and pick the best (ties → cheaper):

```
score = Σ weight[part] × min(partScore, cap[part])
        − pricePenalty × (total / budget)
        − 0.3 × (|cpuTier − gpuTier| − 3)   if the gap > 3   (balance rule)
        − 0.3 × warnings
```

| Purpose | CPU | GPU | RAM | Storage | Price penalty | Notes |
|---|---|---|---|---|---|---|
| Gaming | 25 % | **55 %** | 10 % | 10 % | 0.5 | dedicated GPU required |
| Programming | **45 %** | 5 % | **30 %** | 20 % | 0.5 | GPU capped at tier 3 |
| Study | 40 % | 0 % | 30 % | 30 % | **4.0** | "good enough" caps → affordable |
| Workstation | 35 % | 25 % | 25 % | 15 % | 0.5 | dedicated GPU |
| Video editing | 35 % | 30 % | 20 % | 15 % | 0.5 | dedicated GPU |
| Balanced | 30 % | 30 % | 20 % | 20 % | 1.0 | |

**Efficiency** priority subtracts 0.25 points per 100 W of estimated peak draw.

Part scores (0–10): CPU/GPU = tier; RAM: 8 GB→3, 16→6, 32→9, 64→10; storage: 500 GB→4,
1 TB→6, 2 TB→8, +1 NVMe, −3 HDD. The run takes ~0.1 s and executes in a background isolate (`compute`).
If nothing fits, the user sees the price of the cheapest compatible configuration instead of an invalid build.

## Bonus features

* **Secure storage (+3):** Settings → *PIN for saved builds*. The 4-digit PIN is stored only in
  `flutter_secure_storage` (Android Keystore / iOS Keychain) and locks Saved Builds for the session.
* **Deep linking (+3):** `narxoz://store/product/cpu_001` opens the component details.
  Unknown IDs show "Component not found" (no crash). Configured in `AndroidManifest.xml`
  (intent-filter) and `ios/Runner/Info.plist` (`CFBundleURLTypes`).
  Test on Android: `adb shell am start -a android.intent.action.VIEW -d "narxoz://store/product/cpu_001"`
  Test on iOS simulator: `xcrun simctl openurl booted "narxoz://store/product/cpu_001"`
* **Search debounce (+2):** 400 ms `Timer` in `CatalogScreen`, cancelled in `dispose()`.
* **Icon & splash (+2):** microchip icon (`assets/icon/`, drawn by `tool/make_icons.ps1`),
  `dart run flutter_launcher_icons`, `dart run flutter_native_splash:create`.

## Run in Android Studio

1. **File → Open** → select the project folder. If a banner says the Flutter SDK is not
   configured, point it to your Flutter folder (e.g. `C:\devflutter\flutter_windows_3.47.2-stable\flutter`).
2. Start the local catalog server in the Android Studio **Terminal** and keep it open:
   `powershell -ExecutionPolicy Bypass -File tool/catalog_server.ps1`
3. Pick a device in the toolbar and the matching run configuration (both are in `.run/`):
   * **PCBuilder (emulator)** — any emulator from Device Manager (uses `http://10.0.2.2:8099`).
   * **PCBuilder (phone USB)** — a phone with USB debugging (the script sets up `adb reverse`).
4. Press **Run ▶** (or Debug). Hot reload: `Ctrl+S`.

The local server is optional: the default configuration (`main.dart`) loads the catalog from
GitHub, so `flutter run` works without it.

## Installation

```bash
git clone https://github.com/nurba-git/pcbuilder.git
cd pcbuilder
flutter pub get
flutter run                      # Android emulator / device or iOS simulator
flutter analyze                  # → No issues found
flutter test                     # → 96 tests pass
```

Regenerate data/assets (optional): `python tool/build_catalog.py`,
`dart run flutter_launcher_icons`, `dart run flutter_native_splash:create`.

> Windows note: if the project lives in a very long folder path, `flutter test` can fail with
> "Could not write file" (260-char limit). Clone into a short path such as `C:\dev\pcbuilder`.

## Testing

| Scenario | Covered by |
|---|---|
| Cold start, all tabs at 320×568 (text ×1.3), 390×844 and 820×1180; every secondary screen in dark and light theme, in Russian and in Kazakh; switching the language; no overflow | `test/app_smoke_test.dart` |
| Translations: both languages present, the same `{0}` places, messages with numbers | `test/l10n_test.dart` |
| Budget optimizer, game builder targets, efficiency priority | `test/redesign_services_test.dart` |
| Successful / failed API response, retry, offline cache | `test/api_and_storage_test.dart` |
| CPU–board, DDR4/DDR5, PSU capacity, missing specs, cooler, GPU length | `test/compatibility_service_test.dart` |
| Smart Builder within budget for every purpose, brand filters, budget too small | `test/smart_builder_service_test.dart` |
| Kill & restart: build, favorites, saved builds, theme preserved | `test/api_and_storage_test.dart` |
| Registration, log in / out, wrong password, deep link after registration | `test/auth_test.dart` |
| Save / rename, budget and PIN dialogs close without errors | `test/dialogs_test.dart` |
| Service center: sending a build, retry without a duplicate, status, passport, sign out | `test/service_center_test.dart` |
| Deep link, empty search | manual (see `docs/DEFENSE.md` demo script) |

## Known limitations

* Prices and tiers are demonstration data; real prices change daily. No shop integration.
* All 64 products have a photo of the exact model, stored in `api/images/photos/` and served with the catalog. 58 come from kaspi.kz listings, 6 from ASUS, Corsair, LDLC and KitGuru; the source URL is in the `imageCredit` field. Photos belong to their owners and are used only to identify the part. The second carousel page is a generated spec card.
* Compatibility uses the specifications in the catalog; it can't detect BIOS versions,
  RAM QVL lists or exotic case layouts — it warns instead.
* PCBuilder accounts are local to the device (only the service center uses an online account): there is no account server, no sync between phones and no password recovery.
* The service center was tested with PCService on a local development backend, not yet on a real Supabase project or a phone. There are no push notifications.
* Power numbers are estimates, not measurements.
* Game requirements are summarised from each game's Steam store page; the tier mapping of
  old GPUs/CPUs to the catalog is PCBuilder's estimate. Game artwork is loaded from Steam's CDN.
* The Inter typeface is not bundled (no extra download); the platform's sans-serif is used.
* One storage drive per build.
* Only the interface is translated: product names and game titles stay as in the catalog. The Russian and Kazakh
  texts have not yet been checked by a native speaker.

## Developer

**Nurbakyt Sagidulla** — Narxoz University, Mobile Development final project, 2026.
