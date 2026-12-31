import 'package:flutter_test/flutter_test.dart';
import 'package:medfolio/ai.dart';
import 'package:medfolio/backup_crypto.dart';
import 'package:medfolio/models.dart';
import 'package:medfolio/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('encrypted backups round trip and refuse a wrong passphrase', () async {
    final sw = Stopwatch()..start();
    final enc = await encryptBackup('{"app":"medfolio","reports":[]}', 'correct horse');
    expect(isEncryptedBackup(enc), isTrue);
    expect(enc.contains('reports'), isFalse);
    expect(await decryptBackup(enc, 'correct horse'), '{"app":"medfolio","reports":[]}');
    await expectLater(decryptBackup(enc, 'wrong'), throwsA(isA<WrongPassphrase>()));
    // ignore: avoid_print
    print('encrypt + 2 decrypts took ${sw.elapsedMilliseconds} ms');
  });

  test('backups carry chats', () async {
    SharedPreferences.setMockInitialValues({});
    final a = Store();
    await a.load();
    await a.addReport(Report(id: 'r1', date: '2026-01-01', lab: '', patient: '', added: 1, results: [
      LabResult(name: 'TSH', cat: 'Thyroid', unit: 'mIU/L', lo: 0.4, hi: 4.5, value: 2),
    ]));
    await a.setChat([ChatMsg('user', 'hi'), ChatMsg('assistant', 'hello')]);
    final json = a.exportJson();
    SharedPreferences.setMockInitialValues({});
    final b = Store();
    await b.load();
    expect(await b.importJson(json), 1);
    expect(b.chat.length, 2);
  });
}
