import 'package:material_ui/material_ui.dart';

import '../../core/models.dart';
import '../widgets.dart';
import 'customers.dart';

/// 🧾 تسجيل بيع جديد (ويُستخدم كمان لتعديل بيانات عميل)
class NewSaleScreen extends StatelessWidget {
  const NewSaleScreen({super.key});

  @override
  Widget build(BuildContext context) => const PageScaffold(
        title: '🧾 تسجيل بيع جديد',
        children: [Card(child: Padding(padding: EdgeInsets.all(16), child: SaleForm()))],
      );
}

class SaleForm extends StatefulWidget {
  final Customer? editing;
  final VoidCallback? onDone;
  const SaleForm({super.key, this.editing, this.onDone});

  @override
  State<SaleForm> createState() => _SaleFormState();
}

class _SaleFormState extends State<SaleForm> {
  final _form = GlobalKey<FormState>();
  final name = TextEditingController();
  final phone = TextEditingController();
  final phone2 = TextEditingController();
  final city = TextEditingController();
  final address = TextEditingController();
  final serial = TextEditingController();
  final tech = TextEditingController();
  final value = TextEditingController();
  final notes = TextEditingController();
  final down = TextEditingController();
  String? gov;
  String? model;
  String? repEmail;
  String repName = '';
  String downMethod = 'نقدي';
  DateTime saleDate = DateTime.now();
  DateTime installDate = DateTime.now();
  bool busy = false;

  @override
  void initState() {
    super.initState();
    final c = widget.editing;
    if (c != null) {
      name.text = c.name;
      phone.text = c.phone;
      phone2.text = c.phone2;
      city.text = c.city;
      address.text = c.address;
      serial.text = c.serial;
      tech.text = c.technician;
      value.text = c.saleValue == 0 ? '' : c.saleValue.toString();
      notes.text = c.notes;
      gov = c.governorate;
      model = c.model;
      repEmail = c.repEmail.isEmpty ? null : c.repEmail;
      repName = c.rep;
      saleDate = c.saleDate;
      installDate = c.installDate;
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final s = storeOf(context, listen: false);
    final me = s.me!;
    final x = s.snap;
    final ser = serial.text.trim();
    final dup = s.customers.where((c) =>
        c.serial.trim() == ser && c.code != widget.editing?.code && c.isActive);
    if (dup.isNotEmpty) {
      toast(context, 'الرقم التسلسلي مسجل قبل كده للعميل ${dup.first.name} (${dup.first.code})',
          error: true);
      return;
    }
    if (installDate.isBefore(dateOnly(saleDate))) {
      toast(context, 'تاريخ التركيب لازم يكون بعد أو يوم تاريخ البيع', error: true);
      return;
    }
    if (widget.editing == null && s.perms.inventory && x.readyAvailable(model!) <= 0) {
      final ok = await confirm(context,
          'مفيش فلاتر $model جاهزة في المخزن حسب سجل التجميع. تسجل البيع برضه؟',
          ok: 'سجّل');
      if (!ok || !mounted) return;
    }

    String rEmail = repEmail ?? '';
    String rName = repName;
    if (me.isSales) {
      rEmail = me.email;
      rName = me.name;
    } else if (repEmail != null) {
      rName = s.users.where((u) => u.email == repEmail).map((u) => u.name).firstOrNull ?? repName;
    }

    final draft = Customer(
      code: widget.editing?.code ?? '',
      name: name.text.trim(),
      phone: phone.text.trim(),
      phone2: phone2.text.trim(),
      governorate: gov ?? '',
      city: city.text.trim(),
      address: address.text.trim(),
      model: model!,
      serial: ser,
      saleDate: dateOnly(saleDate),
      installDate: dateOnly(installDate),
      rep: rName,
      repEmail: rEmail,
      technician: tech.text.trim(),
      saleValue: parseNum(value.text),
      notes: notes.text.trim(),
      status: widget.editing?.status ?? RecordStatus.active,
      createdAt: widget.editing?.createdAt,
      createdBy: widget.editing?.createdBy ?? '',
    );

    setState(() => busy = true);
    if (widget.editing != null) {
      final ok = await runSave(context, () => s.updateCustomer(widget.editing!, draft));
      if (ok) widget.onDone?.call();
    } else {
      String? code;
      final ok = await runSave(context, () async {
        code = await s.addSale(draft, downPayment: parseNum(down.text), method: downMethod);
      }, done: 'تم تسجيل البيع ✔');
      if (ok && mounted) {
        toast(context, 'تم تسجيل البيع — كود العميل $code واتعمل جدول صيانة كامل');
        _form.currentState!.reset();
        for (final c in [name, phone, phone2, city, address, serial, tech, value, notes, down]) {
          c.clear();
        }
        setState(() {
          gov = null;
          model = null;
          saleDate = DateTime.now();
          installDate = DateTime.now();
        });
      }
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final s = storeOf(context);
    final me = s.me!;
    final reps = s.users.where((u) => u.active && (u.isSales || u.isSalesAdmin || u.isManager)).toList();
    final editing = widget.editing != null;
    return Form(
      key: _form,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (!editing)
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: Text('املأ الخانات (* إجباري). كود العميل وجدول الصيانة والضمان بيتعملوا تلقائي.'),
          ),
        FormGrid([
          DateIn(label: 'تاريخ البيع *', value: saleDate, onChanged: (d) => setState(() => saleDate = d)),
          TextIn(name, 'اسم العميل *', validator: requiredField),
          TextIn(phone, 'رقم الموبايل *', keyboard: TextInputType.phone, validator: (v) {
            final t = (v ?? '').replaceAll(RegExp(r'\s'), '');
            if (t.isEmpty) return 'مطلوب';
            if (!RegExp(r'^\+?[0-9]{8,15}$').hasMatch(t)) return 'رقم غير صحيح';
            return null;
          }),
          TextIn(phone2, 'موبايل إضافي', keyboard: TextInputType.phone),
          DropIn(
              label: 'المحافظة',
              value: gov,
              items: s.settings.governorates,
              onChanged: (v) => setState(() => gov = v)),
          TextIn(city, 'المدينة / المنطقة'),
          TextIn(address, 'العنوان بالتفصيل'),
          DropIn(
              label: 'موديل الفلتر *',
              value: model,
              items: FilterModels.all,
              isRequired: true,
              onChanged: (v) => setState(() => model = v)),
          TextIn(serial, 'الرقم التسلسلي *', validator: requiredField),
          DateIn(
              label: 'تاريخ التركيب *',
              value: installDate,
              onChanged: (d) => setState(() => installDate = d)),
          if (me.isSales)
            InputDecorator(
                decoration: const InputDecoration(labelText: 'مندوب المبيعات'),
                child: Text(me.name))
          else
            DropIn(
                label: 'مندوب المبيعات',
                value: repEmail,
                items: reps.map((u) => u.email).toList(),
                labelOf: (e) => reps.firstWhere((u) => u.email == e).name,
                onChanged: (v) => setState(() => repEmail = v)),
          TextIn(tech, 'فني التركيب'),
          NumIn(value, 'قيمة البيع'),
          if (!editing) NumIn(down, 'المدفوع الآن (اختياري)'),
          if (!editing)
            DropIn(
                label: 'طريقة الدفع',
                value: downMethod,
                items: s.settings.paymentMethods.where((m) => m != creditMethod).toList(),
                onChanged: (v) => setState(() => downMethod = v ?? 'نقدي')),
        ]),
        const SizedBox(height: 12),
        TextIn(notes, 'ملاحظات', maxLines: 2),
        const SizedBox(height: 16),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: FilledButton.icon(
            onPressed: busy ? null : _save,
            icon: const Icon(Icons.check),
            label: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
              child: Text(editing ? 'حفظ التعديلات' : '✔ احفظ البيع'),
            ),
          ),
        ),
      ]),
    );
  }
}

/// 📒 سجل المبيعات
class SalesLogScreen extends StatefulWidget {
  const SalesLogScreen({super.key});
  @override
  State<SalesLogScreen> createState() => _SalesLogScreenState();
}

class _SalesLogScreenState extends State<SalesLogScreen> {
  String q = '';
  String? model;
  bool showCancelled = false;

  @override
  Widget build(BuildContext context) {
    final s = storeOf(context);
    final x = s.snap;
    final list = s.customers.where((c) {
      if (!showCancelled && !c.isActive) return false;
      if (model != null && c.model != model) return false;
      if (q.isEmpty) return true;
      return '${c.code} ${c.name} ${c.phone} ${c.phone2} ${c.serial} ${c.rep} ${c.governorate} ${c.city}'
          .toLowerCase()
          .contains(q.toLowerCase());
    }).toList();
    final total = list.where((c) => c.isActive).fold(0.0, (a, c) => a + c.saleValue);
    return PageScaffold(title: s.perms.rep ? '📒 مبيعاتي' : '📒 سجل المبيعات', children: [
      SearchBox(onChanged: (v) => setState(() => q = v), hint: 'ابحث بالاسم أو الموبايل أو الكود أو السيريال'),
      Wrap(spacing: 8, children: [
        ChoiceChip(label: const Text('الكل'), selected: model == null, onSelected: (_) => setState(() => model = null)),
        for (final m in FilterModels.all)
          ChoiceChip(label: Text(m), selected: model == m, onSelected: (_) => setState(() => model = m)),
        FilterChip(
            label: const Text('عرض الملغي'),
            selected: showCancelled,
            onSelected: (v) => setState(() => showCancelled = v)),
      ]),
      const SizedBox(height: 12),
      Text('${list.length} عملية — الإجمالي ${money(total)}'),
      const SizedBox(height: 8),
      Card(
        child: DataGrid(
          columns: const ['الكود', 'التاريخ', 'العميل', 'الموبايل', 'الموديل', 'السيريال', 'المندوب', 'القيمة', 'المتبقي', 'الحالة'],
          rows: list
              .map((c) => [
                    DataGrid.t(c.code, bold: true),
                    DataGrid.t(dateF(c.saleDate)),
                    DataGrid.t(c.name),
                    DataGrid.t(c.phone),
                    DataGrid.t(c.model),
                    DataGrid.t(c.serial),
                    DataGrid.t(c.rep),
                    DataGrid.t(numF(c.saleValue)),
                    DataGrid.t(numF(x.remainingFor(c))),
                    StatusChip(c.isActive ? x.balanceStatus(c) : c.status),
                  ])
              .toList(),
          onTap: list.map<VoidCallback?>((c) => () => openCustomer(context, c.code)).toList(),
        ),
      ),
    ]);
  }
}

/// 💰 تقارير المبيعات
class SalesReportsScreen extends StatefulWidget {
  const SalesReportsScreen({super.key});
  @override
  State<SalesReportsScreen> createState() => _SalesReportsScreenState();
}

class _SalesReportsScreenState extends State<SalesReportsScreen> {
  DateTime from = DateTime(DateTime.now().year, 1, 1);
  DateTime to = DateTime.now();

  @override
  Widget build(BuildContext context) {
    final x = storeOf(context).snap;
    final inRange = x.activeCustomers
        .where((c) => !dateOnly(c.saleDate).isBefore(dateOnly(from)) && !dateOnly(c.saleDate).isAfter(dateOnly(to)))
        .toList();
    final revenue = inRange.fold(0.0, (a, c) => a + c.saleValue);
    final collected = inRange.fold(0.0, (a, c) => a + x.collectedFor(c.code));

    Map<String, List<Customer>> groupBy(String Function(Customer) k) {
      final m = <String, List<Customer>>{};
      for (final c in inRange) {
        m.putIfAbsent(k(c).isEmpty ? 'غير محدد' : k(c), () => []).add(c);
      }
      return m;
    }

    Widget groupTable(String label, Map<String, List<Customer>> g) {
      final e = g.entries.toList()..sort((a, b) => b.value.length.compareTo(a.value.length));
      return DataGrid(
        columns: [label, 'عدد', 'الإيراد', 'متوسط البيع'],
        rows: e
            .map((en) {
              final r = en.value.fold(0.0, (a, c) => a + c.saleValue);
              return [
                DataGrid.t(en.key, bold: true),
                DataGrid.t(numF(en.value.length)),
                DataGrid.t(money(r)),
                DataGrid.t(money(r / en.value.length)),
              ];
            })
            .toList(),
      );
    }

    final monthly = x.salesMonthly();
    return PageScaffold(title: '💰 تقارير المبيعات', children: [
      PeriodPicker(from: from, to: to, onChanged: (f, t) => setState(() {
            from = f;
            to = t;
          })),
      KpiGrid([
        Kpi('عدد المبيعات', numF(inRange.length), Icons.shopping_cart),
        Kpi('إجمالي الإيراد', money(revenue), Icons.attach_money),
        Kpi('المحصّل منها', money(collected), Icons.payments, Colors.green),
        Kpi('المتبقي', money(revenue - collected), Icons.pending_actions, Colors.orange),
        Kpi('متوسط سعر البيع', money(inRange.isEmpty ? 0 : revenue / inRange.length), Icons.calculate),
      ]),
      Section(title: 'حسب الموديل', child: groupTable('الموديل', groupBy((c) => c.model))),
      Section(title: 'حسب المندوب', child: groupTable('المندوب', groupBy((c) => c.rep))),
      Section(title: 'حسب المحافظة', child: groupTable('المحافظة', groupBy((c) => c.governorate))),
      Section(
        title: 'المبيعات الشهرية (آخر 12 شهرًا)',
        child: DataGrid(
          columns: const ['الشهر', 'عدد الفلاتر', 'الإيراد'],
          rows: monthly
              .map((m) => [DataGrid.t(monthF(m.month)), DataGrid.t(numF(m.units)), DataGrid.t(money(m.revenue))])
              .toList(),
        ),
      ),
    ]);
  }
}
