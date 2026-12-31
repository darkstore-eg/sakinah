import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sakina_design_system/sakina_design_system.dart';
import 'package:sakina_recitations/sakina_recitations.dart';

/// Builds the recitations section: the catalogue, the downloads folder on
/// this device, and the player.
///
/// Nothing here runs at app start. The folder is resolved and the download
/// index read the first time the section is opened, and the section keeps
/// those objects for as long as it is on screen.
class RecitationsHost extends StatefulWidget {
  const RecitationsHost({super.key, this.supportDirectory});

  /// Where downloads live. Null uses the platform's application support
  /// directory; tests pass a temporary one.
  final Future<Directory> Function()? supportDirectory;

  @override
  State<RecitationsHost> createState() => _RecitationsHostState();
}

class _RecitationsHostState extends State<RecitationsHost> {
  late final Future<_Section> _section = _build();

  Future<_Section> _build() async {
    final support =
        await (widget.supportDirectory ?? getApplicationSupportDirectory)();
    final catalogue = HttpRecitationCatalogue();
    final downloads = RecitationDownloads(
      root: Directory('${support.path}/recitations'),
      downloader: HttpFileDownloader(),
      catalogue: catalogue,
    );
    await downloads.load();
    return _Section(
      catalogue: catalogue,
      downloads: downloads,
      player: JustAudioRecitationPlayer(),
    );
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<_Section>(
    future: _section,
    builder: (context, snapshot) {
      final section = snapshot.data;
      if (section == null) {
        return Scaffold(
          appBar: AppBar(title: const Text('تلاوات القرآن')),
          body: Center(
            child: Text(
              snapshot.hasError
                  ? 'تعذّر فتح مجلد التنزيلات.'
                  : 'بنفتح التلاوات…',
              style: SakinaType.body,
            ),
          ),
        );
      }
      return RecitationsScreen(
        catalogue: section.catalogue,
        downloads: section.downloads,
        player: section.player,
      );
    },
  );
}

class _Section {
  const _Section({
    required this.catalogue,
    required this.downloads,
    required this.player,
  });

  final RecitationCatalogue catalogue;
  final RecitationDownloads downloads;
  final RecitationAudioPlayer player;
}
