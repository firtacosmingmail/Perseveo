import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_quest/data/sync/string_store.dart';
import 'package:habit_quest/features/focus/data/focus_local_store.dart';
import 'package:habit_quest/features/focus/silence/focus_dnd.dart';
import 'package:habit_quest/features/focus/silence/focus_silencer.dart';

import 'focus_test_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('FocusLocalStore.silencePhone', () {
    test('off by default, stored on the device', () async {
      final strings = MemoryStringStore();
      final store = FocusLocalStore(strings);
      expect(store.silencePhone, isFalse);
      await store.setSilencePhone(true);
      expect(FocusLocalStore(strings).silencePhone, isTrue);
      // Never pruned with the legacy plans.
      await store.prunePlans();
      expect(FocusLocalStore(strings).silencePhone, isTrue);
      await store.setSilencePhone(false);
      expect(FocusLocalStore(strings).silencePhone, isFalse);
    });
  });

  group('FocusSilencer', () {
    late FocusHarness h;
    late FakeFocusDnd dnd;
    late bool enabled;
    late FocusSilencer silencer;

    setUp(() {
      h = FocusHarness();
      dnd = FakeFocusDnd();
      enabled = true;
      silencer = FocusSilencer(
        service: h.focus,
        dnd: dnd,
        enabled: () => enabled,
        now: h.clock.call,
      );
    });

    tearDown(() => silencer.dispose());

    Future<void> settle() async {
      await Future<void>.delayed(Duration.zero);
      await silencer.idle;
    }

    test('on app start without a session: turns DND back off', () async {
      await silencer.start();
      expect(dnd.calls, ['disable']);
      expect(dnd.isOn, isFalse);
    });

    test('start → on until the planned end; pause → off; resume → on with '
        'the moved end; finish → off', () async {
      await silencer.start();
      dnd.calls.clear();

      final s = await h.focus.start(timeBlockId: 'b1', date: focusMonday);
      await settle();
      expect(dnd.isOn, isTrue);
      expect(dnd.until, s.plannedEnd);

      h.clock.advance(const Duration(minutes: 10));
      await h.focus.pause();
      await settle();
      expect(dnd.isOn, isFalse);

      h.clock.advance(const Duration(minutes: 5));
      final r = await h.focus.resume();
      await settle();
      expect(dnd.isOn, isTrue);
      expect(dnd.until, r.plannedEnd);
      expect(r.plannedEnd, s.plannedEnd.add(const Duration(minutes: 5)));

      await h.focus.finish();
      await settle();
      expect(dnd.isOn, isFalse);
      expect(dnd.calls, ['enable', 'disable', 'enable', 'disable']);
    });

    test('abandon → off', () async {
      await silencer.start();
      await h.focus.start(timeBlockId: 'b1', date: focusMonday);
      await settle();
      expect(dnd.isOn, isTrue);
      await h.focus.abandon();
      await settle();
      expect(dnd.isOn, isFalse);
    });

    test('reaching the end (refresh after the app was away) → off', () async {
      await silencer.start();
      await h.focus.start(timeBlockId: 'b1', date: focusMonday);
      await settle();
      h.clock.advance(const Duration(hours: 2));
      final done = await h.focus.refresh();
      expect(done?.reachedEnd, isTrue);
      await settle();
      expect(dnd.isOn, isFalse);
    });

    test('a running session found at start (app restarted) → on', () async {
      final s = await h.focus.start(timeBlockId: 'b1', date: focusMonday);
      await silencer.start();
      expect(dnd.calls, ['enable']);
      expect(dnd.until, s.plannedEnd);
    });

    test('a session past its end at start is not silenced', () async {
      await h.focus.start(timeBlockId: 'b1', date: focusMonday);
      h.clock.advance(const Duration(hours: 2));
      await silencer.start();
      expect(dnd.calls, ['disable']);
    });

    test('setting off: never turns DND on', () async {
      enabled = false;
      await silencer.start();
      await h.focus.start(timeBlockId: 'b1', date: focusMonday);
      await settle();
      await h.focus.pause();
      await settle();
      expect(dnd.calls, ['disable']);
      expect(dnd.isOn, isFalse);
    });

    test('setting turned off mid-session → off at the next sync', () async {
      await silencer.start();
      await h.focus.start(timeBlockId: 'b1', date: focusMonday);
      await settle();
      expect(dnd.isOn, isTrue);
      enabled = false;
      await silencer.sync();
      expect(dnd.isOn, isFalse);
    });

    test('no access: asks, but nothing breaks', () async {
      dnd.access = false;
      await silencer.start();
      await h.focus.start(timeBlockId: 'b1', date: focusMonday);
      await settle();
      expect(dnd.isOn, isFalse);
      expect(dnd.calls, ['disable', 'enable']);
    });
  });

  group('MethodChannelFocusDnd', () {
    const channel = MethodChannel(kFocusDndChannel);
    final calls = <MethodCall>[];

    setUp(() {
      calls.clear();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            calls.add(call);
            return switch (call.method) {
              'hasAccess' => true,
              'enable' => 'userDnd',
              'disable' => 'off',
              'openShortcuts' => true,
              _ => null,
            };
          });
    });

    tearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );

    test('sends the planned end in UTC ms and parses the results', () async {
      final dnd = MethodChannelFocusDnd();
      final end = DateTime.utc(2026, 1, 5, 11);
      expect(await dnd.hasAccess(), isTrue);
      expect(await dnd.enable(until: end), FocusDndResult.userDnd);
      expect(await dnd.disable(), FocusDndResult.off);
      expect(await dnd.openShortcuts(), isTrue);
      expect(calls[1].arguments, {'endAtMs': end.millisecondsSinceEpoch});
    });

    test('a missing platform side is not an error', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
      final dnd = MethodChannelFocusDnd();
      expect(await dnd.hasAccess(), isNull);
      expect(
        await dnd.enable(until: DateTime.utc(2026)),
        FocusDndResult.unsupported,
      );
      expect(await dnd.openShortcuts(), isFalse);
    });
  });
}
