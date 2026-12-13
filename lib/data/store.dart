import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../core/calc.dart';
import '../core/models.dart';

enum AuthState { loading, signedOut, notAuthorized, inactive, ready }

/// صلاحيات الشاشات حسب الدور
class Perms {
  final AppUser u;
  Perms(this.u);
  bool get m => u.isManager;
  bool get acc => u.isAccounts;
  bool get sa => u.isSalesAdmin;
  bool get rep => u.isSales;

  bool get dashboard => m;
  bool get newSale => m || sa || rep;
  bool get salesLog => true;
  bool get salesReports => m || sa;
  bool get editCustomer => m || sa;
  bool get collections => m || acc || sa;
  bool get inventory => m || acc || sa;
  bool get purchases => m || acc;
  bool get assembly => m || sa;
  bool get finance => m || acc;
  bool get service => m || sa;
  bool get managementReports => m;
  bool get settings => m;
  bool get delete => m;
  bool get seeAllCustomers => !rep;
}

class Store extends ChangeNotifier {
  late final FirebaseAuth _auth;
  late final FirebaseFirestore _db;

  /// وضع العرض التجريبي: بيانات وهمية في الذاكرة بدون Firebase (للمعاينة فقط)
  final bool demo;

  Store({FirebaseAuth? auth, FirebaseFirestore? db}) : demo = false {
    _auth = auth ?? FirebaseAuth.instance;
    _db = db ?? FirebaseFirestore.instance;
    _authSub = _auth.authStateChanges().listen(_onAuth);
  }

  Store.demo(AppUser user, void Function(Store) seed) : demo = true {
    me = user;
    authEmail = user.email;
    state = AuthState.ready;
    seed(this);
  }

  StreamSubscription<User?>? _authSub;
  final List<StreamSubscription> _subs = [];
  StreamSubscription? _userSub;

  AuthState state = AuthState.loading;
  String? authEmail;
  AppUser? me;
  bool canBootstrap = false;

  AppSettings settings = AppSettings.defaults();
  List<Customer> customers = [];
  List<Visit> visits = [];
  List<Payment> payments = [];
  List<Expense> expenses = [];
  List<Purchase> purchases = [];
  List<Assembly> assemblies = [];
  List<AppUser> users = [];

  Perms get perms => Perms(me!);

  Snapshot get snap => Snapshot(
        settings: settings,
        customers: customers,
        visits: visits,
        payments: payments,
        expenses: expenses,
        purchases: purchases,
        assemblies: assemblies,
      );

  CollectionReference<Map<String, dynamic>> col(String name) {
    if (demo) throw Exception('ده وضع عرض تجريبي — الحفظ متاح بعد ربط Firebase');
    return _db.collection(name);
  }

  // ------------------------------------------------------------------ Auth

  Future<void> _onAuth(User? user) async {
    _cancelData();
    await _userSub?.cancel();
    me = null;
    if (user == null || user.email == null) {
      authEmail = null;
      state = AuthState.signedOut;
      notifyListeners();
      return;
    }
    authEmail = user.email!.toLowerCase();
    state = AuthState.loading;
    notifyListeners();

    _userSub = col('users').doc(authEmail).snapshots().listen((doc) async {
      if (!doc.exists) {
        final boot = await col('meta').doc('bootstrap').get();
        canBootstrap = !boot.exists;
        me = null;
        _cancelData();
        state = AuthState.notAuthorized;
        notifyListeners();
        return;
      }
      final u = AppUser.fromMap(doc.id, doc.data()!);
      final roleChanged = me?.role != u.role || me?.active != u.active;
      me = u;
      if (!u.active) {
        _cancelData();
        state = AuthState.inactive;
      } else {
        state = AuthState.ready;
        if (roleChanged) _subscribeData();
      }
      notifyListeners();
    }, onError: (_) {
      state = AuthState.notAuthorized;
      notifyListeners();
    });
  }

  Future<void> signIn(String email, String password) =>
      _auth.signInWithEmailAndPassword(email: email.trim(), password: password);

  Future<void> register(String email, String password) =>
      _auth.createUserWithEmailAndPassword(email: email.trim(), password: password);

  Future<void> resetPassword(String email) =>
      _auth.sendPasswordResetEmail(email: email.trim());

  Future<void> signOut() async {
    if (demo) return;
    await _auth.signOut();
  }

  /// أول مستخدم في النظام يبقى «مدير» تلقائيًا
  Future<void> bootstrapAsManager(String name) async {
    final b = _db.batch();
    b.set(col('meta').doc('bootstrap'),
        {'by': authEmail, 'at': FieldValue.serverTimestamp()});
    b.set(col('users').doc(authEmail),
        AppUser(authEmail!, name, Roles.manager, true, 'أول مدير').toMap());
    b.set(col('settings').doc('app'), AppSettings.defaults().toMap());
    await b.commit();
  }

  // ------------------------------------------------------------------ Data

  void _cancelData() {
    for (final s in _subs) {
      s.cancel();
    }
    _subs.clear();
    customers = [];
    visits = [];
    payments = [];
    expenses = [];
    purchases = [];
    assemblies = [];
    users = [];
  }

  void _listen<T>(Query<Map<String, dynamic>> q, T Function(QueryDocumentSnapshot<Map<String, dynamic>>) f,
      void Function(List<T>) set) {
    _subs.add(q.snapshots().listen((s) {
      set(s.docs.map(f).toList());
      notifyListeners();
    }, onError: (e) => debugPrint('Firestore error: $e')));
  }

  void _subscribeData() {
    _cancelData();
    final p = perms;
    _subs.add(col('settings').doc('app').snapshots().listen((d) {
      settings = AppSettings.fromMap(d.data());
      notifyListeners();
    }));

    Query<Map<String, dynamic>> scoped(String name) => p.seeAllCustomers
        ? col(name)
        : col(name).where('repEmail', isEqualTo: authEmail);

    _listen<Customer>(scoped('customers'), (d) => Customer.fromMap(d.data()),
        (l) => customers = l..sort((a, b) => b.saleDate.compareTo(a.saleDate)));
    _listen<Payment>(scoped('payments'), (d) => Payment.fromMap(d.id, d.data()),
        (l) => payments = l..sort((a, b) => b.number.compareTo(a.number)));
    _listen<Visit>(scoped('visits'), (d) => Visit.fromMap(d.data()), (l) => visits = l);

    if (p.inventory || p.dashboard) {
      _listen<Purchase>(col('purchases'), (d) => Purchase.fromMap(d.id, d.data()),
          (l) => purchases = l..sort((a, b) => b.number.compareTo(a.number)));
      _listen<Assembly>(col('assemblies'), (d) => Assembly.fromMap(d.id, d.data()),
          (l) => assemblies = l..sort((a, b) => b.number.compareTo(a.number)));
    }
    if (p.finance) {
      _listen<Expense>(col('expenses'), (d) => Expense.fromMap(d.id, d.data()),
          (l) => expenses = l..sort((a, b) => b.number.compareTo(a.number)));
    }
    if (!p.rep) {
      _listen<AppUser>(col('users'), (d) => AppUser.fromMap(d.id, d.data()),
          (l) => users = l..sort((a, b) => a.role.compareTo(b.role)));
    }
  }

  // ------------------------------------------------------------------ Writes

  /// يقرأ كل العدادات المطلوبة أولًا (قاعدة Firestore: كل القراءات قبل أي كتابة) ثم يزوّدها
  Future<List<int>> _nextNumbers(Transaction tx, List<String> counters) async {
    final refs = counters.map((c) => col('counters').doc(c)).toList();
    final nums = <int>[];
    for (final r in refs) {
      final snap = await tx.get(r);
      nums.add(((snap.data()?['next'] as num?) ?? 1).toInt());
    }
    for (var i = 0; i < refs.length; i++) {
      tx.set(refs[i], {'next': nums[i] + 1});
    }
    return nums;
  }

  Future<int> _nextNumber(Transaction tx, String counter) async =>
      (await _nextNumbers(tx, [counter])).first;

  /// تسجيل بيع جديد: كود عميل تلقائي + جدول صيانة كامل + دفعة مقدمة اختيارية
  Future<String> addSale(Customer draft, {double downPayment = 0, String method = 'نقدي'}) {
    col('customers');
    return _db.runTransaction((tx) async {
      final nums = await _nextNumbers(
          tx, downPayment > 0 ? ['customers', 'payments'] : ['customers']);
      final n = nums.first;
      final payNo = downPayment > 0 ? nums[1] : 0;
      final code = 'RV-${n.toString().padLeft(4, '0')}';
      final c = Customer(
        code: code,
        name: draft.name,
        phone: draft.phone,
        phone2: draft.phone2,
        governorate: draft.governorate,
        city: draft.city,
        address: draft.address,
        model: draft.model,
        serial: draft.serial,
        saleDate: draft.saleDate,
        installDate: draft.installDate,
        rep: draft.rep,
        repEmail: draft.repEmail,
        technician: draft.technician,
        saleValue: draft.saleValue,
        notes: draft.notes,
        createdBy: authEmail ?? '',
      );
      tx.set(col('customers').doc(code), c.toMap());
      for (final v in buildVisits(c, settings)) {
        tx.set(col('visits').doc(v.id), v.toMap());
      }
      if (downPayment > 0) {
        tx.set(
            col('payments').doc(),
            Payment('', payNo, c.saleDate, code, c.name, downPayment, method,
                    'دفعة مع البيع', c.repEmail)
                .toMap());
      }
      return code;
    });
  }

  /// تعديل بيانات عميل — لو اتغير الموديل أو تاريخ التركيب يتعاد توليد الزيارات اللي لسه متنفذتش
  Future<void> updateCustomer(Customer old, Customer c) async {
    col('customers');
    final b = _db.batch();
    final m = c.toMap()..remove('createdAt');
    b.update(col('customers').doc(c.code), m);
    final mine = visits.where((v) => v.customerCode == c.code).toList();
    final rebuild = old.model != c.model || dateOnly(old.installDate) != dateOnly(c.installDate);
    if (rebuild) {
      final doneIds = mine.where((v) => v.isDone).map((v) => v.id).toSet();
      for (final v in buildVisits(c, settings)) {
        if (doneIds.contains(v.id)) continue;
        b.set(col('visits').doc(v.id), v.toMap());
      }
    } else if (old.name != c.name || old.phone != c.phone || old.repEmail != c.repEmail) {
      for (final v in mine) {
        b.update(col('visits').doc(v.id),
            {'customerName': c.name, 'phone': c.phone, 'repEmail': c.repEmail});
      }
    }
    await b.commit();
  }

  Future<void> setCustomerStatus(Customer c, String status) async {
    col('customers');
    final b = _db.batch();
    b.update(col('customers').doc(c.code), {'status': status});
    for (final v in visits.where((v) => v.customerCode == c.code && !v.isDone)) {
      b.update(col('visits').doc(v.id), {
        'status': status == RecordStatus.cancelled ? VisitStatus.cancelled : VisitStatus.scheduled
      });
    }
    await b.commit();
  }

  Future<void> addPayment(Customer c, DateTime date, double amount, String method, String notes) =>
      _tx((tx) async {
        final n = await _nextNumber(tx, 'payments');
        tx.set(col('payments').doc(),
            Payment('', n, date, c.code, c.name, amount, method, notes, c.repEmail).toMap());
      });

  Future<void> addExpense(DateTime date, String category, String description, String payee,
          double amount, String method, String notes) =>
      _tx((tx) async {
        final n = await _nextNumber(tx, 'expenses');
        tx.set(
            col('expenses').doc(),
            Expense('', n, date, category, settings.groupOf(category), description, payee,
                    amount, method, notes)
                .toMap());
      });

  Future<void> addPurchase(DateTime date, String component, double qty, double unitPrice,
          String supplier, String method, String notes) =>
      _tx((tx) async {
        final n = await _nextNumber(tx, 'purchases');
        tx.set(col('purchases').doc(),
            Purchase('', n, date, component, qty, unitPrice, supplier, method, notes).toMap());
      });

  Future<void> addAssembly(DateTime date, String model, int count, String notes) =>
      _tx((tx) async {
        final n = await _nextNumber(tx, 'assemblies');
        tx.set(col('assemblies').doc(), Assembly('', n, date, model, count, notes).toMap());
      });

  Future<T> _tx<T>(Future<T> Function(Transaction) f) {
    col('counters');
    return _db.runTransaction(f);
  }

  Future<void> deleteDoc(String collection, String id) => col(collection).doc(id).delete();

  Future<void> setContactStatus(Visit v, String status) =>
      col('visits').doc(v.id).update({'contactStatus': status});

  Future<void> executeVisit(Visit v,
      {String? contactStatus,
      required DateTime actualDate,
      required String candlesChanged,
      required String technician,
      required double cost,
      required String notes}) {
    return col('visits').doc(v.id).update({
      if (contactStatus != null && contactStatus.isNotEmpty) 'contactStatus': contactStatus,
      'status': VisitStatus.done,
      'actualDate': Timestamp.fromDate(actualDate),
      'candlesChanged': candlesChanged,
      'technician': technician,
      'cost': cost,
      'notes': notes,
      'executedBy': authEmail,
    });
  }

  Future<void> undoVisit(Visit v) => col('visits').doc(v.id).update({
        'status': VisitStatus.scheduled,
        'actualDate': null,
        'candlesChanged': '',
        'technician': '',
        'cost': 0,
      });

  Future<void> saveSettings(AppSettings s) => col('settings').doc('app').set(s.toMap());

  Future<void> saveUser(AppUser u) =>
      col('users').doc(u.email.trim().toLowerCase()).set(u.toMap());

  Future<void> deleteUser(String email) => col('users').doc(email).delete();

  @override
  void dispose() {
    _authSub?.cancel();
    _userSub?.cancel();
    _cancelData();
    super.dispose();
  }
}
