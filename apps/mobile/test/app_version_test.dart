import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_mobile/src/app_version.dart';

/// The build has to know its own version, and the value it reports must be
/// the one pubspec.yaml declares: a build that under-reports offers an
/// update to itself, and one that over-reports hides real updates.
void main() {
  test('the version this build reports matches pubspec.yaml', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final match = RegExp(
      r'^version:\s*(\S+)\s*$',
      multiLine: true,
    ).firstMatch(pubspec);
    expect(match, isNotNull, reason: 'pubspec.yaml has no version: line');

    final declared = match!.group(1)!;
    final plus = declared.indexOf('+');
    expect(plus, greaterThan(0), reason: 'version must be name+build');

    expect(appVersionName, declared.substring(0, plus));
    expect(appVersionCode, int.parse(declared.substring(plus + 1)));
  });
}
