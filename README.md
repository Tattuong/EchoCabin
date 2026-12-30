# EchoCabin

![Android preview](docs/preview.png)

Start a scene with Play mix. Drag six channel faders and tap the sound icons to mute them. The mixer synthesizes rain, wind, surf, fire, bells and a low hum in real time on Android using AudioTrack. Sounds are generated from noise, oscillators and envelopes. No recording, streaming or microphone access is needed. The sleep timer stops foreground playback. Leaving the app pauses it. Playback does not resume automatically.

The bookmark saves the audible levels, including mutes and solo. Load or delete saved mixes from the music library. A distinct non-silent mix earns coins once. Fader styles include Firefly. Tools add percentage labels, channel solo and a 90-minute timer.

## Local development

Run `flutter pub get`, `dart analyze` and `flutter test` from this project. Use `flutter run` with an Android device. The English UI runs independently of the network and stores data in a local Hive box. Deleting app storage or uninstalling erases it. No account, private server, analytics or advertising is required.

## Shop

Earn 2 coins per eligible action, up to 40 rewards per day, plus a daily gift of 10. Double rewards applies to earned coins and gifts. Purchased items apply immediately. Use the same control to disable an item and apply it again for free. Reset appearance restores default colors, background and skin. Tool toggles are independent.

The ten coin packs and one permanent skin in `iap_config/iap_products.json` require Play configuration. The local `iap_config/N342.json` is a disabled deployment template. The assigned endpoint https://api2.blwsmartware.net/N342.json controls billing access. Failures and disabled billing leave local features available. See [RELEASE.md](RELEASE.md) for endpoint replacement, signing, client-side purchase limitations and Play testing.

Launcher artwork and store icon are available in `assets/logo.png` and `docs/play-icon.png`. Original generation prompts are in `docs/artwork.txt`. Keep the upload keystore and key properties outside source distribution.

