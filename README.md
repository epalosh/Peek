# Peek

Sometimes I just wanna make sure I don't look too crazy. There are many little apps out there that do this already. *However, UX is an opinion and they weren't to my liking.* 

So, on a slow Thursday morning, I decided to exercise *my opinion* as to how an app like this should work. I authored this application's design, features, and UX decisions, while letting AI do the heavy lifting of implementation.

Open-source, of course. Feel free to steal it.

<p align="center">
  <img src="AppStore/Screenshots/hover.webp" width="640" alt="Hovering the notch opens Peek; moving away closes it">
</p>

## The User Experience

### Masking Cursor Movement

A well-known UX trick is to mask cursor movement using a triangle. Peek determines the user's intent towards adjusting their window. This way, leaving the notch doesn't close the card right away. As long as the user's pointer keeps heading toward it, the card stays open.

<p align="center">
  <img src="AppStore/Screenshots/guides.webp" width="640" alt="The card stays open while the pointer heads for it, and closes when it strays">
</p>

### Ring Light

You can use your screen as a ring light at night. To see under it, the area around the cursor gets masked.

<p align="center">
  <img src="AppStore/Screenshots/ring-light.webp" width="640" alt="The Ring Light fades around the pointer, showing the notification and icons under it">
</p>

### Adjust Hover Area

No notch? Prefer a different location? You can easily adjust the hover zone to any edge of the screen.

<p align="center">
  <img src="AppStore/Screenshots/hover-area.webp" width="640" alt="Dragging the hover area to the right edge, where it snaps into place, then opening Peek from there">
</p>

## Privacy

Peek records nothing and collects no data. The camera runs only while the mirror is open.

## Build from source

Requires macOS 13 or later and Xcode.

```sh
./build.sh run
```

## License

MIT. See [LICENSE](LICENSE).
