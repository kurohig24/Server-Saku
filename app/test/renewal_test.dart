import 'package:flutter_test/flutter_test.dart';
import 'package:serversaku/data/renewal_models.dart';
import 'package:serversaku/services/renewal_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

RenewalItem _item({
  required String id,
  required DateTime due,
  int remind = 7,
  RenewalKind kind = RenewalKind.vps,
}) {
  return RenewalItem(
    id: id,
    kind: kind,
    name: 'Item $id',
    target: 'target-$id',
    dueDate: due,
    remindBeforeDays: remind,
    note: 'catatan',
    createdAt: DateTime(2026, 1, 1),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('RenewalItem', () {
    test('menghitung sisa hari dan status jatuh tempo', () {
      final now = DateTime(2026, 12, 18, 14, 30);
      final item = _item(id: 'a', due: DateTime(2026, 12, 20));
      expect(item.daysLeft(now), 2);
      expect(item.shouldNotify(now), isTrue);
      expect(item.isDueSoon(now), isTrue);
      expect(item.isExpired(now), isFalse);

      final far = _item(id: 'b', due: DateTime(2027, 2, 1));
      expect(far.daysLeft(now), greaterThan(7));
      expect(far.shouldNotify(now), isFalse);
      expect(far.isDueSoon(now), isFalse);

      final expired = _item(id: 'c', due: DateTime(2026, 12, 10));
      expect(expired.daysLeft(now), -8);
      expect(expired.isExpired(now), isTrue);
      expect(expired.shouldNotify(now), isTrue);
    });

    test('JSON roundtrip mempertahankan data penting', () {
      final original = RenewalItem(
        id: 'dom-1',
        kind: RenewalKind.domain,
        name: 'Domain Utama',
        target: 'example.com',
        dueDate: DateTime(2027, 3, 5),
        remindBeforeDays: 14,
        note: 'perpanjang di registrar',
        createdAt: DateTime(2026, 1, 1, 8),
      );
      final parsed = RenewalItem.fromJson(original.toJson());
      expect(parsed, isNotNull);
      expect(parsed!.id, original.id);
      expect(parsed.kind, RenewalKind.domain);
      expect(parsed.name, original.name);
      expect(parsed.target, original.target);
      expect(parsed.dueDate, DateTime(2027, 3, 5));
      expect(parsed.remindBeforeDays, 14);
      expect(parsed.note, original.note);

      final invalid = RenewalItem.fromJson({
        'id': '',
        'name': 'x',
        'dueDate': '2027-01-01',
      });
      expect(invalid, isNull);
    });
  });

  group('RenewalService.notifyDue', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test(
      'hanya mengirim item yang masuk masa pengingat sekali per hari',
      () async {
        final now = DateTime(2026, 12, 18, 10);
        final items = [
          _item(id: 'due', due: DateTime(2026, 12, 20)),
          _item(id: 'far', due: DateTime(2027, 2, 1)),
          _item(id: 'expired', due: DateTime(2026, 12, 17), remind: 3),
        ];
        final sent = <String>[];
        final first = await RenewalService.notifyDue(
          items: items,
          now: now,
          notify: (item, title, body) async {
            sent.add('${item.id}|$title|$body');
          },
        );
        expect(first, 2);
        expect(sent, hasLength(2));
        expect(sent.any((e) => e.startsWith('due|')), isTrue);
        expect(sent.any((e) => e.startsWith('expired|')), isTrue);
        expect(sent.any((e) => e.startsWith('far|')), isFalse);
        expect(sent.first, contains('2026-12-20'));

        final second = await RenewalService.notifyDue(
          items: items,
          now: now.add(const Duration(hours: 2)),
          notify: (_, __, ___) async =>
              fail('tidak boleh kirim ulang di hari sama'),
        );
        expect(second, 0);

        final nextDay = await RenewalService.notifyDue(
          items: items,
          now: now.add(const Duration(days: 1)),
          notify: (_, __, ___) async {},
        );
        expect(nextDay, 2);
      },
    );

    test('tidak menandai terkirim bila notifikasi gagal', () async {
      final now = DateTime(2026, 12, 18, 10);
      final items = [_item(id: 'a', due: DateTime(2026, 12, 19))];
      final failed = await RenewalService.notifyDue(
        items: items,
        now: now,
        notify: (_, __, ___) async => throw StateError('gagal'),
      );
      expect(failed, 0);
      var called = 0;
      final retry = await RenewalService.notifyDue(
        items: items,
        now: now,
        notify: (_, __, ___) async => called++,
      );
      expect(retry, 1);
      expect(called, 1);
    });
  });
}
