# Peek

A mirror that lives behind your MacBook's notch. Hover over the notch and your camera appears in a small card; move away and it's gone.

![Peek](AppStore/Screenshots/1-mirror.png)

- Hover the notch to open, move away to close
- Drag the card anywhere and resize it from the corners
- Click the pin, or the notch, to keep it open
- Snapshot with the shutter or ⌘⇧6, saved to Pictures → Peek
- Fill Light: a soft glow around the screen that lights your face
- No notch? The top center of the screen works too

Peek records nothing and collects no data. The camera runs only while you're peeking.

## Build

Needs macOS 13 or later and Xcode.

```sh
./build.sh run
```

That builds a sandboxed copy signed to run on your own Mac and opens it. Or open `Peek.xcodeproj` in Xcode and press Run (choose your own team under Signing & Capabilities first).

## Where things are

| Folder | What's in it |
| --- | --- |
| `Sources/App` | Launch, the menu bar menu, Open at Login |
| `Sources/Peek` | When the card opens and closes: the notch hot zone, placement, and the path the cursor can take to reach the card |
| `Sources/Card` | The mirror card and its pin and shutter |
| `Sources/Camera` | Camera start, stop and photos |
| `Sources/Overlays` | Fill Light and the guide lines |
| `Sources/Snapshot` | Saving snapshots, the thumbnail, the ⌘⇧6 shortcut |
| `Sources/Guides` | The tutorial window and its animated illustrations |
| `AppStore` | Screenshots, the icon, and the tools that render them |
| `docs` | The website (support and privacy pages), served by GitHub Pages |

## License

MIT. See [LICENSE](LICENSE).
