# Peek: Notch Mirror

Built this for myself - sometimes I just want to check myself out real quick and make sure I don't look too crazy.

There are many little apps out there that do this. However, UX is an opinion. This is my opinion as to how an app like this should work. 

![Hovering the notch opens Peek; moving away closes it](AppStore/Screenshots/hover.gif)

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
