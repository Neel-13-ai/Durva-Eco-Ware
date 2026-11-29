import 'package:durvaeco/app/theme/app_theme.dart';
import 'package:durvaeco/shared/widgets/app_top_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('AppTopBar keeps Warehouses & Locations single-line on 320px width', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var tapped = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          appBar: AppTopBar(
            title: 'Warehouses & Locations',
            leading: const BackButton(),
            actions: [
              AppTopBarAddAction(
                onPressed: () => tapped = true,
                tooltip: 'Add Warehouse',
              ),
            ],
          ),
          body: const SizedBox.shrink(),
        ),
      ),
    );

    expect(tester.takeException(), isNull);

    final titleText = tester.widget<Text>(find.text('Warehouses & Locations'));
    expect(titleText.maxLines, 1);
    expect(titleText.overflow, TextOverflow.ellipsis);
    expect(titleText.style?.fontSize, 18.0);

    // Ensure AppTopBar renders at standard 56px toolbar height and single line.
    final appBarSize = tester.getSize(find.byType(AppTopBar));
    expect(appBarSize.height, kToolbarHeight);

    final titleSize = tester.getSize(find.text('Warehouses & Locations'));
    expect(titleSize.height, lessThan(30.0));

    // Ensure action button meets 48x48 accessible touch target.
    final iconButtonSize = tester.getSize(find.byType(IconButton).last);
    expect(iconButtonSize.width, greaterThanOrEqualTo(48.0));
    expect(iconButtonSize.height, greaterThanOrEqualTo(48.0));

    await tester.tap(find.byTooltip('Add Warehouse'));
    expect(tapped, isTrue);
  });

  testWidgets('AppTopBar expands to 64px cleanly when subtitle is provided', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: const Scaffold(
          appBar: AppTopBar(
            title: 'Warehouses & Locations',
            subtitle: 'Plant & Storage Master',
          ),
          body: SizedBox.shrink(),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('Plant & Storage Master'), findsOneWidget);
    expect(tester.getSize(find.byType(AppTopBar)).height, 64.0);
  });
}
