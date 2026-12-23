# Android Install QR Code

Once you export `builds/android/Matcha.apk` and host it at a real URL (for example GitHub Releases, Google Drive, itch.io, or your local Wi-Fi server):

1. Save the download URL into `assets/qr/install_url.txt` (single line).
2. Generate a QR code PNG pointing to that exact URL and save it as:
   `assets/qr/android_qr.png`
3. Matcha's Home Screen (`Android QR` button) automatically loads `assets/qr/android_qr.png` and displays the URL underneath it.
