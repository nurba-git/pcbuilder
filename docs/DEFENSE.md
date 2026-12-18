# PCBuilder — Project Defense Guide

## 1. Three-minute pitch (≈ 400 words)

> **(0:00 – Problem)** Hello, my project is **PCBuilder — a Smart PC Building Assistant**.
> Building a PC is hard for beginners: a processor may not fit the motherboard, DDR4 memory
> doesn't work in a DDR5 board, the power supply can be too weak, and it is easy to go over
> budget. Students, gamers and programmers waste money on parts that don't work together.
>
> **(0:30 – Solution & audience)** PCBuilder lets you browse components with prices in tenge,
> add them to a build, and instantly see whether they are compatible — green, yellow or red,
> always with an explanation and a suggested fix.
>
> **(0:50 – Unique features)** Three smart features make it different.
> First, the **Compatibility Checker** tests sockets, chipsets, memory type and slots,
> case size, GPU length, cooler fit and PSU power and cables. If a specification is missing it
> shows a warning — it never pretends a part is compatible.
> Second, the **Smart Builder**: I enter a budget, for example 500 000 tenge, and a purpose
> like gaming. A rule-based algorithm checks thousands of compatible combinations and picks the
> best one using transparent weights — for gaming the GPU counts 55 %. If nothing fits, it tells
> me the minimum price instead of giving a broken build.
> Third, the **Budget Optimizer** finds cheaper compatible parts when a build is over budget.
>
> **(1:40 – Technology)** Technically, the app uses **Flutter with Material 3**.
> The catalog comes from a **REST API** — a JSON endpoint in the cloud — with loading,
> success and error-with-retry states and pull-to-refresh.
> **Provider with ChangeNotifier** manages global state: when I add a part in the catalog,
> the badge on *My Build*, the total price and the compatibility update immediately.
> **shared_preferences** saves my build, favorites, saved builds, theme and a copy of the
> catalog, so the app works offline and survives a restart.
> The code is split into models, providers, services, screens and widgets; business logic
> lives in services and is covered by 96 automated tests.
>
> **(2:30 – Bonus)** I also implemented a PIN stored in secure storage, deep links like
> `narxoz://store/product/cpu_001`, search debounce, and a custom icon and splash screen.
>
> **(2:50)** Let me show you the app.

## 2. Live demo script (2–3 min)

0. First launch: **registration page** → name, email, password → *Create account*. Register before the demo to save time.
1. **Cold start** → splash → Home. Point at the current build, quick actions and categories.
2. **Pull-to-Refresh** on Home (REST API reload).
3. Catalog → type `AM5` (debounce) → open **Ryzen 5 7600** (Hero animation, swipe carousel).
4. *Add to Build*. Go back, filter **Motherboard**, the **ASUS PRIME B550M-A (AM4)** card already shows
   *CPU socket mismatch*. Add it → My Build badge = 2.
5. My Build → tap the red line under the motherboard: *"An AM5 processor cannot be installed in an AM4 motherboard"* + solution.
   Replace motherboard with **MSI B650** → turns yellow/green immediately.
6. Smart Builder → Gaming → 500 000 ₸ → leave *Any* → *Generate build* → show "Why these parts" → *Save*.
7. Saved tab → ⋮ → *Duplicate* → **Compare**.
8. Home → gear icon → theme **Light / Dark**. Add a favorite (heart on any card).
9. **Kill the app** (swipe away) → reopen → theme, build, favorites and saved builds are still there.
10. Turn on **airplane mode** → Pull-to-Refresh → *Offline · cached catalog* line.
11. Deep link from terminal: `adb shell am start -a android.intent.action.VIEW -d "narxoz://store/product/gpu_004"`.

## 3. Likely questions — short answers (with the file to point at)

**Why Provider and not setState?**
setState only rebuilds one widget. The build, favorites and theme are needed on many screens,
so I keep them in `ChangeNotifier` classes registered in `MultiProvider` (`lib/app.dart`).
When data changes I call `notifyListeners()` and every screen that watches it rebuilds.

**Difference between `context.watch` and `context.read`?**
`watch` subscribes — use it in `build()` so the widget rebuilds on changes
(`MyBuildScreen`: `context.watch<BuildProvider>()`). `read` only gets the object once — use it in
button callbacks (`ProductCard`: `context.read<FavoritesProvider>().toggle(product)`). Using
`watch` in a callback would throw; using `read` in `build` would not update the UI.

**Show the three network states.**
`ProductProvider` has `LoadState { initial, loading, success, error }`.
`CatalogScreen._buildBody` switches on it: spinner → grid → `AppErrorWidget` with Retry calling
`loadProducts()`.

**How do you parse JSON safely?**
`Product.fromJson` (`lib/models/product.dart`) checks required fields and uses
`(json['price'] as num).toDouble()` because the API can send `95000` (int) or `95000.0`.
Invalid records throw `FormatException` and `ApiService.parseProducts` skips them.

**What happens without internet?**
`ProductProvider.init()` first shows the cached catalog from shared_preferences, then calls
the API. If the request fails and a cache exists, it keeps the cached list and shows the offline
banner; if there's no cache, it shows the error state with Retry.

**How is the theme loaded before the first frame?**
`main.dart`: `WidgetsFlutterBinding.ensureInitialized()`, then `StorageService.create()` and
`loadThemeMode()` **before** `runApp`, and the value is passed to `ThemeProvider`.

**How does the compatibility check work?** (`compatibility_service.dart`)
Each rule compares two parts' specs and returns a `CompatibilityResult` with status, title,
description and solution. Example `checkSocket`: if the CPU socket ≠ board socket → red. If a
value is missing → `_unknown()` → yellow. The overall status is the worst result.

**How do you calculate the PSU?**
CPU max power + GPU power + 50 W + RAM + storage = estimate. Recommended = estimate × 1.35,
rounded up to 50 W, or the GPU manufacturer's recommendation if higher. PSU below the estimate
→ red, below the recommendation → yellow.

**How does the Smart Builder choose?** (`smart_builder_service.dart`)
It tries every compatible CPU/board/RAM/storage/GPU combination, completes it with the cheapest
compatible cooler, case and PSU, drops builds over budget or with red results, and scores the
rest with purpose weights (gaming: GPU 55 %). Highest score wins. No AI API and no machine learning.

**Is the "tier" a benchmark?**
No. It's a relative 1–10 ranking used only to compare parts in the algorithm. The app never shows
FPS or bottleneck percentages because I don't have reliable data for that.

**How do you avoid overflow on small screens?**
`SliverGridDelegateWithMaxCrossAxisExtent` (column count adapts), fixed card height with
`maxLines` + ellipsis, `Expanded`/`Flexible`, `FittedBox(scaleDown)` for prices, and a
`LayoutBuilder` that switches to a NavigationRail / two-column My Build on tablets.
A widget test pumps the app at 320×568 (with 130% text), 390×844 and 820×1180 and fails on any overflow.

**What is in secure storage and why?**
The account (name, email, salt, password hash) and the optional 4-digit PIN. They are encrypted by Android Keystore /
iOS Keychain. Regular data stays in shared_preferences because it is not sensitive. No server
keys are stored in the app.

**How does registration work?** (`auth_provider.dart`, `user_account.dart`)
The form checks name, email and password (6+ characters). `UserAccount.create` makes a random salt and a
SHA-256 hash, so the password itself is never saved. GoRouter's `redirect` sends a user who is not logged in
to `/auth`, and `refreshListenable: auth` runs it again after `notifyListeners()`. The account is local: there
is no account server, because the REST API only serves the catalog.

**How does the deep link work?**
Android intent-filter with `scheme="narxoz" host="store"`; iOS `CFBundleURLTypes`. Flutter passes
the path `/product/cpu_001` to GoRouter, which opens `ProductDetailsScreen(productId)`. A redirect
also accepts `/store/product/…`. Unknown IDs show "Component not found".

**What is debounce?**
In `CatalogScreen._onSearchChanged` every keystroke cancels the previous `Timer` and starts a new
400 ms one; filtering runs only when the user stops typing. The timer and controller are disposed
in `dispose()`.

**Hero animation tags must be unique — how?**
Each list passes a prefix (`home-`, `catalog-`, `fav-`) and the tag goes to the details route
via `extra`, so the same product on two screens never shares a tag.

**How do the three languages work?** (`lib/l10n/tr.dart`, `translations.dart`)
English texts stay in the code. `TrText('Catalog')` looks the text up in one table that gives it in Russian and
Kazakh; `tr('Choose a PSU of at least {0} W.', [750])` also puts the numbers in. A text without a translation stays
English, never empty. The phone's language is used until the user picks one in *Settings → Language*. Compatibility
messages are made again when the language changes, so they switch at once too.

## 4. Code map for the Q&A

| Topic | File : symbol |
|---|---|
| App start / theme before runApp | `lib/main.dart` : `main` |
| Providers registration | `lib/app.dart` : `MultiProvider` |
| Routes, bottom nav, deep links | `lib/routes/app_router.dart` : `createRouter` |
| HTTP + errors | `lib/services/api_service.dart` : `fetchProducts` |
| Cache + offline | `lib/providers/product_provider.dart` : `init`, `loadProducts` |
| Persistence | `lib/services/storage_service.dart` |
| Compatibility rules | `lib/services/compatibility_service.dart` : `check` |
| Builder scoring | `lib/services/smart_builder_service.dart` : `scoreBuild`, `_search` |
| Real-time badge | `lib/widgets/main_shell.dart` : `context.watch` |
| Debounce | `lib/screens/catalog_screen.dart` : `_onSearchChanged` |
| Hero + PageView | `lib/screens/product_details_screen.dart` : `_Gallery` |
| Registration / log in | `lib/providers/auth_provider.dart`, `lib/routes/app_router.dart` : `redirect` |
| PIN | `lib/providers/security_provider.dart` |

## 5. Redesign and new features — likely questions

**Why does the app look so "plain"?**
It follows a product design system, not a template: neutral surfaces, one accent colour, and
green / amber / red only for real compatibility or budget states. All colours, spacing (4-point
scale), radii and type sizes live in `lib/themes/app_theme.dart` (`AppTokens` is a
`ThemeExtension`), so no screen hard-codes styles.

**How do warnings appear next to the right part?**
`CompatibilityService.slotFor(code)` maps each rule to a build slot (e.g. a socket mismatch goes
to the motherboard). `MyBuildScreen` groups problems by slot and passes them to `ComponentCard`.

**How does the Game Builder work without inventing FPS?** (`game_builder_service.dart`)
Each game stores its official minimum/recommended requirements (Steam store page). The
recommended GPU/CPU are mapped to the app's tier scale (an estimate, labelled as such), then the
GPU target grows with resolution (+1 / +3 / +5) and quality (+0 / +1 / +2). The Smart Builder
then searches with those minimum tiers. The screen shows the official text next to the build.

**How does the Budget Optimizer choose replacements?** (`budget_optimizer_service.dart`)
Greedy: repeatedly swap one part for a cheaper compatible one with the best
"money saved ÷ performance lost" ratio until the build fits; then a refine pass upgrades parts
back while the target still allows. Performance mode protects the CPU and GPU; Economy aims 15%
below the budget. Every swap must keep zero incompatible pairs.

## 6. Service center (with the PCService app)

**Show it:** Saved → open a build → *Request assembly* → *Send request*. Accept it in PCService; the status
changes here by itself. The full script is in `docs/DEFENSE.md` of PCService.

**How do the two apps communicate?**
Both use one Supabase database through REST. PCBuilder sends only product ids; the server reads names and prices
from the shared `products` table, so a customer cannot change a price.

**Why is there a second login?**
The PCBuilder account is local and has no server. An order belongs to a real online customer, so the service
center needs its own account. Its tokens are in secure storage; the password is not saved.

**What if the request is sent twice?**
The phone creates the order id. The server returns the existing order when it sees the same id again.

**Can a customer see other people's orders?**
No. Row Level Security in the database returns only the customer's own rows.

**What if the address of the server is not configured?**
The feature is hidden and the rest of PCBuilder works as before.

| Topic | File |
|---|---|
| Requests to the server | `lib/services/service_center_api.dart` |
| State | `lib/providers/service_provider.dart` |
| Screens | `lib/screens/service_screen.dart` |
