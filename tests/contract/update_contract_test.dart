// عقد sakina_update — يُنسخ إلى packages/update/test/ عندما تُنشأ الحزمة.
import 'package:sakina_update/sakina_update.dart';
import 'package:test/test.dart';

UpdateInfo _info(String current, String latest) =>
    UpdateInfo(currentVersion: current, latestVersion: latest);

void main() {
  group('UpdatePolicy.decide', () {
    test('no update info means none', () {
      expect(UpdatePolicy().decide(null, '1.0.0'), UpdateSeverity.none);
    });

    test('same version means none', () {
      expect(UpdatePolicy().decide(_info('1.0.0', '1.0.0'), '1.0.0'),
          UpdateSeverity.none);
    });

    test('newer latest means optional', () {
      expect(UpdatePolicy().decide(_info('1.0.0', '1.2.0'), '1.0.0'),
          UpdateSeverity.optional);
    });

    test('below the minimum means required', () {
      expect(UpdatePolicy().decide(_info('1.0.0', '2.0.0'), '0.9.0'),
          UpdateSeverity.required);
    });
  });

  group('UpdateGateway', () {
    test('is an interface that can be implemented', () async {
      final gateway = _StubGateway(_info('1.0.0', '1.1.0'));
      expect((await gateway.fetchLatest())?.latestVersion, '1.1.0');
    });
  });
}

class _StubGateway implements UpdateGateway {
  _StubGateway(this._info);
  final UpdateInfo _info;
  @override
  Future<UpdateInfo?> fetchLatest() async => _info;
}
