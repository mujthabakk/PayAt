import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:payat/data/repository.dart';
import 'package:payat/main.dart';
import 'package:payat/models/payment.dart';
import 'package:payat/services/report_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('login, add entry, see totals', (t) async {
    t.view.physicalSize = const Size(1400, 900);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);

    final repo = await DemoRepository.create();
    await t.pumpWidget(PayAtApp(repo: repo));
    await t.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);

    // Wrong password is rejected.
    await t.enterText(find.byType(TextFormField).at(0), 'admin@gmail.com');
    await t.enterText(find.byType(TextFormField).at(1), 'wrong');
    await t.tap(find.text('Sign in'));
    await t.pumpAndSettle(const Duration(seconds: 1));
    expect(find.text('Wrong email or password.'), findsOneWidget);

    await t.enterText(find.byType(TextFormField).at(1), 'admin@123##2');
    await t.tap(find.text('Sign in'));
    await t.pumpAndSettle(const Duration(seconds: 1));
    expect(find.text('ADMIN'), findsOneWidget);
    expect(find.text('No entries yet'), findsOneWidget);

    // Add an entry with the + button.
    await t.tap(find.text('Add entry').first);
    await t.pumpAndSettle();
    expect(find.text('New entry'), findsOneWidget);
    final fields = find.byType(TextFormField);
    await t.enterText(fields.at(1), 'Ravi Kumar');
    await t.enterText(fields.at(2), '9876543210');
    await t.enterText(fields.at(3), '1500');
    await t.tap(find.text('UPI'));
    await t.tap(find.widgetWithText(FilledButton, 'Add entry').last);
    await t.pumpAndSettle();

    expect(find.text('Ravi Kumar'), findsWidgets);
    expect(find.textContaining('1,500.00'), findsWidgets);
  });

  test('stats and PDF', () async {
    final now = DateTime.now();
    Payment p(int sn, String phone, double amt, String mode) => Payment(
        id: '$sn', sn: sn, name: 'P$sn', phone: phone, amount: amt,
        mode: mode, createdAt: now, createdBy: 'u', createdByEmail: 'e');
    final list = [
      p(1, '111', 100, 'Cash'),
      p(2, '222', 250.5, 'UPI'),
      p(3, '111', 50, 'Cash'),
    ];
    final s = PaymentStats.from(list);
    expect(s.total, 400.5);
    expect(s.entries, 3);
    expect(s.persons, 2);
    expect(s.byMode['Cash'], 150);
    final bytes = await ReportService.buildPdf(
        payments: list, period: 'All time', generatedBy: 'admin@gmail.com');
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    expect(ReportService.csv(list).split('\n').first,
        'S.No,Name,Phone,Amount,Payment Mode,Date,Note');
  });
}
