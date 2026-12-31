import 'dart:convert';

/// The switches the app reads from the remote config file.
///
/// A flag that is absent from the file is **on**: the file only has to
/// carry the switches someone actually turned off, so a missing key can
/// never hide a section from everyone by accident.
abstract final class RemoteFlags {
  /// The books search section (the "دوّر في الكتب" tab).
  static const String booksSearch = 'books_search';

  /// The tasbih counter. No surface reads it yet; the switch is declared
  /// here so turning it on later is one line, not a new config format.
  static const String tasbih = 'tasbih';

  /// Adhkar reminders. Same: declared, wired when the reminder ships.
  static const String adhkarReminders = 'adhkar_reminders';

  /// Every flag this build knows, for docs and for a test that keeps the
  /// file's spellings honest.
  static const List<String> all = <String>[
    booksSearch,
    tasbih,
    adhkarReminders,
  ];
}

/// One announcement from the remote config file.
///
/// Only [id] and [title] are required. An entry without them cannot be
/// remembered as "seen" (it has no identity) or shown (it has nothing to
/// say), so the parser drops it instead of inventing one.
final class Announcement {
  const Announcement({
    required this.id,
    required this.title,
    this.body = '',
    this.date,
    this.active = true,
    this.link,
    this.notify = false,
  });

  /// Stable identity across reads: the key a person's "seen" record is
  /// kept under. Changing it shows the announcement again.
  final String id;

  final String title;

  /// The full text. The banner shows the first lines of it, the details
  /// screen shows all of it.
  final String body;

  /// Publication date, when the file carries one. Used for ordering only.
  final DateTime? date;

  /// False keeps the entry in the file but out of the app, so an
  /// announcement can be retired without deleting its history.
  final bool active;

  /// HTTPS link the details screen offers to open. Anything else is
  /// dropped by the parser: this is the one thing the app hands a person
  /// to act on, and targetSdk 36 blocks cleartext anyway.
  final Uri? link;

  /// True asks for one local notification the first time the announcement
  /// reaches this device. Nothing leaves the phone: no push, no server.
  final bool notify;

  /// Parses one entry, or null when it cannot be shown or remembered.
  static Announcement? tryParse(Object? source) {
    if (source is! Map<Object?, Object?>) return null;
    final id = _text(source['id']);
    final title = _text(source['title']);
    if (id == null || title == null) return null;

    final rawActive = source['active'];
    final rawNotify = source['notify'];
    // A misspelled boolean ("active": "false") would otherwise read as
    // true, which is the dangerous direction for both switches.
    if (rawActive != null && rawActive is! bool) return null;
    if (rawNotify != null && rawNotify is! bool) return null;

    return Announcement(
      id: id,
      title: title,
      body: _text(source['body']) ?? '',
      date: _date(_text(source['date'])),
      active: rawActive as bool? ?? true,
      link: _httpsUrl(_text(source['link'])),
      notify: rawNotify as bool? ?? false,
    );
  }

  @override
  String toString() => 'Announcement($id, active: $active)';
}

/// Everything the app reads from `config.json` on the CDN.
///
/// [tryParse] is forgiving about entries and strict about the document:
/// one broken announcement is skipped and the rest of the file still
/// works, but a document that is not a JSON object is no config at all and
/// the app keeps whatever it had.
final class RemoteConfig {
  const RemoteConfig({
    this.announcements = const <Announcement>[],
    this.flags = const <String, bool>{},
    this.minVersionCode,
    this.maintenanceMessage,
  });

  /// What a device with no config file and no cache runs on: every feature
  /// on, nothing to announce, no maintenance, no forced update.
  static const RemoteConfig empty = RemoteConfig();

  final List<Announcement> announcements;

  /// Only the flags the file mentions. Read it through [isEnabled], never
  /// directly: an absent flag means on.
  final Map<String, bool> flags;

  /// Lowest Android version code still allowed. Null means no gate.
  final int? minVersionCode;

  /// A maintenance notice, shown instead of the app while it is set.
  final String? maintenanceMessage;

  /// Whether [flag] is on. Unknown and absent flags are on.
  bool isEnabled(String flag) => flags[flag] ?? true;

  /// True when [currentVersionCode] is below the file's minimum.
  bool requiresUpdate(int currentVersionCode) {
    final minimum = minVersionCode;
    return minimum != null && currentVersionCode < minimum;
  }

  /// The active announcements, newest first. An entry with no date sorts
  /// last; ties break on id so the order never changes between reads.
  List<Announcement> activeAnnouncements() {
    final active = [
      for (final announcement in announcements)
        if (announcement.active) announcement,
    ];
    active.sort((a, b) {
      final left = a.date;
      final right = b.date;
      if (left != null && right != null) {
        final byDate = right.compareTo(left);
        if (byDate != 0) return byDate;
      } else if (left != null) {
        return -1;
      } else if (right != null) {
        return 1;
      }
      return a.id.compareTo(b.id);
    });
    return active;
  }

  /// The active announcements whose id is not in [seenIds], newest first.
  List<Announcement> unseenAnnouncements(Set<String> seenIds) => [
    for (final announcement in activeAnnouncements())
      if (!seenIds.contains(announcement.id)) announcement,
  ];

  /// Parses a JSON string or an already-decoded object.
  ///
  /// Returns null when the document cannot be read at all, so the caller
  /// keeps its previous config instead of replacing it with an empty one.
  static RemoteConfig? tryParse(Object? source) {
    final Object? decoded;
    if (source is String) {
      if (source.trim().isEmpty) return null;
      try {
        decoded = jsonDecode(source);
      } on FormatException {
        return null;
      }
    } else {
      decoded = source;
    }
    if (decoded is! Map<Object?, Object?>) return null;

    final announcements = <Announcement>[];
    final rawAnnouncements = decoded['announcements'];
    if (rawAnnouncements is List) {
      final seenIds = <String>{};
      for (final entry in rawAnnouncements) {
        final announcement = Announcement.tryParse(entry);
        // A duplicate id would make "seen" mean two things at once.
        if (announcement == null) continue;
        if (!seenIds.add(announcement.id)) continue;
        announcements.add(announcement);
      }
    }

    final flags = <String, bool>{};
    final rawFlags = decoded['flags'];
    if (rawFlags is Map) {
      for (final entry in rawFlags.entries) {
        final key = entry.key;
        final value = entry.value;
        if (key is! String || key.trim().isEmpty || value is! bool) continue;
        flags[key.trim()] = value;
      }
    }

    final rawMinimum = decoded['min_version_code'];
    final int? minVersionCode;
    if (rawMinimum == null) {
      minVersionCode = null;
    } else if (rawMinimum is int && rawMinimum >= 0) {
      minVersionCode = rawMinimum;
    } else if (rawMinimum is String &&
        int.tryParse(rawMinimum.trim()) != null) {
      minVersionCode = int.parse(rawMinimum.trim());
    } else {
      // A minimum the app cannot read is not a gate: better to open than to
      // lock someone out on a typo.
      minVersionCode = null;
    }

    return RemoteConfig(
      announcements: announcements,
      flags: flags,
      minVersionCode: minVersionCode,
      maintenanceMessage: _maintenanceText(decoded['maintenance']),
    );
  }

  /// `maintenance` is either a message string or an object carrying one;
  /// both spellings appear in hand-written config files.
  static String? _maintenanceText(Object? value) {
    if (value is String) return _text(value);
    if (value is Map<Object?, Object?>) return _text(value['message']);
    return null;
  }
}

String? _text(Object? value) {
  if (value is! String) return null;
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}

Uri? _httpsUrl(String? value) {
  if (value == null) return null;
  final url = Uri.tryParse(value);
  if (url == null || !url.isAbsolute || !url.isScheme('https')) return null;
  if (url.host.isEmpty) return null;
  return url;
}

DateTime? _date(String? value) {
  if (value == null) return null;
  final parsed = DateTime.tryParse(value);
  if (parsed == null) return null;
  // "2026-12-31" is a calendar date, not an instant: pin it to UTC so the
  // same file reads the same in every timezone.
  if (!value.contains('T')) {
    return DateTime.utc(parsed.year, parsed.month, parsed.day);
  }
  return parsed;
}
