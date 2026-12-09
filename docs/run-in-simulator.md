# Running HazScan without an iPhone

You do not need an iPhone to try HazScan. Apple's free developer tool, Xcode,
includes an iPhone simulator: a virtual iPhone in a window on a Mac. HazScan
runs in it exactly as it does on a phone, fully offline.

**What you need**

- A Mac. The simulator runs only on macOS; there is no Windows or web version.
  On Windows, or without a Mac, watch the
  [2-minute demo video](demo/HazScan-demo.mp4) and the
  [screen-by-screen guide](app-guide.md) instead.
- Xcode 16 or later, free from the Mac App Store, plus about 30 GB of free disk
  space for Xcode and the iOS simulator.
- No Apple developer account and no iPhone.

Setup takes 30 to 60 minutes the first time, mostly downloading. After that the
app opens in under a minute.

---

## 1. Install Xcode (once)

1. Open the **App Store** on the Mac, search for **Xcode**, and click **Get**.
   It is a large download.
2. Open Xcode once. Accept the licence and let it install its extra
   components.
3. If Xcode asks which platforms to install, tick **iOS**. If it does not
   ask, open **Xcode > Settings > Components** and download the iOS platform
   (the simulator) from there.

## 2. Get the HazScan code (once)

Either:

- **Without Git:** open <https://github.com/guhankesav/HazScan>, click the
  green **Code** button, choose **Download ZIP**, and double-click the
  downloaded file to unzip it. Or
- **With Git:** `git clone https://github.com/guhankesav/HazScan.git`

## 3. Open and run

1. In the HazScan folder, double-click **`HazScan.xcodeproj`**. Xcode opens the
   project.
2. In the bar at the top of the Xcode window, check that the scheme says
   **HazScan**. Next to it, click the device name and pick any **iPhone**
   simulator (for example "iPhone 16" or newer).
3. Click the **Run** button (▶), or press **⌘R**.

The first build takes a few minutes. Then a virtual iPhone opens and HazScan
starts on it with its launch screen. Leave Xcode open while you use it.

## 4. Using the simulator

| On an iPhone | In the simulator |
|---|---|
| Tap | Click |
| Scroll | Click and drag, or scroll on the trackpad |
| Type | Use the Mac keyboard |
| Home button / swipe up | **⌘⇧H** |
| Take a screenshot | **⌘S** (saved to the Desktop) |

A quick tour, the same as the demo video:

1. On the home screen, type **1203** in the search field and choose
   **UN1203 Gasoline**.
2. Enter a quantity (for example 200 L), choose Liquid, Non-bulk packages and
   Vessel, then tap **Show what to verify**.
3. Open any item to see the regulation word for word and why it applies.
   Mark items Verified, Deficient or N/A.
4. Tap **Finish and create report** to see the PDF inspection report.

The report can be shared from the simulator with **Save to Files**. A finished
example is also in [sample-report.pdf](sample-report.pdf).

To open HazScan again later without rebuilding: open the simulator
(**Xcode > Open Developer Tool > Simulator**; in newer Xcode versions such as
Xcode 27 it is called **Device Hub**) and click the HazScan icon on
the virtual home screen. It stays installed until you erase the simulator.

## 5. If something goes wrong

| Problem | Fix |
|---|---|
| No iPhone appears in the device list | Install the iOS platform: **Xcode > Settings > Components**. |
| "Signing for HazScan requires a development team" | Click the **HazScan** project in the left sidebar, open **Signing & Capabilities**, and under **Team** pick your own name (Personal Team) or **None**. The simulator needs no paid account. |
| "Failed to launch" or a blank simulator | Quit the simulator, then press Run again. |
| The project will not open, or Xcode says it is too old | Update Xcode to 16 or later from the App Store. |
| Build errors about a missing SDK when using Terminal | Run `sudo xcode-select -s /Applications/Xcode.app/Contents/Developer` once. |

---

## For developers: from Terminal

The same, without opening the Xcode window (run from the repository root):

```bash
xcrun simctl list devices available | grep iPhone       # pick a simulator name
xcodebuild -project HazScan.xcodeproj -scheme HazScan \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro' \
  -derivedDataPath build build
xcrun simctl boot "iPhone 18 Pro"
open -a Simulator || open -a "/Applications/Xcode.app/Contents/Applications/DeviceHub.app"
xcrun simctl install booted build/Build/Products/Debug-iphonesimulator/HazScan.app
xcrun simctl launch booted com.guhan.hazscan.demo
```

Replace `iPhone 18 Pro` with a name from the first command. The `build/`
folder is ignored by Git. Debug builds can also open one screen directly, for
example `xcrun simctl launch booted com.guhan.hazscan.demo -preview results
-material un3480` (see `HazScanKit/Sources/HazScanUI/DebugPreview.swift`).

Checked on 9 December 2026 with Xcode 27.1 and the iPhone 18 Pro simulator
(iOS 27.1).
