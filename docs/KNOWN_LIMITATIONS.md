# Known limitations

## Platform and release verification

The deployment target is macOS 14. Verification runs on Apple Silicon with macOS 27.2.1. An Intel binary slice alone cannot establish runtime behavior on an Intel machine. Signing is local and ad hoc. Public branding rights, Developer ID signing and notarization require separate review.

Windows Shell namespaces, FTP and CAB are outside the current filesystem browser. Browse mounted SMB shares through macOS. ZIP support lists members without extracting them. Cloud and network behavior depends on the mounted provider. External drives, read-only media, disconnected SMB shares, Finder transfers and system printing need interactive tests.

## Behavior to account for

- Cross-volume moves compare source and destination signatures before source removal. Unsupported filesystem objects or unverifiable file metadata stop the move. A committed destination can remain after a failed verification. See TEST_REPORT for verified fixture types.
- A replaced destination is retained under a sibling backup name. Undo covers eligible relocations in the current window. Permanent deletion cannot be undone.
- A recursive traversal reports an inaccessible branch and stops. A large directory loads before its rows appear. Spotlight uses a separate bounded traversal fallback. Full incremental list updates remain open.
- Some presentation, shortcut, settings and report options from the master specification remain open. The matrix distinguishes these implementation gaps from macOS restrictions.

On this Mac, File Provider automatically adds a FinderInfo flag to a loose app in Documents. That flag can make strict codesign verification complain about bundle metadata even when the standard signature and sealed resources verify. Packaging performs strict verification inside the distribution image, remounts it read-only, and compares its executable with the staged build. Use the DMG for a clean distribution copy.
