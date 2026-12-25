# KeepItSimple mobile: plan

A Flutter app for iPhone, in `mobile/`, that shows Dashboard, Analytics and Pockets from the existing API. It looks like the web app and keeps working with the last loaded data when the home server is out of reach.

**Status:** approved on 25 December 2026.

## Decisions

| Topic | Decision |
|---|---|
| Platform | iOS only. No `android/` folder for now. |
| Backend | No API or database change in this stack. |
| Features | View only: no create, edit or delete. A login screen is needed because every endpoint requires a signed-in user. |
| Server address | Not decided yet, so it is typed on the login screen and saved. HTTP and HTTPS both work. |
| Server unreachable | Each page shows its last loaded data with "Offline · Updated 3 Dec, 18:20". |
| Delivery | Four stacked draft PRs after this one. |

## Reaching the server

The app has one server address, for example `http://192.168.1.10:3000`.

- **Use the web app's address, not the API's.** Next.js already forwards `/api/*` to the API ([next.config.ts](../frontend/next.config.ts)). The API's local profile listens on `localhost` only, so a phone cannot reach port 5264 without a configuration change.
- **iOS asks for local network access** the first time. The app needs a `NSLocalNetworkUsageDescription` text. If access is denied, the server looks unreachable, so the error message mentions this setting.
- **The app warns about HTTP.** The login screen shows an alert as soon as the typed address is not HTTPS.
- **HTTP is not encrypted.** On plain home Wi-Fi, the password and tokens can be read by other devices on that network. A VPN encrypts the part it covers. HTTPS with a valid certificate is the better final setup. Self-signed certificates are not supported.

"Offline" means that the server did not answer. The phone can have internet and still not reach home, so the app decides from the request itself, not from the phone's network status. A `5xx` counts as offline too: when the API is down, the web app still answers, but with an error.

## Login and session

The API returns its tokens as cookies with a `204`. The app reads them from the response, which needs no backend change.

1. `POST /api/auth/login` returns `kis_access` (60 minutes) and `kis_refresh` (5 days).
2. The app stores both in the iOS Keychain, on this device only, readable after the first unlock so that a later background sync can use them.
3. `GET /api/auth/me` gives the user ID and username, for the header and to separate saved data by user.
4. Requests send `Authorization: Bearer <access>`. Refresh and logout send the `kis_refresh` cookie.
5. On a `401`, the app calls `POST /api/auth/refresh` once, saves the new tokens, then retries the request once.

Rules that prevent accidental logouts:

- **One refresh at a time.** The API treats a reused refresh token as stolen and ends the session.
- **A lost refresh answer is retried immediately.** The API accepts the old token for 10 seconds after a rotation. The refresh times out after 4 seconds, so one retry fits. If that also fails, the next refresh may end the session and the user logs in again.
- **No answer or a `5xx` is not a logout.** Tokens are removed only when the server answers `401` to a refresh, or on logout.

After 5 days without reaching the server, the session expires. Saved data stays visible while the server is unreachable. Once it answers, the app asks for a login.

| Login answer | What the app shows |
|---|---|
| `401` | Wrong username or password |
| `403` with `email_not_confirmed` | Confirm your email, then log in |
| Any other `403` | Password expired, change it in the web app |
| `423` with `retryAfterSeconds` | Account locked, with the remaining time |
| No answer or `5xx` | Server unreachable, with the address used |

Registration and password reset stay in the web app. Logout asks the API to end the session, then removes tokens and saved data even if the server does not answer.

## Look and feel

The reference is the **web app at phone width**. What the web app hides at that width, the mobile app hides too.

- **Colours:** the tokens in [globals.css](../frontend/app/globals.css), light and dark, following the iPhone setting.
- **Category and chart colours:** [colors.ts](../frontend/lib/helpers/colors.ts) and the values inside each web chart.
- **Font:** Geist, bundled in the app so it also works offline.
- **Icons:** Lucide, the same set as the web app.
- **Cards:** 14 px radius, 16 px padding, a thin border at 10% of the text colour, no shadow.
- **Navigation:** the web header (page title, user menu) and bottom bar, with Dashboard, Analytics and Pockets. The user menu only has the username and Log out.
- **Text and numbers:** English, `en-US`, with the same formatting as each web card.
- **Offline notice:** neutral colours, never red.

## Pages

| Page | API calls | Content |
|---|---|---|
| Dashboard | `GET /api/pocket`, `GET /api/analytics/overview` | Total balance with balances by pocket, monthly expenses donut, expenses trend |
| Pockets | `GET /api/pocket` | One card per pocket with name, balance and currency |
| Analytics: Income | `GET /api/analytics/income?month=` | Stat cards, cash flow, 12-month trend, income by category, active and passive, by pocket, top income |
| Analytics: Expense | `GET /api/analytics/expense?month=` | Stat cards, spending pace, income coverage, categories, fixed and variable, monthly comparison, density, by pocket, top expenses |
| Analytics: Saving | `GET /api/analytics/saving?month=` | Stat cards, cash flow, leftover chart and breakdown, savings rate, savings by category, top savings |

Every page has loading, empty and error states, and pull to refresh. Analytics has the same view and month selectors as the web app: months of the current year, up to today. Empty states say to use the web app, because pockets cannot be created here.

Some values are calculated in the web frontend, not in the API. Examples are the spending pace lines, the fixed and variable split, and the density colours. Those calculations are ported to Dart with tests that use the same inputs and expected results.

## Code structure

```text
mobile/
  lib/
    main.dart        app start, theme, login or home
    api/             HTTP client, session, saved responses
    models/          one file per API model, with its fetch function
    pages/           login, dashboard, analytics, pockets
    widgets/         card, header, bottom bar, empty state, charts
    theme.dart       colours, text styles, sizes
  assets/fonts/      Geist
  test/
  ios/
```

| Need | Choice |
|---|---|
| HTTP | `HttpClient` from Dart, which already parses cookies |
| State | Flutter's own `ChangeNotifier` and `FutureBuilder` |
| Tokens | `flutter_secure_storage` |
| Charts | `fl_chart` |
| Icons | `lucide_icons_flutter` |
| Saved data | `sqflite` (SQLite), added in PR 4 |

No state management, routing or code generation package: three tabs and a few read calls do not need them.

## Pull requests

Each PR targets the branch of the one before it.

### PR 0: this plan

Branch `feature/mobile-plan`, base `main`.

### PR 1: app base and login

Branch `feature/mobile-base`.

1. Create the iOS project: `flutter create --platforms=ios --org com.notthadev --project-name keepitsimple mobile`. Set the name, icon and local network text.
2. Add the theme, Geist, category colours, donut, card, header and bottom bar. PR 2 and PR 3 both need them and are built in parallel. The three tabs show an empty state.
3. Add the HTTP client and session rules above.
4. Add the login screen with the server address and the HTTP warning, and logout. The user agent contains `iPhone`, so the Sessions page lists the device as iOS.
5. Add `.github/workflows/mobile.yml` (`flutter analyze`, `flutter test`), the `pub` entry in Dependabot and a README section.

**Done when:** login, app restart and logout work in the simulator against the local server. Tests cover each login answer, parallel `401`s causing one refresh, a lost refresh answer, and an unreachable server keeping the tokens.

### PR 2: Pockets and Dashboard

Branch `feature/mobile-dashboard`.

1. Add the pocket and overview models, tested with real API responses.
2. Build Pockets, then the three Dashboard cards.

**Done when:** both pages show the same numbers as the web app for the same user, in light and dark mode.

### PR 3: Analytics

Branch `feature/mobile-analytics`.

1. Add the view and month selectors, and the shared stat, list and table cards.
2. Build Income, Expense and Saving, one commit each.
3. Port the frontend calculations with their tests.

**Done when:** the three views match the web app for the current month and one past month.

### PR 4: offline data

Branch `feature/mobile-offline`.

1. Save the last good response of each call in SQLite, with its time. Entries are separated by server, user, view, year and month. The API only takes a month of the current year, so without the year, January 2027 would show January 2026.
2. Show saved data first, then refresh it. If the server does not answer or returns a `5xx`, keep the data and show the offline notice.
3. Try again when the app returns to the foreground and on pull to refresh.
4. Delete saved data on logout, on a server address change, and when a different user logs in.

A month that was never opened has no saved data and says so.

**Done when:** with the server stopped, the app restarts and shows the last data with its date. When the server starts again, the notice goes away after a refresh.

### Checks for every PR

- `flutter analyze`, `flutter test` and `flutter build ios --simulator` pass.
- The feature is tested in the simulator against the local server. Test users are deleted afterwards.
- PRs with UI changes include light and dark screenshots next to the web app at phone width.
- PR 1 and PR 4 are also tested on the real iPhone, on Wi-Fi and VPN. The simulator cannot prove local network access.

## Later: adding transactions offline

This is **not part of this stack**. It is described here so that the current work does not block it.

**Flow**

1. Saving a transaction always writes it to a SQLite table on the phone first (the outbox), online or not.
2. The app shows it as "Pending" and tries to send it.
3. Pending transactions are sent oldest first, one at a time.

| Server answer | What happens |
|---|---|
| Success | Removed from the outbox, and balances are loaded again |
| No answer, `5xx`, `408` or `429` | Stays pending, tried again later |
| `401` | Refresh the session. If that fails, stays pending until the next login |
| Other `4xx` | Marked as failed, so the user can edit or delete it |

**When it sends:** right after saving, when the app opens or returns to the foreground, at intervals while it is open, and in an iOS background task.

**What iOS allows in the background.** iOS decides when a background task runs, and it can be hours later or not at all. There is no reliable "run when I get home". According to the `workmanager` plugin's documentation, tasks do not run after the app is closed from the app switcher. Opening the app at home is the dependable way to sync, and the background task is an extra.

**It needs one small API and database change.** If the server saves a transaction but the answer is lost, the app sends it again. Today that would create a duplicate and change the balance twice. The fix is an optional unique ID, generated by the phone, on `POST /api/transactions`. When the ID already exists for that user, the API returns the saved transaction. A unique database index enforces it, because two identical requests can arrive together. Transfers use a separate endpoint and need the same ID. The web app is not affected.

**Two problems to solve in that plan:**

- The background task runs separately from the open app. Both could refresh the session at once and end it, so they need a shared lock.
- The API updates a pocket balance without checking for a simultaneous change. A phone sync and a web edit at the same moment could lose one update.

**The 5-day session matters more here.** A background sync cannot type a password. After 5 days away, pending transactions wait for a login. They are never deleted by an expired session. Logout warns if any are pending, and each one belongs to the server and user it was created for. The PR 4 clean-up must not delete them.

**What this stack already prepares:** the difference between "no answer" and "refused", Keychain access in the background, and a SQLite database with versioned migrations.

## Risks

| Risk | Handling |
|---|---|
| Custom categories ([#91](https://github.com/NotThaDev/KeepItSimple/issues/91)) replace `category` with `categoryId` in the API. An app built before that stops showing categories correctly. | Category code stays in one file. If [PR 5/5](https://github.com/NotThaDev/KeepItSimple/pull/244) merges first, the app uses the new API from the start. Otherwise the app is updated before that PR is deployed. |
| Unlike the web app, an installed app is not updated together with the server. | The app ignores unknown fields, and unknown categories use the "Other" colour. API changes that remove fields need an app update first. |
| On another Wi-Fi network, a different device can have the same private address as the home server. Over HTTP, the app would send it the tokens, and a `401` from it would log the user out. | Use HTTPS, or an address that exists only on the VPN. HTTPS solves it completely. |
| Financial data is stored on the phone. | It is protected by iOS file encryption and removed on logout. It can be part of the phone's backup. |

## Questions before transactions

These do not block PR 1 to 4.

1. **Apple account:** with a free account, the app must be reinstalled from the Mac every 7 days. A paid account extends this to 1 year. Which one will you use?
2. **Session length:** should the refresh token last longer than 5 days, for example 30? It is one setting, but it also applies to the web app.
3. **Final address:** will the server have a domain with HTTPS?
