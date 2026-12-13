import 'package:cloud_firestore/cloud_firestore.dart';

/// أدوار المستخدمين كما في شيت «المستخدمون»
class Roles {
  static const manager = 'مدير';
  static const accounts = 'حسابات';
  static const salesAdmin = 'أدمن مبيعات';
  static const sales = 'سيلز';
  static const all = [manager, accounts, salesAdmin, sales];
}

class RecordStatus {
  static const active = 'نشط';
  static const cancelled = 'ملغي';
}

class VisitStatus {
  static const scheduled = 'مجدولة';
  static const done = 'تم التنفيذ';
  static const cancelled = 'ملغاة';

  // حالات محسوبة للعرض
  static const overdue = 'متأخرة';
  static const due = 'مستحقة';
  static const upcoming = 'قادمة';
}

class ContactStatus {
  static const values = [
    'لم يتم التواصل',
    'تم التواصل',
    'تم تحديد موعد',
    'لا يرد',
    'مؤجل',
    'رفض الصيانة',
  ];
}

class ExpenseGroups {
  static const stock = 'مشتريات مخزون';
  static const cogs = 'تكلفة مبيعات';
  static const opex = 'مصروفات تشغيل';
  static const settlement = 'تسوية';
}

const String creditMethod = 'آجل';
const String supplierSettlementCategory = 'سداد مستحقات الموردين';

DateTime? _date(dynamic v) {
  if (v == null) return null;
  if (v is Timestamp) return v.toDate();
  if (v is DateTime) return v;
  if (v is String && v.isNotEmpty) return DateTime.tryParse(v);
  return null;
}

double _num(dynamic v) {
  if (v == null) return 0;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString()) ?? 0;
}

int _int(dynamic v) => _num(v).round();

String _str(dynamic v) => v == null ? '' : v.toString();

Timestamp? _ts(DateTime? d) => d == null ? null : Timestamp.fromDate(d);

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// يضيف عدد شهور لتاريخ مع ضبط آخر يوم في الشهر (مثل EDATE في الشيت)
DateTime addMonths(DateTime d, int months) {
  final y = d.year + ((d.month - 1 + months) ~/ 12);
  final m = ((d.month - 1 + months) % 12) + 1;
  final lastDay = DateTime(y, m + 1, 0).day;
  return DateTime(y, m, d.day > lastDay ? lastDay : d.day);
}

// ---------------------------------------------------------------- الإعدادات

class PlanRow {
  final int visit;
  final int month;
  final String candles5;
  final String candles7;
  const PlanRow(this.visit, this.month, this.candles5, this.candles7);

  Map<String, dynamic> toMap() =>
      {'visit': visit, 'month': month, 'candles5': candles5, 'candles7': candles7};
  factory PlanRow.fromMap(Map<String, dynamic> m) => PlanRow(
      _int(m['visit']), _int(m['month']), _str(m['candles5']), _str(m['candles7']));
}

class Category {
  final String name;
  final String group;
  const Category(this.name, this.group);
  Map<String, dynamic> toMap() => {'name': name, 'group': group};
  factory Category.fromMap(Map<String, dynamic> m) =>
      Category(_str(m['name']), _str(m['group']));
}

class Component {
  final String name;
  final double qty5;
  final double qty7;
  final String notes;
  const Component(this.name, this.qty5, this.qty7, [this.notes = '']);

  double qtyFor(String model) => model == FilterModels.five ? qty5 : qty7;

  Map<String, dynamic> toMap() =>
      {'name': name, 'qty5': qty5, 'qty7': qty7, 'notes': notes};
  factory Component.fromMap(Map<String, dynamic> m) => Component(
      _str(m['name']), _num(m['qty5']), _num(m['qty7']), _str(m['notes']));
}

class FilterModels {
  static const five = '5 مراحل';
  static const seven = '7 مراحل';
  static const all = [five, seven];
}

class AppSettings {
  final int warrantyMonths;
  final int alertDays;
  final double openingBalance;
  final int collectionGraceDays;
  final double lowStockThreshold;
  final List<PlanRow> plan;
  final List<Category> categories;
  final List<String> paymentMethods;
  final List<Component> components;
  final List<String> governorates;

  const AppSettings({
    required this.warrantyMonths,
    required this.alertDays,
    required this.openingBalance,
    required this.collectionGraceDays,
    required this.lowStockThreshold,
    required this.plan,
    required this.categories,
    required this.paymentMethods,
    required this.components,
    required this.governorates,
  });

  String groupOf(String category) =>
      categories.firstWhere((c) => c.name == category,
          orElse: () => const Category('', ExpenseGroups.opex)).group;

  Map<String, dynamic> toMap() => {
        'warrantyMonths': warrantyMonths,
        'alertDays': alertDays,
        'openingBalance': openingBalance,
        'collectionGraceDays': collectionGraceDays,
        'lowStockThreshold': lowStockThreshold,
        'plan': plan.map((e) => e.toMap()).toList(),
        'categories': categories.map((e) => e.toMap()).toList(),
        'paymentMethods': paymentMethods,
        'components': components.map((e) => e.toMap()).toList(),
        'governorates': governorates,
      };

  factory AppSettings.fromMap(Map<String, dynamic>? m) {
    final d = AppSettings.defaults();
    if (m == null) return d;
    List<T> list<T>(String k, T Function(Map<String, dynamic>) f, List<T> def) {
      final v = m[k];
      if (v is! List || v.isEmpty) return def;
      return v.map((e) => f(Map<String, dynamic>.from(e as Map))).toList();
    }

    return AppSettings(
      warrantyMonths: m['warrantyMonths'] == null ? d.warrantyMonths : _int(m['warrantyMonths']),
      alertDays: m['alertDays'] == null ? d.alertDays : _int(m['alertDays']),
      openingBalance: _num(m['openingBalance']),
      collectionGraceDays: m['collectionGraceDays'] == null
          ? d.collectionGraceDays
          : _int(m['collectionGraceDays']),
      lowStockThreshold: m['lowStockThreshold'] == null
          ? d.lowStockThreshold
          : _num(m['lowStockThreshold']),
      plan: list('plan', PlanRow.fromMap, d.plan),
      categories: list('categories', Category.fromMap, d.categories),
      paymentMethods: (m['paymentMethods'] is List && (m['paymentMethods'] as List).isNotEmpty)
          ? (m['paymentMethods'] as List).map(_str).toList()
          : d.paymentMethods,
      components: list('components', Component.fromMap, d.components),
      governorates: (m['governorates'] is List && (m['governorates'] as List).isNotEmpty)
          ? (m['governorates'] as List).map(_str).toList()
          : d.governorates,
    );
  }

  /// القيم الافتراضية منقولة حرفيًا من شيت «الإعدادات» و«مكونات الفلتر» و«التصنيفات»
  factory AppSettings.defaults() {
    const a = 'الأولى';
    const abc = 'الأولى، الثانية، الثالثة';
    const abce5 = 'الأولى، الثانية، الثالثة، الخامسة';
    const abce7 = 'الأولى، الثانية، الثالثة، الخامسة، السادسة، السابعة';
    const mem = 'الرابعة (الممبرين)';
    const plan = <PlanRow>[
      PlanRow(1, 3, a, a),
      PlanRow(2, 6, abc, abc),
      PlanRow(3, 9, a, a),
      PlanRow(4, 12, abce5, abce7),
      PlanRow(5, 15, a, a),
      PlanRow(6, 18, abc, abc),
      PlanRow(7, 20, mem, mem),
      PlanRow(8, 21, a, a),
      PlanRow(9, 24, abce5, abce7),
      PlanRow(10, 27, a, a),
      PlanRow(11, 30, abc, abc),
      PlanRow(12, 33, a, a),
      PlanRow(13, 36, abce5, abce7),
      PlanRow(14, 39, a, a),
      PlanRow(15, 40, mem, mem),
      PlanRow(16, 42, abc, abc),
      PlanRow(17, 45, a, a),
      PlanRow(18, 48, abce5, abce7),
      PlanRow(19, 51, a, a),
      PlanRow(20, 54, abc, abc),
      PlanRow(21, 57, a, a),
      PlanRow(22, 60, 'الأولى، الثانية، الثالثة، الرابعة (الممبرين)، الخامسة',
          'الأولى، الثانية، الثالثة، الرابعة (الممبرين)، الخامسة، السادسة، السابعة'),
    ];
    return const AppSettings(
      warrantyMonths: 12,
      alertDays: 30,
      openingBalance: 0,
      collectionGraceDays: 30,
      lowStockThreshold: 5,
      plan: plan,
      categories: [
        Category('مشتريات بضاعة (قطع الفلاتر)', ExpenseGroups.stock),
        Category('نقل وشحن مشتريات', ExpenseGroups.cogs),
        Category('أدوات وتغليف وتجميع', ExpenseGroups.cogs),
        Category('مصروفات نثرية', ExpenseGroups.opex),
        Category('رواتب', ExpenseGroups.opex),
        Category('إعلانات وتسويق', ExpenseGroups.opex),
        Category('إيجار', ExpenseGroups.opex),
        Category('كهرباء ومياه وإنترنت', ExpenseGroups.opex),
        Category('عمولات مبيعات', ExpenseGroups.opex),
        Category('صيانة وقطع غيار للعملاء', ExpenseGroups.opex),
        Category('أخرى', ExpenseGroups.opex),
        Category(supplierSettlementCategory, ExpenseGroups.settlement),
      ],
      paymentMethods: ['نقدي', 'تحويل بنكي', 'فيزا / بطاقة', 'محفظة إلكترونية', creditMethod],
      components: [
        Component('شمعة 1 (ترسيب)', 1, 1),
        Component('شمعة 2 (كربون حبيبي)', 1, 1),
        Component('شمعة 3 (كربون مضغوط)', 1, 1),
        Component('ممبرين', 1, 1),
        Component('شمعة 5 (بوست كربون)', 1, 1),
        Component('شمعة 6 (معدنية)', 0, 1, 'لفلتر 7 مراحل فقط'),
        Component('شمعة 7 (قلوية)', 0, 1, 'لفلتر 7 مراحل فقط'),
        Component('هيكل وحامل الفلتر', 1, 1),
        Component('طلمبة وترانس', 1, 1),
        Component('خزان', 1, 1),
        Component('وصلات وخراطيم (طقم)', 1, 1),
      ],
      governorates: [
        'القاهرة', 'الجيزة', 'الإسكندرية', 'القليوبية', 'الشرقية', 'الدقهلية',
        'الغربية', 'المنوفية', 'البحيرة', 'كفر الشيخ', 'دمياط', 'بورسعيد',
        'الإسماعيلية', 'السويس', 'الفيوم', 'بني سويف', 'المنيا', 'أسيوط',
        'سوهاج', 'قنا', 'الأقصر', 'أسوان', 'البحر الأحمر', 'الوادي الجديد',
        'مطروح', 'شمال سيناء', 'جنوب سيناء',
      ],
    );
  }
}

// ---------------------------------------------------------------- المستخدمون

class AppUser {
  final String email; // lowercase, وهو معرّف المستند
  final String name;
  final String role;
  final bool active;
  final String notes;
  const AppUser(this.email, this.name, this.role, this.active, [this.notes = '']);

  bool get isManager => role == Roles.manager;
  bool get isAccounts => role == Roles.accounts;
  bool get isSalesAdmin => role == Roles.salesAdmin;
  bool get isSales => role == Roles.sales;

  Map<String, dynamic> toMap() =>
      {'email': email, 'name': name, 'role': role, 'active': active, 'notes': notes};
  factory AppUser.fromMap(String id, Map<String, dynamic> m) => AppUser(
      id, _str(m['name']), _str(m['role']), m['active'] != false, _str(m['notes']));
}

// ---------------------------------------------------------------- العميل / البيع

class Customer {
  final String code;
  final String name;
  final String phone;
  final String phone2;
  final String governorate;
  final String city;
  final String address;
  final String model;
  final String serial;
  final DateTime saleDate;
  final DateTime installDate;
  final String rep;
  final String repEmail;
  final String technician;
  final double saleValue;
  final String notes;
  final String status;
  final DateTime? createdAt;
  final String createdBy;

  const Customer({
    required this.code,
    required this.name,
    required this.phone,
    this.phone2 = '',
    this.governorate = '',
    this.city = '',
    this.address = '',
    required this.model,
    required this.serial,
    required this.saleDate,
    required this.installDate,
    this.rep = '',
    this.repEmail = '',
    this.technician = '',
    this.saleValue = 0,
    this.notes = '',
    this.status = RecordStatus.active,
    this.createdAt,
    this.createdBy = '',
  });

  bool get isActive => status != RecordStatus.cancelled;

  DateTime warrantyEnd(int months) => addMonths(installDate, months);

  Map<String, dynamic> toMap() => {
        'code': code,
        'name': name,
        'phone': phone,
        'phone2': phone2,
        'governorate': governorate,
        'city': city,
        'address': address,
        'model': model,
        'serial': serial,
        'saleDate': _ts(saleDate),
        'installDate': _ts(installDate),
        'rep': rep,
        'repEmail': repEmail,
        'technician': technician,
        'saleValue': saleValue,
        'notes': notes,
        'status': status,
        'createdAt': createdAt == null ? FieldValue.serverTimestamp() : _ts(createdAt),
        'createdBy': createdBy,
        // حقل مساعد للبحث
        'search': '$code $name $phone $phone2 $serial'.toLowerCase(),
      };

  factory Customer.fromMap(Map<String, dynamic> m) => Customer(
        code: _str(m['code']),
        name: _str(m['name']),
        phone: _str(m['phone']),
        phone2: _str(m['phone2']),
        governorate: _str(m['governorate']),
        city: _str(m['city']),
        address: _str(m['address']),
        model: _str(m['model']),
        serial: _str(m['serial']),
        saleDate: _date(m['saleDate']) ?? DateTime(2000),
        installDate: _date(m['installDate']) ?? _date(m['saleDate']) ?? DateTime(2000),
        rep: _str(m['rep']),
        repEmail: _str(m['repEmail']),
        technician: _str(m['technician']),
        saleValue: _num(m['saleValue']),
        notes: _str(m['notes']),
        status: m['status'] == null ? RecordStatus.active : _str(m['status']),
        createdAt: _date(m['createdAt']),
        createdBy: _str(m['createdBy']),
      );

  Customer copyWith({
    String? name,
    String? phone,
    String? phone2,
    String? governorate,
    String? city,
    String? address,
    String? model,
    String? serial,
    DateTime? saleDate,
    DateTime? installDate,
    String? rep,
    String? repEmail,
    String? technician,
    double? saleValue,
    String? notes,
    String? status,
  }) =>
      Customer(
        code: code,
        name: name ?? this.name,
        phone: phone ?? this.phone,
        phone2: phone2 ?? this.phone2,
        governorate: governorate ?? this.governorate,
        city: city ?? this.city,
        address: address ?? this.address,
        model: model ?? this.model,
        serial: serial ?? this.serial,
        saleDate: saleDate ?? this.saleDate,
        installDate: installDate ?? this.installDate,
        rep: rep ?? this.rep,
        repEmail: repEmail ?? this.repEmail,
        technician: technician ?? this.technician,
        saleValue: saleValue ?? this.saleValue,
        notes: notes ?? this.notes,
        status: status ?? this.status,
        createdAt: createdAt,
        createdBy: createdBy,
      );
}

// ---------------------------------------------------------------- زيارة صيانة

class Visit {
  final String id;
  final String customerCode;
  final String customerName;
  final String phone;
  final String repEmail;
  final int visitNo;
  final int month;
  final DateTime expectedDate;
  final String candles;
  final String contactStatus;
  final String status;
  final DateTime? actualDate;
  final String candlesChanged;
  final String technician;
  final double cost;
  final String notes;

  const Visit({
    required this.id,
    required this.customerCode,
    required this.customerName,
    required this.phone,
    this.repEmail = '',
    required this.visitNo,
    required this.month,
    required this.expectedDate,
    required this.candles,
    this.contactStatus = 'لم يتم التواصل',
    this.status = VisitStatus.scheduled,
    this.actualDate,
    this.candlesChanged = '',
    this.technician = '',
    this.cost = 0,
    this.notes = '',
  });

  bool get isDone => status == VisitStatus.done;
  bool get isCancelled => status == VisitStatus.cancelled;

  Map<String, dynamic> toMap() => {
        'id': id,
        'customerCode': customerCode,
        'customerName': customerName,
        'phone': phone,
        'repEmail': repEmail,
        'visitNo': visitNo,
        'month': month,
        'expectedDate': _ts(expectedDate),
        'candles': candles,
        'contactStatus': contactStatus,
        'status': status,
        'actualDate': _ts(actualDate),
        'candlesChanged': candlesChanged,
        'technician': technician,
        'cost': cost,
        'notes': notes,
      };

  factory Visit.fromMap(Map<String, dynamic> m) => Visit(
        id: _str(m['id']),
        customerCode: _str(m['customerCode']),
        customerName: _str(m['customerName']),
        phone: _str(m['phone']),
        repEmail: _str(m['repEmail']),
        visitNo: _int(m['visitNo']),
        month: _int(m['month']),
        expectedDate: _date(m['expectedDate']) ?? DateTime(2000),
        candles: _str(m['candles']),
        contactStatus:
            m['contactStatus'] == null ? 'لم يتم التواصل' : _str(m['contactStatus']),
        status: m['status'] == null ? VisitStatus.scheduled : _str(m['status']),
        actualDate: _date(m['actualDate']),
        candlesChanged: _str(m['candlesChanged']),
        technician: _str(m['technician']),
        cost: _num(m['cost']),
        notes: _str(m['notes']),
      );
}

// ---------------------------------------------------------------- القيود المالية

class Payment {
  final String id;
  final int number;
  final DateTime date;
  final String customerCode;
  final String customerName;
  final double amount;
  final String method;
  final String notes;
  final String repEmail;
  const Payment(this.id, this.number, this.date, this.customerCode, this.customerName,
      this.amount, this.method, this.notes, this.repEmail);

  Map<String, dynamic> toMap() => {
        'number': number,
        'date': _ts(date),
        'customerCode': customerCode,
        'customerName': customerName,
        'amount': amount,
        'method': method,
        'notes': notes,
        'repEmail': repEmail,
        'createdAt': FieldValue.serverTimestamp(),
      };
  factory Payment.fromMap(String id, Map<String, dynamic> m) => Payment(
      id,
      _int(m['number']),
      _date(m['date']) ?? DateTime(2000),
      _str(m['customerCode']),
      _str(m['customerName']),
      _num(m['amount']),
      _str(m['method']),
      _str(m['notes']),
      _str(m['repEmail']));
}

class Expense {
  final String id;
  final int number;
  final DateTime date;
  final String category;
  final String group;
  final String description;
  final String payee;
  final double amount;
  final String method;
  final String notes;
  const Expense(this.id, this.number, this.date, this.category, this.group,
      this.description, this.payee, this.amount, this.method, this.notes);

  Map<String, dynamic> toMap() => {
        'number': number,
        'date': _ts(date),
        'category': category,
        'group': group,
        'description': description,
        'payee': payee,
        'amount': amount,
        'method': method,
        'notes': notes,
        'createdAt': FieldValue.serverTimestamp(),
      };
  factory Expense.fromMap(String id, Map<String, dynamic> m) => Expense(
      id,
      _int(m['number']),
      _date(m['date']) ?? DateTime(2000),
      _str(m['category']),
      _str(m['group']),
      _str(m['description']),
      _str(m['payee']),
      _num(m['amount']),
      _str(m['method']),
      _str(m['notes']));
}

class Purchase {
  final String id;
  final int number;
  final DateTime date;
  final String component;
  final double qty;
  final double unitPrice;
  final String supplier;
  final String method;
  final String notes;
  const Purchase(this.id, this.number, this.date, this.component, this.qty,
      this.unitPrice, this.supplier, this.method, this.notes);

  double get total => qty * unitPrice;

  Map<String, dynamic> toMap() => {
        'number': number,
        'date': _ts(date),
        'component': component,
        'qty': qty,
        'unitPrice': unitPrice,
        'total': total,
        'supplier': supplier,
        'method': method,
        'notes': notes,
        'createdAt': FieldValue.serverTimestamp(),
      };
  factory Purchase.fromMap(String id, Map<String, dynamic> m) => Purchase(
      id,
      _int(m['number']),
      _date(m['date']) ?? DateTime(2000),
      _str(m['component']),
      _num(m['qty']),
      _num(m['unitPrice']),
      _str(m['supplier']),
      _str(m['method']),
      _str(m['notes']));
}

class Assembly {
  final String id;
  final int number;
  final DateTime date;
  final String model;
  final int count;
  final String notes;
  const Assembly(this.id, this.number, this.date, this.model, this.count, this.notes);

  Map<String, dynamic> toMap() => {
        'number': number,
        'date': _ts(date),
        'model': model,
        'count': count,
        'notes': notes,
        'createdAt': FieldValue.serverTimestamp(),
      };
  factory Assembly.fromMap(String id, Map<String, dynamic> m) => Assembly(
      id,
      _int(m['number']),
      _date(m['date']) ?? DateTime(2000),
      _str(m['model']),
      _int(m['count']),
      _str(m['notes']));
}
