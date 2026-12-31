import 'package:material_ui/material_ui.dart';

import 'components.dart';
import 'settings_screens.dart';
import 'tokens.dart';

/// «صوت الأذان»: the choice of sound, and everything that belongs to it, on a
/// screen of its own.
///
/// In settings this was a card holding every sound in a flat list, above the
/// duration, the recorder and the import row: four decisions and eleven rows
/// in one section, which pushed the rest of the page out of reach. Settings
/// now shows one row naming the sound in use, and the choice lives here.
///
/// The screen keeps its own copy of the two selected ids so a tap marks the
/// new row immediately; the app applies the same choice to its own state
/// through the callbacks, which is what the settings row reads when the
/// screen closes.
class SakinaAdhanSoundScreen extends StatefulWidget {
  const SakinaAdhanSoundScreen({
    super.key,
    required this.sounds,
    required this.soundId,
    required this.durations,
    required this.durationId,
    this.downloadNote,
    this.customSoundLabel,
    this.importError,
    this.onSound,
    this.onPreviewSound,
    this.onDuration,
    this.onRecord,
    this.onImport,
  });

  /// The sounds the build can play, in the order they are shown.
  final List<SakinaChoice> sounds;
  final String? soundId;

  final List<SakinaChoice> durations;
  final String? durationId;

  /// What the last download left behind, in the row's own words.
  final String? downloadNote;

  /// The recording the person already has, when they have one.
  final String? customSoundLabel;

  /// Why the last import failed, when it did.
  final String? importError;

  final void Function(String soundId)? onSound;

  /// Plays a sound as soon as it is picked, so the choice is heard and not
  /// only read.
  final void Function(String soundId)? onPreviewSound;
  final void Function(String durationId)? onDuration;
  final VoidCallback? onRecord;
  final VoidCallback? onImport;

  @override
  State<SakinaAdhanSoundScreen> createState() => _SakinaAdhanSoundScreenState();
}

class _SakinaAdhanSoundScreenState extends State<SakinaAdhanSoundScreen> {
  late String? _soundId = widget.soundId;
  late String? _durationId = widget.durationId;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Scaffold(
      appBar: AppBar(title: const Text('صوت الأذان')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            SakinaSpacing.page,
            SakinaSpacing.md,
            SakinaSpacing.page,
            SakinaSpacing.xl,
          ),
          children: [
            if (widget.sounds.isNotEmpty) ...[
              const SectionTitle('الصوت'),
              SakinaCard(
                padding: const EdgeInsets.symmetric(vertical: SakinaSpacing.xs),
                child: Column(
                  children: [
                    for (var i = 0; i < widget.sounds.length; i++)
                      ...() {
                        final sound = widget.sounds[i];
                        final previous =
                            i == 0 ? null : widget.sounds[i - 1].group;
                        final tiles = <Widget>[];
                        if (sound.group != null && sound.group != previous) {
                          tiles.add(
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                SakinaSpacing.md,
                                SakinaSpacing.sm,
                                SakinaSpacing.md,
                                0,
                              ),
                              child: Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: Text(
                                  sound.group!,
                                  style: SakinaType.caption.copyWith(
                                    color: palette.green,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          );
                        }
                        tiles.add(
                          ListTile(
                            minTileHeight: SakinaSpacing.minTouch,
                            title: Text(sound.label, style: SakinaType.body),
                            subtitle: sound.note == null
                                ? null
                                : Text(
                                    sound.note!,
                                    style: SakinaType.caption.copyWith(
                                      color: palette.muted,
                                    ),
                                  ),
                            trailing: sound.id == _soundId
                                ? Icon(Icons.check_circle, color: palette.green)
                                : const Icon(Icons.circle_outlined),
                            onTap: widget.onSound == null
                                ? null
                                : () {
                                    setState(() => _soundId = sound.id);
                                    widget.onSound!(sound.id);
                                    widget.onPreviewSound?.call(sound.id);
                                  },
                          ),
                        );
                        return tiles;
                      }(),
                  ],
                ),
              ),
              const SizedBox(height: SakinaSpacing.lg),
            ],
            if (widget.durations.isNotEmpty) ...[
              const SectionTitle('مدة التنبيه'),
              SakinaCard(
                padding: const EdgeInsets.symmetric(vertical: SakinaSpacing.xs),
                child: Column(
                  children: [
                    for (final duration in widget.durations)
                      ListTile(
                        minTileHeight: SakinaSpacing.minTouch,
                        title: Text(duration.label, style: SakinaType.body),
                        subtitle: duration.note == null
                            ? null
                            : Text(
                                duration.note!,
                                style: SakinaType.caption.copyWith(
                                  color: palette.muted,
                                ),
                              ),
                        trailing: duration.id == _durationId
                            ? Icon(Icons.check_circle, color: palette.green)
                            : const Icon(Icons.circle_outlined),
                        onTap: widget.onDuration == null
                            ? null
                            : () {
                                setState(() => _durationId = duration.id);
                                widget.onDuration!(duration.id);
                              },
                      ),
                    if (widget.downloadNote != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          SakinaSpacing.md,
                          0,
                          SakinaSpacing.md,
                          SakinaSpacing.sm,
                        ),
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(
                            widget.downloadNote!,
                            style: SakinaType.caption.copyWith(
                              color: palette.green,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: SakinaSpacing.lg),
            ],
            const SectionTitle('صوتك انت'),
            SakinaCard(
              padding: const EdgeInsets.symmetric(vertical: SakinaSpacing.xs),
              child: Column(
                children: [
                  ListTile(
                    minTileHeight: SakinaSpacing.minTouch,
                    leading: Icon(
                      Icons.mic_none_outlined,
                      color: palette.green,
                    ),
                    title: Text('سجّل أذانك', style: SakinaType.body),
                    subtitle: Text(
                      widget.customSoundLabel == null
                          ? 'سجّل بصوتك واستخدمه في التنبيه — بيتخزن على الموبايل بس'
                          : 'عندك: ${widget.customSoundLabel}',
                      style: SakinaType.caption.copyWith(color: palette.muted),
                    ),
                    trailing: TextButton(
                      onPressed: widget.onRecord,
                      child: const Text('افتح'),
                    ),
                  ),
                  ListTile(
                    minTileHeight: SakinaSpacing.minTouch,
                    leading: Icon(
                      Icons.library_music_outlined,
                      color: palette.green,
                    ),
                    title: Text(
                      'اختار ملف أذان من الجهاز',
                      style: SakinaType.body,
                    ),
                    subtitle: Text(
                      widget.importError ??
                          'mp3 أو wav أو m4a، والحد الأقصى ٢٠ ميجا',
                      style: SakinaType.caption.copyWith(
                        color: widget.importError == null
                            ? palette.muted
                            : palette.green,
                      ),
                    ),
                    trailing: TextButton(
                      onPressed: widget.onImport,
                      child: const Text('اختار'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
