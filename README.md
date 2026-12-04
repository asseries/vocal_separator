# Vocal Separator

**Offline-first Flutter audio workstation for separating vocals and instrumentals, previewing stems, and creating AI-assisted covers.**

Import a song, separate or prepare its vocal and instrumental parts, mix them with independent controls, and export your result. The project includes mobile and desktop targets; available models and features depend on the platform and model files you install.

## Screenshots

### Vocal Studio home
![Vocal Studio home screen](screenshots/home.png)

### Vocal separation studio
![Vocal separation models and project list](screenshots/separator-studio.png)

### AI Music Studio
![AI Music Studio generation workflow](screenshots/ai-music-studio.png)

### Diagnostics
![Diagnostics log list](screenshots/diagnostics.png)

## Features

- Import common audio formats including MP3, M4A, FLAC, WAV, and OGG.
- Separate vocal and instrumental stems with selectable engines where supported:
  - **DSP** — lightweight, model-free option with more limited separation quality.
  - **MDX-Net** — ONNX-based separation model.
  - **Demucs / HTDemucs** — higher-quality model with greater compute and memory requirements.
- Preview vocal and instrumental together with synchronized playback and separate volume faders.
- Mix stems and export audio as MP3 or WAV where the platform's FFmpeg support is available.
- Keep projects and exports on the device; core separation can run locally without sending audio to a cloud service.
- Windows edition includes an **AI Cover Studio** workflow backed by a local AI server, with generation settings and a history of results.

## Important model and AI notes

Model weights may have separate licenses and may be too large for Git. Check each model's upstream terms before downloading, redistributing, or bundling it. The repository's model notes explain how to prepare the Demucs ONNX model. AI Cover Studio may require separately downloaded models and a compatible local Python/server environment; see the Windows and ACE-Step setup guides. Generation speed and quality depend on the device, model, and available GPU/RAM.

## Run

Install Flutter, then:

```sh
flutter pub get
flutter run
```

Windows desktop requires Flutter desktop support and Visual Studio 2022 Build Tools with **Desktop development with C++** and the Windows SDK:

```powershell
flutter run -d windows
flutter build windows --release
```

macOS desktop (Apple Silicon notes and CMake requirements may apply):

```sh
brew install cmake
flutter run -d macos
```

For model export, local AI server setup, GPU configuration, and platform-specific requirements, see [`docs/`](docs/) and [`assets/models/README.md`](assets/models/README.md).

## Tech

Flutter · Dart · ONNX Runtime · `flutter_soloud` · FFmpeg · `file_picker`

## Contributing

Bug reports and pull requests are welcome. Include your OS, device/GPU, model and version, input format, and steps to reproduce. Do not upload copyrighted audio or private recordings without permission.

## License

No project license has been selected yet. Third-party model weights and dependencies have their own terms. Add a project `LICENSE` and document each model's license before publishing the repository as open source or redistributing model files.
