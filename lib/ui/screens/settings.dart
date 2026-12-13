import 'package:material_ui/material_ui.dart';

import '../../core/models.dart';
import '../widgets.dart';

/// ⚙️ الإعدادات — نفس شيت «الإعدادات» + «مكونات الفلتر» + «التصنيفات»
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  AppSettings? draft;
  final warranty = TextEditingController();
  final alert = TextEditingController();
  final opening = TextEditingController();
  final grace = TextEditingController();
  final low = TextEditingController();
  final methods = TextEditingController();
  final govs = TextEditingController();
  late List<PlanRow> plan;
  late List<Category> cats;
  late List<Component> comps;

  void _load(AppSettings s) {
    draft = s;
    warranty.text = '${s.warrantyMonths}';
    alert.text = '${s.alertDays}';
    opening.text = numF(s.openingBalance).replaceAll(',', '');
    grace.text = '${s.collectionGraceDays}';
    low.text = numF(s.lowStockThreshold).replaceAll(',', '');
    methods.text = s.paymentMethods.join('\n');
    govs.text = s.governorates.join('\n');
    plan = s.plan.toList();
    cats = s.categories.toList();
    comps = s.components.toList();
  }

  List<String> _lines(String t) =>
      t.split('\n').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

  Future<void> _save() async {
    final s = storeOf(context, listen: false);
    final m = _lines(methods.text);
    if (!m.contains(creditMethod)) m.add(creditMethod);
    final n = AppSettings(
      warrantyMonths: int.tryParse(warranty.text) ?? 12,
      alertDays: int.tryParse(alert.text) ?? 30,
      openingBalance: parseNum(opening.text),
      collectionGraceDays: int.tryParse(grace.text) ?? 30,
      lowStockThreshold: parseNum(low.text),
      plan: plan..sort((a, b) => a.visit.compareTo(b.visit)),
      categories: cats,
      paymentMethods: m,
      components: comps,
      governorates: _lines(govs.text),
    );
    await runSave(context, () => s.saveSettings(n));
  }

  Future<void> _editPlan([int? i]) async {
    final r = i == null ? null : plan[i];
    final v = TextEditingController(text: r == null ? '${plan.length + 1}' : '${r.visit}');
    final m = TextEditingController(text: r == null ? '' : '${r.month}');
    final c5 = TextEditingController(text: r?.candles5 ?? '');
    final c7 = TextEditingController(text: r?.candles7 ?? '');
    final ok = await _dialog('زيارة صيانة', [
      NumIn(v, 'رقم الزيارة'),
      NumIn(m, 'الشهر (بعد التركيب)'),
      TextIn(c5, 'شمعات فلتر 5 مراحل'),
      TextIn(c7, 'شمعات فلتر 7 مراحل'),
    ]);
    if (ok == true) {
      final row = PlanRow(int.tryParse(v.text) ?? 0, int.tryParse(m.text) ?? 0, c5.text.trim(), c7.text.trim());
      setState(() => i == null ? plan.add(row) : plan[i] = row);
    }
  }

  Future<void> _editCat([int? i]) async {
    final r = i == null ? null : cats[i];
    final n = TextEditingController(text: r?.name ?? '');
    String g = r?.group ?? ExpenseGroups.opex;
    final ok = await _dialog('تصنيف مصروف', [
      TextIn(n, 'التصنيف'),
      StatefulBuilder(
          builder: (c, set) => DropIn(
              label: 'المجموعة',
              value: g,
              items: const [ExpenseGroups.stock, ExpenseGroups.cogs, ExpenseGroups.opex, ExpenseGroups.settlement],
              onChanged: (v) => set(() => g = v ?? g))),
    ]);
    if (ok == true && n.text.trim().isNotEmpty) {
      final row = Category(n.text.trim(), g);
      setState(() => i == null ? cats.add(row) : cats[i] = row);
    }
  }

  Future<void> _editComp([int? i]) async {
    final r = i == null ? null : comps[i];
    final n = TextEditingController(text: r?.name ?? '');
    final q5 = TextEditingController(text: r == null ? '1' : numF(r.qty5));
    final q7 = TextEditingController(text: r == null ? '1' : numF(r.qty7));
    final nt = TextEditingController(text: r?.notes ?? '');
    final ok = await _dialog('مكوّن فلتر', [
      TextIn(n, 'المكوّن'),
      NumIn(q5, 'الكمية في فلتر 5 مراحل'),
      NumIn(q7, 'الكمية في فلتر 7 مراحل'),
      TextIn(nt, 'ملاحظات'),
    ]);
    if (ok == true && n.text.trim().isNotEmpty) {
      final row = Component(n.text.trim(), parseNum(q5.text), parseNum(q7.text), nt.text.trim());
      setState(() => i == null ? comps.add(row) : comps[i] = row);
    }
  }

  Future<bool?> _dialog(String title, List<Widget> fields) => showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(title),
          content: SizedBox(
            width: 420,
            child: Column(
                mainAxisSize: MainAxisSize.min,
                children: fields.expand((f) => [f, const SizedBox(height: 12)]).toList()),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('تم')),
          ],
        ),
      );

  Widget _rowActions(VoidCallback edit, VoidCallback del) => Row(mainAxisSize: MainAxisSize.min, children: [
        IconButton(icon: const Icon(Icons.edit, size: 18), onPressed: edit),
        IconButton(icon: const Icon(Icons.delete_outline, size: 18, color: Colors.red), onPressed: del),
      ]);

  @override
  Widget build(BuildContext context) {
    final s = storeOf(context);
    if (draft == null) _load(s.settings);
    return PageScaffold(
      title: '⚙️ الإعدادات',
      actions: [
        TextButton(onPressed: () => setState(() => _load(s.settings)), child: const Text('تراجع')),
        const SizedBox(width: 8),
        FilledButton.icon(onPressed: _save, icon: const Icon(Icons.save), label: const Text('حفظ')),
      ],
      children: [
        Section(
          title: 'إعدادات عامة',
          child: FormGrid([
            NumIn(warranty, 'مدة الضمان (بالأشهر)'),
            NumIn(alert, 'أيام التنبيه قبل موعد الصيانة'),
            NumIn(opening, 'رصيد الخزينة الافتتاحي'),
            NumIn(grace, 'أيام السماح للتحصيل قبل اعتبار العميل متأخرًا'),
            NumIn(low, 'حد تنبيه نقص القطع (أقل من)'),
          ]),
        ),
        Section(
          title: 'خطة زيارات الصيانة',
          trailing: IconButton(onPressed: () => _editPlan(), icon: const Icon(Icons.add)),
          child: DataGrid(
            columns: const ['رقم الزيارة', 'الشهر', 'شمعات فلتر 5 مراحل', 'شمعات فلتر 7 مراحل', ''],
            rows: [
              for (var i = 0; i < plan.length; i++)
                [
                  DataGrid.t('${plan[i].visit}'),
                  DataGrid.t('${plan[i].month}'),
                  DataGrid.t(plan[i].candles5),
                  DataGrid.t(plan[i].candles7),
                  _rowActions(() => _editPlan(i), () => setState(() => plan.removeAt(i))),
                ],
            ],
          ),
        ),
        const Padding(
          padding: EdgeInsets.only(bottom: 16),
          child: Text('ملاحظة: تعديل خطة الصيانة بيطبق على المبيعات الجديدة فقط.'),
        ),
        Section(
          title: '🧩 مكونات الفلتر',
          trailing: IconButton(onPressed: () => _editComp(), icon: const Icon(Icons.add)),
          child: DataGrid(
            columns: const ['المكوّن', '5 مراحل', '7 مراحل', 'ملاحظات', ''],
            rows: [
              for (var i = 0; i < comps.length; i++)
                [
                  DataGrid.t(comps[i].name),
                  DataGrid.t(numF(comps[i].qty5)),
                  DataGrid.t(numF(comps[i].qty7)),
                  DataGrid.t(comps[i].notes),
                  _rowActions(() => _editComp(i), () => setState(() => comps.removeAt(i))),
                ],
            ],
          ),
        ),
        Section(
          title: 'تصنيفات المصروفات',
          trailing: IconButton(onPressed: () => _editCat(), icon: const Icon(Icons.add)),
          child: DataGrid(
            columns: const ['التصنيف', 'المجموعة', ''],
            rows: [
              for (var i = 0; i < cats.length; i++)
                [
                  DataGrid.t(cats[i].name),
                  DataGrid.t(cats[i].group),
                  _rowActions(() => _editCat(i), () => setState(() => cats.removeAt(i))),
                ],
            ],
          ),
        ),
        Section(
          title: 'طرق الدفع والمحافظات (كل سطر عنصر)',
          child: FormGrid([
            TextIn(methods, 'طرق الدفع', maxLines: 6),
            TextIn(govs, 'المحافظات', maxLines: 6),
          ]),
        ),
      ],
    );
  }
}

/// 👥 المستخدمون
class UsersScreen extends StatelessWidget {
  const UsersScreen({super.key});

  Future<void> _edit(BuildContext context, [AppUser? u]) async {
    final email = TextEditingController(text: u?.email ?? '');
    final name = TextEditingController(text: u?.name ?? '');
    final notes = TextEditingController(text: u?.notes ?? '');
    String role = u?.role ?? Roles.sales;
    bool active = u?.active ?? true;
    final form = GlobalKey<FormState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: Text(u == null ? 'إضافة مستخدم' : 'تعديل مستخدم'),
          content: SizedBox(
            width: 420,
            child: Form(
              key: form,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                TextFormField(
                  controller: email,
                  enabled: u == null,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'البريد الإلكتروني'),
                  validator: (v) => (v ?? '').contains('@') ? null : 'بريد غير صحيح',
                ),
                const SizedBox(height: 12),
                TextIn(name, 'الاسم', validator: requiredField),
                const SizedBox(height: 12),
                DropIn(label: 'الدور', value: role, items: Roles.all, onChanged: (v) => set(() => role = v ?? role)),
                const SizedBox(height: 12),
                SwitchListTile(
                    title: const Text('نشط'), value: active, onChanged: (v) => set(() => active = v)),
                TextIn(notes, 'ملاحظات'),
              ]),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
            FilledButton(
                onPressed: () {
                  if (form.currentState!.validate()) Navigator.pop(c, true);
                },
                child: const Text('حفظ')),
          ],
        ),
      ),
    );
    if (ok == true && context.mounted) {
      await runSave(
          context,
          () => storeOf(context, listen: false).saveUser(AppUser(
              email.text.trim().toLowerCase(), name.text.trim(), role, active, notes.text.trim())));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = storeOf(context);
    return PageScaffold(
      title: '👥 المستخدمون',
      fab: FloatingActionButton.extended(
          onPressed: () => _edit(context), icon: const Icon(Icons.person_add), label: const Text('إضافة مستخدم')),
      children: [
        const Card(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Text(
                'أضف بريد الموظف ودوره هنا، وبعدين الموظف يفتح التطبيق ويختار «إنشاء حساب» بنفس البريد.\n'
                '• مدير: كل حاجة  • حسابات: التحصيل والمصروفات والخزينة والأرباح والمشتريات\n'
                '• أدمن مبيعات: كل المبيعات والعملاء والصيانة والتجميع  • سيلز: يسجل بيع ويشوف عملاءه بس'),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: DataGrid(
            columns: const ['البريد الإلكتروني', 'الاسم', 'الدور', 'نشط؟', 'ملاحظات', ''],
            rows: s.users
                .map((u) => [
                      DataGrid.t(u.email),
                      DataGrid.t(u.name, bold: true),
                      DataGrid.t(u.role),
                      StatusChip(u.active ? 'نشط' : 'موقوف'),
                      DataGrid.t(u.notes),
                      Row(mainAxisSize: MainAxisSize.min, children: [
                        IconButton(icon: const Icon(Icons.edit, size: 18), onPressed: () => _edit(context, u)),
                        if (u.email != s.me!.email)
                          IconButton(
                            icon: const Icon(Icons.delete_outline, size: 18, color: Colors.red),
                            onPressed: () async {
                              if (await confirm(context, 'حذف ${u.name}؟', ok: 'حذف') && context.mounted) {
                                await runSave(context, () => s.deleteUser(u.email), done: 'تم الحذف');
                              }
                            },
                          ),
                      ]),
                    ])
                .toList(),
          ),
        ),
      ],
    );
  }
}
