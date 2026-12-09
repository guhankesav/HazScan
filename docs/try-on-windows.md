# Trying HazScan on a Windows laptop

HazScan is an iPhone app, and Apple's iPhone simulator runs only on a Mac. On
a Windows laptop (or any computer) you can still use the real app, hands-on,
in a web browser: a service called Appetize.io runs an iPhone with HazScan on
it inside a browser tab. Nothing is installed on your laptop.

On a Mac, use [run-in-simulator.md](run-in-simulator.md) instead.

---

## For testers: using the link

**You need:** a Windows laptop with Chrome or Edge, an internet connection,
and the HazScan link: the web address (for example
`https://appetize.io/app/...`) that the team gets when it uploads the app to
Appetize, as described in the second half of this guide. Ask the team for it
(see [Contacts](#contacts) below).

1. Open the HazScan link in **Chrome** or **Edge**.
2. Click **Tap to play**. After a few seconds an iPhone appears in the page
   with HazScan starting on it.
3. Use it with the mouse and keyboard:

| On an iPhone | In the browser |
|---|---|
| Tap | Click |
| Scroll | Click and drag, or use the mouse wheel |
| Type | Use the laptop keyboard |

**A first test** (the same steps as the
[2-minute demo video](demo/HazScan-demo.mp4)):

1. On the home screen, type **1203** and choose **UN1203 Gasoline**.
2. Enter a quantity (for example 200 L), choose **Liquid**, **Non-bulk
   packages** and **Vessel**, then click **Show what to verify**.
3. Open any item to read the regulation word for word and why it applies.
   Mark items **Verified**, **Deficient** or **N/A**.
4. Click **Finish and create report** to see the PDF inspection report.

Other good tests: **3480** (lithium ion batteries), **1017** (chlorine), a
name such as **petrol**, or any UN number you inspect often.

**Good to know**

- Each session is fresh. Like the app on a phone, HazScan keeps nothing:
  closing the tab clears the inspection.
- The browser version runs on Appetize's servers, so it needs internet. The
  app itself works fully offline on an iPhone.
- The free Appetize plan allows a limited number of minutes each month. If
  the link stops working, ask the team.

**If something goes wrong**

| Problem | Fix |
|---|---|
| The page does not load, or says it is blocked | Coast Guard and other government networks may block the site. Try from a home network. |
| A queue or "waiting for a device" message | Wait a minute, or try again later; free plans share devices. |
| The link says the app is unavailable or out of minutes | Ask the team for a new link. |
| Typing does not appear | Click inside the iPhone screen first, then type. |

Without internet access to the site, the
[demo video](demo/HazScan-demo.mp4), the screen-by-screen
[app guide](app-guide.md) and the [sample report](sample-report.pdf) show
the whole app.

---

## For the team: creating or renewing the link

Do this once, and again after any change to the app.

**Ready-made build:** the handover version is already built. Download
[HazScan-simulator.zip](https://github.com/guhankesav/HazScan/releases/download/v1.0-handover/HazScan-simulator.zip) from the
[v1.0-handover release](https://github.com/guhankesav/HazScan/releases/tag/v1.0-handover)
and go straight to step 2. Build it yourself only after changing the app.

**1. Build the app for the simulator (on a Mac with Xcode)**, from the
repository root:

```bash
xcodebuild -project HazScan.xcodeproj -scheme HazScan -configuration Release \
  -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath build/appetize ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO build
cd build/appetize/Build/Products/Release-iphonesimulator
ditto -c -k --sequesterRsrc --keepParent HazScan.app ~/Desktop/HazScan-simulator.zip
```

This makes `HazScan-simulator.zip` on the Desktop, a Release build for both
Intel and Apple-silicon simulators. The `build/` folder is ignored by Git.

**2. Upload it to Appetize**

1. Sign in at <https://appetize.io> (a free account is enough to start).
2. Choose **Upload**, select `HazScan-simulator.zip` (downloaded from the
   release or built in step 1), and choose **iOS** if asked.
3. In the app's settings, pick an iPhone model and iOS 17 or later.
4. Copy the **public link** and send it to testers. To update the app later,
   upload the new zip to the same app so the link stays the same.

The app's code is already public in this repository, so uploading the build
exposes nothing new. HazScan stores no inspection data, and nothing a tester
enters is kept by the app.

**Other ways to put HazScan in a tester's hands**

- **Live demo:** run the app in the simulator on a Mac and share the screen
  over Teams or Zoom; the tester says what to enter.
- **TestFlight (on an iPhone):** Apple's beta-testing app. Needs a paid Apple
  Developer Program membership and a short Apple review before external
  testers can be invited. Government-managed iPhones may not allow it. This is
  also the likely route for a field trial (see the handover, section 11).

---

## Contacts

For the current link or help: Guhan Kesavasamy, guhankesav@gmail.com.
