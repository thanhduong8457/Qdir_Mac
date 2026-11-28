# Development plan
Build locally for macOS 14 with the installed macOS 27.2 SDK, Swift 6.4.2 and Xcode 27.2 on arm64 macOS 27.2.1. Use the existing Git repository. No external package manager is required.

1. Establish the shared Xcode scheme, workspace schema and asynchronous directory reader.
2. Connect independent tabs to twelve native split layouts.
3. Exercise non-overwriting filesystem operations on temporary fixtures before exposing them in the browser.
4. Add search, previews, sorting and directory reports.
5. Integrate Finder, workspace documents, volumes, printing and preferences.
6. Run XCTest, GUI checks and large-directory measurements. Package and verify a local signed universal build.
