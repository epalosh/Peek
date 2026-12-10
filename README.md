# Peek

Sometimes I just want to check myself out. Make sure I don't look too crazy. There are many little apps out there that do this already. However, UX is an opinion and I found some of them not to my liking. This is my opinion as to how an app like this should work. All design, features, and UX decisions were made by me.

<img src="AppStore/Screenshots/hover.gif" width="640" alt="Hovering the notch opens Peek; moving away closes it">

## UX

There's a commonly used UX trick to mask cursor movement towards a new menu using a triangle. In this case, we use the triangle method to determine the user's intent twords adjusting their peek window. This way, leaving the notch doesn't close the card right away. As long as the user's pointer keeps heading toward it, the card stays open.

<img src="AppStore/Screenshots/guides.gif" width="640" alt="The card stays open while the pointer heads for it, and closes when it strays">

### See through the Ring Light

The Ring Light covers the edges of your screen. However, the pointer gets masked so you can see below it.

<img src="AppStore/Screenshots/ring-light.gif" width="640" alt="The Ring Light fades around the pointer, showing the notification and icons under it">

## Privacy

Peek records nothing and collects no data. The camera runs only while the mirror is open.

## Build from source

Requires macOS 13 or later and Xcode.

```sh
./build.sh run
```

This builds a sandboxed copy signed for your own Mac and opens it. You can also open `Peek.xcodeproj` in Xcode and click Run, after choosing your own team under Signing & Capabilities.

The code is in `Sources`, one folder per part of the app. `AppStore/Tools` renders the icon, screenshots and the GIFs, and `docs` is the website.

## License

MIT. See [LICENSE](LICENSE).
