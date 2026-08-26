import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'borrower_provider.dart';
import 'add_borrower_screen.dart';
import 'borrower_detail_screen.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/pdf_generator.dart';

class BorrowerListScreen extends ConsumerStatefulWidget {
  const BorrowerListScreen({super.key});

  @override
  ConsumerState<BorrowerListScreen> createState() => _BorrowerListScreenState();
}

enum BorrowerSortOption { name, amountDesc, amountAsc, dateDesc }

class _BorrowerListScreenState extends ConsumerState<BorrowerListScreen> {
  final _searchController = TextEditingController();
  BorrowerSortOption _sortOption = BorrowerSortOption.dateDesc;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String query) {
    ref.read(borrowersProvider.notifier).fetchBorrowers(search: query);
  }

  void _confirmDelete(int id, String name) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Borrower'),
        content: Text('Are you sure you want to delete borrower $name? All payment history will be lost.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              ref.read(borrowersProvider.notifier).deleteBorrower(id);
              Navigator.of(ctx).pop();
            },
            child: const Text('Delete', style: TextStyle(color: AppColors.pending)),
          ),
        ],
      ),
    );
  }

  void _confirmRenew(Borrower b) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Renew Loan'),
        content: Text('Pay interest only: ${Formatters.formatCurrency(b.monthlyInterest)}\n\nLoan will renew for next month with same principal ${Formatters.formatCurrency(b.loanAmount)} @ ${b.interestRate}%'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              ref.read(borrowersProvider.notifier).renewLoan(b.id);
              Navigator.of(ctx).pop();
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange, foregroundColor: Colors.white),
            child: const Text('Confirm Renew'),
          ),
        ],
      ),
    );
  }

  void _confirmComplete(Borrower b) {
    final totalAmount = b.loanAmount + b.monthlyInterest;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Complete Loan'),
        content: Text('Collect full settlement amount: ${Formatters.formatCurrency(totalAmount)}\n(Principal: ${Formatters.formatCurrency(b.loanAmount)} + Interest: ${Formatters.formatCurrency(b.monthlyInterest)})'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.of(ctx).pop();
              try {
                await ref.read(borrowersProvider.notifier).completeLoan(b.id);
                if (mounted) _showCelebrationDialog(b);
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
                }
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.success, foregroundColor: Colors.white),
            child: const Text('Confirm Settlement'),
          ),
        ],
      ),
    );
  }

  void _confirmPartialPay(Borrower b) {
    final interestCtrl = TextEditingController(text: b.monthlyInterest.toStringAsFixed(2));
    final principalCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Partial Payment'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Enter amounts for interest and principal return:'),
            const SizedBox(height: 12),
            TextField(
              controller: interestCtrl,
              decoration: const InputDecoration(labelText: 'Interest Amount (₹)', border: OutlineInputBorder()),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: principalCtrl,
              decoration: const InputDecoration(labelText: 'Principal Return Amount (₹)', border: OutlineInputBorder()),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final interest = double.tryParse(interestCtrl.text) ?? 0;
              final principal = double.tryParse(principalCtrl.text) ?? 0;
              if (interest > 0 || principal > 0) {
                Navigator.of(ctx).pop();
                try {
                  await ref.read(borrowersProvider.notifier).partialPayment(b.id, interest, principal);
                  if (mounted && principal >= b.loanAmount) {
                     _showCelebrationDialog(b);
                  } else if (mounted) {
                     ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Partial payment successful')));
                  }
                } catch (e) {
                  if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
                }
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
  }

  void _showCelebrationDialog(Borrower b) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Column(
          children: [
            Icon(Icons.celebration, color: Colors.orange, size: 48),
            SizedBox(height: 8),
            Text('All Payment Done!', style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.success)),
          ],
        ),
        content: Text('${b.name} has successfully completed the loan of ${Formatters.formatCurrency(b.loanAmount)}. \n\nTotal Renewals: ${b.renewalCount}\nEstimated Total Interest Earned: ${Formatters.formatCurrency(b.totalInterestEarned + b.monthlyInterest)}', textAlign: TextAlign.center),
        actions: [
          Center(
            child: ElevatedButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Awesome!'),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final borrowersState = ref.watch(borrowersProvider);

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Borrowers'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Current Entries'),
              Tab(text: 'Past Entries'),
            ],
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.add),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const AddBorrowerScreen()),
              ),
            )
          ],
        ),
        body: Column(
          children: [
            // Summary Header (always visible)
            borrowersState.when(
              loading: () => const SizedBox(),
              error: (_, __) => const SizedBox(),
              data: (list) => _buildSummaryHeader(list),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      onChanged: _onSearchChanged,
                      decoration: InputDecoration(
                        hintText: 'Search by Name or Phone',
                        prefixIcon: const Icon(Icons.search, color: AppColors.primary),
                        filled: true,
                        fillColor: AppColors.cardLight,
                        contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: AppColors.borderLight),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: AppColors.borderLight),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    decoration: BoxDecoration(
                      color: AppColors.cardLight,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.borderLight),
                    ),
                    child: PopupMenuButton<BorrowerSortOption>(
                      icon: const Icon(Icons.sort, color: AppColors.primary),
                      tooltip: 'Sort Borrowers',
                      onSelected: (val) => setState(() => _sortOption = val),
                      itemBuilder: (ctx) => [
                        const PopupMenuItem(value: BorrowerSortOption.name, child: Text('Name (A-Z)')),
                        const PopupMenuItem(value: BorrowerSortOption.amountDesc, child: Text('Amount (High to Low)')),
                        const PopupMenuItem(value: BorrowerSortOption.amountAsc, child: Text('Amount (Low to High)')),
                        const PopupMenuItem(value: BorrowerSortOption.dateDesc, child: Text('Recent First')),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            // Tab Views
            Expanded(
              child: borrowersState.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (err, stack) => const Center(child: Text('Failed to load borrowers')),
                data: (list) {
                  final activeList = list.where((b) => b.status == 'Pending').toList();
                  final completedList = list.where((b) => b.status == 'Completed').toList();
                  
                  void sortBorrowers(List<Borrower> l) {
                    l.sort((a, b) {
                      switch (_sortOption) {
                        case BorrowerSortOption.name:
                          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
                        case BorrowerSortOption.amountDesc:
                          return b.loanAmount.compareTo(a.loanAmount);
                        case BorrowerSortOption.amountAsc:
                          return a.loanAmount.compareTo(b.loanAmount);
                        case BorrowerSortOption.dateDesc:
                        default:
                          return b.startDate.compareTo(a.startDate);
                      }
                    });
                  }
                  
                  sortBorrowers(activeList);
                  sortBorrowers(completedList);

                  return TabBarView(
                    children: [
                      _buildList(activeList, isActive: true),
                      _buildPastList(completedList),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// ─── Summary Header showing totals ───
  Widget _buildSummaryHeader(List<Borrower> allBorrowers) {
    final activeList = allBorrowers.where((b) => b.status == 'Pending').toList();
    final completedList = allBorrowers.where((b) => b.status == 'Completed').toList();

    final double activeLanded = activeList.fold(0.0, (sum, b) => sum + b.loanAmount);
    final double totalInterestEarned = allBorrowers.fold(0.0, (sum, b) => sum + b.totalInterestEarned);
    final double monthlyInterest = activeList.fold(0.0, (sum, b) => sum + b.monthlyInterest);
    final double principalBack = completedList.fold(0.0, (sum, b) => sum + b.loanAmount);

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF581C87), Color(0xFFA855F7)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(color: AppColors.primary.withValues(alpha: 0.3), blurRadius: 10, offset: const Offset(0, 4)),
        ],
      ),
      child: Row(
        children: [
          _summaryItem('Outstanding', Formatters.formatCurrency(activeLanded), Icons.account_balance),
          Container(width: 1, height: 36, color: Colors.white24),
          _summaryItem('Monthly', Formatters.formatCurrency(monthlyInterest), Icons.calendar_month),
          Container(width: 1, height: 36, color: Colors.white24),
          _summaryItem('Earned', Formatters.formatCurrency(totalInterestEarned), Icons.trending_up),
          Container(width: 1, height: 36, color: Colors.white24),
          _summaryItem('Returned', Formatters.formatCurrency(principalBack), Icons.check_circle),
        ],
      ),
    );
  }

  Widget _summaryItem(String label, String value, IconData icon) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, color: Colors.white60, size: 16),
          const SizedBox(height: 4),
          Text(label, style: const TextStyle(color: Colors.white60, fontSize: 10), textAlign: TextAlign.center),
          const SizedBox(height: 2),
          Text(value, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
        ],
      ),
    );
  }

  Widget _buildList(List<Borrower> list, {bool isActive = false}) {
    if (list.isEmpty) {
      return const Center(child: Text('No borrowers found in this section'));
    }
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      itemCount: list.length,
      itemBuilder: (context, index) {
        final b = list[index];
        final isPending = b.status == 'Pending';

        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: AppColors.borderLight),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => BorrowerDetailScreen(borrower: b)),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 10, 10),
              child: Column(
                children: [
                  // ── Row 1: Name, Phone, Status ──
                  Row(
                    children: [
                      // Avatar with first letter
                      CircleAvatar(
                        radius: 20,
                        backgroundColor: AppColors.primary.withValues(alpha: 0.1),
                        child: Text(
                          b.name.isNotEmpty ? b.name[0].toUpperCase() : '?',
                          style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary, fontSize: 16),
                        ),
                      ),
                      const SizedBox(width: 12),
                      // Name & Phone
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(b.name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
                            const SizedBox(height: 2),
                            Text(b.phone, style: const TextStyle(fontSize: 12, color: AppColors.textSecondaryLight)),
                          ],
                        ),
                      ),
                      // Amount badge
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(Formatters.formatCurrency(b.loanAmount), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                          Text('@ ${b.interestRate}%', style: const TextStyle(fontSize: 11, color: AppColors.textSecondaryLight)),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  // ── Row 2: Key metrics chips ──
                  Row(
                    children: [
                      if (b.nextDueDate != null)
                        _metricChip(
                          Icons.calendar_month,
                          'Due: ${Formatters.formatDate(b.nextDueDate!)}',
                          _getDueDateColor(b.nextDueDate!),
                        )
                      else
                        _metricChip(Icons.calendar_month, 'Due: ${b.startDate.day}th', AppColors.warning),
                      const SizedBox(width: 6),
                      _metricChip(Icons.monetization_on, Formatters.formatCurrency(b.monthlyInterest), AppColors.success),
                      if (b.totalInterestEarned > 0) ...[
                        const SizedBox(width: 6),
                        _metricChip(Icons.trending_up, Formatters.formatCurrency(b.totalInterestEarned), AppColors.primary),
                      ],
                      const Spacer(),
                      // Renewal count
                      if (b.renewalCount > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.orange.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text('R${b.renewalCount}', style: const TextStyle(fontSize: 10, color: Colors.orange, fontWeight: FontWeight.bold)),
                        ),
                    ],
                  ),
                  // ── Row 3: Action buttons (only for active) ──
                  if (isPending) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _actionBtn(Icons.autorenew, 'Renew', Colors.orange, () => _confirmRenew(b)),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: _actionBtn(Icons.pie_chart_outline, 'Partial', AppColors.primary, () => _confirmPartialPay(b)),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: _actionBtn(Icons.check_circle, 'Complete', AppColors.success, () => _confirmComplete(b)),
                        ),
                        const SizedBox(width: 4),
                        _iconAction(Icons.edit_outlined, AppColors.primaryLight, () => Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => AddBorrowerScreen(borrower: b)),
                        )),
                        _iconAction(Icons.picture_as_pdf_outlined, Colors.redAccent, () {
                           PdfGenerator.generateAndPrintBorrowerStatement(b);
                        }),
                        _iconAction(Icons.delete_outline, AppColors.pending, () => _confirmDelete(b.id, b.name)),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _metricChip(IconData icon, String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(text, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color)),
        ],
      ),
    );
  }

  Color _getDueDateColor(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final dueDate = DateTime(date.year, date.month, date.day);
    
    final diff = dueDate.difference(today).inDays;
    
    if (diff < 0) return AppColors.pending; // Overdue
    if (diff <= 3) return Colors.orange; // Due very soon
    return AppColors.success; // Not due yet
  }

  Widget _actionBtn(IconData icon, String label, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 4),
            Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color)),
          ],
        ),
      ),
    );
  }

  Widget _iconAction(IconData icon, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Icon(icon, size: 18, color: color),
      ),
    );
  }

  /// ─── Past Entries (Completed loans) ───
  /// Shows collection details: how much was collected back from whom
  Widget _buildPastList(List<Borrower> list) {
    if (list.isEmpty) {
      return const Center(child: Text('No completed loans yet'));
    }

    // Calculate totals for past entries
    final double totalPrincipalCollected = list.fold(0.0, (sum, b) => sum + b.loanAmount);
    final double totalInterestCollected = list.fold(0.0, (sum, b) => sum + b.totalInterestEarned);
    final double totalCollected = totalPrincipalCollected + totalInterestCollected;

    return Column(
      children: [
        // Past Entry Summary Card
        Container(
          margin: const EdgeInsets.all(16),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF059669), Color(0xFF22C55E)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: AppColors.success.withValues(alpha: 0.3),
                blurRadius: 12,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            children: [
              const Text('Past Collection Summary', style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w600)),
              const SizedBox(height: 12),
              Row(
                children: [
                  _pastSummaryItem('Principal Collected', Formatters.formatCurrency(totalPrincipalCollected)),
                  Container(width: 1, height: 40, color: Colors.white24),
                  _pastSummaryItem('Interest Collected', Formatters.formatCurrency(totalInterestCollected)),
                ],
              ),
              const SizedBox(height: 12),
              const Divider(color: Colors.white24, height: 1),
              const SizedBox(height: 12),
              Text(
                'Total Collected: ${Formatters.formatCurrency(totalCollected)}',
                style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
        // List of past entries
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: list.length,
            itemBuilder: (context, index) {
              final b = list[index];
              final totalCollectedFromBorrower = b.loanAmount + b.totalInterestEarned;

              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => BorrowerDetailScreen(borrower: b)),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Header
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                b.name,
                                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Row(
                              children: [
                                InkWell(
                                  onTap: () => PdfGenerator.generateAndPrintBorrowerStatement(b),
                                  borderRadius: BorderRadius.circular(20),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: Colors.redAccent.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: const Row(
                                      children: [
                                        Icon(Icons.picture_as_pdf, color: Colors.redAccent, size: 14),
                                        SizedBox(width: 4),
                                        Text('History', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold, fontSize: 11)),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: AppColors.success.withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: const Text(
                                    'Completed',
                                    style: TextStyle(
                                      color: AppColors.success,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            const Icon(Icons.phone, size: 14, color: AppColors.textSecondaryLight),
                            const SizedBox(width: 6),
                            Text(b.phone, style: const TextStyle(fontSize: 13, color: AppColors.textSecondaryLight)),
                          ],
                        ),
                        const Divider(height: 24, color: AppColors.borderLight),

                        // Collection Details
                        _pastEntryRow(Icons.arrow_upward, 'Money Lent', Formatters.formatCurrency(b.loanAmount), AppColors.pending),
                        _pastEntryRow(Icons.trending_up, 'Interest Collected', Formatters.formatCurrency(b.totalInterestEarned), AppColors.success),
                        _pastEntryRow(Icons.autorenew, 'Total Renewals', '${b.renewalCount}', AppColors.warning),
                        const Divider(height: 16, color: AppColors.borderLight),
                        _pastEntryRow(Icons.check_circle, 'Total Collected', Formatters.formatCurrency(totalCollectedFromBorrower), AppColors.success, bold: true),

                        // Payment timeline
                        if (b.payments.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          const Text('Payment History:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textSecondaryLight)),
                          const SizedBox(height: 8),
                          ...b.payments.take(5).map((p) {
                            final amount = double.tryParse(p['payment_amount']?.toString() ?? '0') ?? 0;
                            final dateStr = p['payment_date'] as String?;
                            final type = p['payment_type'] ?? 'interest_only';
                            final isSettlement = type == 'full_settlement';
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Row(
                                children: [
                                  Icon(
                                    isSettlement ? Icons.task_alt : Icons.autorenew,
                                    size: 14,
                                    color: isSettlement ? AppColors.success : Colors.orange,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      '${isSettlement ? "Settlement" : "Interest"} — ${dateStr != null ? Formatters.formatDateString(dateStr) : ""}',
                                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondaryLight),
                                    ),
                                  ),
                                  Text(
                                    '+${Formatters.formatCurrency(amount)}',
                                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.success),
                                  ),
                                ],
                              ),
                            );
                          }),
                        ],
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _pastSummaryItem(String label, String value) {
    return Expanded(
      child: Column(
        children: [
          Text(label, style: const TextStyle(color: Colors.white60, fontSize: 11), textAlign: TextAlign.center),
          const SizedBox(height: 4),
          Text(value, style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
        ],
      ),
    );
  }

  Widget _pastEntryRow(IconData icon, String label, String value, Color color, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(label, style: const TextStyle(fontSize: 13, color: AppColors.textSecondaryLight)),
          ),
          Text(
            value,
            style: TextStyle(
              fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
              fontSize: bold ? 15 : 13,
              color: bold ? color : null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoColumn(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textSecondaryLight)),
        const SizedBox(height: 2),
        Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
      ],
    );
  }

  Widget _collectionColumn(String label, String value, Color color) {
    return Column(
      children: [
        Text(label, style: const TextStyle(fontSize: 10, color: AppColors.textSecondaryLight)),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: color),
        ),
      ],
    );
  }
}
