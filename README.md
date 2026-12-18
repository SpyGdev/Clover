# 🍀 Clover 0.0.2

Clover is a shader port for **[Retrine](https://github.com/oneulddu/Retrine) and [Vitrine](https://github.com/My-Name-Is-Jeff/vitrine)** on iOS. It brings custom shaders to Spotify’s player, full-screen lyrics and Lock Screen artwork.

> **No shader packs, IPAs or compiled builds are included here.** Bring your own shaders and a compatible host IPA. Clover includes the Prism shader and a synced lyrics card.

Want to support your own fork? **Pull requests are welcome.** Start with the [host adapter](harness/shader-port/companion/Host.h) and include the fork name, version and what you tested.

## 1. Get your own shaders

Obtain a compatible Workshop JSON package or player draft ZIP from its author. Save the package in Files on your iPhone. You can import it after installation without rebuilding Clover.

Draft ZIP support is limited to self-contained player shaders. External images and labels aren’t supported in draft ZIPs.

## 2. Build Clover

Use an Apple Silicon Mac with full Xcode, the iPhoneOS 26 SDK or newer, Rust, Cargo and matching `rust-src`. The first build downloads the dependencies pinned in `Cargo.lock`.

From the repository root:

```sh
mkdir -p out
bash harness/shader-port/companion/build.sh "$PWD/out/Shaders.dylib"
```

The output is unsigned. Choose a fresh output filename for each build.

## 3. Add Clover to your host

Start with your own Retrine or Vitrine IPA without Clover or a bundled shader library. Using [cyan](https://github.com/asdfzxcvbn/pyzule-rw), replace the input path below with your IPA’s location:

```sh
cyan -i "/path/to/your-host.ipa" -o "$PWD/out/Clover.ipa" -f "$PWD/out/Shaders.dylib" -d
```

The `-d` flag enables Documents access in Files. Sign and install `out/Clover.ipa` with your usual iOS signing tool.

## 4. Import a shader

1. Enable Clover in **Mod Settings**.
2. Open **Mod Settings → Clover → Import shader from Files** and select the file.
3. Choose **Use now** or select the shader later in Clover’s settings.

For the player and full-screen lyrics, enable **Redesigned UI** and restart Spotify. Lock Screen artwork requires iOS 26 or later.

## 5. Lock Screen lyrics and power

Choose **Clover → Lock Screen shader → Synced lyrics (built-in)** to show the current lyric, its translation when available, and the next line. The card uses the host’s lyrics and falls back to the title and artist for songs without timing.

Under **Lock Screen shader → Card design**, choose **Native** or **Original** for each imported card. Native draws on demand and reuses artwork between lines. It recognizes 27 designs and uses a simple synced layout for other cards. Some effects look different from the CSS version. For exact HTML, fonts and CSS, choose Original and keep Spotify open while WebKit prepares snapshots. Changing the file resets this choice.

Under **Clover → Performance**, Automatic selects a profile based on your device’s GPU. You can also choose Battery Saver (up to 20 FPS), Balanced (30 FPS) or Quality (60 FPS). These limits apply to live player and lyrics effects. Individual shaders can request lower rates.

Clover pauses effects in Low Power Mode or at high device temperatures. Prism reuses its Lock Screen video across tracks.

## Contributors

Thanks to [@Spoti-fix](https://github.com/Spoti-fix) for [PR #1](https://github.com/SpyGdev/Clover/pull/1), which introduced on-demand Lock Screen lyrics, playback-aware rendering and Prism caching.

## Source and documentation

- [Host adapters and draft importer](harness/shader-port/companion/)
- [Renderer, settings and shader library](tweak/Sources/Shared/ShaderPort/)
- [Offline WGSL compiler](harness/shader-port/wgsl/)

## Disclaimer

Clover is an independent project. It is not affiliated with, endorsed by, or sponsored by Spotify. You must supply your own compatible host IPA and any additional shaders. Use only software and assets you have permission to use.

## Donations

If you’ve liked my work, I’d appreciate any donation to help me stay motivated and keep going.

- **BTC (Bitcoin network)** - `3Bq5URW7DtHS1UHNRmcc1CUoHxydHK8fJf`
- **ETH (Ethereum network)** - `0x58e6658b426000D49400f317212A182B48402a2d`
- **SOL (Solana network)** - `3jbFdmjtTWt86irU8RoHGA7hMM3d4QsEBFdE667MqU2A`

## License

Clover is free to use under the [GNU General Public License v3.0](LICENSE).

Please share Clover for free rather than selling copies. This is a request, not a license restriction.
