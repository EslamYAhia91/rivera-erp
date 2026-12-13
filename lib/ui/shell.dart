import 'package:material_ui/material_ui.dart';

import '../data/store.dart';
import 'screens/collections.dart';
import 'screens/customers.dart';
import 'screens/dashboard.dart';
import 'screens/finance.dart';
import 'screens/inventory.dart';
import 'screens/maintenance.dart';
import 'screens/reports.dart';
import 'screens/sales.dart';
import 'screens/settings.dart';
import 'widgets.dart';

class NavItem {
  final String group;
  final String title;
  final IconData icon;
  final bool Function(Perms) allowed;
  final WidgetBuilder builder;
  const NavItem(this.group, this.title, this.icon, this.allowed, this.builder);
}

/// نفس أقسام «لوحة الإدارة» في الشيت
final List<NavItem> navItems = [
  NavItem('الرئيسية', 'لوحة الإدارة', Icons.dashboard, (p) => p.dashboard, (_) => const DashboardScreen()),
  NavItem('الرئيسية', 'لوحتي', Icons.home, (p) => !p.dashboard, (_) => const MyHomeScreen()),
  NavItem('المبيعات', 'تسجيل بيع جديد', Icons.add_shopping_cart, (p) => p.newSale, (_) => const NewSaleScreen()),
  NavItem('المبيعات', 'سجل المبيعات', Icons.receipt_long, (p) => p.salesLog, (_) => const SalesLogScreen()),
  NavItem('المبيعات', 'تقارير المبيعات', Icons.bar_chart, (p) => p.salesReports, (_) => const SalesReportsScreen()),
  NavItem('العملاء والتحصيل', 'البحث عن عميل', Icons.person_search, (p) => true, (_) => const CustomerSearchScreen()),
  NavItem('العملاء والتحصيل', 'التحصيل والعملاء', Icons.payments, (p) => p.collections, (_) => const CollectionsScreen()),
  NavItem('العملاء والتحصيل', 'سجل التحصيل', Icons.history, (p) => p.collections, (_) => const PaymentsLogScreen()),
  NavItem('المخازن', 'المخزون', Icons.inventory_2, (p) => p.inventory, (_) => const InventoryScreen()),
  NavItem('المشتريات والتجميع', 'شراء قطع', Icons.shopping_bag, (p) => p.purchases, (_) => const PurchasesScreen()),
  NavItem('المشتريات والتجميع', 'تجميع فلاتر', Icons.build, (p) => p.assembly, (_) => const AssemblyScreen()),
  NavItem('المالية', 'المصروفات', Icons.money_off, (p) => p.finance, (_) => const ExpensesScreen()),
  NavItem('المالية', 'الخزينة', Icons.account_balance, (p) => p.finance, (_) => const TreasuryScreen()),
  NavItem('المالية', 'تقرير الأرباح والمصروفات', Icons.trending_up, (p) => p.finance, (_) => const ProfitScreen()),
  NavItem('خدمة العملاء', 'خدمة العملاء', Icons.support_agent, (p) => p.service, (_) => const CustomerServiceScreen()),
  NavItem('خدمة العملاء', 'جدول الصيانة', Icons.calendar_month, (p) => p.service, (_) => const MaintenanceScheduleScreen()),
  NavItem('خدمة العملاء', 'سجل التنفيذ', Icons.task_alt, (p) => p.service, (_) => const ExecutionLogScreen()),
  NavItem('التقارير', 'تقارير الإدارة', Icons.insights, (p) => p.managementReports, (_) => const ManagementReportsScreen()),
  NavItem('الإعدادات', 'الإعدادات', Icons.settings, (p) => p.settings, (_) => const SettingsScreen()),
  NavItem('الإعدادات', 'المستخدمون', Icons.group, (p) => p.settings, (_) => const UsersScreen()),
];

/// يسمح لأي شاشة تنقل لشاشة تانية بالاسم (زي روابط لوحة الإدارة في الشيت)
class ShellNav extends InheritedWidget {
  final void Function(String title) go;
  const ShellNav({super.key, required this.go, required super.child});
  static ShellNav? of(BuildContext c) => c.dependOnInheritedWidgetOfExactType<ShellNav>();
  @override
  bool updateShouldNotify(ShellNav old) => false;
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final s = storeOf(context);
    final items = navItems.where((i) => i.allowed(s.perms)).toList();
    if (_index >= items.length) _index = 0;
    final current = items[_index];
    final wide = MediaQuery.sizeOf(context).width >= 1000;

    void go(String title) {
      final i = items.indexWhere((e) => e.title == title);
      if (i >= 0) setState(() => _index = i);
    }

    final menu = _Menu(
      items: items,
      selected: _index,
      onSelect: (i) {
        setState(() => _index = i);
        if (!wide) Navigator.of(context).maybePop();
      },
    );

    return ShellNav(
      go: go,
      child: Scaffold(
        appBar: AppBar(
          title: Text(wide ? 'RIVERA — نظام إدارة العملاء والصيانة' : current.title),
          actions: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Center(child: Text('${s.me!.name} · ${s.me!.role}')),
            ),
            IconButton(
                tooltip: 'تسجيل الخروج', onPressed: s.signOut, icon: const Icon(Icons.logout)),
          ],
        ),
        drawer: wide ? null : Drawer(child: menu),
        body: Column(children: [
          if (s.demo)
            MaterialBanner(
              backgroundColor: Colors.amber.shade100,
              content: const Text(
                  'وضع العرض التجريبي — البيانات وهمية والحفظ مقفول لحد ما يتربط Firebase.'),
              actions: const [SizedBox.shrink()],
            ),
          Expanded(child: Row(children: [
          if (wide) SizedBox(width: 260, child: Material(elevation: 1, child: menu)),
          Expanded(child: KeyedSubtree(key: ValueKey(current.title), child: current.builder(context))),
        ])),
        ]),
      ),
    );
  }
}

class _Menu extends StatelessWidget {
  final List<NavItem> items;
  final int selected;
  final ValueChanged<int> onSelect;
  const _Menu({required this.items, required this.selected, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[
      DrawerHeader(
        child: Row(children: [
          Icon(Icons.water_drop, size: 40, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 12),
          const Text('RIVERA ERP', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        ]),
      ),
    ];
    String? group;
    for (var i = 0; i < items.length; i++) {
      final it = items[i];
      if (it.group != group) {
        group = it.group;
        children.add(Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 4),
          child: Text(group,
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).colorScheme.onSurfaceVariant)),
        ));
      }
      children.add(ListTile(
        dense: true,
        leading: Icon(it.icon),
        title: Text(it.title),
        selected: i == selected,
        onTap: () => onSelect(i),
      ));
    }
    return ListView(children: children);
  }
}
