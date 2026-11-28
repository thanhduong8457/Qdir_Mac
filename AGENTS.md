# Repository Guidelines

## Project structure

Read QDir_macOS_Codex_Master_Prompt.md for acceptance criteria. QDir/App owns application scenes, menus and settings. QDir/Views connects the window and browser panes to the workspace in QDir/ViewModels. Codable records live in QDir/Models. Put filesystem enumeration, mutations, and export formatting in QDir/Services. Keep original bundle resources in QDir/Resources.

## Building and testing

Run scripts from the repository root on a Mac with Xcode selected. Use `./scripts/build.sh` to compile both Release architectures. Use `./scripts/test.sh` for XCTest and XCUITest or pass `-only-testing:QDirTests` for filesystem and model checks. Use `./scripts/test-volume.sh --all` to include the disposable mounted-volume fixture. Run one Xcode test session at a time. UI tests require a logged-in graphical session. Use `./scripts/package.sh` to assemble the app, disk image and checksums in dist. Build output belongs in build and dist.

## Swift conventions

Use four-space indentation, UpperCamelCase type names and lowerCamelCase members. Keep UI updates on the main actor. Run directory enumeration and mutations off the main thread. Mutations must preserve originals on failure and reject collisions at commit time. Exercise new operations on disposable test fixtures, including symlinks and existing targets.

## Review and verification

Group XCTest cases by behavior and prefix methods with test. Record measured results, skipped checks and remaining platform coverage in docs/TEST_REPORT.md. Update docs/TASKS.md and docs/FEATURE_PARITY.md after each phase. Mark features verified only against a passing check that exercises the stated behavior. The repository began without commit history. Use short imperative commit subjects and describe verification in pull requests.

Format Swift with `xcrun swift-format format -i -r QDir QDirTests QDirUITests`. The repository configuration specifies four-space indentation.
