import 'dart:math' as math;

import 'models.dart';

/// كل الحسابات اللي كانت معادلات في الشيت — دوال نقية بدون Firebase عشان تتختبر بسهولة.
class Snapshot {
  final AppSettings settings;
  final List<Customer> customers;
  final List<Visit> visits;
  final List<Payment> payments;
  final List<Expense> expenses;
  final List<Purchase> purchases;
  final List<Assembly> assemblies;
  final DateTime today;

  Snapshot({
    required this.settings,
    required this.customers,
    required this.visits,
    required this.payments,
    required this.expenses,
    required this.purchases,
    required this.assemblies,
    DateTime? today,
  }) : today = dateOnly(today ?? DateTime.now());

  List<Customer> get activeCustomers => customers.where((c) => c.isActive).toList();

  // -------------------------------------------------------------- المخزون

  /// متوسط سعر الوحدة لكل قطعة (إجمالي قيمة المشتريات ÷ إجمالي الكمية)
  double avgUnitPrice(String component) {
    double q = 0, t = 0;
    for (final p in purchases.where((p) => p.component == component)) {
      q += p.qty;
      t += p.total;
    }
    return q == 0 ? 0 : t / q;
  }

  double partPurchased(String component) => purchases
      .where((p) => p.component == component)
      .fold(0.0, (s, p) => s + p.qty);

  double partConsumed(Component c) => assemblies.fold(
      0.0, (s, a) => s + a.count * c.qtyFor(a.model));

  double partRemaining(Component c) => partPurchased(c.name) - partConsumed(c);

  /// كم فلتر من الموديل ممكن يتجمع من القطع المتبقية
  int canAssemble(String model) {
    int? best;
    for (final c in settings.components) {
      final need = c.qtyFor(model);
      if (need <= 0) continue;
      final n = (partRemaining(c) / need).floor();
      best = best == null ? n : math.min(best, n);
    }
    return math.max(0, best ?? 0);
  }

  int partEnoughFor(Component c, String model) {
    final need = c.qtyFor(model);
    if (need <= 0) return -1; // غير مستخدمة في الموديل
    return math.max(0, (partRemaining(c) / need).floor());
  }

  /// تكلفة الفلتر = مجموع (كمية القطعة × متوسط سعرها)
  double filterUnitCost(String model) => settings.components
      .fold(0.0, (s, c) => s + c.qtyFor(model) * avgUnitPrice(c.name));

  int assembled(String model) => assemblies
      .where((a) => a.model == model)
      .fold(0, (s, a) => s + a.count);

  int sold(String model) => activeCustomers.where((c) => c.model == model).length;

  int readyAvailable(String model) => assembled(model) - sold(model);

  double readyValue(String model) =>
      math.max(0, readyAvailable(model)) * filterUnitCost(model);

  double partsValue() => settings.components.fold(
      0.0, (s, c) => s + math.max(0, partRemaining(c)) * avgUnitPrice(c.name));

  double inventoryValue() =>
      partsValue() + FilterModels.all.fold(0.0, (s, m) => s + readyValue(m));

  List<Component> lowStockParts() => settings.components
      .where((c) => partRemaining(c) < settings.lowStockThreshold)
      .toList();

  /// القطع الناقصة لتجميع عدد معيّن من موديل (للتحقق قبل التجميع)
  Map<String, double> shortagesFor(String model, int count) {
    final out = <String, double>{};
    for (final c in settings.components) {
      final need = c.qtyFor(model) * count;
      final have = partRemaining(c);
      if (need > have) out[c.name] = need - have;
    }
    return out;
  }

  // -------------------------------------------------------------- التحصيل

  double collectedFor(String code) => payments
      .where((p) => p.customerCode == code)
      .fold(0.0, (s, p) => s + p.amount);

  double remainingFor(Customer c) => c.saleValue - collectedFor(c.code);

  int daysSinceSale(Customer c) => today.difference(dateOnly(c.saleDate)).inDays;

  String balanceStatus(Customer c) {
    final rem = remainingFor(c);
    if (rem <= 0.0001) return 'مسدد';
    if (daysSinceSale(c) > settings.collectionGraceDays) return 'متأخر';
    return collectedFor(c.code) > 0 ? 'مسدد جزئيًا' : 'لم يُسدد';
  }

  double get totalSales => activeCustomers.fold(0.0, (s, c) => s + c.saleValue);

  double get totalCollected => payments.fold(0.0, (s, p) => s + p.amount);

  double get totalReceivable => activeCustomers.fold(
      0.0, (s, c) => s + math.max(0, remainingFor(c)));

  List<Customer> get lateCustomers =>
      activeCustomers.where((c) => balanceStatus(c) == 'متأخر').toList();

  List<Customer> customersByDebt() {
    final l = activeCustomers.toList();
    l.sort((a, b) => remainingFor(b).compareTo(remainingFor(a)));
    return l;
  }

  // -------------------------------------------------------------- الخزينة

  /// المدفوعات الفعلية (غير الآجل): المصروفات + مشتريات القطع
  double paidOut({DateTime? from, DateTime? to}) {
    bool inRange(DateTime d) => _inRange(d, from, to);
    final e = expenses
        .where((x) => x.method != creditMethod && inRange(x.date))
        .fold(0.0, (s, x) => s + x.amount);
    final p = purchases
        .where((x) => x.method != creditMethod && inRange(x.date))
        .fold(0.0, (s, x) => s + x.total);
    return e + p;
  }

  double collectedIn({DateTime? from, DateTime? to}) => payments
      .where((p) => _inRange(p.date, from, to))
      .fold(0.0, (s, p) => s + p.amount);

  double get treasuryBalance =>
      settings.openingBalance + collectedIn() - paidOut();

  /// مستحقات الموردين = مشتريات ومصروفات آجلة − سداد مستحقات الموردين
  double get supplierPayables {
    final creditPurchases = purchases
        .where((p) => p.method == creditMethod)
        .fold(0.0, (s, p) => s + p.total);
    final creditExpenses = expenses
        .where((e) => e.method == creditMethod && e.category != supplierSettlementCategory)
        .fold(0.0, (s, e) => s + e.amount);
    final settled = expenses
        .where((e) => e.category == supplierSettlementCategory && e.method != creditMethod)
        .fold(0.0, (s, e) => s + e.amount);
    return creditPurchases + creditExpenses - settled;
  }

  /// آخر 12 شهر بما فيهم الشهر الحالي
  List<DateTime> last12Months() => List.generate(
      12, (i) => DateTime(today.year, today.month - 11 + i, 1));

  List<MonthFlow> treasuryMonthly() {
    final months = last12Months();
    final out = <MonthFlow>[];
    // رصيد بداية أول شهر
    double running = settings.openingBalance +
        collectedIn(to: months.first.subtract(const Duration(days: 1))) -
        paidOut(to: months.first.subtract(const Duration(days: 1)));
    for (final m in months) {
      final end = DateTime(m.year, m.month + 1, 0);
      final inn = collectedIn(from: m, to: end);
      final outt = paidOut(from: m, to: end);
      running += inn - outt;
      out.add(MonthFlow(m, inn, outt, running));
    }
    return out;
  }

  // -------------------------------------------------------------- الأرباح

  ProfitReport profit(DateTime from, DateTime to) {
    final sales = activeCustomers.where((c) => _inRange(c.saleDate, from, to)).toList();
    final revenue = sales.fold(0.0, (s, c) => s + c.saleValue);
    final goodsCost = sales.fold(0.0, (s, c) => s + filterUnitCost(c.model));
    final exp = expenses.where((e) => _inRange(e.date, from, to)).toList();
    double sumGroup(String g) =>
        exp.where((e) => e.group == g).fold(0.0, (s, e) => s + e.amount);
    final cogsExp = sumGroup(ExpenseGroups.cogs);
    final cogs = goodsCost + cogsExp;
    final opex = sumGroup(ExpenseGroups.opex);
    final byCat = <String, double>{};
    for (final e in exp) {
      byCat[e.category] = (byCat[e.category] ?? 0) + e.amount;
    }
    final sortedCats = byCat.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return ProfitReport(
      revenue: revenue,
      cogs: cogs,
      opex: opex,
      totalExpenses: exp.fold(0.0, (s, e) => s + e.amount),
      expenseCount: exp.length,
      stockPurchases: sumGroup(ExpenseGroups.stock) +
          purchases.where((p) => _inRange(p.date, from, to)).fold(0.0, (s, p) => s + p.total),
      byCategory: sortedCats,
    );
  }

  List<MonthProfit> profitMonthly() => last12Months().map((m) {
        final r = profit(m, DateTime(m.year, m.month + 1, 0));
        return MonthProfit(m, r.revenue, r.cogs + r.opex);
      }).toList();

  // -------------------------------------------------------------- الصيانة

  String visitState(Visit v) {
    if (v.isDone) return VisitStatus.done;
    if (v.isCancelled) return VisitStatus.cancelled;
    final d = dateOnly(v.expectedDate);
    if (d.isBefore(today)) return VisitStatus.overdue;
    if (!d.isAfter(today.add(Duration(days: settings.alertDays)))) return VisitStatus.due;
    return VisitStatus.upcoming;
  }

  int daysLate(Visit v) {
    final d = today.difference(dateOnly(v.expectedDate)).inDays;
    return d > 0 ? d : 0;
  }

  List<Visit> get openVisits =>
      visits.where((v) => !v.isDone && !v.isCancelled).toList();

  List<Visit> get overdueVisits =>
      openVisits.where((v) => visitState(v) == VisitStatus.overdue).toList();

  List<Visit> get dueVisits =>
      openVisits.where((v) => visitState(v) == VisitStatus.due).toList();

  /// الزيارات المطلوب متابعتها (متأخرة + مستحقة) مرتبة بالموعد
  List<Visit> get followUpVisits {
    final l = openVisits
        .where((v) {
          final s = visitState(v);
          return s == VisitStatus.overdue || s == VisitStatus.due;
        })
        .toList();
    l.sort((a, b) => a.expectedDate.compareTo(b.expectedDate));
    return l;
  }

  List<Customer> warrantiesEndingWithin(int days) {
    final limit = today.add(Duration(days: days));
    final l = activeCustomers.where((c) {
      final end = c.warrantyEnd(settings.warrantyMonths);
      return !end.isBefore(today) && !end.isAfter(limit);
    }).toList();
    l.sort((a, b) => a
        .warrantyEnd(settings.warrantyMonths)
        .compareTo(b.warrantyEnd(settings.warrantyMonths)));
    return l;
  }

  String warrantyStatus(Customer c) =>
      c.warrantyEnd(settings.warrantyMonths).isBefore(today) ? 'منتهي' : 'ساري';

  // -------------------------------------------------------------- تقارير الإدارة

  List<ProductRow> productProfitability(DateTime from, DateTime to) {
    return FilterModels.all.map((m) {
      final s = activeCustomers.where((c) => c.model == m && _inRange(c.saleDate, from, to));
      final count = s.length;
      final rev = s.fold(0.0, (a, c) => a + c.saleValue);
      final unit = filterUnitCost(m);
      return ProductRow(m, count, rev, unit, unit * count);
    }).toList();
  }

  List<RepRow> repPerformance(DateTime from, DateTime to) {
    final map = <String, RepRow>{};
    for (final c in activeCustomers.where((c) => _inRange(c.saleDate, from, to))) {
      final key = c.rep.isEmpty ? 'بدون مندوب' : c.rep;
      final r = map.putIfAbsent(key, () => RepRow(key));
      r.count++;
      r.revenue += c.saleValue;
      r.collected += collectedFor(c.code);
    }
    final l = map.values.toList()..sort((a, b) => b.revenue.compareTo(a.revenue));
    return l;
  }

  List<MapEntry<String, int>> technicianInstalls(DateTime from, DateTime to) {
    final m = <String, int>{};
    for (final c in activeCustomers.where((c) => _inRange(c.installDate, from, to))) {
      final k = c.technician.isEmpty ? 'غير محدد' : c.technician;
      m[k] = (m[k] ?? 0) + 1;
    }
    return m.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  }

  List<TechVisitsRow> technicianVisits(DateTime from, DateTime to) {
    final m = <String, TechVisitsRow>{};
    for (final v in visits.where(
        (v) => v.isDone && v.actualDate != null && _inRange(v.actualDate!, from, to))) {
      final k = v.technician.isEmpty ? 'غير محدد' : v.technician;
      final r = m.putIfAbsent(k, () => TechVisitsRow(k));
      r.count++;
      r.cost += v.cost;
    }
    return m.values.toList()..sort((a, b) => b.count.compareTo(a.count));
  }

  /// مبيعات كل شهر في آخر 12 شهر (وحدات وإيراد)
  List<MonthSales> salesMonthly() => last12Months().map((m) {
        final end = DateTime(m.year, m.month + 1, 0);
        final s = activeCustomers.where((c) => _inRange(c.saleDate, m, end));
        return MonthSales(m, s.length, s.fold(0.0, (a, c) => a + c.saleValue));
      }).toList();

  /// توقعات 3 شهور بالاتجاه الخطي (زي FORECAST/TREND في الشيت)
  List<MonthSales> forecast3() {
    final hist = salesMonthly();
    final xs = List.generate(hist.length, (i) => (i + 1).toDouble());
    final units = linearForecast(xs, hist.map((e) => e.units.toDouble()).toList());
    final rev = linearForecast(xs, hist.map((e) => e.revenue).toList());
    return List.generate(3, (i) {
      final x = (hist.length + i + 1).toDouble();
      final m = DateTime(today.year, today.month + 1 + i, 1);
      return MonthSales(m, math.max(0, units(x)).round(), math.max(0, rev(x)));
    });
  }

  int get forecastUnits3 => forecast3().fold(0, (s, m) => s + m.units);

  int get readyTotal =>
      FilterModels.all.fold(0, (s, m) => s + math.max(0, readyAvailable(m)));

  int get requiredToAssemble => math.max(0, forecastUnits3 - readyTotal);

  // -------------------------------------------------------------- لوحة الإدارة

  List<Alert> alerts() {
    final out = <Alert>[];
    for (final m in FilterModels.all) {
      if (readyAvailable(m) <= 0) {
        out.add(Alert(true, 'نفد مخزون فلتر $m الجاهز'));
      }
    }
    final low = lowStockParts();
    if (low.isNotEmpty) {
      out.add(Alert(true, '${low.length} قطعة أقل من حد التنبيه — راجع المخزون'));
    }
    final od = overdueVisits.length;
    out.add(od > 0
        ? Alert(true, '$od صيانة متأخرة — راجع خدمة العملاء')
        : Alert(false, 'لا توجد صيانات متأخرة'));
    final late = lateCustomers.length;
    out.add(late > 0
        ? Alert(true, '$late عميل متأخر في السداد')
        : Alert(false, 'لا يوجد تأخر في التحصيل'));
    out.add(treasuryBalance >= 0
        ? Alert(false, 'رصيد الخزينة موجب')
        : Alert(true, 'رصيد الخزينة سالب'));
    out.add(Alert(false,
        'توقعات 3 شهور: $forecastUnits3 فلتر — المطلوب تجميعه: $requiredToAssemble فلتر',
        info: true));
    return out;
  }

  double salesInMonth(DateTime m) => activeCustomers
      .where((c) => c.saleDate.year == m.year && c.saleDate.month == m.month)
      .fold(0.0, (s, c) => s + c.saleValue);

  double collectedInMonth(DateTime m) => payments
      .where((p) => p.date.year == m.year && p.date.month == m.month)
      .fold(0.0, (s, p) => s + p.amount);
}

bool _inRange(DateTime d, DateTime? from, DateTime? to) {
  final x = dateOnly(d);
  if (from != null && x.isBefore(dateOnly(from))) return false;
  if (to != null && x.isAfter(dateOnly(to))) return false;
  return true;
}

/// انحدار خطي بسيط: يرجّع دالة y = a + b·x
double Function(double) linearForecast(List<double> xs, List<double> ys) {
  final n = xs.length;
  if (n == 0) return (_) => 0;
  final mx = xs.reduce((a, b) => a + b) / n;
  final my = ys.reduce((a, b) => a + b) / n;
  double num = 0, den = 0;
  for (var i = 0; i < n; i++) {
    num += (xs[i] - mx) * (ys[i] - my);
    den += (xs[i] - mx) * (xs[i] - mx);
  }
  final b = den == 0 ? 0.0 : num / den;
  final a = my - b * mx;
  return (x) => a + b * x;
}

/// يولّد جدول زيارات الصيانة لعميل جديد حسب خطة الإعدادات
List<Visit> buildVisits(Customer c, AppSettings s) => s.plan
    .map((p) => Visit(
          id: '${c.code}-V${p.visit.toString().padLeft(2, '0')}',
          customerCode: c.code,
          customerName: c.name,
          phone: c.phone,
          repEmail: c.repEmail,
          visitNo: p.visit,
          month: p.month,
          expectedDate: addMonths(c.installDate, p.month),
          candles: c.model == FilterModels.five ? p.candles5 : p.candles7,
        ))
    .toList();

class MonthFlow {
  final DateTime month;
  final double inflow, outflow, endBalance;
  MonthFlow(this.month, this.inflow, this.outflow, this.endBalance);
  double get net => inflow - outflow;
}

class MonthProfit {
  final DateTime month;
  final double sales, costs;
  MonthProfit(this.month, this.sales, this.costs);
  double get net => sales - costs;
}

class MonthSales {
  final DateTime month;
  final int units;
  final double revenue;
  MonthSales(this.month, this.units, this.revenue);
}

class ProfitReport {
  final double revenue, cogs, opex, totalExpenses, stockPurchases;
  final int expenseCount;
  final List<MapEntry<String, double>> byCategory;
  ProfitReport({
    required this.revenue,
    required this.cogs,
    required this.opex,
    required this.totalExpenses,
    required this.expenseCount,
    required this.stockPurchases,
    required this.byCategory,
  });
  double get gross => revenue - cogs;
  double get net => gross - opex;
  double get grossMargin => revenue == 0 ? 0 : gross / revenue;
  double get netMargin => revenue == 0 ? 0 : net / revenue;
}

class ProductRow {
  final String model;
  final int count;
  final double revenue, unitCost, totalCost;
  ProductRow(this.model, this.count, this.revenue, this.unitCost, this.totalCost);
  double get gross => revenue - totalCost;
  double get margin => revenue == 0 ? 0 : gross / revenue;
}

class RepRow {
  final String rep;
  int count = 0;
  double revenue = 0, collected = 0;
  RepRow(this.rep);
  double get remaining => revenue - collected;
}

class TechVisitsRow {
  final String tech;
  int count = 0;
  double cost = 0;
  TechVisitsRow(this.tech);
}

class Alert {
  final bool warning;
  final bool info;
  final String text;
  Alert(this.warning, this.text, {this.info = false});
}
