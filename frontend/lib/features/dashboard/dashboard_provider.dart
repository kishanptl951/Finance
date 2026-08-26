import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/network/api_client.dart';

class DashboardData {
  final Map<String, dynamic> loanSummary;
  final Map<String, dynamic> fdSummary;
  final Map<String, dynamic> alerts;
  final List<dynamic> monthlyTrend;
  final List<dynamic> yearlyTrend;
  final Map<String, dynamic> incomeDistribution;
  final Map<String, dynamic> loanStatusBreakdown;
  final List<dynamic> recentActivity;
  final Map<String, dynamic> moneyFlow;

  DashboardData({
    required this.loanSummary,
    required this.fdSummary,
    required this.alerts,
    required this.monthlyTrend,
    required this.yearlyTrend,
    required this.incomeDistribution,
    required this.loanStatusBreakdown,
    required this.recentActivity,
    required this.moneyFlow,
  });

  factory DashboardData.fromJson(Map<String, dynamic> json) {
    return DashboardData(
      loanSummary: json['loan_summary'] ?? {},
      fdSummary: json['fd_summary'] ?? {},
      alerts: json['alerts'] ?? {},
      monthlyTrend: json['monthly_trend'] ?? [],
      yearlyTrend: json['yearly_trend'] ?? [],
      incomeDistribution: json['income_distribution'] ?? {},
      loanStatusBreakdown: json['loan_status_breakdown'] ?? {},
      recentActivity: json['recent_activity'] ?? [],
      moneyFlow: json['money_flow'] ?? {},
    );
  }
}

class DashboardNotifier extends StateNotifier<AsyncValue<DashboardData>> {
  final _api = ApiClient().dio;

  DashboardNotifier() : super(const AsyncValue.loading()) {
    fetchDashboard();
  }

  Future<void> fetchDashboard() async {
    state = const AsyncValue.loading();
    try {
      final response = await _api.get('/dashboard/');
      final data = DashboardData.fromJson(response.data);
      state = AsyncValue.data(data);
    } catch (e, stack) {
      state = AsyncValue.error(e, stack);
    }
  }
}

final dashboardProvider = StateNotifierProvider.autoDispose<DashboardNotifier, AsyncValue<DashboardData>>((ref) {
  // Keep alive while the widget tree is active, but allow disposal on logout
  final link = ref.keepAlive();
  ref.onDispose(() {});
  return DashboardNotifier();
});
