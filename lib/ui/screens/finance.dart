import 'package:material_ui/material_ui.dart';

import '../../core/models.dart';
import '../widgets.dart';
import 'collections.dart';
import 'dashboard.dart';

/// 💸 تسجيل مصروف + 📒 سجل المصروفات
class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({super.key});
  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  String? cat;
  String q = '';

  @override
  Widget build(BuildContext context) {
    final s = storeOf(context);
    final list = s.expenses.where((e) {
      if (cat != null && e.category != cat) return false;
      if (q.isEmpty) return true;
      return '${e.description} ${e.payee} ${e.notes}'.toLowerCase().contains(q.toLowerCase());
    }).toList();
    return PageScaffold(
      title: '💸 المصروفات',
      fab: FloatingActionButton.extended(
          onPressed: () => openForm(context, '💸 تسجيل مصروف', const ExpenseForm()),
          icon: const Icon(Icons.add),
          label: const Text('تسجيل مصروف')),
      children: [
        SearchBox(onChanged: (v) => setState(() => q = v)),
        SizedBox(
          width: 360,
          child: DropIn(
              label: 'التصنيف',
              value: cat,
              items: s.settings.categories.map((c) => c.name).toList(),
              onChanged: (v) => setState(() => cat = v)),
        ),
        if (cat != null)
          Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(onPressed: () => setState(() => cat = null), child: const Text('كل التصنيفات'))),
        const SizedBox(height: 12),
        Text('${list.length} قيد — الإجمالي ${money(list.fold(0.0, (a, e) => a + e.amount))}'),
        const SizedBox(height: 8),
        Card(
          child: DataGrid(
            columns: [
              'رقم القيد', 'التاريخ', 'التصنيف', 'البند / الوصف', 'المورد / المستلم', 'المبلغ', 'طريقة الدفع', 'المجموعة', 'ملاحظات',
              if (s.perms.delete) '',
            ],
            rows: list
                .map((e) => [
                      DataGrid.t('${e.number}'),
                      DataGrid.t(dateF(e.date)),
                      DataGrid.t(e.category),
                      DataGrid.t(e.description),
                      DataGrid.t(e.payee),
                      DataGrid.t(money(e.amount), bold: true),
                      DataGrid.t(e.method),
                      DataGrid.t(e.group),
                      DataGrid.t(e.notes),
                      if (s.perms.delete) DeleteButton(collection: 'expenses', id: e.id),
                    ])
                .toList(),
          ),
        ),
      ],
    );
  }
}

class ExpenseForm extends StatefulWidget {
  const ExpenseForm({super.key});
  @override
  State<ExpenseForm> createState() => _ExpenseFormState();
}

class _ExpenseFormState extends State<ExpenseForm> {
  final _form = GlobalKey<FormState>();
  DateTime date = DateTime.now();
  String? category;
  String method = 'نقدي';
  final desc = TextEditingController();
  final payee = TextEditingController();
  final amount = TextEditingController();
  final notes = TextEditingController();
  bool busy = false;

  @override
  Widget build(BuildContext context) {
    final s = storeOf(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          FormGrid([
            DateIn(label: 'التاريخ *', value: date, onChanged: (d) => setState(() => date = d)),
            DropIn(
                label: 'التصنيف *',
                value: category,
                isRequired: true,
                items: s.settings.categories.map((c) => c.name).toList(),
                onChanged: (v) => setState(() => category = v)),
            TextIn(desc, 'البند / الوصف *', validator: requiredField),
            TextIn(payee, 'المورد / المستلم'),
            NumIn(amount, 'المبلغ *', requiredPositive: true),
            DropIn(
                label: 'طريقة الدفع',
                value: method,
                items: s.settings.paymentMethods,
                onChanged: (v) => setState(() => method = v ?? 'نقدي')),
          ]),
          if (category != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('المجموعة: ${s.settings.groupOf(category!)}'
                  '${method == creditMethod ? ' — آجل: هيتسجل كمستحقات موردين ومش هيخصم من الخزينة' : ''}'),
            ),
          const SizedBox(height: 12),
          TextIn(notes, 'ملاحظات'),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: busy
                ? null
                : () async {
                    if (!_form.currentState!.validate()) return;
                    setState(() => busy = true);
                    final ok = await runSave(
                        context,
                        () => s.addExpense(dateOnly(date), category!, desc.text.trim(), payee.text.trim(),
                            parseNum(amount.text), method, notes.text.trim()),
                        done: 'تم تسجيل المصروف ✔');
                    if (!context.mounted) return;
                    setState(() => busy = false);
                    if (ok) Navigator.of(context).maybePop();
                  },
            child: const Padding(padding: EdgeInsets.all(12), child: Text('✔ احفظ المصروف')),
          ),
        ]),
      ),
    );
  }
}

/// 🏦 الخزينة
class TreasuryScreen extends StatelessWidget {
  const TreasuryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final x = storeOf(context).snap;
    final flows = x.treasuryMonthly();
    return PageScaffold(title: '🏦 الخزينة', children: [
      KpiGrid([
        Kpi('رصيد افتتاحي', money(x.settings.openingBalance), Icons.flag),
        Kpi('إجمالي التحصيلات', money(x.collectedIn()), Icons.arrow_downward, Colors.green),
        Kpi('إجمالي المدفوعات', money(x.paidOut()), Icons.arrow_upward, Colors.red),
        Kpi('رصيد الخزينة الحالي', money(x.treasuryBalance), Icons.account_balance,
            x.treasuryBalance < 0 ? Colors.red : Colors.teal),
        Kpi('مستحقات موردين (آجل)', money(x.supplierPayables), Icons.local_shipping, Colors.orange),
      ]),
      Section(
        title: 'التدفق النقدي الشهري (آخر 12 شهرًا)',
        child: DataGrid(
          columns: const ['الشهر', 'التحصيلات', 'المدفوعات', 'الصافي', 'الرصيد نهاية الشهر'],
          rows: flows
              .map((f) => [
                    DataGrid.t(monthF(f.month)),
                    DataGrid.t(numF(f.inflow), color: Colors.green.shade700),
                    DataGrid.t(numF(f.outflow), color: Colors.red.shade700),
                    DataGrid.t(numF(f.net), bold: true),
                    DataGrid.t(numF(f.endBalance), bold: true),
                  ])
              .toList(),
        ),
      ),
      const Text('المدفوعات = المصروفات + مشتريات القطع (ما عدا الآجل). الآجل بيظهر في مستحقات الموردين لحد ما يتسجل «سداد مستحقات الموردين».'),
    ]);
  }
}

/// 📈 تقرير الأرباح والمصروفات
class ProfitScreen extends StatefulWidget {
  const ProfitScreen({super.key});
  @override
  State<ProfitScreen> createState() => _ProfitScreenState();
}

class _ProfitScreenState extends State<ProfitScreen> {
  DateTime from = DateTime(DateTime.now().year, 1, 1);
  DateTime to = DateTime.now();

  @override
  Widget build(BuildContext context) {
    final x = storeOf(context).snap;
    final r = x.profit(from, to);
    final monthly = x.profitMonthly();
    return PageScaffold(title: '📈 تقرير الأرباح والمصروفات', children: [
      PeriodPicker(from: from, to: to, onChanged: (f, t) => setState(() {
            from = f;
            to = t;
          })),
      KpiGrid([
        Kpi('إجمالي المبيعات', money(r.revenue), Icons.shopping_cart),
        Kpi('تكلفة البضاعة المباعة', money(r.cogs), Icons.inventory),
        Kpi('مجمل الربح', money(r.gross), Icons.trending_up, r.gross < 0 ? Colors.red : Colors.green),
        Kpi('مصروفات التشغيل', money(r.opex), Icons.money_off, Colors.orange),
        Kpi('صافي الربح', money(r.net), Icons.savings, r.net < 0 ? Colors.red : Colors.green),
        Kpi('هامش مجمل الربح', pct(r.grossMargin), Icons.percent),
        Kpi('هامش صافي الربح', pct(r.netMargin), Icons.percent),
        Kpi('إجمالي المصروفات', money(r.totalExpenses), Icons.receipt),
        Kpi('عدد قيود المصروفات', numF(r.expenseCount), Icons.numbers),
        Kpi('مشتريات مخزون (لا تدخل في الربح)', money(r.stockPurchases), Icons.shopping_bag),
      ]),
      Section(
        title: 'المصروفات حسب التصنيف',
        child: DataGrid(
          empty: 'لا توجد مصروفات',
          columns: const ['التصنيف', 'المبلغ', 'النسبة'],
          rows: r.byCategory
              .map((e) => [
                    DataGrid.t(e.key),
                    DataGrid.t(money(e.value)),
                    DataGrid.t(pct(r.totalExpenses == 0 ? 0 : e.value / r.totalExpenses)),
                  ])
              .toList(),
        ),
      ),
      Section(title: 'المبيعات مقابل المصروفات (آخر 12 شهرًا)', child: MonthlyBars(monthly)),
      Section(
        title: 'تفاصيل شهرية',
        child: DataGrid(
          columns: const ['الشهر', 'المبيعات', 'التكلفة والمصروفات', 'الصافي'],
          rows: monthly
              .map((m) => [
                    DataGrid.t(monthF(m.month)),
                    DataGrid.t(numF(m.sales)),
                    DataGrid.t(numF(m.costs)),
                    DataGrid.t(numF(m.net), bold: true, color: m.net < 0 ? Colors.red : null),
                  ])
              .toList(),
        ),
      ),
      const Text('تكلفة البضاعة المباعة = عدد الفلاتر المباعة × تكلفة الفلتر (متوسط أسعار القطع) + مصروفات مجموعة «تكلفة مبيعات».'),
    ]);
  }
}
