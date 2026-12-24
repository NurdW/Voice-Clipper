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
- [x] CI builds libvosk 0.3.50 from source (pipeline green on a
      workflow_dispatch test run; the recipe took many iterations — see
      gotchas before touching it).

## Next
- [x] v2.2.3 tag run published AppImage + .zsync to the release; download,
      extract and `clipctl --version` verified from the published asset.
- [ ] Flatpak on Flathub — the real "one command, updates with the system".
      Harder than the AppImage:
      - the app spawns `gpu-screen-recorder` as a subprocess; GSR needs
        `/dev/dri` + PipeWire, which means `--device=dri`,
        `--socket=pipewire-0` etc. in the manifest, or shipping GSR inside
        the Flatpak;
      - Flathub forbids downloading prebuilt binaries in CI, so libvosk must
        be built from source as a flatpak-builder module — the CI recipe in
        `.github/workflows/release.yml` is the working reference (kaldi +
        openfst + openblas, all -fPIC);
      - needs a Flathub account, a review PR, and a maintainer name/email in
        the manifest.
      Start from the existing `desktop/voice-clipper.desktop` and the
      AppRun logic in `packaging/appimage/`.

## Gotchas
- appimagetool writes the `.zsync` next to its own runtime (often `$HOME`),
  not next to the output AppImage; `build-appimage.sh` collects it after the
  run and fails loudly if UPDATE_INFO was set but no zsync appeared.
- `packaging/appimage/build-appimage.sh` must pass ABSOLUTE paths to
  appimagetool (it fails cryptically otherwise), and sets
  `APPIMAGELAUNCHER_DISABLE=1` so a desktop AppImageLauncher (binfmt) does
  not hijack the tool mid-build.
- The libvosk-from-source recipe in the workflow is load-bearing and
  non-obvious; every one of these was a failed CI run:
  - upstream prebuilts stop at 0.3.45, which lacks
    `vosk_recognizer_set_endpointer_delays` (the app needs 0.3.50);
  - kaldi pin = alphacep/kaldi 93ef0019 (same as Fedora) + Fedora's four
    patches kaldi-fst, kaldi-lapack, kaldi-openblas, vosk-lapack (NOT
    vosk-lib_fst — we keep static libfst so libvosk.so is self-contained);
  - OpenBLAS 0.3.28 from the (redirecting) xianyi URL: 0.3.20/0.3.23 fail
    getarch on the runner CPU, 0.3.24+ LAPACK prototypes need the Fedora
    patches; liblapack.a/libblas.a are symlinks to libopenblas.a;
  - OpenFST 1.8.4 from the Debian archive (openfst.org blocks CI runners;
    needs autoreconf, `--enable-ngram-fsts`, and BOTH static+shared libs —
    kaldi's configure demands libfst.so, vosk links libfst.a);
  - openfst AND kaldi must build with -fPIC (static archives link into the
    shared libvosk.so);
  - kaldi configure needs `--mathlib=OPENBLAS_NO_F2C` (defaults to MKL) and
    a binary literally named `python2.7` (symlink to python3 satisfies it);
  - rust-lld does not search /usr/local/lib; RUSTFLAGS=-L/usr/local/lib.
  The whole build is cached (actions/cache key `libvosk-...`); a cache miss
  costs ~35 minutes.
- The AppImage desktop entry (`packaging/appimage/voice-clipper.desktop`)
  is deliberately separate from `desktop/voice-clipper.desktop`: the latter
  has `@HOME@` substitution and a per-machine `VOICE_CLIPPER_POS`.
