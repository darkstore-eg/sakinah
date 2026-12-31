# Recitations — eight reciters, streamed or downloaded

`packages/recitations` adds «تلاوات القرآن» to the Quran tab: eight reciters,
all 114 suras each, played from the network by default and downloadable sura
by sura. **No audio ships in the app**; the APK carries no recitation files,
so the 62 MB the app already weighs does not grow by a single surah.

## Where the audio comes from

| | |
|---|---|
| source | `mp3quran.net` |
| API | `https://api.mp3quran.net/v4` (public, read-only, no key) |
| catalogue read on | 2026-12-31, catalogue version 117 |
| riwayah | حفص عن عاصم (Hafs), murattal, for all eight |
| licence | MP3Quran publishes the audio as free to listen to and download; the app rehosts nothing and keeps no copy of its own |

The recitation codes are the catalogue's own, and each one covers all 114
suras as the catalogue reports it:

| reciter | recitation code |
| --- | --- |
| عبد الباسط عبد الصمد | `abdulbasit-abdulsamad/r3` (murattal, Hafs) |
| محمد صديق المنشاوي | `muhammad-minshawi/r1` |
| محمود خليل الحصري | `mahmoud-husary/r1` |
| مصطفى إسماعيل | `mustafa-ismail/r1` |
| ماهر المعيقلي | `maher-muaiqly/r1` |
| عبد الرحمن السديس | `abdulrahman-sudais/r1` |
| أحمد العجمي | `ahmad-ajmi/r1` |
| ياسر الدوسري | `yasser-dosari/r1` |

`abdulbasit-abdulsamad/r1` in the catalogue is the *mujawwad* reading and
`r2` is Warsh; `r3` is the murattal Hafs one the reader asked for.

### What the app requests

1. `GET /v4/recitations/{code}` — the server (`audio.base`) and the file-name
   pattern (`audio.files.original`, `{surah:03d}.mp3`).
2. `GET /v4/recitations/{code}/surahs` — `duration_ms` for each sura. If this
   one fails, the suras still play; they just show no duration.
3. `HEAD` on a sura's URL for its size, asked per row the list actually
   builds and cached for the session.

The API answers `bytes: null`, so the size shown before a download is the
`Content-Length` the file host reports, not a number the app made up. When
the host does not say, the dialog says so instead of inventing a figure.

## Listening and downloading

* Tapping a sura streams it. A sura that is on the device always plays from
  the file, never from the network.
* The download button opens a confirmation with the file's size first. The
  transfer streams to `<sura>.mp3.part`, is renamed only when it completes,
  and a cancelled or failed transfer leaves nothing behind.
* Downloads live under the app's support directory in `recitations/`, one
  folder per recitation, with a `downloads.json` index. A missing file is
  dropped from the index at load; a corrupt index is treated as empty.
* `مسح` on a row deletes that sura; the menu deletes every download and
  reports the space it frees.
* Offline with nothing downloaded is a line of text in the player —
  «مفيش نت والسورة دي مش منزّلة. نزّلها أول ما يرجع الاتصال.» — never a crash
  and never a spinner that never ends.

## Player

Play/pause, the next sura (up to 114), a seek bar with elapsed and total
time, and a line saying where the audio is coming from: «من الملف المنزّل» or
«بثّ من الإنترنت». The end of a sura is a message, and play starts it again.

## Credit

The source is shown in the section itself (`مصدر التلاوات`: the site, the API,
the eight reciters and their riwayah) and in the settings credit list next to
the adhan recordings. The section's own line says the audio is streamed or
downloaded on request and that no recording is bundled with the app.

## Tests

`packages/recitations/test` covers the catalogue parsing against the real
response shape, the download store on a real temporary directory with a fake
transport, the player controller with a fake player (streaming, local file,
offline, next, seek, end of sura) and the screens with fakes: the eight
reciters, the sura list, the player bar, the size dialog and the offline
message.
