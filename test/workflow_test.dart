import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'factory_test.dart';
import 'package:app_echocabin/main.dart';
import 'package:app_echocabin/config.dart';
import 'package:app_echocabin/ui.dart';
import 'package:app_echocabin/wallet.dart';
import 'package:app_echocabin/activity.dart';

Future<void> boot(WidgetTester t, Wallet w) async {
  await initialize(w);
  await t.pumpWidget(Root(w, FakePlay(w)));
  await t.pumpAndSettle();
}

void main() {
  test('Muted, solo and archived levels', () async {
    final w = Wallet(Memory());
    final v = [25, 50, 75, 100, 0, 0];
    expect(gains(v, {1}, -1), [.25, 0, .75, 1, 0, 0]);
    expect(gains(v, {}, 1), [0, .5, 0, 0, 0, 0]);
    expect(await archive(w, v, 'A'), true);
    expect(await archive(w, v, 'B'), false);
    expect(w.coins, 2);
  });
  testWidgets('Switch scene and restore a saved mix', (t) async {
    final w = Wallet(Memory());
    await boot(t, w);
    await tap(t, find.text('Dusk'));
    expect(w.value('levels'), scenes['Dusk']);
    await tap(t, find.byTooltip('Save'));
    await t.enterText(find.byType(TextField), 'Late');
    await tap(t, find.text('Save mix'));
    expect(w.coins, 2);
    await t.pumpWidget(const SizedBox());
    await boot(t, Wallet(w.box));
    await tap(t, find.text('Cove'));
    await tap(t, find.byTooltip('Library'));
    await tap(t, find.text('Late'));
    expect(w.value('levels'), scenes['Dusk']);
  });
  testWidgets(
    'Use each Shop option from a compact phone, return to home and reset',
    (t) async {
      t.view.physicalSize = const Size(360, 640);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final w = Wallet(Memory());
      await w.deliver(packs.keys.last, 'test');

      await boot(t, w);
      for (final item in Item.values) {
        await tap(t, find.byTooltip('Shop'));
        final section = switch (item.category) {
          Category.theme => 'Colors',
          Category.skin => 'Faders',
          Category.wallpaper => 'Scenes',
          Category.tools => 'Tools',
        };
        await tap(t, find.text(section));
        final button = find.byKey(ValueKey(item.name));
        if (button.evaluate().isEmpty) {
          await t.scrollUntilVisible(
            button,
            110,
            scrollable: find.byType(Scrollable).last,
          );
        }
        await tap(t, button);
        expect(w.active(item), true);
        await t.pageBack();
        await t.pumpAndSettle();
        expect(
          Theme.of(t.element(find.byType(Home))).colorScheme.primary,
          w.tone,
        );
        if (item.category == Category.wallpaper) expect(w.tint, isNotNull);
        if (item == Item.twice) expect(w.multiplier, 2);

        if (item.category == Category.skin) {
          expect(
            t.widget<Slider>(find.byKey(const Key('fader0'))).activeColor,
            item == Item.first
                ? const Color(0xff50eae5)
                : item == Item.second
                ? const Color(0xffff8973)
                : gold,
          );
        }
        if (item == Item.toolA) expect(find.text('32%'), findsOneWidget);
        if (item == Item.toolB) {
          expect(find.byTooltip('Solo Rain'), findsOneWidget);
        }
        if (item == Item.toolC) {
          await tap(t, find.text('Timer'));
          expect(find.text('90 min'), findsOneWidget);
          await tap(t, find.text('Off'));
        }
      }
      await w.resetLook();
      await t.pumpAndSettle();
      expect(w.tint, isNull);
      t.view.physicalSize = const Size(640, 320);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    },
  );
}
