import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/calc.dart';
import '../shell.dart';
import '../widgets.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = storeOf(context);
    final x = s.snap;
    final now = DateTime.now();
    final m = DateTime(now.year, now.month, 1);
    final profit = x.profit(DateTime(now.year, 1, 1), now);
    return PageScaffold(title: '🏢 لوحة الإدارة', children: [
      KpiGrid([
        Kpi('مبيعات الشهر الحالي', money(x.salesInMonth(m)), Icons.shopping_cart),
        Kpi('تحصيلات الشهر الحالي', money(x.collectedInMonth(m)), Icons.payments, Colors.green),
        Kpi('المتبقي لدى العملاء', money(x.totalReceivable), Icons.pending_actions, Colors.orange),
        Kpi('رصيد الخزينة', money(x.treasuryBalance), Icons.account_balance,
            x.treasuryBalance < 0 ? Colors.red : Colors.teal),
        Kpi('صافي الربح (من أول السنة)', money(profit.net), Icons.trending_up,
            profit.net < 0 ? Colors.red : Colors.green),
        Kpi('إجمالي العملاء', numF(x.activeCustomers.length), Icons.groups),
        Kpi('فلاتر جاهزة بالمخزن', numF(x.readyTotal), Icons.inventory_2),
        Kpi('قيمة المخزون', money(x.inventoryValue()), Icons.warehouse),
        Kpi('صيانات متأخرة', numF(x.overdueVisits.length), Icons.warning_amber, Colors.red),
        Kpi('صيانات مستحقة', numF(x.dueVisits.length), Icons.event, Colors.orange),
        Kpi('مستحقات موردين', money(x.supplierPayables), Icons.local_shipping),
        Kpi('ضمانات تنتهي خلال 60 يومًا', numF(x.warrantiesEndingWithin(60).length),
            Icons.verified_user),
      ]),
      Section(title: 'تنبيهات وقرارات', child: AlertsList(x.alerts())),
      Section(title: 'المبيعات مقابل التكاليف (آخر 12 شهرًا)', child: MonthlyBars(x.profitMonthly())),
      const Section(title: 'وصول سريع', child: QuickLinks()),
    ]);
  }
}

class AlertsList extends StatelessWidget {
  final List<Alert> alerts;
  const AlertsList(this.alerts, {super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: alerts
          .map((a) => ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  a.info
                      ? Icons.insights
                      : a.warning
                          ? Icons.warning_amber_rounded
                          : Icons.check_circle,
                  color: a.info
                      ? Colors.blue
                      : a.warning
                          ? Colors.orange.shade800
                          : Colors.green,
                ),
                title: Text(a.text),
              ))
          .toList(),
    );
  }
}

class QuickLinks extends StatelessWidget {
  const QuickLinks({super.key});

  @override
  Widget build(BuildContext context) {
    final nav = ShellNav.of(context);
    final p = storeOf(context).perms;
    final items = navItems.where((i) => i.allowed(p) && i.group != 'الرئيسية').toList();
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: items
          .map((i) => ActionChip(
                avatar: Icon(i.icon, size: 18),
                label: Text(i.title),
                onPressed: () => nav?.go(i.title),
              ))
          .toList(),
    );
  }
}

class MonthlyBars extends StatelessWidget {
  final List<MonthProfit> data;
  const MonthlyBars(this.data, {super.key});

  @override
  Widget build(BuildContext context) {
    final maxY = data.fold<double>(0, (m, e) => [m, e.sales, e.costs].reduce((a, b) => a > b ? a : b));
    return Column(children: [
      SizedBox(
        height: 220,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: BarChart(BarChartData(
            maxY: maxY == 0 ? 10 : maxY * 1.15,
            gridData: const FlGridData(drawVerticalLine: false),
            borderData: FlBorderData(show: false),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(),
              rightTitles: const AxisTitles(),
              leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 52)),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  getTitlesWidget: (v, meta) => Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text('${data[v.toInt()].month.month}', style: const TextStyle(fontSize: 11)),
                  ),
                ),
              ),
            ),
            barGroups: [
              for (var i = 0; i < data.length; i++)
                BarChartGroupData(x: i, barsSpace: 2, barRods: [
                  BarChartRodData(toY: data[i].sales, color: Colors.teal, width: 7),
                  BarChartRodData(toY: data[i].costs, color: Colors.orange, width: 7),
                ]),
            ],
          )),
        ),
      ),
      const SizedBox(height: 8),
      const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        _Legend(Colors.teal, 'المبيعات'),
        SizedBox(width: 16),
        _Legend(Colors.orange, 'التكلفة والمصروفات'),
      ]),
    ]);
  }
}

class _Legend extends StatelessWidget {
  final Color c;
  final String t;
  const _Legend(this.c, this.t);
  @override
  Widget build(BuildContext context) => Row(children: [
        Container(width: 12, height: 12, color: c),
        const SizedBox(width: 6),
        Text(t, style: const TextStyle(fontSize: 12)),
      ]);
}

/// الشاشة الرئيسية لغير المدير (حسابات / أدمن مبيعات / مندوب)
class MyHomeScreen extends StatelessWidget {
  const MyHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = storeOf(context);
    final x = s.snap;
    final p = s.perms;
    final now = DateTime.now();
    final m = DateTime(now.year, now.month, 1);
    final kpis = <Kpi>[];
    if (p.rep) {
      final mine = x.activeCustomers;
      kpis.addAll([
        Kpi('مبيعاتي هذا الشهر', money(x.salesInMonth(m)), Icons.shopping_cart),
        Kpi('عدد عملائي', numF(mine.length), Icons.groups),
        Kpi('فلاتر بعتها هذا الشهر',
            numF(mine.where((c) => c.saleDate.year == m.year && c.saleDate.month == m.month).length),
            Icons.water_drop),
        Kpi('المتبقي لدى عملائي', money(x.totalReceivable), Icons.pending_actions, Colors.orange),
      ]);
    }
    if (p.acc) {
      kpis.addAll([
        Kpi('تحصيلات الشهر الحالي', money(x.collectedInMonth(m)), Icons.payments, Colors.green),
        Kpi('المتبقي لدى العملاء', money(x.totalReceivable), Icons.pending_actions, Colors.orange),
        Kpi('رصيد الخزينة', money(x.treasuryBalance), Icons.account_balance),
        Kpi('مستحقات موردين', money(x.supplierPayables), Icons.local_shipping),
        Kpi('عملاء متأخرون في السداد', numF(x.lateCustomers.length), Icons.warning_amber, Colors.red),
      ]);
    }
    if (p.sa) {
      kpis.addAll([
        Kpi('مبيعات الشهر الحالي', money(x.salesInMonth(m)), Icons.shopping_cart),
        Kpi('صيانات متأخرة', numF(x.overdueVisits.length), Icons.warning_amber, Colors.red),
        Kpi('صيانات مستحقة', numF(x.dueVisits.length), Icons.event, Colors.orange),
        Kpi('فلاتر جاهزة بالمخزن', numF(x.readyTotal), Icons.inventory_2),
        Kpi('ضمانات تنتهي خلال 60 يومًا', numF(x.warrantiesEndingWithin(60).length),
            Icons.verified_user),
      ]);
    }
    return PageScaffold(title: 'أهلًا ${s.me!.name} 👋', children: [
      KpiGrid(kpis),
      const Section(title: 'وصول سريع', child: QuickLinks()),
    ]);
  }
}
