# Publishing Peek to the Mac App Store

Everything is prepared. Go through the parts below in order. Each one is clicks and pasting only.
Total time: about 45 minutes of your time, plus Apple's review (usually 1–2 days).

**What's ready (in `peek/AppStore`, and the website in `peek/docs`):**
- `Screenshots/` — six App Store screenshots, 2880 × 1800
- `icon-1024.png` — the app icon (it's already built into the app too)
- `../docs/` — the home, support and privacy pages, served by GitHub Pages
- The copy to paste is in Part 4 below.

---

## Part 0 — Try the App Store version (5 minutes)

The version running on your Mac right now is sandboxed exactly like the App Store build.
Before uploading, check by hand:

1. Hover the notch: the card opens. Move away: it closes.
2. Click the notch: the card pins open. Click again: it unpins.
3. Press **⌘⇧6**: a snapshot is taken. Then click the menu bar icon → **Show Snapshots Folder**: the photo is there.
4. Menu → Settings → flip the **Fill Light** switch: the menu stays open, the light and the camera show, and the Warmth and Brightness sliders work. Close the menu: they go away.
5. Menu → Settings → **Open at Login**: the checkmark turns on. (This test build isn't signed with your account, so if the checkmark doesn't stick, that's expected. It works in the App Store version.)

Tell Claude if anything doesn't work before you continue.

---

## Part 1 — The website (already online)

Apple needs two public links: a **Support URL** and a **Privacy Policy URL**.
The `docs/` folder of the public repo github.com/epalosh/peek is served by GitHub Pages:

- Support: `https://epalosh.github.io/peek/support.html`
- Privacy: `https://epalosh.github.io/peek/privacy.html`

Open both links in your browser to confirm they load before Part 4.

---

## Part 2 — Set up Xcode (10 minutes, one time only)

1. Open the `peek` folder in Finder and double-click **`Peek.xcodeproj`**. Xcode opens.
   - If Xcode asks to install components, click **Install** and wait.
2. In the menu bar, click **Xcode → Settings…** (or press ⌘,).
3. Click the **Accounts** tab at the top.
4. Click the **+** at the bottom left → **Apple Account** → **Continue**. Sign in with the Apple ID that has your developer membership.
5. Close the Settings window.
6. In Xcode's left sidebar, click the blue **Peek** icon at the very top.
7. In the middle area, under **TARGETS**, click **Peek**.
8. Click the **Signing & Capabilities** tab.
9. Make sure **Automatically manage signing** is checked.
10. Click the **Team** dropdown and choose your name (the one that does *not* say "Personal Team").
    - Xcode now registers Peek with Apple. Wait until any red errors on this page disappear (up to a minute).

---

## Part 3 — Create the app in App Store Connect (5 minutes)

1. Go to **appstoreconnect.apple.com** and sign in.
2. If a banner asks you to review or accept an agreement, open it and accept it first.
3. Click **Apps**, then the blue **+** button → **New App**.
4. Fill in the form:
   - **Platforms:** check **macOS** only
   - **Name:** `Peek: Notch Mirror`
     - If Apple says the name is taken, try `Peek – Notch Mirror`, then `Peek Mirror`.
   - **Primary Language:** English (U.S.)
   - **Bundle ID:** choose **com.ethanpalosh.Peek** from the list
     - Not in the list? Go back to Xcode, Part 2 step 10, wait a minute, then reload this page.
   - **SKU:** `peek-mac`
   - **User Access:** Full Access (only shown for team accounts)
5. Click **Create**.

---

## Part 4 — Upload the app from Xcode (10 minutes)

1. In Xcode, at the top center of the window, click the device name next to "Peek" and choose **Any Mac (Apple Silicon, Intel)**.
2. In the menu bar, click **Product → Archive**. Wait for the build to finish (a minute or two).
3. The **Organizer** window opens with your archive selected. Click **Distribute App**.
4. Choose **App Store Connect**, then click **Distribute** (if it asks more questions, keep the defaults and click **Next** until it uploads).
5. Wait for **"Uploaded to Apple"**. Click **Done**.
6. Apple processes the upload for 10–30 minutes and emails you when it's ready. Continue with Part 5 meanwhile.

---

## Part 5 — Fill in the store page and submit (20 minutes)

In App Store Connect, open **Apps → Peek: Notch Mirror**. Everything below is in the left sidebar.

### 5a. App Information (sidebar, under "General")
- **Subtitle:** `A mirror behind your notch`
- **Category:** Primary **Utilities**, Secondary **Photography**
- **Content Rights:** click **Set Up Content Rights Information** → **No, it does not contain, show, or access third-party content** → **Done**
- **Age Rating:** click **Set Up Age Rating** (or **Edit**) → answer **None** or **No** to every question → **Done**. It comes out as **4+**.
- Click **Save** (top right).

### 5b. Pricing and Availability
- **Price:** click **Add Pricing** → **Free (USD 0.00)** → **Next** → **Confirm**.
- **Availability:** leave all countries selected.
- Click **Save**.

### 5c. App Privacy
- **Privacy Policy URL:** `https://epalosh.github.io/peek/privacy.html` → **Save**
- Under **Data Types**, click **Get Started** → choose **No, we do not collect data from this app** → **Save**.
- Click **Publish** (top right).

### 5d. The 1.0 version page (sidebar, under "macOS App" → **1.0 Prepare for Submission**)

**Screenshots:** drag all six files from `AppStore/Screenshots/` into the screenshot box, in order 1 to 6.

**Promotional Text:**
```
Check yourself before your next call in one move: hover over the notch. Peek opens a quick camera mirror and gets out of the way the moment you move on.
```

**Description:**
```
Peek is a mirror that lives behind your notch.

Hover over the notch and your camera appears in a small card. Move away and it's gone. It's the fastest way to check your hair before a call, or make sure there's nothing in your teeth.

• Hover the notch to open, move away to close
• Drag the card anywhere and resize it from the corners. Peek remembers where you left it
• Click the pin, or the notch, to keep it open
• Take a snapshot with the shutter or ⌘⇧6. Snapshots go to Pictures → Peek
• Turn on Fill Light for a soft glow around your screen that lights your face
• No notch? Hover the top center of your screen instead

Peek doesn't record anything or collect any data. The camera runs only while you're peeking and turns off a few seconds after.
```

**Keywords:**
```
mirror,camera,webcam,notch,selfie,video call,meeting,fill light,ring light,menu bar,look
```

**Support URL:**
```
https://epalosh.github.io/peek/support.html
```

**Marketing URL** (optional):
```
https://epalosh.github.io/peek/
```

**Version:** `1.0`

**Copyright:**
```
2026 Ethan Palosh
```

**Build:** once Apple's email says processing is done, click **Add Build** (or the **+** next to Build), choose **1.0 (1)**, click **Done**.
- If it asks about encryption, choose **None of the algorithms mentioned above**. (The app already declares this, so it usually won't ask.)

**App Review Information:**
- **Sign-in required:** unchecked
- **Contact Information:** your first name, last name, phone number and email (Apple uses these only if the reviewer has a question)
- **Notes:**
```
Peek is a menu bar app with no Dock icon. Hover the pointer over the notch at the top center of the screen (on Macs without a notch, the top center of the menu bar) and a camera mirror appears; move away to close it. Click the notch to pin it open. Settings and a Tutorial are in the aperture icon in the menu bar. Take a snapshot with the shutter button on the card or ⌘⇧6; snapshots are saved to Pictures > Peek. No account needed.
```

**Version Release:** choose **Automatically release this version**.

Click **Save** (top right).

### 5e. Selling in the European Union
If App Store Connect shows a notice about the **Digital Services Act** or **trader status**:
open it and declare your status. If Peek is a free hobby project and you're not running a business,
choose that you are **not a trader**. (Traders must show contact details on the store page.)

### 5f. Submit
1. At the top right of the 1.0 page, click **Add for Review**.
2. Click **Submit to App Review** (or **Submit for Review**).

Done. The status changes to **Waiting for Review**, then **In Review**, then **Ready for Distribution**.
Apple emails you at each step. With "Automatically release" on, Peek appears on the Mac App Store as soon as it's approved.

---

## If Apple rejects it

It happens to most first apps and is usually a quick fix. Copy the message from App Store Connect
(**Apps → Peek → App Review**) into a chat with Claude.

## Updating Peek later

1. Make the change.
2. In Xcode, click the **Peek** target → **General** tab, and raise **Version** (for example 1.1) and **Build** (2).
3. Repeat Part 4, then in App Store Connect click the **+** next to "macOS App" to add version 1.1, fill in **What's New**, add the build, and submit.
