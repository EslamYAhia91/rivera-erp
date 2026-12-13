import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/store.dart';

// ------------------------------------------------------------------ تنسيق

final _money = NumberFormat('#,##0.##', 'en');
final _dateF = DateFormat('dd/MM/yyyy');
final _monthF = DateFormat('MM/yyyy');

String money(num v) => '${_money.format(v)} ج.م';
String numF(num v) => _money.format(v);
String pct(double v) => '${(v * 100).toStringAsFixed(1)}%';
String dateF(DateTime? d) => d == null ? '' : _dateF.format(d);
String monthF(DateTime d) => _monthF.format(d);

Store storeOf(BuildContext context, {bool listen = true}) =>
    Provider.of<Store>(context, listen: listen);

void toast(BuildContext context, String msg, {bool error = false}) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(msg),
    backgroundColor: error ? Colors.red.shade700 : null,
  ));
}

Future<bool> confirm(BuildContext context, String msg, {String ok = 'تأكيد'}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      content: Text(msg),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(ok)),
      ],
    ),
  );
  return r ?? false;
}

/// يشغّل عملية حفظ ويعرض رسالة نجاح أو خطأ
Future<bool> runSave(BuildContext context, Future<void> Function() f,
    {String done = 'تم الحفظ ✔'}) async {
  try {
    await f();
    if (context.mounted) toast(context, done);
    return true;
  } catch (e) {
    if (context.mounted) toast(context, 'حصل خطأ: $e', error: true);
    return false;
  }
}

Future<void> callPhone(String phone) => launchUrl(Uri.parse('tel:$phone'));

Future<void> whatsapp(String phone) {
  var p = phone.replaceAll(RegExp(r'[^0-9]'), '');
  if (p.startsWith('0')) p = '2$p'; // مصر
  return launchUrl(Uri.parse('https://wa.me/$p'), mode: LaunchMode.externalApplication);
}

// ------------------------------------------------------------------ تخطيط

class PageScaffold extends StatelessWidget {
  final String title;
  final List<Widget> children;
  final List<Widget>? actions;
  final Widget? fab;
  const PageScaffold(
      {super.key, required this.title, required this.children, this.actions, this.fab});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: fab,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          Row(children: [
            Expanded(
              child: Text(title,
                  style: Theme.of(context)
                      .textTheme
                      .headlineSmall
                      ?.copyWith(fontWeight: FontWeight.bold)),
            ),
            ...?actions,
          ]),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    );
  }
}

class Section extends StatelessWidget {
  final String title;
  final Widget child;
  final Widget? trailing;
  const Section({super.key, required this.title, required this.child, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(
                child: Text(title,
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold))),
            ?trailing,
          ]),
          const SizedBox(height: 12),
          child,
        ]),
      ),
    );
  }
}

class Kpi {
  final String label;
  final String value;
  final IconData icon;
  final Color? color;
  const Kpi(this.label, this.value, this.icon, [this.color]);
}

class KpiGrid extends StatelessWidget {
  final List<Kpi> items;
  const KpiGrid(this.items, {super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final cols = c.maxWidth > 1100 ? 6 : c.maxWidth > 800 ? 4 : c.maxWidth > 500 ? 3 : 2;
      final w = (c.maxWidth - (cols - 1) * 12) / cols;
      return Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Wrap(
          spacing: 12,
          runSpacing: 12,
          children: items.map((k) => SizedBox(width: w, child: _KpiCard(k))).toList(),
        ),
      );
    });
  }
}

class _KpiCard extends StatelessWidget {
  final Kpi k;
  const _KpiCard(this.k);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final color = k.color ?? cs.primary;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(k.icon, size: 18, color: color),
            const SizedBox(width: 6),
            Expanded(
                child: Text(k.label,
                    style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis)),
          ]),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(k.value,
                style: TextStyle(
                    fontSize: 20, fontWeight: FontWeight.bold, color: cs.onSurface)),
          ),
        ]),
      ),
    );
  }
}

/// جدول بيانات قابل للتمرير أفقيًا (بيشتغل على الموبايل والكمبيوتر)
class DataGrid extends StatelessWidget {
  final List<String> columns;
  final List<List<Widget>> rows;
  final String empty;
  final List<VoidCallback?>? onTap;
  const DataGrid(
      {super.key,
      required this.columns,
      required this.rows,
      this.empty = 'لا توجد بيانات',
      this.onTap});

  static Widget t(String s, {bool bold = false, Color? color}) => Text(s,
      style: TextStyle(fontWeight: bold ? FontWeight.bold : null, color: color));

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Center(
            child: Text(empty,
                style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant))),
      );
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        headingRowColor:
            WidgetStatePropertyAll(Theme.of(context).colorScheme.surfaceContainerHighest),
        columnSpacing: 24,
        showCheckboxColumn: false,
        columns: columns
            .map((c) => DataColumn(label: Text(c, style: const TextStyle(fontWeight: FontWeight.bold))))
            .toList(),
        rows: [
          for (var i = 0; i < rows.length; i++)
            DataRow(
              onSelectChanged: onTap?[i] == null ? null : (_) => onTap![i]!(),
              cells: rows[i].map((w) => DataCell(w)).toList(),
            ),
        ],
      ),
    );
  }
}

class StatusChip extends StatelessWidget {
  final String text;
  const StatusChip(this.text, {super.key});

  static Color colorFor(String s) {
    switch (s) {
      case 'متأخرة':
      case 'متأخر':
      case 'ملغي':
      case 'ملغاة':
      case 'منتهي':
      case 'لم يُسدد':
        return Colors.red;
      case 'مستحقة':
      case 'مسدد جزئيًا':
        return Colors.orange;
      case 'تم التنفيذ':
      case 'مسدد':
      case 'ساري':
      case 'نشط':
        return Colors.green;
      default:
        return Colors.blueGrey;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = colorFor(text);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
          color: c.withValues(alpha: .12), borderRadius: BorderRadius.circular(20)),
      child: Text(text, style: TextStyle(color: c, fontWeight: FontWeight.w600, fontSize: 12)),
    );
  }
}

// ------------------------------------------------------------------ نماذج الإدخال

class FormGrid extends StatelessWidget {
  final List<Widget> children;
  const FormGrid(this.children, {super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final cols = c.maxWidth > 900 ? 3 : c.maxWidth > 560 ? 2 : 1;
      final w = (c.maxWidth - (cols - 1) * 12) / cols;
      return Wrap(
        spacing: 12,
        runSpacing: 12,
        children: children.map((e) => SizedBox(width: w, child: e)).toList(),
      );
    });
  }
}

String? requiredField(String? v) => (v == null || v.trim().isEmpty) ? 'مطلوب' : null;

String? positiveNumber(String? v) {
  final n = double.tryParse((v ?? '').trim());
  if (n == null) return 'رقم غير صحيح';
  if (n <= 0) return 'لازم يكون أكبر من صفر';
  return null;
}

String? optionalNumber(String? v) {
  if (v == null || v.trim().isEmpty) return null;
  return double.tryParse(v.trim()) == null ? 'رقم غير صحيح' : null;
}

double parseNum(String s) => double.tryParse(s.trim()) ?? 0;

class TextIn extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String? Function(String?)? validator;
  final TextInputType? keyboard;
  final int maxLines;
  final bool obscure;
  const TextIn(this.controller, this.label,
      {super.key, this.validator, this.keyboard, this.maxLines = 1, this.obscure = false});

  @override
  Widget build(BuildContext context) => TextFormField(
        controller: controller,
        validator: validator,
        keyboardType: keyboard,
        maxLines: maxLines,
        obscureText: obscure,
        decoration: InputDecoration(labelText: label),
      );
}

class NumIn extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final bool requiredPositive;
  const NumIn(this.controller, this.label, {super.key, this.requiredPositive = false});

  @override
  Widget build(BuildContext context) => TextIn(controller, label,
      keyboard: const TextInputType.numberWithOptions(decimal: true),
      validator: requiredPositive ? positiveNumber : optionalNumber);
}

class DropIn extends StatelessWidget {
  final String label;
  final String? value;
  final List<String> items;
  final ValueChanged<String?> onChanged;
  final bool isRequired;
  final String Function(String)? labelOf;
  const DropIn(
      {super.key,
      required this.label,
      required this.value,
      required this.items,
      required this.onChanged,
      this.isRequired = false,
      this.labelOf});

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String>(
        initialValue: items.contains(value) ? value : null,
        isExpanded: true,
        decoration: InputDecoration(labelText: label),
        items: items
            .map((e) => DropdownMenuItem(value: e, child: Text(labelOf?.call(e) ?? e)))
            .toList(),
        onChanged: onChanged,
        validator: isRequired ? (v) => v == null ? 'مطلوب' : null : null,
      );
}

class DateIn extends StatelessWidget {
  final String label;
  final DateTime? value;
  final ValueChanged<DateTime> onChanged;
  const DateIn({super.key, required this.label, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () async {
        final d = await showDatePicker(
          context: context,
          initialDate: value ?? DateTime.now(),
          firstDate: DateTime(2015),
          lastDate: DateTime(2100),
        );
        if (d != null) onChanged(d);
      },
      child: InputDecorator(
        decoration: InputDecoration(
            labelText: label, suffixIcon: const Icon(Icons.calendar_month)),
        child: Text(value == null ? 'اختر التاريخ' : dateF(value)),
      ),
    );
  }
}

/// اختيار فترة (من / إلى) للتقارير
class PeriodPicker extends StatelessWidget {
  final DateTime from;
  final DateTime to;
  final void Function(DateTime from, DateTime to) onChanged;
  const PeriodPicker({super.key, required this.from, required this.to, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Wrap(spacing: 12, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: [
          SizedBox(width: 180, child: DateIn(label: 'من تاريخ', value: from, onChanged: (d) => onChanged(d, to))),
          SizedBox(width: 180, child: DateIn(label: 'إلى تاريخ', value: to, onChanged: (d) => onChanged(from, d))),
          ActionChip(
              label: const Text('الشهر الحالي'),
              onPressed: () {
                final n = DateTime.now();
                onChanged(DateTime(n.year, n.month, 1), n);
              }),
          ActionChip(
              label: const Text('السنة الحالية'),
              onPressed: () {
                final n = DateTime.now();
                onChanged(DateTime(n.year, 1, 1), n);
              }),
        ]),
      ),
    );
  }
}

class SearchBox extends StatelessWidget {
  final ValueChanged<String> onChanged;
  final String hint;
  const SearchBox({super.key, required this.onChanged, this.hint = 'بحث...'});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          onChanged: onChanged,
          decoration: InputDecoration(hintText: hint, prefixIcon: const Icon(Icons.search)),
        ),
      );
}

/// يفتح نموذج في Dialog على الكمبيوتر أو صفحة كاملة على الموبايل
Future<T?> openForm<T>(BuildContext context, String title, Widget body) {
  final wide = MediaQuery.sizeOf(context).width > 700;
  if (wide) {
    return showDialog<T>(
      context: context,
      builder: (c) => Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760, maxHeight: 760),
          child: Scaffold(
            appBar: AppBar(title: Text(title)),
            body: body,
          ),
        ),
      ),
    );
  }
  return Navigator.of(context).push<T>(MaterialPageRoute(
    builder: (c) => Scaffold(appBar: AppBar(title: Text(title)), body: body),
  ));
}
