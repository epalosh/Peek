<p align="center">
  <img src="docs/icon.png" width="128" alt="Peek app icon">
</p>

<h1 align="center">Peek</h1>

Sometimes I just want to check myself out. Make sure I don't look too crazy. There are many little apps out there that do this already. However, UX is an opinion and I found some of them not to my liking. This is my opinion as to how an app like this should work. All design, features, and UX decisions were made by me.

<p align="center">
  <img src="AppStore/Screenshots/hover.gif" width="720" alt="Hovering the notch opens Peek; moving away closes it">
</p>

---

## UX

### The card waits for you

<p align="center">
  <img src="AppStore/Screenshots/guides.gif" width="640" alt="The card stays open while the pointer heads for it, and closes when it strays">
</p>

Leaving the notch doesn't close the card right away. As long as your pointer keeps heading toward it, the card stays open. Stop, turn back or stray off the path and it closes. Turn on **Show Guide Lines** to see that path.

### See through the Ring Light

<p align="center">
  <img src="AppStore/Screenshots/ring-light.gif" width="640" alt="The Ring Light fades around the pointer, showing the notification and icons under it">
</p>

The Ring Light covers the edges of your screen, but it never gets in the way. Wherever your pointer goes, the light fades out in a soft circle around it, so you can see and click whatever is underneath.

---

## Privacy

Peek records nothing and collects no data. The camera runs only while the mirror is open and turns off a few seconds after it closes.

---

## Build from source

Requires macOS 13 or later and Xcode.

```sh
./build.sh run
```

This builds a sandboxed copy signed for your own Mac and opens it. You can also open `Peek.xcodeproj` in Xcode and click Run, after choosing your own team under Signing & Capabilities.

The code is in `Sources`, one folder per part of the app. `AppStore/Tools` renders the icon, screenshots and the GIFs, and `docs` is the website.

---

## License

MIT. See [LICENSE](LICENSE).
