import 'package:material_ui/material_ui.dart';

import '../widgets.dart';

/// 📑 تقارير الإدارة — اتخاذ القرار
class ManagementReportsScreen extends StatefulWidget {
  const ManagementReportsScreen({super.key});
  @override
  State<ManagementReportsScreen> createState() => _ManagementReportsScreenState();
}

class _ManagementReportsScreenState extends State<ManagementReportsScreen> {
  DateTime from = DateTime(DateTime.now().year, 1, 1);
  DateTime to = DateTime.now();

  @override
  Widget build(BuildContext context) {
    final x = storeOf(context).snap;
    final products = x.productProfitability(from, to);
    final tCount = products.fold(0, (a, p) => a + p.count);
    final tRev = products.fold(0.0, (a, p) => a + p.revenue);
    final tCost = products.fold(0.0, (a, p) => a + p.totalCost);
    final reps = x.repPerformance(from, to);
    final installs = x.technicianInstalls(from, to);
    final techVisits = x.technicianVisits(from, to);
    final hist = x.salesMonthly();
    final fc = x.forecast3();

    return PageScaffold(title: '📑 تقارير الإدارة — اتخاذ القرار', children: [
      PeriodPicker(from: from, to: to, onChanged: (f, t) => setState(() {
            from = f;
            to = t;
          })),
      Section(
        title: 'ربحية المنتجات (فترة التقرير)',
        child: DataGrid(
          columns: const ['الموديل', 'عدد المبيعات', 'الإيراد', 'تكلفة الوحدة', 'إجمالي التكلفة', 'مجمل الربح', 'الهامش %'],
          rows: [
            ...products.map((p) => [
                  DataGrid.t(p.model, bold: true),
                  DataGrid.t(numF(p.count)),
                  DataGrid.t(numF(p.revenue)),
                  DataGrid.t(numF(p.unitCost)),
                  DataGrid.t(numF(p.totalCost)),
                  DataGrid.t(numF(p.gross), bold: true),
                  DataGrid.t(pct(p.margin)),
                ]),
            [
              DataGrid.t('الإجمالي', bold: true),
              DataGrid.t(numF(tCount), bold: true),
              DataGrid.t(numF(tRev), bold: true),
              DataGrid.t(''),
              DataGrid.t(numF(tCost), bold: true),
              DataGrid.t(numF(tRev - tCost), bold: true),
              DataGrid.t(pct(tRev == 0 ? 0 : (tRev - tCost) / tRev), bold: true),
            ],
          ],
        ),
      ),
      Section(
        title: 'أداء المندوبين (فترة التقرير)',
        child: DataGrid(
          columns: const ['المندوب', 'عدد المبيعات', 'الإيراد', 'المحصّل', 'المتبقي', 'نسبة التحصيل'],
          rows: reps
              .map((r) => [
                    DataGrid.t(r.rep, bold: true),
                    DataGrid.t(numF(r.count)),
                    DataGrid.t(numF(r.revenue)),
                    DataGrid.t(numF(r.collected)),
                    DataGrid.t(numF(r.remaining)),
                    DataGrid.t(pct(r.revenue == 0 ? 0 : r.collected / r.revenue)),
                  ])
              .toList(),
        ),
      ),
      LayoutBuilder(builder: (context, c) {
        final a = Section(
          title: 'الفنيون — التركيبات',
          child: DataGrid(
            columns: const ['الفني', 'عدد التركيبات'],
            rows: installs.map((e) => [DataGrid.t(e.key), DataGrid.t(numF(e.value))]).toList(),
          ),
        );
        final b = Section(
          title: 'الفنيون — زيارات الصيانة المنفذة',
          child: DataGrid(
            empty: 'لا توجد زيارات منفذة',
            columns: const ['الفني', 'عدد الزيارات', 'إجمالي التكلفة'],
            rows: techVisits
                .map((e) => [DataGrid.t(e.tech), DataGrid.t(numF(e.count)), DataGrid.t(numF(e.cost))])
                .toList(),
          ),
        );
        if (c.maxWidth < 800) return Column(children: [a, b]);
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: a),
          const SizedBox(width: 16),
          Expanded(child: b),
        ]);
      }),
      Section(
        title: 'توقعات المبيعات (اتجاه خطي لآخر 12 شهرًا)',
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          KpiGrid([
            Kpi('إجمالي الوحدات المتوقعة (3 شهور)', numF(x.forecastUnits3), Icons.insights),
            Kpi('الفلاتر الجاهزة حاليًا', numF(x.readyTotal), Icons.inventory_2),
            Kpi('المطلوب تجميعه', numF(x.requiredToAssemble), Icons.build, Colors.orange),
            Kpi('الإيراد المتوقع (3 شهور)', money(fc.fold(0.0, (a, m) => a + m.revenue)), Icons.attach_money),
          ]),
          DataGrid(
            columns: const ['الشهر', 'وحدات', 'إيراد', 'النوع'],
            rows: [
              ...hist.map((m) => [
                    DataGrid.t(monthF(m.month)),
                    DataGrid.t(numF(m.units)),
                    DataGrid.t(numF(m.revenue)),
                    DataGrid.t('فعلي'),
                  ]),
              ...fc.map((m) => [
                    DataGrid.t(monthF(m.month), bold: true),
                    DataGrid.t(numF(m.units), bold: true),
                    DataGrid.t(numF(m.revenue), bold: true),
                    DataGrid.t('متوقع', color: Colors.blue),
                  ]),
            ],
          ),
        ]),
      ),
    ]);
  }
}
