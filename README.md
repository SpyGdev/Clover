# Clover

Clover is a shader port for **[Retrine](https://github.com/oneulddu/Retrine) and [Vitrine](https://github.com/My-Name-Is-Jeff/vitrine)** on iOS. It brings custom shaders to Spotify’s player, full-screen lyrics and Lock Screen artwork.

> **No shader packs, IPAs or compiled builds are included here.** Bring your own shaders and a compatible host IPA. The renderer currently has one hardcoded demo, Prism.

Want to support your own fork? **Pull requests are welcome.** Start with the [host adapter](harness/shader-port/companion/Host.h) and include the fork name, version and what you tested.

## 1. Get your own shaders

Obtain a compatible Workshop JSON package or player draft ZIP from its author, or write your own using the [player](docs%20shaders/PlayerShader.md), [lyrics](docs%20shaders/LyricsShader.md) or [Lock Screen](docs%20shaders/LockScreenShader.md) contract. Save the package in Files on your iPhone. You can import it after installation without rebuilding Clover.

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

## Source and documentation

- [Host adapters and draft importer](harness/shader-port/companion/)
- [Renderer, settings and shader library](tweak/Sources/Shared/ShaderPort/)
- [Offline WGSL compiler](harness/shader-port/wgsl/)
- [Lyrics contract](docs%20shaders/LyricsShader.md) · [Lock Screen contract](docs%20shaders/LockScreenShader.md)

## Donations

If you’ve liked my work, I’d appreciate any donation to help me stay motivated and keep going.

- **BTC (Bitcoin network)** - `3Bq5URW7DtHS1UHNRmcc1CUoHxydHK8fJf`
- **ETH (Ethereum network)** - `0x58e6658b426000D49400f317212A182B48402a2d`
- **SOL (Solana network)** - `3jbFdmjtTWt86irU8RoHGA7hMM3d4QsEBFdE667MqU2A`

## License

[GNU General Public License v3.0](LICENSE)
