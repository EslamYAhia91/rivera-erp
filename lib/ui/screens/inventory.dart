import 'package:material_ui/material_ui.dart';

import '../../core/models.dart';
import '../widgets.dart';
import 'collections.dart';

/// 📦 المخزون + 🧩 مكونات الفلتر
class InventoryScreen extends StatelessWidget {
  const InventoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = storeOf(context);
    final x = s.snap;
    final comps = s.settings.components;
    return PageScaffold(title: '📦 المخزون', children: [
      KpiGrid([
        for (final m in FilterModels.all)
          Kpi('فلاتر $m جاهزة', numF(x.readyAvailable(m)), Icons.water_drop,
              x.readyAvailable(m) <= 0 ? Colors.red : null),
        Kpi('قيمة القطع المتبقية', money(x.partsValue()), Icons.category),
        Kpi('إجمالي قيمة المخزون', money(x.inventoryValue()), Icons.warehouse),
        Kpi('قطع أقل من حد التنبيه', numF(x.lowStockParts().length), Icons.warning_amber,
            x.lowStockParts().isEmpty ? Colors.green : Colors.orange),
      ]),
      Section(
        title: 'الفلاتر الجاهزة (بعد التجميع)',
        child: DataGrid(
          columns: const ['الموديل', 'تم تجميعه', 'تم بيعه', 'المتاح في المخزن', 'يمكن تجميعه من القطع', 'تكلفة الفلتر', 'قيمة الجاهز'],
          rows: FilterModels.all
              .map((m) => [
                    DataGrid.t(m, bold: true),
                    DataGrid.t(numF(x.assembled(m))),
                    DataGrid.t(numF(x.sold(m))),
                    DataGrid.t(numF(x.readyAvailable(m)), bold: true, color: x.readyAvailable(m) <= 0 ? Colors.red : null),
                    DataGrid.t(numF(x.canAssemble(m))),
                    DataGrid.t(money(x.filterUnitCost(m))),
                    DataGrid.t(money(x.readyValue(m))),
                  ])
              .toList(),
        ),
      ),
      Section(
        title: 'مخزون القطع',
        child: DataGrid(
          columns: const ['القطعة', 'مشتراة', 'مستهلكة في التجميع', 'المتبقي', 'تكفي لتجميع (5 مراحل)', 'تكفي لتجميع (7 مراحل)', 'متوسط سعر الوحدة'],
          rows: comps.map((c) {
            final rem = x.partRemaining(c);
            final low = rem < s.settings.lowStockThreshold;
            String enough(String m) {
              final n = x.partEnoughFor(c, m);
              return n < 0 ? '-' : numF(n);
            }

            return [
              DataGrid.t(c.name, bold: true),
              DataGrid.t(numF(x.partPurchased(c.name))),
              DataGrid.t(numF(x.partConsumed(c))),
              Row(mainAxisSize: MainAxisSize.min, children: [
                DataGrid.t(numF(rem), bold: true, color: low ? Colors.red : null),
                if (low) const Icon(Icons.warning_amber, size: 16, color: Colors.orange),
              ]),
              DataGrid.t(enough(FilterModels.five)),
              DataGrid.t(enough(FilterModels.seven)),
              DataGrid.t(money(x.avgUnitPrice(c.name))),
            ];
          }).toList(),
        ),
      ),
      Section(
        title: '🧩 مكونات الفلتر',
        trailing: s.perms.settings ? const Text('تتعدل من الإعدادات', style: TextStyle(fontSize: 12)) : null,
        child: DataGrid(
          columns: const ['المكوّن', 'الكمية في فلتر 5 مراحل', 'الكمية في فلتر 7 مراحل', 'ملاحظات'],
          rows: comps
              .map((c) => [DataGrid.t(c.name), DataGrid.t(numF(c.qty5)), DataGrid.t(numF(c.qty7)), DataGrid.t(c.notes)])
              .toList(),
        ),
      ),
    ]);
  }
}

/// 🛍️ شراء قطع + 📜 سجل شراء القطع
class PurchasesScreen extends StatelessWidget {
  const PurchasesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = storeOf(context);
    final list = s.purchases;
    return PageScaffold(
      title: '🛍️ شراء قطع',
      fab: FloatingActionButton.extended(
          onPressed: () => openForm(context, '🛍️ شراء قطع', const PurchaseForm()),
          icon: const Icon(Icons.add),
          label: const Text('تسجيل شراء')),
      children: [
        Text('${list.length} قيد — الإجمالي ${money(list.fold(0.0, (a, p) => a + p.total))}'),
        const SizedBox(height: 8),
        Card(
          child: DataGrid(
            columns: [
              'رقم القيد', 'التاريخ', 'المكوّن', 'الكمية', 'سعر الوحدة', 'الإجمالي', 'المورد', 'طريقة الدفع', 'ملاحظات',
              if (s.perms.delete) '',
            ],
            rows: list
                .map((p) => [
                      DataGrid.t('${p.number}'),
                      DataGrid.t(dateF(p.date)),
                      DataGrid.t(p.component),
                      DataGrid.t(numF(p.qty)),
                      DataGrid.t(numF(p.unitPrice)),
                      DataGrid.t(money(p.total), bold: true),
                      DataGrid.t(p.supplier),
                      DataGrid.t(p.method),
                      DataGrid.t(p.notes),
                      if (s.perms.delete) DeleteButton(collection: 'purchases', id: p.id),
                    ])
                .toList(),
          ),
        ),
      ],
    );
  }
}

class PurchaseForm extends StatefulWidget {
  const PurchaseForm({super.key});
  @override
  State<PurchaseForm> createState() => _PurchaseFormState();
}

class _PurchaseFormState extends State<PurchaseForm> {
  final _form = GlobalKey<FormState>();
  DateTime date = DateTime.now();
  String? component;
  String method = 'نقدي';
  final qty = TextEditingController();
  final price = TextEditingController();
  final supplier = TextEditingController();
  final notes = TextEditingController();
  bool busy = false;

  @override
  Widget build(BuildContext context) {
    final s = storeOf(context);
    final total = parseNum(qty.text) * parseNum(price.text);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          FormGrid([
            DateIn(label: 'التاريخ *', value: date, onChanged: (d) => setState(() => date = d)),
            DropIn(
                label: 'المكوّن *',
                value: component,
                isRequired: true,
                items: s.settings.components.map((c) => c.name).toList(),
                onChanged: (v) => setState(() => component = v)),
            TextFormField(
              controller: qty,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'الكمية *'),
              validator: positiveNumber,
              onChanged: (_) => setState(() {}),
            ),
            TextFormField(
              controller: price,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'سعر الوحدة *'),
              validator: positiveNumber,
              onChanged: (_) => setState(() {}),
            ),
            TextIn(supplier, 'المورد'),
            DropIn(
                label: 'طريقة الدفع',
                value: method,
                items: s.settings.paymentMethods,
                onChanged: (v) => setState(() => method = v ?? 'نقدي')),
          ]),
          const SizedBox(height: 8),
          Text('الإجمالي: ${money(total)}', style: const TextStyle(fontWeight: FontWeight.bold)),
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
                        () => s.addPurchase(dateOnly(date), component!, parseNum(qty.text), parseNum(price.text),
                            supplier.text.trim(), method, notes.text.trim()),
                        done: 'تم تسجيل الشراء ✔');
                    if (!context.mounted) return;
                    setState(() => busy = false);
                    if (ok) Navigator.of(context).maybePop();
                  },
            child: const Padding(padding: EdgeInsets.all(12), child: Text('✔ احفظ الشراء')),
          ),
        ]),
      ),
    );
  }
}

/// 🔧 تجميع فلاتر + 📜 سجل التجميع
class AssemblyScreen extends StatelessWidget {
  const AssemblyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = storeOf(context);
    final x = s.snap;
    return PageScaffold(
      title: '🔧 تجميع فلاتر',
      fab: FloatingActionButton.extended(
          onPressed: () => openForm(context, '🔧 تجميع فلاتر', const AssemblyForm()),
          icon: const Icon(Icons.add),
          label: const Text('تسجيل تجميع')),
      children: [
        KpiGrid([
          for (final m in FilterModels.all) ...[
            Kpi('يمكن تجميعه ($m)', numF(x.canAssemble(m)), Icons.build),
            Kpi('جاهز ($m)', numF(x.readyAvailable(m)), Icons.water_drop),
          ],
        ]),
        Card(
          child: DataGrid(
            columns: ['رقم القيد', 'التاريخ', 'موديل الفلتر', 'عدد الفلاتر المجمّعة', 'ملاحظات', if (s.perms.delete) ''],
            rows: s.assemblies
                .map((a) => [
                      DataGrid.t('${a.number}'),
                      DataGrid.t(dateF(a.date)),
                      DataGrid.t(a.model),
                      DataGrid.t(numF(a.count), bold: true),
                      DataGrid.t(a.notes),
                      if (s.perms.delete) DeleteButton(collection: 'assemblies', id: a.id),
                    ])
                .toList(),
          ),
        ),
      ],
    );
  }
}

class AssemblyForm extends StatefulWidget {
  const AssemblyForm({super.key});
  @override
  State<AssemblyForm> createState() => _AssemblyFormState();
}

class _AssemblyFormState extends State<AssemblyForm> {
  final _form = GlobalKey<FormState>();
  DateTime date = DateTime.now();
  String? model;
  final count = TextEditingController();
  final notes = TextEditingController();
  bool busy = false;

  @override
  Widget build(BuildContext context) {
    final s = storeOf(context);
    final x = s.snap;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          FormGrid([
            DateIn(label: 'التاريخ *', value: date, onChanged: (d) => setState(() => date = d)),
            DropIn(
                label: 'موديل الفلتر *',
                value: model,
                isRequired: true,
                items: FilterModels.all,
                onChanged: (v) => setState(() => model = v)),
            TextFormField(
              controller: count,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'عدد الفلاتر المجمّعة *'),
              validator: (v) {
                final n = int.tryParse((v ?? '').trim());
                if (n == null || n <= 0) return 'رقم صحيح أكبر من صفر';
                return null;
              },
            ),
          ]),
          if (model != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('المتاح من القطع يكفي لتجميع ${x.canAssemble(model!)} فلتر $model'),
            ),
          const SizedBox(height: 12),
          TextIn(notes, 'ملاحظات'),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: busy
                ? null
                : () async {
                    if (!_form.currentState!.validate()) return;
                    final n = int.parse(count.text.trim());
                    final short = x.shortagesFor(model!, n);
                    if (short.isNotEmpty) {
                      final msg = short.entries.map((e) => '• ${e.key}: ناقص ${numF(e.value)}').join('\n');
                      final ok = await confirm(context, 'القطع مش كفاية:\n$msg\n\nتسجّل التجميع برضه؟');
                      if (!ok || !context.mounted) return;
                    }
                    setState(() => busy = true);
                    final ok = await runSave(
                        context, () => s.addAssembly(dateOnly(date), model!, n, notes.text.trim()),
                        done: 'تم تسجيل التجميع ✔');
                    if (!context.mounted) return;
                    setState(() => busy = false);
                    if (ok) Navigator.of(context).maybePop();
                  },
            child: const Padding(padding: EdgeInsets.all(12), child: Text('✔ احفظ التجميع')),
          ),
        ]),
      ),
    );
  }
}
