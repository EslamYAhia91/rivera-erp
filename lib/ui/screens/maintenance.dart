import 'package:material_ui/material_ui.dart';

import '../../core/models.dart';
import '../widgets.dart';
import 'customers.dart';

/// يفتح نموذج تنفيذ زيارة صيانة (بديل «سجل التنفيذ» في الشيت)
Future<void> openVisitForm(BuildContext context, Visit v) =>
    openForm(context, 'زيارة ${v.id} — ${v.customerName}', VisitForm(visit: v));

class VisitForm extends StatefulWidget {
  final Visit visit;
  const VisitForm({super.key, required this.visit});
  @override
  State<VisitForm> createState() => _VisitFormState();
}

class _VisitFormState extends State<VisitForm> {
  final _form = GlobalKey<FormState>();
  late DateTime date;
  late String contact;
  late final TextEditingController candles;
  late final TextEditingController tech;
  late final TextEditingController cost;
  late final TextEditingController notes;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    final v = widget.visit;
    date = v.actualDate ?? DateTime.now();
    contact = v.contactStatus;
    candles = TextEditingController(text: v.candlesChanged.isEmpty ? v.candles : v.candlesChanged);
    tech = TextEditingController(text: v.technician);
    cost = TextEditingController(text: v.cost == 0 ? '' : v.cost.toString());
    notes = TextEditingController(text: v.notes);
  }

  @override
  Widget build(BuildContext context) {
    final s = storeOf(context);
    final x = s.snap;
    final v = widget.visit;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Wrap(spacing: 16, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text('الزيارة رقم ${v.visitNo} (الشهر ${v.month})'),
            Text('المتوقع: ${dateF(v.expectedDate)}'),
            StatusChip(x.visitState(v)),
            TextButton.icon(onPressed: () => callPhone(v.phone), icon: const Icon(Icons.call), label: Text(v.phone)),
            TextButton.icon(onPressed: () => whatsapp(v.phone), icon: const Icon(Icons.chat), label: const Text('واتساب')),
            TextButton(onPressed: () => openCustomer(context, v.customerCode), child: const Text('ملف العميل')),
          ]),
          const SizedBox(height: 8),
          Text('الشمعات المطلوبة: ${v.candles}', style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          DropIn(
              label: 'حالة التواصل',
              value: contact,
              items: ContactStatus.values,
              onChanged: (c) => setState(() => contact = c ?? contact)),
          const SizedBox(height: 8),
          if (!v.isDone)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: OutlinedButton(
                onPressed: () async {
                  final ok = await runSave(context, () => s.setContactStatus(v, contact),
                      done: 'تم تحديث حالة التواصل');
                  if (ok && context.mounted) Navigator.of(context).maybePop();
                },
                child: const Text('حفظ حالة التواصل فقط'),
              ),
            ),
          const Divider(height: 32),
          Text('تسجيل التنفيذ', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          FormGrid([
            DateIn(label: 'التاريخ الفعلي للتنفيذ *', value: date, onChanged: (d) => setState(() => date = d)),
            TextIn(tech, 'اسم الفني *', validator: requiredField),
            NumIn(cost, 'التكلفة'),
          ]),
          const SizedBox(height: 12),
          TextIn(candles, 'الشمعات التي تم تغييرها *', validator: requiredField),
          const SizedBox(height: 12),
          TextIn(notes, 'ملاحظات'),
          const SizedBox(height: 16),
          Wrap(spacing: 12, runSpacing: 12, children: [
            FilledButton.icon(
              icon: const Icon(Icons.task_alt),
              onPressed: busy
                  ? null
                  : () async {
                      if (!_form.currentState!.validate()) return;
                      setState(() => busy = true);
                      final ok = await runSave(
                          context,
                          () => s.executeVisit(v,
                              contactStatus: contact,
                              actualDate: dateOnly(date),
                              candlesChanged: candles.text.trim(),
                              technician: tech.text.trim(),
                              cost: parseNum(cost.text),
                              notes: notes.text.trim()),
                          done: 'تم تسجيل تنفيذ الزيارة ✔');
                      if (!context.mounted) return;
                      setState(() => busy = false);
                      if (ok) Navigator.of(context).maybePop();
                    },
              label: Text(v.isDone ? 'تحديث بيانات التنفيذ' : '✔ تم التنفيذ'),
            ),
            if (v.isDone && s.perms.m)
              OutlinedButton(
                onPressed: () async {
                  if (await confirm(context, 'إلغاء تسجيل التنفيذ وإرجاع الزيارة مجدولة؟') && context.mounted) {
                    final ok = await runSave(context, () => s.undoVisit(v));
                    if (ok && context.mounted) Navigator.of(context).maybePop();
                  }
                },
                child: const Text('إلغاء التنفيذ'),
              ),
          ]),
        ]),
      ),
    );
  }
}

/// 📞 خدمة العملاء — الصيانة والضمان
class CustomerServiceScreen extends StatefulWidget {
  const CustomerServiceScreen({super.key});
  @override
  State<CustomerServiceScreen> createState() => _CustomerServiceScreenState();
}

class _CustomerServiceScreenState extends State<CustomerServiceScreen> {
  String filter = 'الكل';

  @override
  Widget build(BuildContext context) {
    final s = storeOf(context);
    final x = s.snap;
    var list = x.followUpVisits;
    if (filter == VisitStatus.overdue || filter == VisitStatus.due) {
      list = list.where((v) => x.visitState(v) == filter).toList();
    }
    final follow = x.followUpVisits;
    final warranties = x.warrantiesEndingWithin(60);
    return PageScaffold(title: '📞 خدمة العملاء — الصيانة والضمان', children: [
      KpiGrid([
        Kpi('صيانات مستحقة', numF(x.dueVisits.length), Icons.event, Colors.orange),
        Kpi('صيانات متأخرة', numF(x.overdueVisits.length), Icons.warning_amber, Colors.red),
        Kpi('تم التواصل معهم', numF(follow.where((v) => v.contactStatus == 'تم التواصل').length), Icons.phone_in_talk),
        Kpi('تم تحديد موعد', numF(follow.where((v) => v.contactStatus == 'تم تحديد موعد').length), Icons.event_available, Colors.green),
        Kpi('ضمانات تنتهي خلال 60 يومًا', numF(warranties.length), Icons.verified_user),
      ]),
      Wrap(spacing: 8, children: [
        for (final f in ['الكل', VisitStatus.overdue, VisitStatus.due])
          ChoiceChip(label: Text(f), selected: filter == f, onSelected: (_) => setState(() => filter = f)),
      ]),
      const SizedBox(height: 12),
      Section(
        title: 'زيارات الصيانة المطلوب متابعتها (مرتبة بالموعد)',
        child: DataGrid(
          empty: 'لا توجد زيارات مطلوبة',
          columns: const ['معرّف الزيارة', 'العميل', 'الموبايل', 'التاريخ المتوقع', 'الشمعات المطلوبة', 'الحالة', 'أيام التأخير', 'التواصل', ''],
          rows: list
              .map((v) => [
                    DataGrid.t(v.id, bold: true),
                    DataGrid.t(v.customerName),
                    DataGrid.t(v.phone),
                    DataGrid.t(dateF(v.expectedDate)),
                    DataGrid.t(v.candles),
                    StatusChip(x.visitState(v)),
                    DataGrid.t('${x.daysLate(v)}'),
                    DataGrid.t(v.contactStatus),
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      IconButton(tooltip: 'اتصال', icon: const Icon(Icons.call, size: 20), onPressed: () => callPhone(v.phone)),
                      IconButton(tooltip: 'واتساب', icon: const Icon(Icons.chat, size: 20), onPressed: () => whatsapp(v.phone)),
                    ]),
                  ])
              .toList(),
          onTap: list.map<VoidCallback?>((v) => () => openVisitForm(context, v)).toList(),
        ),
      ),
      Section(
        title: 'ضمانات تنتهي خلال 60 يومًا',
        child: DataGrid(
          empty: 'لا توجد',
          columns: const ['كود العميل', 'العميل', 'الموبايل', 'انتهاء الضمان'],
          rows: warranties
              .map((c) => [
                    DataGrid.t(c.code),
                    DataGrid.t(c.name),
                    DataGrid.t(c.phone),
                    DataGrid.t(dateF(c.warrantyEnd(s.settings.warrantyMonths))),
                  ])
              .toList(),
          onTap: warranties.map<VoidCallback?>((c) => () => openCustomer(context, c.code)).toList(),
        ),
      ),
    ]);
  }
}

/// 🛠 جدول الصيانة (كل الزيارات) + 📊 لوحة الصيانة والعملاء
class MaintenanceScheduleScreen extends StatefulWidget {
  const MaintenanceScheduleScreen({super.key});
  @override
  State<MaintenanceScheduleScreen> createState() => _MaintenanceScheduleScreenState();
}

class _MaintenanceScheduleScreenState extends State<MaintenanceScheduleScreen> {
  String status = 'الكل';
  String q = '';
  DateTime? from;
  DateTime? to;
  int limit = 200;

  @override
  Widget build(BuildContext context) {
    final s = storeOf(context);
    final x = s.snap;
    var list = s.visits.where((v) {
      final st = x.visitState(v);
      if (status != 'الكل' && st != status) return false;
      if (from != null && dateOnly(v.expectedDate).isBefore(dateOnly(from!))) return false;
      if (to != null && dateOnly(v.expectedDate).isAfter(dateOnly(to!))) return false;
      if (q.isNotEmpty && !'${v.id} ${v.customerName} ${v.phone}'.toLowerCase().contains(q.toLowerCase())) {
        return false;
      }
      return true;
    }).toList()
      ..sort((a, b) => a.expectedDate.compareTo(b.expectedDate));
    final total = list.length;
    list = list.take(limit).toList();

    final counts = <String, int>{};
    for (final v in s.visits) {
      final st = x.visitState(v);
      counts[st] = (counts[st] ?? 0) + 1;
    }

    return PageScaffold(title: '🛠 جدول الصيانة', children: [
      KpiGrid([
        Kpi('إجمالي الزيارات', numF(s.visits.length), Icons.list),
        Kpi(VisitStatus.overdue, numF(counts[VisitStatus.overdue] ?? 0), Icons.warning_amber, Colors.red),
        Kpi(VisitStatus.due, numF(counts[VisitStatus.due] ?? 0), Icons.event, Colors.orange),
        Kpi(VisitStatus.upcoming, numF(counts[VisitStatus.upcoming] ?? 0), Icons.schedule),
        Kpi(VisitStatus.done, numF(counts[VisitStatus.done] ?? 0), Icons.task_alt, Colors.green),
      ]),
      SearchBox(onChanged: (v) => setState(() => q = v), hint: 'ابحث بالعميل أو الموبايل أو معرّف الزيارة'),
      Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
        for (final f in ['الكل', VisitStatus.overdue, VisitStatus.due, VisitStatus.upcoming, VisitStatus.done, VisitStatus.cancelled])
          ChoiceChip(label: Text(f), selected: status == f, onSelected: (_) => setState(() => status = f)),
        SizedBox(width: 170, child: DateIn(label: 'من', value: from, onChanged: (d) => setState(() => from = d))),
        SizedBox(width: 170, child: DateIn(label: 'إلى', value: to, onChanged: (d) => setState(() => to = d))),
        if (from != null || to != null)
          TextButton(onPressed: () => setState(() => from = to = null), child: const Text('مسح التاريخ')),
      ]),
      const SizedBox(height: 12),
      Card(
        child: DataGrid(
          columns: const ['معرّف الزيارة', 'كود العميل', 'العميل', 'رقم الزيارة', 'الشهر', 'التاريخ المتوقع', 'الشمعات المطلوبة', 'التواصل', 'الحالة', 'التاريخ الفعلي', 'الفني', 'التكلفة'],
          rows: list
              .map((v) => [
                    DataGrid.t(v.id),
                    DataGrid.t(v.customerCode),
                    DataGrid.t(v.customerName),
                    DataGrid.t('${v.visitNo}'),
                    DataGrid.t('${v.month}'),
                    DataGrid.t(dateF(v.expectedDate)),
                    DataGrid.t(v.candles),
                    DataGrid.t(v.contactStatus),
                    StatusChip(x.visitState(v)),
                    DataGrid.t(dateF(v.actualDate)),
                    DataGrid.t(v.technician),
                    DataGrid.t(v.cost == 0 ? '' : numF(v.cost)),
                  ])
              .toList(),
          onTap: list.map<VoidCallback?>((v) => v.isCancelled ? null : () => openVisitForm(context, v)).toList(),
        ),
      ),
      if (total > limit)
        Center(
          child: TextButton(
              onPressed: () => setState(() => limit += 200),
              child: Text('عرض المزيد (${total - limit} زيارة أخرى)')),
        ),
    ]);
  }
}

/// ✅ سجل التنفيذ (الزيارات المنفذة)
class ExecutionLogScreen extends StatelessWidget {
  const ExecutionLogScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = storeOf(context);
    final list = s.visits.where((v) => v.isDone).toList()
      ..sort((a, b) => (b.actualDate ?? DateTime(2000)).compareTo(a.actualDate ?? DateTime(2000)));
    return PageScaffold(title: '✅ سجل التنفيذ', children: [
      Text('${list.length} زيارة منفذة — إجمالي التكلفة ${money(list.fold(0.0, (a, v) => a + v.cost))}'),
      const SizedBox(height: 8),
      Card(
        child: DataGrid(
          columns: const ['معرّف الزيارة', 'العميل', 'حالة التواصل', 'التاريخ الفعلي للتنفيذ', 'الشمعات التي تم تغييرها', 'اسم الفني', 'التكلفة', 'ملاحظات'],
          rows: list
              .map((v) => [
                    DataGrid.t(v.id, bold: true),
                    DataGrid.t(v.customerName),
                    DataGrid.t(v.contactStatus),
                    DataGrid.t(dateF(v.actualDate)),
                    DataGrid.t(v.candlesChanged),
                    DataGrid.t(v.technician),
                    DataGrid.t(numF(v.cost)),
                    DataGrid.t(v.notes),
                  ])
              .toList(),
          onTap: list.map<VoidCallback?>((v) => () => openVisitForm(context, v)).toList(),
        ),
      ),
    ]);
  }
}
