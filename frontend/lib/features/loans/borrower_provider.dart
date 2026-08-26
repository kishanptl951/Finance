import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/network/api_client.dart';
import '../dashboard/dashboard_provider.dart';

class Borrower {
  final int id;
  final String name;
  final String phone;
  final String? address;
  final double loanAmount;
  final double interestRate;
  final double monthlyInterest;

  final DateTime startDate;
  final DateTime? nextDueDate;
  final String? notes;
  final String status;
  final int renewalCount;
  final double totalInterestEarned;
  final List<dynamic> payments;

  Borrower({
    required this.id,
    required this.name,
    required this.phone,
    this.address,
    required this.loanAmount,
    required this.interestRate,
    required this.monthlyInterest,

    required this.startDate,
    this.nextDueDate,
    this.notes,
    required this.status,
    required this.renewalCount,
    required this.totalInterestEarned,
    required this.payments,
  });

  factory Borrower.fromJson(Map<String, dynamic> json) {
    final monthlyInterest = double.tryParse(json['monthly_interest']?.toString() ?? '0') ?? 0;
    return Borrower(
      id: json['id'],
      name: json['name'],
      phone: json['phone'],
      address: json['address'],
      loanAmount: double.tryParse(json['loan_amount']?.toString() ?? '0') ?? 0,
      interestRate: double.tryParse(json['interest_rate']?.toString() ?? '0') ?? 0,
      monthlyInterest: monthlyInterest,

      startDate: json['start_date'] != null ? DateTime.parse(json['start_date']) : DateTime.now(),
      nextDueDate: json['next_due_date'] != null ? DateTime.parse(json['next_due_date']) : null,
      notes: json['notes'],
      status: json['status'] ?? 'Pending',
      renewalCount: json['renewal_count'] ?? 0,
      totalInterestEarned: double.tryParse(json['total_interest_earned']?.toString() ?? '0') ?? 0,
      payments: json['payments'] ?? [],
    );
  }
}

class BorrowerNotifier extends StateNotifier<AsyncValue<List<Borrower>>> {
  final _api = ApiClient().dio;
  final Ref ref;

  BorrowerNotifier(this.ref) : super(const AsyncValue.loading()) {
    fetchBorrowers();
  }

  Future<void> fetchBorrowers({String? search, String? statusFilter}) async {
    try {
      final queryParams = <String, dynamic>{};
      if (search != null && search.isNotEmpty) queryParams['search'] = search;
      if (statusFilter != null && statusFilter.isNotEmpty) queryParams['status_filter'] = statusFilter;

      final response = await _api.get('/borrowers/', queryParameters: queryParams);
      final list = (response.data as List).map((e) => Borrower.fromJson(e)).toList();
      state = AsyncValue.data(list);
    } catch (e, stack) {
      state = AsyncValue.error(e, stack);
    }
  }

  Future<void> addBorrower(Map<String, dynamic> data) async {
    try {
      await _api.post('/borrowers/', data: data);
      await fetchBorrowers();
      ref.read(dashboardProvider.notifier).fetchDashboard(); // auto update stats
    } catch (e) {
      rethrow;
    }
  }

  Future<void> updateBorrower(int id, Map<String, dynamic> data) async {
    try {
      await _api.put('/borrowers/$id', data: data);
      await fetchBorrowers();
      ref.read(dashboardProvider.notifier).fetchDashboard();
    } catch (e) {
      rethrow;
    }
  }

  Future<void> deleteBorrower(int id) async {
    try {
      await _api.delete('/borrowers/$id');
      await fetchBorrowers();
      ref.read(dashboardProvider.notifier).fetchDashboard();
    } catch (e) {
      rethrow;
    }
  }

  Future<void> completeLoan(int id) async {
    try {
      await _api.post('/borrowers/$id/pay');
      await fetchBorrowers();
      ref.read(dashboardProvider.notifier).fetchDashboard();
    } catch (e) {
      rethrow;
    }
  }

  Future<void> renewLoan(int id) async {
    try {
      await _api.post('/borrowers/$id/renew');
      await fetchBorrowers();
      ref.read(dashboardProvider.notifier).fetchDashboard();
    } catch (e) {
      rethrow;
    }
  }

  Future<void> partialPayment(int id, double interestAmount, double principalAmount) async {
    try {
      await _api.post(
        '/borrowers/$id/partial-pay',
        data: {
          'interest_amount': interestAmount,
          'principal_amount': principalAmount,
        },
      );
      await fetchBorrowers();
      ref.read(dashboardProvider.notifier).fetchDashboard();
    } catch (e) {
      rethrow;
    }
  }
}

final borrowersProvider = StateNotifierProvider.autoDispose<BorrowerNotifier, AsyncValue<List<Borrower>>>((ref) {
  final link = ref.keepAlive();
  return BorrowerNotifier(ref);
});
