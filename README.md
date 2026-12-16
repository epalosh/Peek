# Peek

Sometimes I just wanna make sure I don't look too crazy. There are many little apps out there that do this already. However, UX is an opinion and they aren't to my liking. 

Peek is *my opinion* as to how an app like this should work. All design, features, and UX decisions were made by me.

<p align="center">
  <img src="AppStore/Screenshots/hover.gif" width="640" alt="Hovering the notch opens Peek; moving away closes it">
</p>

## UX

A well-known UX trick is to mask cursor movement using a triangle. Peek determines the user's intent towards adjusting their window. This way, leaving the notch doesn't close the card right away. As long as the user's pointer keeps heading toward it, the card stays open.

<p align="center">
  <img src="AppStore/Screenshots/guides.gif" width="640" alt="The card stays open while the pointer heads for it, and closes when it strays">
</p>

### Ring Light

You can use your screen as a ring light at night. To see under it, the area around the cursor gets masked.

<p align="center">
  <img src="AppStore/Screenshots/ring-light.gif" width="640" alt="The Ring Light fades around the pointer, showing the notification and icons under it">
</p>

### Adjust Hover Area

No notch? Prefer a different location? You can easily adjust the hover zone to any edge of the screen.

<p align="center">
  <img src="AppStore/Screenshots/hover-area.gif" width="640" alt="Dragging the hover area to the right edge, where it snaps into place, then opening Peek from there">
</p>

## Privacy

Peek records nothing and collects no data. The camera runs only while the mirror is open.

## Build from source

Requires macOS 13 or later and Xcode.

```sh
./build.sh run
```

## Project layout

| Folder | What's in it |
| --- | --- |
| `Sources/App` | Launch, the menu bar menu and its custom rows, Enable at Login |
| `Sources/Peek` | Opening and closing the card: the hover area, the safe path to the card, placement |
| `Sources/Card` | The mirror card, its pin and its shutter |
| `Sources/Camera` | Starting and stopping the camera, and photos |
| `Sources/Overlays` | Ring Light, Dim Screen and the guide lines |
| `Sources/Snapshot` | Saving snapshots, the thumbnail, the ⌘⇧6 shortcut |
| `Sources/Guides` | The tutorial and its animated illustrations |
| `Sources/Shared` | Settings, the overlay window type, drawing helpers |
| `Resources` | The app icon (Icon Composer) and the tutorial photo |
| `AppStore/Tools` | Scripts that render the App Store screenshots, the GIFs above and the website icon |
| `docs` | The website, served by GitHub Pages |

## License

MIT. See [LICENSE](LICENSE).
