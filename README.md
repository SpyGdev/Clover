# Clover — source backup · 14 December 2026

This is the working source for the Clover Spotify iOS companion, including local edits that were never committed. **Start with [AGENTS.md](AGENTS.md)** for an engineering handoff. Keep an untouched copy of this folder or its ZIP and work in a duplicate.

- [Companion and host adapters](harness/shader-port/companion/) · [shared renderer and settings](tweak/Sources/Shared/ShaderPort/) · [offline compiler](harness/shader-port/wgsl/)
- [Shader authoring guide as supplied](docs/shader-port/Chroma-Contract-1.txt) · [build, packaging and import reference](docs/shader-port/README.md)
- [Original Event Horizon draft](examples/event-horizon.zip) · [converted package](examples/Event-Horizon.json) · [regression library](fixtures/ChromaShaders/)
- [Release hashes](reference/release-checksums.txt) · [upstream license](LICENSE)

After extracting, run `shasum -a 256 -c SHA256SUMS` from this folder before editing. The checksums cover all files except the checksum list itself. The separate release hashes describe the original distribution layout, including the two IPAs.

This snapshot targets the standalone companion. It includes the host source tree for headers and context. Full host build dependencies, Spotify IPAs, signing identities, Git history and Cargo caches are external. Keep your host IPAs separately. No installation or signing is needed to read the code.
# Clover
