import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/network/api_client.dart';
import '../dashboard/dashboard_provider.dart';

class FixedDeposit {
  final int id;
  final String clientName;
  final String phone;
  final String bankName;
  final double fdAmount;
  final double interestRate;
  final double monthlyInterest;
  final double totalInterest;
  final double maturityAmount;
  final DateTime startDate;
  final DateTime maturityDate;
  final String status;
  final String? notes;

  FixedDeposit({
    required this.id,
    required this.clientName,
    required this.phone,
    required this.bankName,
    required this.fdAmount,
    required this.interestRate,
    required this.monthlyInterest,
    required this.totalInterest,
    required this.maturityAmount,
    required this.startDate,
    required this.maturityDate,
    required this.status,
    this.notes,
  });

  factory FixedDeposit.fromJson(Map<String, dynamic> json) {
    return FixedDeposit(
      id: json['id'],
      clientName: json['client_name'],
      phone: json['phone'],
      bankName: json['bank_name'],
      fdAmount: double.tryParse(json['fd_amount']?.toString() ?? '0') ?? 0,
      interestRate: double.tryParse(json['interest_rate']?.toString() ?? '0') ?? 0,
      monthlyInterest: double.tryParse(json['monthly_interest']?.toString() ?? '0') ?? 0,
      totalInterest: double.tryParse(json['total_interest']?.toString() ?? '0') ?? 0,
      maturityAmount: double.tryParse(json['maturity_amount']?.toString() ?? '0') ?? 0,
      startDate: DateTime.parse(json['start_date']),
      maturityDate: DateTime.parse(json['maturity_date']),
      status: json['status'] ?? 'Active',
      notes: json['notes'],
    );
  }
}

class FDSummaryData {
  final int totalActiveFds;
  final int totalFds;
  final double totalInvested;
  final double totalMonthlyYield;
  final double totalYearlyYield;
  final double totalMaturityValue;
  final double totalYearEndValue;
  final double totalInterestThisYear;
  final double percentageGainThisYear;

  FDSummaryData({
    required this.totalActiveFds,
    required this.totalFds,
    required this.totalInvested,
    required this.totalMonthlyYield,
    required this.totalYearlyYield,
    required this.totalMaturityValue,
    required this.totalYearEndValue,
    required this.totalInterestThisYear,
    required this.percentageGainThisYear,
  });

  factory FDSummaryData.fromJson(Map<String, dynamic> json) {
    return FDSummaryData(
      totalActiveFds: json['total_active_fds'] ?? 0,
      totalFds: json['total_fds'] ?? 0,
      totalInvested: double.tryParse(json['total_invested']?.toString() ?? '0') ?? 0,
      totalMonthlyYield: double.tryParse(json['total_monthly_yield']?.toString() ?? '0') ?? 0,
      totalYearlyYield: double.tryParse(json['total_yearly_yield']?.toString() ?? '0') ?? 0,
      totalMaturityValue: double.tryParse(json['total_maturity_value']?.toString() ?? '0') ?? 0,
      totalYearEndValue: double.tryParse(json['total_year_end_value']?.toString() ?? '0') ?? 0,
      totalInterestThisYear: double.tryParse(json['total_interest_this_year']?.toString() ?? '0') ?? 0,
      percentageGainThisYear: double.tryParse(json['percentage_gain_this_year']?.toString() ?? '0') ?? 0,
    );
  }
}

class FDNotifier extends StateNotifier<AsyncValue<List<FixedDeposit>>> {
  final _api = ApiClient().dio;
  final Ref ref;

  FDNotifier(this.ref) : super(const AsyncValue.loading()) {
    fetchFDs();
  }

  Future<void> fetchFDs({String? search, String? statusFilter}) async {
    try {
      final queryParams = <String, dynamic>{};
      if (search != null && search.isNotEmpty) queryParams['search'] = search;
      if (statusFilter != null && statusFilter.isNotEmpty) queryParams['status_filter'] = statusFilter;

      final response = await _api.get('/fds/', queryParameters: queryParams);
      final list = (response.data as List).map((e) => FixedDeposit.fromJson(e)).toList();
      state = AsyncValue.data(list);
    } catch (e, stack) {
      state = AsyncValue.error(e, stack);
    }
  }

  Future<void> addFD(Map<String, dynamic> data) async {
    try {
      await _api.post('/fds/', data: data);
      await fetchFDs();
      ref.read(dashboardProvider.notifier).fetchDashboard();
      ref.invalidate(fdSummaryProvider);
    } catch (e) {
      rethrow;
    }
  }

  Future<void> updateFD(int id, Map<String, dynamic> data) async {
    try {
      await _api.put('/fds/$id', data: data);
      await fetchFDs();
      ref.read(dashboardProvider.notifier).fetchDashboard();
      ref.invalidate(fdSummaryProvider);
    } catch (e) {
      rethrow;
    }
  }

  Future<void> deleteFD(int id) async {
    try {
      await _api.delete('/fds/$id');
      await fetchFDs();
      ref.read(dashboardProvider.notifier).fetchDashboard();
      ref.invalidate(fdSummaryProvider);
    } catch (e) {
      rethrow;
    }
  }

  Future<void> renewFD(int id, {double? newInterestRate, int? newTenureMonths}) async {
    try {
      final data = <String, dynamic>{};
      if (newInterestRate != null) data['new_interest_rate'] = newInterestRate;
      if (newTenureMonths != null) data['new_tenure_months'] = newTenureMonths;

      await _api.post('/fds/$id/renew', data: data.isEmpty ? null : data);
      await fetchFDs();
      ref.read(dashboardProvider.notifier).fetchDashboard();
      ref.invalidate(fdSummaryProvider);
    } catch (e) {
      rethrow;
    }
  }

  Future<void> breakFD(int id) async {
    try {
      await _api.post('/fds/$id/break');
      await fetchFDs();
      ref.read(dashboardProvider.notifier).fetchDashboard();
      ref.invalidate(fdSummaryProvider);
    } catch (e) {
      rethrow;
    }
  }

  Future<void> completeFD(int id) async {
    try {
      await _api.post('/fds/$id/complete');
      await fetchFDs();
      ref.read(dashboardProvider.notifier).fetchDashboard();
      ref.invalidate(fdSummaryProvider);
    } catch (e) {
      rethrow;
    }
  }
}

final fdsProvider = StateNotifierProvider.autoDispose<FDNotifier, AsyncValue<List<FixedDeposit>>>((ref) {
  final link = ref.keepAlive();
  return FDNotifier(ref);
});

final fdSummaryProvider = FutureProvider.autoDispose<FDSummaryData>((ref) async {
  final api = ApiClient().dio;
  final response = await api.get('/fds/summary');
  return FDSummaryData.fromJson(response.data);
});
