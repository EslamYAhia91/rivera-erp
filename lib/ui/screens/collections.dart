import 'package:material_ui/material_ui.dart';

import '../../core/models.dart';
import '../widgets.dart';
import 'customers.dart';

/// يفتح نموذج «تسجيل تحصيل»
Future<void> openPaymentForm(BuildContext context, {Customer? customer}) =>
    openForm(context, '💵 تسجيل تحصيل', PaymentForm(customer: customer));

/// اختيار عميل بالبحث (بالاسم / الموبايل / الكود)
class CustomerPicker extends StatelessWidget {
  final Customer? value;
  final ValueChanged<Customer?> onChanged;
  const CustomerPicker({super.key, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final s = storeOf(context);
    return Autocomplete<Customer>(
      initialValue: TextEditingValue(text: value == null ? '' : '${value!.name} (${value!.code})'),
      displayStringForOption: (c) => '${c.name} (${c.code})',
      optionsBuilder: (t) {
        final q = t.text.trim().toLowerCase();
        if (q.isEmpty) return const Iterable<Customer>.empty();
        return s.customers
            .where((c) => c.isActive && '${c.code} ${c.name} ${c.phone}'.toLowerCase().contains(q))
            .take(20);
      },
      onSelected: onChanged,
      fieldViewBuilder: (context, ctrl, focus, submit) => TextFormField(
        controller: ctrl,
        focusNode: focus,
        decoration: const InputDecoration(
            labelText: 'العميل * (ابحث بالاسم أو الموبايل أو الكود)', prefixIcon: Icon(Icons.search)),
        validator: (_) => value == null ? 'اختر العميل من القائمة' : null,
        onChanged: (_) {
          if (value != null) onChanged(null);
        },
      ),
    );
  }
}

class PaymentForm extends StatefulWidget {
  final Customer? customer;
  const PaymentForm({super.key, this.customer});
  @override
  State<PaymentForm> createState() => _PaymentFormState();
}

class _PaymentFormState extends State<PaymentForm> {
  final _form = GlobalKey<FormState>();
  Customer? customer;
  DateTime date = DateTime.now();
  final amount = TextEditingController();
  final notes = TextEditingController();
  String method = 'نقدي';
  bool busy = false;

  @override
  void initState() {
    super.initState();
    customer = widget.customer;
  }

  @override
  Widget build(BuildContext context) {
    final s = storeOf(context);
    final x = s.snap;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          CustomerPicker(value: customer, onChanged: (c) => setState(() => customer = c)),
          if (customer != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                  'القيمة ${money(customer!.saleValue)} — المحصّل ${money(x.collectedFor(customer!.code))} — المتبقي ${money(x.remainingFor(customer!))}',
                  style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
          const SizedBox(height: 12),
          FormGrid([
            DateIn(label: 'التاريخ *', value: date, onChanged: (d) => setState(() => date = d)),
            NumIn(amount, 'المبلغ المحصّل *', requiredPositive: true),
            DropIn(
                label: 'طريقة التحصيل',
                value: method,
                items: s.settings.paymentMethods.where((m) => m != creditMethod).toList(),
                onChanged: (v) => setState(() => method = v ?? 'نقدي')),
          ]),
          const SizedBox(height: 12),
          TextIn(notes, 'ملاحظات'),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: busy
                ? null
                : () async {
                    if (!_form.currentState!.validate()) return;
                    final a = parseNum(amount.text);
                    if (a > x.remainingFor(customer!) + 0.001) {
                      final ok = await confirm(context,
                          'المبلغ أكبر من المتبقي على العميل (${money(x.remainingFor(customer!))}). تسجّله برضه؟');
                      if (!ok) return;
                    }
                    setState(() => busy = true);
                    if (!context.mounted) return;
                    final ok = await runSave(
                        context, () => s.addPayment(customer!, dateOnly(date), a, method, notes.text.trim()),
                        done: 'تم تسجيل التحصيل ✔');
                    if (!context.mounted) return;
                    setState(() => busy = false);
                    if (ok) Navigator.of(context).maybePop();
                  },
            child: const Padding(padding: EdgeInsets.all(12), child: Text('✔ احفظ التحصيل')),
          ),
        ]),
      ),
    );
  }
}

/// 📊 التحصيل ومديونيات العملاء
class CollectionsScreen extends StatefulWidget {
  const CollectionsScreen({super.key});
  @override
  State<CollectionsScreen> createState() => _CollectionsScreenState();
}

class _CollectionsScreenState extends State<CollectionsScreen> {
  String filter = 'عليهم مديونية';
  String q = '';

  @override
  Widget build(BuildContext context) {
    final x = storeOf(context).snap;
    final sales = x.totalSales;
    final coll = x.activeCustomers.fold(0.0, (a, c) => a + x.collectedFor(c.code));
    var list = x.customersByDebt();
    if (filter == 'عليهم مديونية') list = list.where((c) => x.remainingFor(c) > 0.001).toList();
    if (filter == 'متأخر') list = list.where((c) => x.balanceStatus(c) == 'متأخر').toList();
    if (q.isNotEmpty) {
      list = list.where((c) => '${c.code} ${c.name} ${c.phone}'.toLowerCase().contains(q.toLowerCase())).toList();
    }
    return PageScaffold(
      title: '💵 التحصيل ومديونيات العملاء',
      fab: FloatingActionButton.extended(
          onPressed: () => openPaymentForm(context),
          icon: const Icon(Icons.add),
          label: const Text('تسجيل تحصيل')),
      children: [
        KpiGrid([
          Kpi('إجمالي المبيعات', money(sales), Icons.shopping_cart),
          Kpi('إجمالي المحصّل', money(coll), Icons.payments, Colors.green),
          Kpi('المتبقي لدى العملاء', money(x.totalReceivable), Icons.pending_actions, Colors.orange),
          Kpi('نسبة التحصيل', pct(sales == 0 ? 0 : coll / sales), Icons.percent),
          Kpi('عملاء متأخرون في السداد', numF(x.lateCustomers.length), Icons.warning_amber, Colors.red),
        ]),
        SearchBox(onChanged: (v) => setState(() => q = v)),
        Wrap(spacing: 8, children: [
          for (final f in ['عليهم مديونية', 'متأخر', 'الكل'])
            ChoiceChip(label: Text(f), selected: filter == f, onSelected: (_) => setState(() => filter = f)),
        ]),
        const SizedBox(height: 12),
        Section(
          title: 'أرصدة العملاء (مرتبة بالأكثر مديونية)',
          child: DataGrid(
            columns: const ['كود العميل', 'الاسم', 'الموبايل', 'تاريخ البيع', 'القيمة', 'المحصّل', 'المتبقي', 'الحالة', 'أيام منذ البيع', ''],
            rows: list
                .map((c) => [
                      DataGrid.t(c.code, bold: true),
                      DataGrid.t(c.name),
                      DataGrid.t(c.phone),
                      DataGrid.t(dateF(c.saleDate)),
                      DataGrid.t(numF(c.saleValue)),
                      DataGrid.t(numF(x.collectedFor(c.code))),
                      DataGrid.t(numF(x.remainingFor(c)), bold: true),
                      StatusChip(x.balanceStatus(c)),
                      DataGrid.t('${x.daysSinceSale(c)}'),
                      IconButton(
                          tooltip: 'تحصيل',
                          icon: const Icon(Icons.add_card),
                          onPressed: () => openPaymentForm(context, customer: c)),
                    ])
                .toList(),
            onTap: list.map<VoidCallback?>((c) => () => openCustomer(context, c.code)).toList(),
          ),
        ),
      ],
    );
  }
}

/// 📜 سجل التحصيل
class PaymentsLogScreen extends StatelessWidget {
  const PaymentsLogScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = storeOf(context);
    final list = s.payments;
    return PageScaffold(
      title: '📜 سجل التحصيل',
      fab: FloatingActionButton.extended(
          onPressed: () => openPaymentForm(context), icon: const Icon(Icons.add), label: const Text('تسجيل تحصيل')),
      children: [
        Text('${list.length} قيد — الإجمالي ${money(list.fold(0.0, (a, p) => a + p.amount))}'),
        const SizedBox(height: 8),
        Card(
          child: DataGrid(
            columns: [
              'رقم القيد', 'التاريخ', 'كود العميل', 'اسم العميل', 'المبلغ', 'الطريقة', 'ملاحظات',
              if (s.perms.delete) '',
            ],
            rows: list
                .map((p) => [
                      DataGrid.t('${p.number}'),
                      DataGrid.t(dateF(p.date)),
                      DataGrid.t(p.customerCode),
                      DataGrid.t(p.customerName),
                      DataGrid.t(money(p.amount), bold: true),
                      DataGrid.t(p.method),
                      DataGrid.t(p.notes),
                      if (s.perms.delete) DeleteButton(collection: 'payments', id: p.id),
                    ])
                .toList(),
          ),
        ),
      ],
    );
  }
}

class DeleteButton extends StatelessWidget {
  final String collection;
  final String id;
  const DeleteButton({super.key, required this.collection, required this.id});

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'حذف',
        icon: const Icon(Icons.delete_outline, color: Colors.red),
        onPressed: () async {
          if (await confirm(context, 'حذف القيد ده نهائيًا؟', ok: 'حذف') && context.mounted) {
            await runSave(context, () => storeOf(context, listen: false).deleteDoc(collection, id),
                done: 'تم الحذف');
          }
        },
      );
}
