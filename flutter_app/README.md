# Many Hands (Flutter app)

The Flutter version of the Many Hands website: the same community, tasks and issues, on Android and iOS,
connected to the same Firebase project (`many-hands-a3777`) and the same security rules.

**What's in it:** log in / sign up, Home (what needs a volunteer), Issues (search, health, tasks, comments),
tasks (take, status, give back, reassign, comments), Calendar, Members, group chat rooms, private messages,
profile, Admin (remove / let back in), the **AI assistant** (chat, search, take tasks, comment, with Confirm
and Undo), and **voice to text** on every text box (tap the mic).

## 1. Put it in your repo
Copy the contents of this download into the root of your `many-hands` repo so you have:

```
flutter_app/            (this app)
.github/workflows/flutter.yml
worker/src/index.js     (replaces your current one; see "AI assistant")
```
Then commit and push to GitHub. (`android/` and `ios/` are created by the build, so they are not in the repo.)

## 2. Connect the app to your Firebase project
Android and iOS apps each need their own app registered in Firebase (same project as the website).

**Android**
1. Firebase console > your project > Project settings > Your apps > **Add app > Android**.
2. Package name: `com.manyhands.many_hands`. Skip the optional steps and download `google-services.json`.
3. Open it. Copy `"current_key"` (under `api_key`) and `"mobilesdk_app_id"` (under `client_info`).
4. Paste them into `flutter_app/lib/firebase_options.dart`, replacing `PASTE_ANDROID_API_KEY` and `PASTE_ANDROID_APP_ID`.

**iOS**
1. Add app > **iOS**. Bundle ID: `com.manyhands.manyHands`. Download `GoogleService-Info.plist`.
2. Copy `API_KEY` and `GOOGLE_APP_ID` into `PASTE_IOS_API_KEY` and `PASTE_IOS_APP_ID`.

These values are public by design. Security comes from `firestore.rules`.
Also make sure **Authentication > Sign-in method > Email/Password** is enabled (it already is if the website works).

## 3. Build the Android app (free download link)
1. On GitHub: **Actions > Flutter apps > Run workflow**.
2. When it finishes (about 10 minutes), open the repo's **Releases** page. **Many Hands for Android** has
   `ManyHands.apk`. **That release page is your download link for Android.**
3. On an Android phone: open the link, download the file, open it, and allow "install unknown apps".

If the build shows errors, open the failed step, copy the red text, and send it to me. This code was written
without being compiled, so a first round of small fixes is normal.

## 4. iOS
Apple does not allow installing an app from a plain link. The workflow builds an **unsigned** iOS app to
prove it compiles, but it can't be installed on an iPhone. For a real iOS download link you need:
- an Apple Developer account ($99/year; some schools provide one), and
- a signed build uploaded to **TestFlight**, which gives you a public link anyone can open on an iPhone.

Ask your professor whether the school has an Apple Developer account you can use, or whether a screen
recording of the iOS app (or the Android link plus the code) is acceptable for the iOS half.

## AI assistant
The assistant uses the same Cloudflare Worker as the website (`worker/`). Two things must be true:
1. **Replace `worker/src/index.js` with the one in this download** and redeploy (`npx wrangler deploy` inside `worker/`).
   The website's Worker only accepts requests from websites; this change also accepts the phone app (it still
   requires a valid Firebase sign-in).
2. **`FIREBASE_PROJECT_ID` in `worker/wrangler.toml` must be `many-hands-a3777`.** The copy you sent says
   `tasks-f16b8`, an older project. If your deployed Worker still has that, sign-ins from this app are rejected
   (the assistant says it "didn't accept your sign-in"). Change it and redeploy.

To use a different Worker address, build with `--dart-define=CHAT_ENDPOINT=https://your-worker.workers.dev`.

## Test data
The test members, issues and tasks you already loaded into Firebase show up here automatically.
