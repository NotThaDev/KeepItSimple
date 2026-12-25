# KeepItSimple mobile

The iPhone app, built with Flutter. It uses the same API as the web app and is view only for now. See [PLAN.md](./PLAN.md) for the decisions behind it.

## Run it

You need Flutter 3.50 and Xcode. Start the web app and the API first (`process-compose up` in the root folder), then:

```bash
cd mobile
flutter run
```

On the login screen, type the address of the **web app**, not the API:

- **Simulator:** `http://localhost:3000`
- **iPhone:** the address of the server on your Wi-Fi or VPN, for example `http://192.168.1.10:3000`. Allow local network access when iOS asks.

The app warns you when the address is not HTTPS, because the password and your data then travel unencrypted.

## Check it

```bash
flutter analyze
flutter test
```

## Structure

- `lib/api/`: requests, login session and tokens
- `lib/models/`: API models
- `lib/pages/`: screens
- `lib/widgets/`: shared UI
- `lib/theme.dart`, `lib/category.dart`: colours, copied from the web app
