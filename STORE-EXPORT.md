# Putting the game in a store

export_presets.cfg has a preset for each store build: Web, Linux, Windows Desktop, macOS, Android and iOS.
Ghost Code builds Web and Linux for you. The others are built on your own computer with Godot (the same version as the game),
after Editor > Manage Export Templates > Download. Lines marked **You:** are yours to do: they need your computer, your Mac or
your store account.

The macOS, Android and iOS builds need this in project.godot, under [rendering]:
`textures/vram_compression/import_etc2_astc=true` (Godot refuses those exports without it).

## Secrets never go in the repository
- A keystore, a password, an Apple certificate or key, a store login: never commit them, never paste them into a chat.
- Godot keeps the passwords you type in its export window in .godot/export_credentials.cfg. .godot/ is in .gitignore: keep it there.
- Add these to .gitignore: `.godot/`, `build/`, `*.keystore`, `*.jks`, `*.p12`, `*.p8`, `*.mobileprovision`.

## Steam (Windows, macOS, Linux)
1. **You:** join Steamworks (a fee for each game) and create the app.
2. **You:** export "Windows Desktop", "macOS" and "Linux" in Godot (Project > Export).
3. **You (on your Mac):** a Mac build should be signed and notarized with your Apple Developer account; set it in the macOS preset there.
4. **You:** upload each build to its own depot with SteamPipe, then run it from Steam on each system (a Steam Deck too, if you can).
Checklist:
- [ ] Icons: the store capsule pictures in every size Steamworks asks for, and the game's own icon.
- [ ] Screenshots: at least 5 from the real game, and a trailer if you have one.
- [ ] Age rating: answer the content survey honestly.
- [ ] Privacy: a privacy policy link if the game collects any data (accounts, analytics, online play).
- [ ] The "Coming soon" page is up before launch, and the store page and the build pass Valve's review.

## Google Play (Android)
The Android preset makes a signed .aab (Android App Bundle), the file Google Play takes.
1. **You:** install the Android SDK and Java (JDK 17), and set both paths in Editor > Editor Settings > Export > Android.
2. **You:** Project > Install Android Build Template (the preset uses the Gradle build, which an .aab needs).
3. **You:** make the upload keystore on your own computer, kept outside the game folder and backed up:
   `keytool -genkeypair -v -keystore ~/keys/upload.keystore -alias upload -keyalg RSA -keysize 2048 -validity 10000`
4. **You:** give Godot its path, alias and password in the export window, or in GODOT_ANDROID_KEYSTORE_RELEASE_PATH,
   GODOT_ANDROID_KEYSTORE_RELEASE_USER and GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD on your computer. Never in a file here.
5. Set package/unique_name to your own (com.yourname.game): it can never change after the first upload.
6. **You:** in the Play Console, turn on Play App Signing (Google keeps the app key, you keep the upload key) and upload the .aab
   to a test track first. A new personal account must run a closed test before it may publish.
Checklist:
- [ ] Icons: a 512 x 512 icon and a 1024 x 500 feature picture.
- [ ] Screenshots: at least 2 phone screenshots from the real game.
- [ ] Age rating: the content rating questions.
- [ ] Privacy: a privacy policy link and the Data safety form (say what the game collects, even if nothing).
- [ ] The target API level the Play Console asks for this year.

## The App Store (iPhone and iPad)
iOS builds only on a Mac with Xcode: Ghost Code cannot do these steps.
1. **You:** join the Apple Developer Program and make the app in App Store Connect.
2. **You (on your Mac):** in the iOS preset, fill in your Team ID and the bundle id (com.yourname.game). Xcode signs it with your account.
3. **You (on your Mac):** export "iOS" from Godot, open the Xcode project it makes, Product > Archive, then upload.
4. **You:** test it with TestFlight, then send it for review.
Checklist:
- [ ] Icons: a 1024 x 1024 icon with no transparency.
- [ ] Screenshots: the sizes App Store Connect asks for (the largest iPhone, and iPad if the game runs on it).
- [ ] Age rating: the age rating questions.
- [ ] Privacy: a privacy policy link and the App Privacy answers (what the game collects, even if nothing).
- [ ] Export compliance: say whether the game uses encryption (plain HTTPS counts as exempt).
