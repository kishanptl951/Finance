import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dashboard_provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import 'package:fl_chart/fl_chart.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});
  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> with TickerProviderStateMixin {
  late TabController _summaryTab;
  late TabController _financialTab;

  @override
  void initState() {
    super.initState();
    _summaryTab = TabController(length: 2, vsync: this);
    _financialTab = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _summaryTab.dispose();
    _financialTab.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dashboardState = ref.watch(dashboardProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Finance Portfolio'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.read(dashboardProvider.notifier).fetchDashboard(),
          )
        ],
      ),
      body: dashboardState.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 64, color: AppColors.pending),
              const SizedBox(height: 16),
              const Text('Failed to load dashboard data'),
              const SizedBox(height: 8),
              ElevatedButton(
                onPressed: () => ref.read(dashboardProvider.notifier).fetchDashboard(),
                child: const Text('Try Again'),
              )
            ],
          ),
        ),
        data: (data) => SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(context),
              const SizedBox(height: 16),
              _buildMoneyFlowCards(data.moneyFlow, isDark),
              const SizedBox(height: 20),
              _buildTabbedSummary(data, isDark),
              const SizedBox(height: 20),
              _buildTabbedFinancials(data, isDark),
              const SizedBox(height: 20),
              _sectionTitle(context, 'Portfolio Overview'),
              const SizedBox(height: 10),
              _buildPieCharts(data.incomeDistribution, data.loanStatusBreakdown),
              const SizedBox(height: 20),
              _sectionTitle(context, 'Recent Activity'),
              const SizedBox(height: 10),
              _buildRecentActivity(data.recentActivity),
              const SizedBox(height: 20),
              _sectionTitle(context, 'Alerts & Reminders'),
              const SizedBox(height: 10),
              _buildAlertsSection(data.alerts),
              const SizedBox(height: 20),
              _sectionTitle(context, 'Monthly Income Trend'),
              const SizedBox(height: 10),
              _buildIncomeChart(data.monthlyTrend),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Welcome Back,', style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.textSecondaryLight)),
        Text('Agent Dashboard', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold)),
      ],
    );
  }

  Widget _sectionTitle(BuildContext context, String title) {
    return Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold));
  }

  // ─── Money Flow ───
  Widget _buildMoneyFlowCards(Map<String, dynamic> flow, bool isDark) {
    final double moneyOut = double.tryParse(flow['total_money_out']?.toString() ?? '0') ?? 0;
    final double moneyIn = double.tryParse(flow['total_money_in']?.toString() ?? '0') ?? 0;
    final double netProfit = double.tryParse(flow['net_profit']?.toString() ?? '0') ?? 0;
    final double activeInv = double.tryParse(flow['active_investments']?.toString() ?? '0') ?? 0;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF581C87), Color(0xFFA855F7)], begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: AppColors.primary.withValues(alpha: 0.3), blurRadius: 12, offset: const Offset(0, 6))],
      ),
      child: Column(
        children: [
          Row(
            children: [
              _flowItem(Icons.trending_up, 'Deployed', Formatters.formatCurrency(moneyOut)),
              Container(width: 1, height: 40, color: Colors.white24),
              _flowItem(Icons.trending_down, 'Collected', Formatters.formatCurrency(moneyIn)),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(color: Colors.white24, height: 1),
          const SizedBox(height: 12),
          Row(
            children: [
              _flowItem(Icons.account_balance_wallet, 'Net Profit', Formatters.formatCurrency(netProfit)),
              Container(width: 1, height: 40, color: Colors.white24),
              _flowItem(Icons.savings, 'Active Inv.', Formatters.formatCurrency(activeInv)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _flowItem(IconData icon, String label, String value) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, color: Colors.white70, size: 18),
          const SizedBox(height: 4),
          Text(label, style: const TextStyle(color: Colors.white60, fontSize: 10), textAlign: TextAlign.center),
          const SizedBox(height: 2),
          Text(value, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
        ],
      ),
    );
  }

  // ─── Tabbed Summary (Loan / FD) ───
  Widget _buildTabbedSummary(DashboardData data, bool isDark) {
    return _tabbedCard(
      controller: _summaryTab,
      tabs: const [Tab(text: 'Loan Summary'), Tab(text: 'FD Summary')],
      children: [_loanSummaryContent(data.loanSummary), _fdSummaryContent(data.fdSummary)],
      isDark: isDark,
    );
  }

  Widget _loanSummaryContent(Map<String, dynamic> loan) {
    final int total = int.tryParse(loan['total_borrowers']?.toString() ?? '0') ?? 0;
    final int active = int.tryParse(loan['active_borrowers']?.toString() ?? '0') ?? 0;
    final int completed = int.tryParse(loan['completed_borrowers']?.toString() ?? '0') ?? 0;
    final double activeLent = double.tryParse(loan['active_money_lent']?.toString() ?? '0') ?? 0;
    final double thisMonth = double.tryParse(loan['this_month_interest']?.toString() ?? '0') ?? 0;
    final double expectedMonthly = double.tryParse(loan['expected_monthly_interest']?.toString() ?? '0') ?? 0;
    final double yieldPct = activeLent > 0 ? (expectedMonthly / activeLent) * 100 : 0;

    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          // Hero: Total Deployed
          Row(
            children: [
              Expanded(
                child: _heroStat(
                  icon: Icons.account_balance_wallet,
                  label: 'Total Deployed',
                  value: Formatters.formatCurrency(activeLent),
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _heroStat(
                  icon: Icons.currency_rupee,
                  label: 'This Month Earnings',
                  value: Formatters.formatCurrency(expectedMonthly),
                  color: AppColors.success,
                  subtitle: '${yieldPct.toStringAsFixed(1)}% monthly yield',
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _miniStat('Total', '$total', AppColors.primary),
              _miniStat('Active', '$active', AppColors.warning),
              _miniStat('Done', '$completed', AppColors.success),
              _miniStat('Collected', Formatters.formatCurrency(thisMonth), AppColors.primaryLight, small: true),
            ],
          ),
        ],
      ),
    );
  }

  Widget _fdSummaryContent(Map<String, dynamic> fd) {
    final int activeFds = int.tryParse(fd['total_active_fds']?.toString() ?? '0') ?? 0;
    final double totalFd = double.tryParse(fd['total_fd_amount']?.toString() ?? '0') ?? 0;
    final double monthlyInterest = double.tryParse(fd['total_monthly_fd_interest']?.toString() ?? '0') ?? 0;
    final double maturityAmount = double.tryParse(fd['total_fd_maturity_amount']?.toString() ?? '0') ?? 0;
    final double yieldPct = totalFd > 0 ? (monthlyInterest / totalFd) * 100 : 0;

    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          // Hero: Total FD Invested & Monthly Earnings
          Row(
            children: [
              Expanded(
                child: _heroStat(
                  icon: Icons.account_balance,
                  label: 'Total FD Invested',
                  value: Formatters.formatCurrency(totalFd),
                  color: AppColors.active,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _heroStat(
                  icon: Icons.trending_up,
                  label: 'This Month Earnings',
                  value: Formatters.formatCurrency(monthlyInterest),
                  color: AppColors.success,
                  subtitle: '${yieldPct.toStringAsFixed(2)}% monthly yield',
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Bottom: Maturity & counts
          Row(
            children: [
              _miniStat('Active FDs', '$activeFds', AppColors.active),
              _miniStat('Maturity', Formatters.formatCurrency(maturityAmount), const Color(0xFF059669), small: true),
              _miniStat('This Mo.', fd['maturing_this_month']?.toString() ?? '0', AppColors.warning),
              _miniStat('Next Mo.', fd['maturing_next_month']?.toString() ?? '0', AppColors.primaryLight),
            ],
          ),
        ],
      ),
    );
  }

  Widget _heroStat({required IconData icon, required String label, required String value, required Color color, String? subtitle}) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [color.withValues(alpha: 0.12), color.withValues(alpha: 0.04)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(label, style: TextStyle(fontSize: 10, color: color.withValues(alpha: 0.8), fontWeight: FontWeight.w600), maxLines: 1),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(value, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: color), maxLines: 1, overflow: TextOverflow.ellipsis),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(subtitle, style: TextStyle(fontSize: 9, color: color.withValues(alpha: 0.7), fontWeight: FontWeight.w500)),
          ],
        ],
      ),
    );
  }

  Widget _miniStat(String label, String value, Color color, {bool small = false}) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.2)),
        ),
        child: Column(
          children: [
            Container(width: 6, height: 6, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
            const SizedBox(height: 4),
            Text(label, style: const TextStyle(fontSize: 9, color: AppColors.textSecondaryLight), textAlign: TextAlign.center, maxLines: 1),
            const SizedBox(height: 2),
            Text(value, style: TextStyle(fontSize: small ? 11 : 14, fontWeight: FontWeight.bold), textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis),
          ],
        ),
      ),
    );
  }

  // ─── Tabbed Financials (Loan / FD) ───
  Widget _buildTabbedFinancials(DashboardData data, bool isDark) {
    return _tabbedCard(
      controller: _financialTab,
      tabs: const [Tab(text: 'Loan Financials'), Tab(text: 'FD Financials')],
      children: [_loanFinContent(data.loanSummary), _fdFinContent(data.fdSummary)],
      isDark: isDark,
    );
  }

  Widget _loanFinContent(Map<String, dynamic> loan) {
    final double totalLent = double.tryParse(loan['total_money_lent']?.toString() ?? '0') ?? 0;
    final double activeLent = double.tryParse(loan['active_money_lent']?.toString() ?? '0') ?? 0;
    final double totalInterest = double.tryParse(loan['total_interest_earned']?.toString() ?? '0') ?? 0;
    final double expectedMonthly = double.tryParse(loan['expected_monthly_interest']?.toString() ?? '0') ?? 0;
    final double expectedTotal = double.tryParse(loan['expected_total_interest']?.toString() ?? '0') ?? 0;
    final double expectedCollection = double.tryParse(loan['expected_total_collection']?.toString() ?? '0') ?? 0;
    final double principalBack = double.tryParse(loan['principal_collected_back']?.toString() ?? '0') ?? 0;
    final double pending = double.tryParse(loan['pending_collections']?.toString() ?? '0') ?? 0;

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
      child: Column(
        children: [
          _finRow('Total Money Lent', Formatters.formatCurrency(totalLent), AppColors.primary),
          _finRow('Currently Outstanding', Formatters.formatCurrency(activeLent), AppColors.warning),
          _finRow('Principal Collected', Formatters.formatCurrency(principalBack), AppColors.success),
          const Divider(height: 16),
          _finRow('Interest Earned', Formatters.formatCurrency(totalInterest), AppColors.success),
          _finRow('Expected Monthly', Formatters.formatCurrency(expectedMonthly), AppColors.primaryLight),
          _finRow('Expected Total Int. (End of Year)', Formatters.formatCurrency(expectedTotal), AppColors.accent),
          const Divider(height: 16),
          _finRow('Total Collection (End of Year)', Formatters.formatCurrency(expectedCollection), const Color(0xFF059669), bold: true),
          _finRow('Pending This Month', Formatters.formatCurrency(pending), AppColors.pending),
        ],
      ),
    );
  }

  Widget _fdFinContent(Map<String, dynamic> fd) {
    final double totalFd = double.tryParse(fd['total_fd_amount']?.toString() ?? '0') ?? 0;
    final double monthlyInt = double.tryParse(fd['total_monthly_fd_interest']?.toString() ?? '0') ?? 0;
    final double expectedInt = double.tryParse(fd['total_expected_fd_interest']?.toString() ?? '0') ?? 0;
    final double maturity = double.tryParse(fd['total_fd_maturity_amount']?.toString() ?? '0') ?? 0;

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
      child: Column(
        children: [
          _finRow('Total FD Invested', Formatters.formatCurrency(totalFd), AppColors.primary),
          _finRow('Monthly Interest', Formatters.formatCurrency(monthlyInt), AppColors.success),
          _finRow('Expected Interest', Formatters.formatCurrency(expectedInt), AppColors.accent),
          const Divider(height: 16),
          _finRow('Maturity Amount', Formatters.formatCurrency(maturity), const Color(0xFF059669), bold: true),
        ],
      ),
    );
  }

  Widget _finRow(String label, String value, Color color, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(children: [
            Container(width: 7, height: 7, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
            const SizedBox(width: 8),
            Text(label, style: const TextStyle(fontSize: 12, color: AppColors.textSecondaryLight)),
          ]),
          Text(value, style: TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.w600, fontSize: bold ? 14 : 12, color: bold ? color : null)),
        ],
      ),
    );
  }

  // ─── Reusable Tabbed Card ───
  Widget _tabbedCard({required TabController controller, required List<Tab> tabs, required List<Widget> children, required bool isDark}) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: AppColors.borderLight)),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.06)),
            child: TabBar(
              controller: controller,
              labelColor: AppColors.primary,
              unselectedLabelColor: AppColors.textSecondaryLight,
              indicatorColor: AppColors.primary,
              indicatorSize: TabBarIndicatorSize.tab,
              labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
              unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13),
              tabs: tabs,
            ),
          ),
          TabContentSwitcher(controller: controller, children: children),
        ],
      ),
    );
  }

  // ─── Pie Charts ───
  Widget _buildPieCharts(Map<String, dynamic> income, Map<String, dynamic> loanStatus) {
    final double loanIncome = double.tryParse(income['loans']?.toString() ?? '0') ?? 0;
    final double fdIncome = double.tryParse(income['fds']?.toString() ?? '0') ?? 0;
    final int pendingLoans = int.tryParse(loanStatus['pending']?.toString() ?? '0') ?? 0;
    final int completedLoans = int.tryParse(loanStatus['completed']?.toString() ?? '0') ?? 0;

    return Row(
      children: [
        Expanded(child: _pieCard('Income Source', [
          if (loanIncome > 0) PieChartSectionData(color: AppColors.primary, value: loanIncome, title: 'Loans', radius: 28, titleStyle: const TextStyle(fontSize: 9, color: Colors.white, fontWeight: FontWeight.bold)),
          if (fdIncome > 0) PieChartSectionData(color: AppColors.success, value: fdIncome, title: 'FDs', radius: 28, titleStyle: const TextStyle(fontSize: 9, color: Colors.white, fontWeight: FontWeight.bold)),
          if (loanIncome == 0 && fdIncome == 0) PieChartSectionData(color: Colors.grey.shade300, value: 1, title: '', radius: 28),
        ])),
        const SizedBox(width: 10),
        Expanded(child: _pieCard('Loan Status', [
          if (pendingLoans > 0) PieChartSectionData(color: AppColors.pending, value: pendingLoans.toDouble(), title: 'Active\n$pendingLoans', radius: 28, titleStyle: const TextStyle(fontSize: 9, color: Colors.white, fontWeight: FontWeight.bold)),
          if (completedLoans > 0) PieChartSectionData(color: AppColors.success, value: completedLoans.toDouble(), title: 'Done\n$completedLoans', radius: 28, titleStyle: const TextStyle(fontSize: 9, color: Colors.white, fontWeight: FontWeight.bold)),
          if (pendingLoans == 0 && completedLoans == 0) PieChartSectionData(color: Colors.grey.shade300, value: 1, title: '', radius: 28),
        ])),
      ],
    );
  }

  Widget _pieCard(String title, List<PieChartSectionData> sections) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: AppColors.borderLight)),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
            const SizedBox(height: 8),
            SizedBox(height: 100, child: PieChart(PieChartData(sectionsSpace: 2, centerSpaceRadius: 18, sections: sections))),
          ],
        ),
      ),
    );
  }

  // ─── Recent Activity ───
  Widget _buildRecentActivity(List<dynamic> activities) {
    if (activities.isEmpty) {
      return const Card(child: Padding(padding: EdgeInsets.all(14), child: Row(children: [Icon(Icons.history, color: AppColors.textSecondaryLight), SizedBox(width: 12), Text('No recent activity found.')])));
    }
    final displayList = activities.length > 8 ? activities.sublist(0, 8) : activities;
    return Column(
      children: displayList.map<Widget>((item) {
        final type = item['type'] ?? '';
        final description = item['description'] ?? '';
        final dateStr = item['date'] ?? '';
        final amount = double.tryParse(item['amount']?.toString() ?? '0') ?? 0;
        IconData icon; Color iconColor; String prefix;
        switch (type) {
          case 'interest_collected': icon = Icons.trending_up; iconColor = AppColors.success; prefix = '+'; break;
          case 'loan_completed': icon = Icons.check_circle; iconColor = AppColors.success; prefix = '+'; break;
          case 'loan_given': icon = Icons.arrow_upward; iconColor = AppColors.pending; prefix = '-'; break;
          default: icon = Icons.swap_horiz; iconColor = AppColors.primaryLight; prefix = '';
        }
        return Card(
          margin: const EdgeInsets.only(bottom: 6),
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: const BorderSide(color: AppColors.borderLight)),
          child: ListTile(
            dense: true,
            leading: CircleAvatar(radius: 16, backgroundColor: iconColor.withValues(alpha: 0.1), child: Icon(icon, color: iconColor, size: 16)),
            title: Text(description, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500), maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(Formatters.formatDateString(dateStr), style: const TextStyle(fontSize: 10, color: AppColors.textSecondaryLight)),
            trailing: Text('$prefix${Formatters.formatCurrency(amount)}', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: iconColor)),
          ),
        );
      }).toList(),
    );
  }

  // ─── Alerts ───
  Widget _buildAlertsSection(Map<String, dynamic> alerts) {
    final List<dynamic> todaysLoans = alerts['todays_collections'] ?? [];
    final List<dynamic> upcomingLoans = alerts['upcoming_collections'] ?? [];
    final List<dynamic> todaysFds = alerts['todays_maturities'] ?? [];
    final List<dynamic> upcomingFds = alerts['upcoming_maturities'] ?? [];
    final allAlerts = [
      ...todaysLoans.map((i) => {'item': i, 'color': AppColors.pending}),
      ...upcomingLoans.map((i) => {'item': i, 'color': AppColors.warning}),
      ...todaysFds.map((i) => {'item': i, 'color': AppColors.success}),
      ...upcomingFds.map((i) => {'item': i, 'color': AppColors.active}),
    ];
    if (allAlerts.isEmpty) {
      return const Card(child: Padding(padding: EdgeInsets.all(14), child: Row(children: [Icon(Icons.check_circle_outline, color: AppColors.success), SizedBox(width: 12), Text('No pending payments or maturities today!')])));
    }
    return Card(
      elevation: 0, clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: AppColors.borderLight)),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowColor: WidgetStateProperty.all(AppColors.primary.withValues(alpha: 0.1)),
          dataRowMinHeight: 36, dataRowMaxHeight: 42, headingRowHeight: 40,
          columns: const [
            DataColumn(label: Text('Type', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
            DataColumn(label: Text('Name', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
            DataColumn(label: Text('Amount', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
            DataColumn(label: Text('Due', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
          ],
          rows: allAlerts.map((alertMap) {
            final item = alertMap['item'] as Map<String, dynamic>;
            final color = alertMap['color'] as Color;
            final typeStr = item['type'] == 'fd' ? 'FD' : 'Loan';
            final icon = item['type'] == 'fd' ? Icons.account_balance : Icons.currency_rupee;
            return DataRow(cells: [
              DataCell(Row(children: [Icon(icon, size: 14, color: color), const SizedBox(width: 4), Text(typeStr, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 11))])),
              DataCell(Text(item['client_name'] ?? '', style: const TextStyle(fontSize: 11))),
              DataCell(Text(Formatters.formatCurrency(double.tryParse(item['amount']?.toString() ?? '0') ?? 0), style: const TextStyle(fontSize: 11))),
              DataCell(Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
                child: Text(item['due_date'] ?? '', style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.bold)),
              )),
            ]);
          }).toList(),
        ),
      ),
    );
  }

  // ─── Income Chart ───
  Widget _buildIncomeChart(List<dynamic> trend) {
    if (trend.isEmpty) return const SizedBox();
    final maxVal = trend.map((e) => double.tryParse(e['value'].toString()) ?? 0).reduce((a, b) => a > b ? a : b);
    final maxY = maxVal == 0 ? 100.0 : maxVal * 1.2;
    return Container(
      height: 180,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: AppColors.cardLight, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.borderLight)),
      child: BarChart(BarChartData(
        alignment: BarChartAlignment.spaceAround, maxY: maxY,
        barTouchData: BarTouchData(enabled: false),
        titlesData: FlTitlesData(
          show: true,
          bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, getTitlesWidget: (double value, TitleMeta meta) {
            int index = value.toInt();
            if (index >= 0 && index < trend.length) return Text(trend[index]['label'], style: const TextStyle(color: AppColors.textSecondaryLight, fontSize: 9));
            return const Text('');
          })),
          leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        barGroups: trend.asMap().entries.map((entry) {
          return BarChartGroupData(x: entry.key, barRods: [
            BarChartRodData(toY: double.tryParse(entry.value['value'].toString()) ?? 0, color: AppColors.primaryLight, width: 10, borderRadius: BorderRadius.circular(4)),
          ]);
        }).toList(),
      )),
    );
  }
}

// Animated tab content switcher
class TabContentSwitcher extends StatefulWidget {
  final TabController controller;
  final List<Widget> children;
  const TabContentSwitcher({super.key, required this.controller, required this.children});
  @override
  State<TabContentSwitcher> createState() => _TabContentSwitcherState();
}

class _TabContentSwitcherState extends State<TabContentSwitcher> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onTabChanged);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onTabChanged);
    super.dispose();
  }

  void _onTabChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      child: KeyedSubtree(
        key: ValueKey(widget.controller.index),
        child: widget.children[widget.controller.index],
      ),
    );
  }
}
