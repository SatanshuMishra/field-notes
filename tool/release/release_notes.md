## Installing Field Notes

### macOS

Open `field-notes-<version>-macos.dmg` and drag Field Notes into Applications. The app is not notarised, so macOS stops the first launch. Open System Settings > Privacy & Security, choose Open Anyway beside the Field Notes message, and confirm. Later launches open normally.

### Windows

There are two installers. `field-notes-<version>-windows-x64-setup.exe` is for most PCs, and `field-notes-<version>-windows-arm64-setup.exe` is for PCs with an ARM processor, such as Snapdragon ones. To see which one your PC has, open Settings > System > About and read System type.

Run the installer for your PC. It is not code-signed, so SmartScreen warns before it starts: choose More info, then Run anyway. Field Notes installs for the current user only, needs no administrator rights, and adds a Field Notes shortcut to the Start menu. Remove it from Settings > Apps.

### Android

Download `field-notes-<version>-android.apk` on the phone. Allow installs from the browser or files app you opened it with when Android asks, then open the APK and choose Install. If an earlier Field Notes build that did not come from a release is installed, uninstall it first: Android refuses to replace an app signed with a different key.

### Checksums

`SHA256SUMS.txt` lists the SHA-256 checksum of each file in this release, so a download can be checked before it is installed.
