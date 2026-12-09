# Trying HazScan on a Windows laptop

You can use HazScan hands-on from a Windows laptop, in your web browser. There
is nothing to install and no iPhone is needed.

## Open HazScan

**[Open HazScan in your browser](https://appetize.io/app/b_5tzt2nvozfwgtrvtrzv7unfsru)**

`https://appetize.io/app/b_5tzt2nvozfwgtrvtrzv7unfsru`

1. Open the link above in **Chrome** or **Edge**.
2. Click **Tap to play**.
3. After a few seconds, an iPhone appears in the page with HazScan starting
   on it.

## How to use it

| On an iPhone | In the browser |
|---|---|
| Tap | Click |
| Scroll | Click and drag, or use the mouse wheel |
| Type | Click in the search box, then type on your keyboard |

## Try an inspection (about 5 minutes)

1. In the search box on the home screen, type **1203** and click
   **UN1203 Gasoline**.
2. Enter a quantity, for example **200** and **L**. Choose **Liquid**,
   **Non-bulk packages** and **Vessel**. Click **Show what to verify**.
3. The checklist opens. **Exceptions & Special Cases** are at the top, then
   documentation, marking, labeling, placarding, packaging and stowage.
4. Click any item to read the regulation **word for word**, with its citation
   and why it applies.
5. Mark items **Verified**, **Deficient** or **N/A**. A deficient item asks
   for a short note.
6. Click **Finish and create report** to see the PDF inspection report.

**Other things to try:** type **3480** (lithium ion batteries), **1017**
(chlorine), a name such as **petrol**, or any UN number you see often in
inspections. The **ⓘ** button at the top left shows what HazScan covers.

## Good to know

- **Nothing is saved.** Like the app on a phone, HazScan keeps no inspection
  data. Closing the browser tab clears everything.
- **The browser version needs internet.** On an iPhone, HazScan works fully
  offline.
- **Time limit.** Each session runs for a limited time. If it ends, open the
  link again.
- **HazScan covers 49 CFR only.** The IMDG Code is not included.
- HazScan is a prototype and is not approved for field use. Results are items
  to verify, not a compliance verdict; the regulation text governs.

## If something goes wrong

| Problem | What to do |
|---|---|
| The page does not load or says it is blocked | Government networks may block the site. Try from a home network. |
| "Waiting for a device" or a queue | Wait a minute and try again. |
| Typing does not appear | Click inside the iPhone screen first, then type. |
| The link says the app is unavailable | Contact Guhan Kesavasamy, guhankesav@gmail.com. |

Without access to the site, the [2-minute demo video](demo/HazScan-demo.mp4),
the screen-by-screen [app guide](app-guide.md) and the
[sample report](sample-report.pdf) show the whole app.

Questions or feedback: **Guhan Kesavasamy**, guhankesav@gmail.com.

---

## For the HazScan team: updating the browser version

Testers can skip this section.

The link runs a simulator build of HazScan uploaded to
[Appetize.io](https://appetize.io). After changing the app:

1. On a Mac with Xcode, from the repository root, build the app for the
   simulator:

   ```bash
   xcodebuild -project HazScan.xcodeproj -scheme HazScan -configuration Release \
     -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' \
     -derivedDataPath build/appetize ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO build
   cd build/appetize/Build/Products/Release-iphonesimulator
   ditto -c -k --sequesterRsrc --keepParent HazScan.app ~/Desktop/HazScan-simulator.zip
   ```

   The handover version is already built:
   [HazScan-simulator.zip](https://github.com/guhankesav/HazScan/releases/download/v1.0-handover/HazScan-simulator.zip)
   in the [v1.0-handover release](https://github.com/guhankesav/HazScan/releases/tag/v1.0-handover).
2. Sign in to Appetize and upload the new zip **to the same app**, so the link
   above stays the same.

On a Mac, HazScan can also run in Apple's iPhone simulator:
[run-in-simulator.md](run-in-simulator.md).
