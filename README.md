# Peek

**A mirror behind your MacBook's notch.** Hover over the notch and your camera appears in a small card. Move away and it's gone. It's the quickest way to check yourself before a call.

![Hovering the notch opens Peek; moving away closes it](AppStore/Screenshots/hover.gif)

## How it works

- **Peek:** hover the notch to open the mirror. No notch? The top center of the screen works the same way.
- **Reach the card:** after you leave the notch, the card stays open as long as you keep heading toward it. Stop, turn back or wander off, and it closes. Turn on **Show Guide Lines** to see that path.
- **Keep it open:** click the notch, or the pin on the card. Click again to let it go.
- **Move and resize:** drag the card anywhere and resize it from the corners. Peek remembers where you left it.
- **Snapshot:** click the shutter on the card, or press **⌘⇧6** from anywhere. Photos are saved to Pictures → Peek.
- **Fill Light:** a soft, warm glow around the edge of your screen that lights your face. Set its warmth and brightness from the menu, and it fades away wherever your pointer is.

Everything else is in the aperture icon in the menu bar, including a short tutorial.

## Privacy

Peek records nothing and collects no data. The camera runs only while the mirror is open and turns off a few seconds after it closes.

## Build from source

Requires macOS 13 or later and Xcode.

```sh
./build.sh run
```

This builds a sandboxed copy signed for your own Mac and opens it. You can also open `Peek.xcodeproj` in Xcode and click Run, after choosing your own team under Signing & Capabilities.

The code is in `Sources`, one folder per part of the app. `AppStore/Tools` renders the icon, screenshots and the GIF above, and `docs` is the website.

## License

MIT. See [LICENSE](LICENSE).
