# QDir for macOS

QDir is a native multi-pane file manager for macOS 14 and later. Browse four folders side by side, keep separate tabs and histories, and save a group of folders as a workspace. This is an independent implementation inspired by Windows Q-Dir.

## Build and launch

Use a Mac with Xcode 16 or later selected as the developer directory. The project uses SwiftUI, AppKit, Foundation and system utilities.

```sh
./scripts/build.sh
open build/Build/Products/Release/QDir.app
./scripts/test.sh
./scripts/package.sh
open dist/QDir.app
(cd dist && shasum -a 256 -c SHA256SUMS.txt)
```

To debug, open QDir.xcodeproj and run the QDir scheme. Release packaging builds arm64 and x86_64, uses local ad-hoc signing, and writes a compressed disk image. Public distribution still requires branding review and an authorized signing/notarization workflow.

## Project references

- [User guide](docs/USER_GUIDE.md)
- [Feature coverage](docs/FEATURE_PARITY.md)
- [Test and benchmark report](docs/TEST_REPORT.md)
- [Known limitations](docs/KNOWN_LIMITATIONS.md)
- [Contributor guide](AGENTS.md)

## License

The original macOS code, documentation and artwork are available under the [MIT License](LICENSE). Windows Q-Dir is a separate product by Nenad Hrg (SoftwareOK) with its own [license agreement](https://www.softwareok.com/?seite=Freeware/Q-Dir/Eula). Third-party components and marks remain subject to their respective terms. See [third-party notices](THIRD_PARTY_NOTICES.md).
