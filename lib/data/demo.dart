import 'dart:math';

import '../core/calc.dart';
import '../core/models.dart';
import 'store.dart';

/// بيانات تجريبية للمعاينة فقط (تشغيل:  flutter run --dart-define=DEMO=true)
void seedDemo(Store s) {
  final r = Random(7);
  final now = DateTime.now();
  final settings = AppSettings.defaults();
  s.settings = settings;
  s.users = const [
    AppUser('manager@rivera.demo', 'المدير', Roles.manager, true),
    AppUser('acc@rivera.demo', 'حسابات', Roles.accounts, true),
    AppUser('admin@rivera.demo', 'أدمن مبيعات', Roles.salesAdmin, true),
    AppUser('rep1@rivera.demo', 'محمد علي', Roles.sales, true),
    AppUser('rep2@rivera.demo', 'أحمد سمير', Roles.sales, true),
  ];
  final reps = s.users.where((u) => u.isSales).toList();
  const names = ['محمود حسن', 'سارة إبراهيم', 'خالد عبد الله', 'منى أحمد', 'ياسر فؤاد', 'هبة محمد',
    'عمرو سعيد', 'نهى كمال', 'طارق يوسف', 'إيمان رضا', 'حسام مصطفى', 'دينا عادل'];
  const govs = ['القاهرة', 'الجيزة', 'الإسكندرية', 'القليوبية', 'الشرقية'];
  const techs = ['فني: سامح', 'فني: وليد', 'فني: كريم'];

  var pNo = 1, eNo = 1;
  // مشتريات القطع
  for (final c in settings.components) {
    final price = 40.0 + r.nextInt(300);
    s.purchases.add(Purchase('p$pNo', pNo++, DateTime(now.year, now.month - 10, 5), c.name, 60, price,
        'مورد القاهرة', r.nextBool() ? 'نقدي' : creditMethod, ''));
  }
  s.assemblies.addAll([
    Assembly('a1', 1, DateTime(now.year, now.month - 9, 1), FilterModels.five, 25, ''),
    Assembly('a2', 2, DateTime(now.year, now.month - 9, 2), FilterModels.seven, 20, ''),
  ]);

  for (var i = 0; i < 38; i++) {
    var sale = DateTime(now.year, now.month - 11 + (i * 12 ~/ 38), 1 + r.nextInt(27));
    if (sale.isAfter(now)) sale = DateTime(now.year, now.month, now.day);
    final model = r.nextInt(3) == 0 ? FilterModels.seven : FilterModels.five;
    final rep = reps[r.nextInt(reps.length)];
    final c = Customer(
      code: 'RV-${(i + 1).toString().padLeft(4, '0')}',
      name: names[i % names.length],
      phone: '010${(10000000 + r.nextInt(89999999))}',
      governorate: govs[r.nextInt(govs.length)],
      city: 'مدينة نصر',
      model: model,
      serial: 'SN${100200 + i}',
      saleDate: sale,
      installDate: sale.add(const Duration(days: 2)),
      rep: rep.name,
      repEmail: rep.email,
      technician: techs[r.nextInt(techs.length)],
      saleValue: model == FilterModels.five ? 6500 : 8500,
    );
    s.customers.add(c);
    final paid = r.nextInt(3);
    if (paid > 0) {
      s.payments.add(Payment('pay$i', s.payments.length + 1, sale, c.code, c.name,
          paid == 2 ? c.saleValue : c.saleValue / 2, 'نقدي', '', c.repEmail));
    }
    for (final v in buildVisits(c, settings)) {
      final past = v.expectedDate.isBefore(now.subtract(const Duration(days: 20)));
      s.visits.add(past && r.nextInt(4) != 0
          ? Visit(
              id: v.id,
              customerCode: v.customerCode,
              customerName: v.customerName,
              phone: v.phone,
              repEmail: v.repEmail,
              visitNo: v.visitNo,
              month: v.month,
              expectedDate: v.expectedDate,
              candles: v.candles,
              contactStatus: 'تم التواصل',
              status: VisitStatus.done,
              actualDate: v.expectedDate.add(const Duration(days: 3)),
              candlesChanged: v.candles,
              technician: techs[r.nextInt(techs.length)],
              cost: 150,
            )
          : v);
    }
  }
  for (var m = 0; m < 12; m++) {
    for (final e in [('رواتب', 12000.0), ('إيجار', 4000.0), ('إعلانات وتسويق', 1500.0 + r.nextInt(2000))]) {
      s.expenses.add(Expense('e$eNo', eNo++, DateTime(now.year, now.month - 11 + m, 1), e.$1,
          settings.groupOf(e.$1), e.$1, '', e.$2, 'نقدي', ''));
    }
  }
  s.settings = AppSettings.fromMap(settings.toMap()..['openingBalance'] = 50000);
  if (s.me!.isSales) {
    // نفس فلترة Firestore للمندوب: عملاؤه فقط
    final e = s.me!.email;
    s.customers.removeWhere((c) => c.repEmail != e);
    s.payments.removeWhere((p) => p.repEmail != e);
    s.visits.removeWhere((v) => v.repEmail != e);
  }
  s.customers.sort((a, b) => b.saleDate.compareTo(a.saleDate));
  s.payments.sort((a, b) => b.number.compareTo(a.number));
  s.expenses.sort((a, b) => b.number.compareTo(a.number));
}

AppUser demoUser(String role) => AppUser(
    role == Roles.sales ? 'rep1@rivera.demo' : 'manager@rivera.demo',
    role == Roles.sales ? 'محمد علي' : 'المدير',
    role,
    true);
