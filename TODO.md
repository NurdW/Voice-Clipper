# TODO

## Done
- [x] AppImage packaging: `packaging/appimage/build-appimage.sh` assembles
      `Voice-Clipper-x86_64.AppImage` (bundles clipctl, voice-clipper GUI,
      libvosk). Verified locally: bundled `clipctl --version` runs and
      `libvosk.so` resolves from inside the AppImage.
- [x] Self-update metadata: CI embeds `gh-releases-zsync` update info and
      publishes the `.zsync` file, so `appimageupdatetool` / AppImageLauncher
      can self-update. Requires `zsync` on the build runner (installed in CI).
- [x] GitHub Actions: `.github/workflows/release.yml` builds and attaches the
      AppImage on every `v*` tag push. Built on ubuntu-22.04 on purpose —
      older glibc means the AppImage runs on older distros. Do not bump the
      runner image without thinking about glibc targets.

## Next
- [ ] Push the v2.2.3 tag and confirm the workflow publishes the AppImage to
      the release (first real run of the pipeline).
- [ ] Flatpak on Flathub — the real "one command, updates with the system".
      Harder than the AppImage:
      - the app spawns `gpu-screen-recorder` as a subprocess; GSR needs
        `/dev/dri` + PipeWire, which means `--device=dri`,
        `--socket=pipewire-0` etc. in the manifest, or shipping GSR inside
        the Flatpak;
      - Flathub forbids downloading prebuilt binaries in CI, so libvosk must
        be built from source as a flatpak-builder module (vosk-api pulls in
        Kaldi — heavy);
      - needs a Flathub account, a review PR, and a maintainer name/email in
        the manifest.
      Start from the existing `desktop/voice-clipper.desktop` and the
      AppRun logic in `packaging/appimage/`.

## Gotchas
- `packaging/appimage/build-appimage.sh` must pass ABSOLUTE paths to
  appimagetool (it fails cryptically otherwise), and sets
  `APPIMAGELAUNCHER_DISABLE=1` so a desktop AppImageLauncher (binfmt) does
  not hijack the tool mid-build.
- Upstream stopped shipping prebuilt libvosk after 0.3.45, and the app needs
  0.3.50 APIs (`vosk_recognizer_set_endpointer_delays`), so CI BUILDS libvosk
  from source (alphacep/vosk-api 0.3.50 + the alphacep/kaldi pin Fedora uses,
  `make openfst openblas` then `make online2 lm rnnlm`). Cached in
  actions/cache keyed `libvosk-0.3.50-kaldi93ef0019-ubuntu2204-v1`; first
  release after a cache miss takes ~30 extra minutes. Local Fedora builds use
  the distro `vosk-api-devel`. The FFI in `src/vosk.rs` only uses long-stable
  calls, so version skew is fine.
- The AppImage desktop entry (`packaging/appimage/voice-clipper.desktop`)
  is deliberately separate from `desktop/voice-clipper.desktop`: the latter
  has `@HOME@` substitution and a per-machine `VOICE_CLIPPER_POS`.
