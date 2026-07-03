# Vocal Separator

Offline, tekin mobil ilova: qo'shiqni **vokal** va **musiqa (instrumental)** ga
ajratadi, ikkalasini bir vaqtda o'ynatadi va har birining ovozini alohida
fader bilan boshqaradi. Tanlangan miksni (masalan, vokal 10%) faylga saqlash
mumkin. Hamma narsa qurilma ichida — internet kerak emas.

## Imkoniyatlar

- 🎵 Qo'shiq import qilish (mp3 / m4a / flac / wav / ogg)
- 🤖 Uchta ajratish modeli (engine) — tanlanadigan:
  - **Tez (DSP)** — modelsiz, darhol, sifat past
  - **MDX-Net** — AI (UVR), offline, sifat yuqori — *tavsiya*
  - **Demucs (htdemucs)** — eng yuqori sifat, og'ir
- 🏷️ Har bir loyihada qaysi model bilan ajratilgani — rangli **badge**
- 🎚️ Ikki line'li pleyer: vokal va musiqa uchun alohida ovoz faderlari
  (sinxron o'ynatish — `flutter_soloud` voice group)
- 💾 Joriy miksni MP3 yoki WAV ga eksport qilish
- 📴 To'liq offline, tekin, ochiq kutubxonalar

## Arxitektura

```
lib/
├── main.dart                       Ilova kirish nuqtasi + tema
├── models/
│   └── project.dart                Loyiha modeli (status, yo'llar, progress)
├── services/
│   ├── app_controller.dart         Markaziy holat: import → ajratish → saqlash
│   ├── audio_buffer.dart           Planar float audio buffer
│   ├── audio_io.dart               FFmpeg dekod (→PCM) va MP3 eksport
│   ├── wav_io.dart                 WAV o'qish/yozish (16-bit, 24-bit, f32)
│   ├── separation_service.dart     Demucs ONNX: segmentlash + overlap-add
│   ├── stem_player.dart            Ikki stemni sinxron o'ynatish + faderlar
│   ├── mixer.dart                  Gain'lar bilan miks va eksport (isolate)
│   └── storage_service.dart        Loyiha/eksport fayllarini saqlash
├── screens/
│   ├── home_screen.dart            Loyihalar ro'yxati, import, progress
│   └── player_screen.dart          Faderlar, seek, play/pause, saqlash
└── widgets/
    └── volume_fader.dart           Vertikal ovoz fader'i
```

### Ajratish strategiyasi

Demucs `--two-stems=vocals` bilan bir xil: faqat **vocal** stemini hisoblaymiz,
so'ng `instrumental = original − vocal`. Bu vokal + musiqa = asl qo'shiq
ekanini kafolatlaydi va xotirani tejaydi. Normalizatsiya modelning ichida
(htdemucs forward) bo'lgani uchun Dart tomonida faqat segmentlash va
uchburchak oyna bilan overlap-add bajariladi.

## Ishga tushirish

### Mobil (Android / iOS)

```bash
flutter pub get
flutter run
```

### macOS desktop (M1/Apple Silicon)

Bitta kod baza macOS'da ham ishlaydi. Talablar:

```bash
brew install cmake   # flutter_soloud native build uchun
flutter run -d macos
# yoki: flutter build macos --release
```

Desktop'da ajratish telefondan ancha tez. Sandbox uchun fayl o'qish
entitlement'lari (`com.apple.security.files.user-selected.read-write`)
qo'shilgan.

### Modelni qo'shish (majburiy — ajratish uchun)

`htdemucs.onnx` katta bo'lgani uchun repo'ga kiritilmaydi. O'zingiz yarating:

```bash
pip install demucs torch onnx
python tool/export_demucs_onnx.py --out assets/models/htdemucs.onnx
```

Keyin skript chiqargan `segmentSamples` ni `assets/models/htdemucs.json`
bilan solishtiring. Tafsilotlar: `assets/models/README.md`.

> Model joylanmaguncha pleyer, faderlar va saqlash tayyor stemlar bilan
> ishlayveradi; faqat yangi ajratish "Model topilmadi" deydi.

## Eslatmalar (offline AI ning narxi)

- Qurilmada ajratish sekin (~1–5 daqiqa/qo'shiq) va RAM talab qiladi.
- Natija saqlanadi — qayta o'ynatish/saqlash tez ishlaydi.
- ONNX eksportida `torch.stft/istft` muammo bo'lsa — `assets/models/README.md`
  dagi muqobillarni ko'ring (onnxruntime-extensions yoki demucs.onnx).

## Texnologiyalar

Flutter • flutter_soloud • onnxruntime • ffmpeg_kit_flutter_new •
file_picker • path_provider • permission_handler
# vocal_separator
