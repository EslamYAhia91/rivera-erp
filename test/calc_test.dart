import 'package:flutter_test/flutter_test.dart';
import 'package:rivera_erp/core/calc.dart';
import 'package:rivera_erp/core/models.dart';

Customer cust(String code, String model, DateTime sale, double value, {String rep = 'أحمد'}) => Customer(
      code: code,
      name: 'عميل $code',
      phone: '01000000000',
      model: model,
      serial: 'S$code',
      saleDate: sale,
      installDate: sale,
      saleValue: value,
      rep: rep,
    );

void main() {
  final settings = AppSettings.defaults();
  final today = DateTime(2026, 6, 15);

  test('addMonths يضبط آخر يوم في الشهر', () {
    expect(addMonths(DateTime(2026, 1, 31), 1), DateTime(2026, 2, 28));
    expect(addMonths(DateTime(2026, 11, 15), 3), DateTime(2027, 2, 15));
  });

  test('جدول الصيانة: 22 زيارة والشمعات حسب الموديل', () {
    final c = cust('RV-0001', FilterModels.seven, DateTime(2026, 1, 10), 5000);
    final v = buildVisits(c, settings);
    expect(v.length, 22);
    expect(v.first.id, 'RV-0001-V01');
    expect(v.first.expectedDate, DateTime(2026, 4, 10));
    expect(v[3].candles, contains('السابعة'));
    expect(v.last.expectedDate, DateTime(2031, 1, 10));
  });

  test('المخزون وتكلفة الفلتر وإمكانية التجميع', () {
    final purchases = settings.components
        .map((c) => Purchase('', 1, DateTime(2026, 1, 1), c.name, 10, 100, '', 'نقدي', ''))
        .toList();
    final x = Snapshot(
      settings: settings,
      customers: [cust('RV-0001', FilterModels.five, DateTime(2026, 5, 1), 6000)],
      visits: const [],
      payments: const [],
      expenses: const [],
      purchases: purchases,
      assemblies: [Assembly('', 1, DateTime(2026, 2, 1), FilterModels.five, 4, '')],
      today: today,
    );
    // 5 مراحل = 9 قطع × 100
    expect(x.filterUnitCost(FilterModels.five), 900);
    expect(x.filterUnitCost(FilterModels.seven), 1100);
    expect(x.readyAvailable(FilterModels.five), 3);
    // باقي 6 من كل قطعة مستخدمة
    expect(x.canAssemble(FilterModels.five), 6);
    expect(x.canAssemble(FilterModels.seven), 6);
    expect(x.shortagesFor(FilterModels.five, 7).length, 9);
  });

  test('التحصيل والتأخير والخزينة ومستحقات الموردين', () {
    final c1 = cust('RV-0001', FilterModels.five, DateTime(2026, 4, 1), 6000);
    final c2 = cust('RV-0002', FilterModels.five, DateTime(2026, 6, 10), 4000);
    final x = Snapshot(
      settings: settings,
      customers: [c1, c2],
      visits: const [],
      payments: [
        Payment('', 1, DateTime(2026, 4, 1), 'RV-0001', '', 2000, 'نقدي', '', ''),
        Payment('', 2, DateTime(2026, 6, 10), 'RV-0002', '', 4000, 'نقدي', '', ''),
      ],
      expenses: [
        Expense('', 1, DateTime(2026, 5, 1), 'إيجار', ExpenseGroups.opex, '', '', 1000, 'نقدي', ''),
        Expense('', 2, DateTime(2026, 5, 2), 'أخرى', ExpenseGroups.opex, '', '', 300, creditMethod, ''),
        Expense('', 3, DateTime(2026, 5, 3), supplierSettlementCategory, ExpenseGroups.settlement, '', '', 500, 'نقدي', ''),
      ],
      purchases: [Purchase('', 1, DateTime(2026, 3, 1), 'خزان', 10, 50, '', creditMethod, '')],
      assemblies: const [],
      today: today,
    );
    expect(x.remainingFor(c1), 4000);
    expect(x.balanceStatus(c1), 'متأخر');
    expect(x.balanceStatus(c2), 'مسدد');
    expect(x.totalReceivable, 4000);
    expect(x.treasuryBalance, 6000 - 1000 - 500);
    expect(x.supplierPayables, 500 + 300 - 500);
    final r = x.profit(DateTime(2026, 1, 1), today);
    expect(r.revenue, 10000);
    expect(r.opex, 1300);
  });

  test('حالة الزيارة: متأخرة / مستحقة / قادمة', () {
    Visit v(DateTime d) => Visit(
        id: 'x', customerCode: 'c', customerName: '', phone: '', visitNo: 1, month: 3, expectedDate: d, candles: '');
    final x = Snapshot(
        settings: settings,
        customers: const [],
        visits: const [],
        payments: const [],
        expenses: const [],
        purchases: const [],
        assemblies: const [],
        today: today);
    expect(x.visitState(v(DateTime(2026, 6, 1))), VisitStatus.overdue);
    expect(x.visitState(v(DateTime(2026, 7, 1))), VisitStatus.due);
    expect(x.visitState(v(DateTime(2026, 9, 1))), VisitStatus.upcoming);
  });

  test('التوقع الخطي', () {
    final f = linearForecast([1, 2, 3, 4], [2, 4, 6, 8]);
    expect(f(5), closeTo(10, 1e-9));
  });
}
