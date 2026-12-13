import 'package:material_ui/material_ui.dart';

import '../../core/models.dart';
import '../widgets.dart';
import 'collections.dart';
import 'maintenance.dart';
import 'sales.dart';

void openCustomer(BuildContext context, String code) {
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => CustomerProfileScreen(code: code)));
}

/// 🔍 البحث عن عميل
class CustomerSearchScreen extends StatefulWidget {
  const CustomerSearchScreen({super.key});
  @override
  State<CustomerSearchScreen> createState() => _CustomerSearchScreenState();
}

class _CustomerSearchScreenState extends State<CustomerSearchScreen> {
  String q = '';

  @override
  Widget build(BuildContext context) {
    final s = storeOf(context);
    final x = s.snap;
    final query = q.trim().toLowerCase();
    final list = query.isEmpty
        ? <Customer>[]
        : s.customers
            .where((c) => '${c.code} ${c.name} ${c.phone} ${c.phone2} ${c.serial}'
                .toLowerCase()
                .contains(query))
            .take(50)
            .toList();
    return PageScaffold(title: '🔍 البحث عن عميل', children: [
      SearchBox(
          onChanged: (v) => setState(() => q = v),
          hint: 'اكتب اسم العميل أو رقم الموبايل أو الكود أو الرقم التسلسلي'),
      if (query.isEmpty)
        const Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: Text('ابدأ الكتابة للبحث')),
        )
      else if (list.isEmpty)
        const Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: Text('مفيش نتايج')),
        )
      else
        ...list.map((c) => Card(
              child: ListTile(
                leading: CircleAvatar(child: Text(c.name.isEmpty ? '?' : c.name.characters.first)),
                title: Text('${c.name}  ·  ${c.code}'),
                subtitle: Text('${c.phone} · ${c.model} · ${c.governorate} ${c.city}'),
                trailing: StatusChip(c.isActive ? x.balanceStatus(c) : c.status),
                onTap: () => openCustomer(context, c.code),
              ),
            )),
    ]);
  }
}

/// 👤 ملف العميل
class CustomerProfileScreen extends StatelessWidget {
  final String code;
  const CustomerProfileScreen({super.key, required this.code});

  @override
  Widget build(BuildContext context) {
    final s = storeOf(context);
    final x = s.snap;
    final p = s.perms;
    final c = s.customers.where((c) => c.code == code).firstOrNull;
    if (c == null) {
      return Scaffold(appBar: AppBar(), body: const Center(child: Text('العميل غير موجود')));
    }
    final pays = s.payments.where((e) => e.customerCode == code).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    final visits = s.visits.where((v) => v.customerCode == code).toList()
      ..sort((a, b) => a.visitNo.compareTo(b.visitNo));
    final wEnd = c.warrantyEnd(s.settings.warrantyMonths);
    final nextVisit = visits.where((v) => !v.isDone && !v.isCancelled).firstOrNull;

    Widget info(String k, String v) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(
                width: 130,
                child: Text(k, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant))),
            Expanded(child: SelectableText(v.isEmpty ? '—' : v)),
          ]),
        );

    return Scaffold(
      appBar: AppBar(title: Text('👤 ${c.name}'), actions: [
        IconButton(tooltip: 'اتصال', onPressed: () => callPhone(c.phone), icon: const Icon(Icons.call)),
        IconButton(tooltip: 'واتساب', onPressed: () => whatsapp(c.phone), icon: const Icon(Icons.chat)),
        if (p.editCustomer)
          PopupMenuButton<String>(
            onSelected: (v) async {
              if (v == 'edit') {
                openForm(
                    context,
                    'تعديل بيانات ${c.name}',
                    SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: Builder(
                          builder: (fc) => SaleForm(editing: c, onDone: () => Navigator.of(fc).pop())),
                    ));
              } else if (v == 'cancel') {
                if (await confirm(context, 'إلغاء البيع؟ هيتلغي جدول الصيانة ويتشال من المبيعات.',
                    ok: 'إلغاء البيع')) {
                  if (context.mounted) {
                    await runSave(context, () => s.setCustomerStatus(c, RecordStatus.cancelled));
                  }
                }
              } else if (v == 'restore') {
                await runSave(context, () => s.setCustomerStatus(c, RecordStatus.active));
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'edit', child: Text('تعديل البيانات')),
              if (c.isActive)
                const PopupMenuItem(value: 'cancel', child: Text('إلغاء البيع'))
              else
                const PopupMenuItem(value: 'restore', child: Text('استرجاع البيع')),
            ],
          ),
      ]),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        KpiGrid([
          Kpi('قيمة البيع', money(c.saleValue), Icons.attach_money),
          Kpi('المحصّل', money(x.collectedFor(code)), Icons.payments, Colors.green),
          Kpi('المتبقي', money(x.remainingFor(c)), Icons.pending_actions, Colors.orange),
          Kpi('حالة الضمان', '${x.warrantyStatus(c)} حتى ${dateF(wEnd)}', Icons.verified_user),
          Kpi('الصيانة القادمة',
              nextVisit == null ? '—' : '${dateF(nextVisit.expectedDate)} (${x.visitState(nextVisit)})',
              Icons.build),
        ]),
        Section(
          title: 'بيانات العميل',
          trailing: StatusChip(c.isActive ? x.balanceStatus(c) : c.status),
          child: Column(children: [
            info('كود العميل', c.code),
            info('الموبايل', [c.phone, c.phone2].where((e) => e.isNotEmpty).join(' / ')),
            info('العنوان', [c.governorate, c.city, c.address].where((e) => e.isNotEmpty).join(' - ')),
            info('موديل الفلتر', c.model),
            info('الرقم التسلسلي', c.serial),
            info('تاريخ البيع', dateF(c.saleDate)),
            info('تاريخ التركيب', dateF(c.installDate)),
            info('المندوب', c.rep),
            info('فني التركيب', c.technician),
            info('ملاحظات', c.notes),
          ]),
        ),
        Section(
          title: 'المدفوعات',
          trailing: p.collections && c.isActive
              ? FilledButton.tonalIcon(
                  onPressed: () => openPaymentForm(context, customer: c),
                  icon: const Icon(Icons.add),
                  label: const Text('تحصيل'))
              : null,
          child: DataGrid(
            empty: 'لا توجد مدفوعات',
            columns: const ['رقم القيد', 'التاريخ', 'المبلغ', 'الطريقة', 'ملاحظات'],
            rows: pays
                .map((e) => [
                      DataGrid.t('${e.number}'),
                      DataGrid.t(dateF(e.date)),
                      DataGrid.t(money(e.amount)),
                      DataGrid.t(e.method),
                      DataGrid.t(e.notes),
                    ])
                .toList(),
          ),
        ),
        Section(
          title: 'زيارات الصيانة',
          child: DataGrid(
            columns: const ['#', 'الشهر', 'التاريخ المتوقع', 'الشمعات المطلوبة', 'التواصل', 'الحالة', 'التنفيذ', 'الفني'],
            rows: visits
                .map((v) => [
                      DataGrid.t('${v.visitNo}'),
                      DataGrid.t('${v.month}'),
                      DataGrid.t(dateF(v.expectedDate)),
                      DataGrid.t(v.candles),
                      DataGrid.t(v.contactStatus),
                      StatusChip(x.visitState(v)),
                      DataGrid.t(dateF(v.actualDate)),
                      DataGrid.t(v.technician),
                    ])
                .toList(),
            onTap: p.service
                ? visits.map<VoidCallback?>((v) => () => openVisitForm(context, v)).toList()
                : null,
          ),
        ),
      ]),
    );
  }
}
