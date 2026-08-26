import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'fd_provider.dart';
import 'add_fd_screen.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';

class FDListScreen extends ConsumerStatefulWidget {
  const FDListScreen({super.key});

  @override
  ConsumerState<FDListScreen> createState() => _FDListScreenState();
}

enum FDSortOption { clientName, bankName, amountDesc, amountAsc, maturityDate }

class _FDListScreenState extends ConsumerState<FDListScreen> {
  final _searchController = TextEditingController();
  FDSortOption _sortOption = FDSortOption.maturityDate;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String query) {
    ref.read(fdsProvider.notifier).fetchFDs(search: query);
  }

  void _confirmDelete(int id, String clientName) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Fixed Deposit'),
        content: Text('Are you sure you want to delete the FD for $clientName?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              ref.read(fdsProvider.notifier).deleteFD(id);
              Navigator.of(ctx).pop();
            },
            child: const Text('Delete', style: TextStyle(color: AppColors.pending)),
          ),
        ],
      ),
    );
  }

  // ── Renew FD Confirmation Dialog ──
  void _showRenewDialog(FixedDeposit fd) {
    // Calculate previous tenure
    final prevTenureMonths = ((fd.maturityDate.year - fd.startDate.year) * 12 +
        (fd.maturityDate.month - fd.startDate.month));
    final tenure = prevTenureMonths <= 0 ? 12 : prevTenureMonths;

    // Calculate interest earned
    final monthlyInterest = fd.fdAmount * fd.interestRate / 100 / 12;
    final accruedInterest = monthlyInterest * tenure;
    final newAmount = fd.fdAmount + accruedInterest;

    final tenureController = TextEditingController(text: tenure.toString());
    final rateController = TextEditingController(text: fd.interestRate.toString());

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            // Recalculate with current dialog values
            final newRate = double.tryParse(rateController.text) ?? fd.interestRate;
            final newTenure = int.tryParse(tenureController.text) ?? tenure;
            final previewMonthly = newAmount * newRate / 100 / 12;
            final previewTotal = previewMonthly * newTenure;
            final previewMaturity = newAmount + previewTotal;

            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.success.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(Icons.autorenew, color: AppColors.success, size: 22),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text('Renew Fixed Deposit', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Current FD Info
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.bgLight,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.borderLight),
                      ),
                      child: Column(
                        children: [
                          _dialogInfoRow('Client', fd.clientName),
                          _dialogInfoRow('Bank', fd.bankName),
                          _dialogInfoRow('Current Amount', Formatters.formatCurrency(fd.fdAmount)),
                          _dialogInfoRow('Current Rate', '${fd.interestRate}%'),
                          _dialogInfoRow('Previous Tenure', '$tenure months'),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Interest Earned
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            AppColors.success.withOpacity(0.08),
                            AppColors.success.withOpacity(0.03),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.success.withOpacity(0.25)),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Icon(Icons.trending_up, size: 16, color: AppColors.success),
                              const SizedBox(width: 6),
                              const Text('Interest Earned',
                                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                            ],
                          ),
                          const SizedBox(height: 8),
                          _dialogInfoRow(
                            'Interest ($tenure mo)',
                            Formatters.formatCurrency(accruedInterest),
                            valueColor: AppColors.success,
                          ),
                          const Divider(height: 16),
                          _dialogInfoRow(
                            'New Principal',
                            Formatters.formatCurrency(newAmount),
                            valueColor: AppColors.primary,
                            bold: true,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Editable fields
                    const Text('Renewal Settings',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: rateController,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                            ],
                            decoration: const InputDecoration(
                              labelText: 'Interest Rate (%)',
                              prefixIcon: Icon(Icons.percent, size: 18),
                              border: OutlineInputBorder(),
                              isDense: true,
                              contentPadding: EdgeInsets.symmetric(vertical: 12, horizontal: 12),
                            ),
                            onChanged: (_) => setDialogState(() {}),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: tenureController,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            decoration: const InputDecoration(
                              labelText: 'Tenure (months)',
                              prefixIcon: Icon(Icons.schedule, size: 18),
                              border: OutlineInputBorder(),
                              isDense: true,
                              contentPadding: EdgeInsets.symmetric(vertical: 12, horizontal: 12),
                            ),
                            onChanged: (_) => setDialogState(() {}),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Renewal Preview
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withOpacity(0.05),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.primary.withOpacity(0.2)),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Icon(Icons.preview, size: 16, color: AppColors.primary),
                              const SizedBox(width: 6),
                              const Text('After Renewal',
                                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                            ],
                          ),
                          const SizedBox(height: 8),
                          _dialogInfoRow('New Amount', Formatters.formatCurrency(newAmount)),
                          _dialogInfoRow('Monthly Interest', Formatters.formatCurrency(previewMonthly)),
                          _dialogInfoRow('Total Interest ($newTenure mo)', Formatters.formatCurrency(previewTotal)),
                          const Divider(height: 16),
                          _dialogInfoRow(
                            'Maturity Amount',
                            Formatters.formatCurrency(previewMaturity),
                            valueColor: AppColors.primary,
                            bold: true,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Cancel'),
                ),
                ElevatedButton.icon(
                  onPressed: () async {
                    Navigator.of(ctx).pop();
                    final newRateVal = double.tryParse(rateController.text);
                    final newTenureVal = int.tryParse(tenureController.text);
                    try {
                      await ref.read(fdsProvider.notifier).renewFD(
                        fd.id,
                        newInterestRate: newRateVal,
                        newTenureMonths: newTenureVal,
                      );
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('FD for ${fd.clientName} renewed successfully!'),
                            backgroundColor: AppColors.success,
                          ),
                        );
                      }
                    } catch (e) {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Failed to renew FD.'),
                            backgroundColor: AppColors.pending,
                          ),
                        );
                      }
                    }
                  },
                  icon: const Icon(Icons.autorenew, size: 18),
                  label: const Text('Renew FD'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.success,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // ── Break FD Confirmation Dialog ──
  void _showBreakDialog(FixedDeposit fd) {
    // Calculate how many months have passed
    final now = DateTime.now();
    final monthsPassed = ((now.year - fd.startDate.year) * 12 +
        (now.month - fd.startDate.month));
    final safePassed = monthsPassed <= 0 ? 0 : monthsPassed;

    // Calculate interest earned till now
    final monthlyInterest = fd.fdAmount * fd.interestRate / 100 / 12;
    final earnedSoFar = monthlyInterest * safePassed;
    final totalReturnAmount = fd.fdAmount + earnedSoFar;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.pending.withOpacity(0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(Icons.cancel, color: AppColors.pending, size: 22),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Text('Break Fixed Deposit', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.pending.withOpacity(0.06),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.pending.withOpacity(0.2)),
              ),
              child: Row(
                children: [
                  Icon(Icons.warning_amber_rounded, color: AppColors.pending, size: 28),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Are you sure you want to break this FD? This action cannot be undone. The FD amount will be returned to the bank.',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.pending.withOpacity(0.9),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.bgLight,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.borderLight),
              ),
              child: Column(
                children: [
                  _dialogInfoRow('Client', fd.clientName),
                  _dialogInfoRow('Bank', fd.bankName),
                  _dialogInfoRow('FD Amount', Formatters.formatCurrency(fd.fdAmount)),
                  _dialogInfoRow('Interest Rate', '${fd.interestRate}%'),
                  _dialogInfoRow('Time Passed', '$safePassed months'),
                  _dialogInfoRow('Interest Earned', Formatters.formatCurrency(earnedSoFar),
                      valueColor: AppColors.success),
                  const Divider(height: 16),
                  _dialogInfoRow(
                    'Return to Bank',
                    Formatters.formatCurrency(totalReturnAmount),
                    valueColor: AppColors.primary,
                    bold: true,
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton.icon(
            onPressed: () async {
              Navigator.of(ctx).pop();
              try {
                await ref.read(fdsProvider.notifier).breakFD(fd.id);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('FD for ${fd.clientName} has been broken.'),
                      backgroundColor: AppColors.warning,
                    ),
                  );
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Failed to break FD.'),
                      backgroundColor: AppColors.pending,
                    ),
                  );
                }
              }
            },
            icon: const Icon(Icons.cancel, size: 18),
            label: const Text('Break FD'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.pending,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _dialogInfoRow(String label, String value, {Color? valueColor, bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 12, color: AppColors.textSecondaryLight)),
          Text(
            value,
            style: TextStyle(
              fontSize: 12,
              fontWeight: bold ? FontWeight.bold : FontWeight.w600,
              color: valueColor ?? AppColors.textPrimaryLight,
            ),
          ),
        ],
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'Due Soon':
        return AppColors.warning;
      case 'Renewed':
        return AppColors.success;
      case 'Active':
        return AppColors.active;
      case 'Broken':
        return AppColors.pending;
      case 'Completed':
      default:
        return AppColors.textSecondaryLight;
    }
  }

  IconData _getStatusIcon(String status) {
    switch (status) {
      case 'Due Soon':
        return Icons.access_time;
      case 'Active':
        return Icons.play_circle_outline;
      case 'Broken':
        return Icons.cancel_outlined;
      case 'Renewed':
        return Icons.autorenew;
      case 'Completed':
        return Icons.check_circle_outline;
      default:
        return Icons.circle_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final fdsState = ref.watch(fdsProvider);
    final summaryState = ref.watch(fdSummaryProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Fixed Deposits'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const AddFDScreen()),
            ),
          )
        ],
      ),
      body: Column(
        children: [
          // ── FD Portfolio Summary Card ──
          summaryState.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            ),
            error: (_, __) => const SizedBox.shrink(),
            data: (summary) => Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Container(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF7E22CE), Color(0xFF6366F1)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withOpacity(0.3),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.18),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.account_balance, color: Colors.white, size: 20),
                          ),
                          const SizedBox(width: 10),
                          const Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'FD Portfolio Summary',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),
                              Text(
                                'Year-end projection',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.18),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              '${summary.totalActiveFds} Active',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      // Main Numbers Row
                      Row(
                        children: [
                          Expanded(
                            child: _summaryMetric(
                              'Total Invested',
                              Formatters.formatCurrency(summary.totalInvested),
                              Icons.savings_outlined,
                            ),
                          ),
                          Container(
                            width: 1,
                            height: 44,
                            color: Colors.white.withOpacity(0.2),
                          ),
                          Expanded(
                            child: _summaryMetric(
                              'Year-End Value',
                              Formatters.formatCurrency(summary.totalYearEndValue),
                              Icons.trending_up,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      // Bottom Row: Percentage + Monthly Yield
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  summary.percentageGainThisYear >= 0
                                      ? Icons.arrow_upward
                                      : Icons.arrow_downward,
                                  color: summary.percentageGainThisYear >= 0
                                      ? const Color(0xFF4ADE80)
                                      : const Color(0xFFFB7185),
                                  size: 16,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  '${summary.percentageGainThisYear.toStringAsFixed(2)}% gain',
                                  style: TextStyle(
                                    color: summary.percentageGainThisYear >= 0
                                        ? const Color(0xFF4ADE80)
                                        : const Color(0xFFFB7185),
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                            Row(
                              children: [
                                const Icon(Icons.calendar_month, color: Colors.white70, size: 14),
                                const SizedBox(width: 5),
                                Text(
                                  'Monthly: ${Formatters.formatCurrency(summary.totalMonthlyYield)}',
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      if (summary.totalInterestThisYear > 0) ...[
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.info_outline, color: Colors.white54, size: 13),
                            const SizedBox(width: 6),
                            Text(
                              'Interest earned by Dec: ${Formatters.formatCurrency(summary.totalInterestThisYear)}',
                              style: const TextStyle(
                                color: Colors.white60,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    onChanged: _onSearchChanged,
                    decoration: InputDecoration(
                      hintText: 'Search by Client Name or Bank',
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
                  child: PopupMenuButton<FDSortOption>(
                    icon: const Icon(Icons.sort, color: AppColors.primary),
                    tooltip: 'Sort Fixed Deposits',
                    onSelected: (val) => setState(() => _sortOption = val),
                    itemBuilder: (ctx) => [
                      const PopupMenuItem(value: FDSortOption.maturityDate, child: Text('Maturity Date (Earliest)')),
                      const PopupMenuItem(value: FDSortOption.clientName, child: Text('Client Name (A-Z)')),
                      const PopupMenuItem(value: FDSortOption.bankName, child: Text('Bank Name (A-Z)')),
                      const PopupMenuItem(value: FDSortOption.amountDesc, child: Text('Amount (High to Low)')),
                      const PopupMenuItem(value: FDSortOption.amountAsc, child: Text('Amount (Low to High)')),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // Scrollable List
          Expanded(
            child: fdsState.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, stack) => const Center(child: Text('Failed to load Fixed Deposits')),
              data: (list) {
                if (list.isEmpty) {
                  return const Center(child: Text('No Fixed Deposits found'));
                }
                
                final sortedList = List<FixedDeposit>.from(list);
                sortedList.sort((a, b) {
                  switch (_sortOption) {
                    case FDSortOption.clientName:
                      return a.clientName.toLowerCase().compareTo(b.clientName.toLowerCase());
                    case FDSortOption.bankName:
                      return a.bankName.toLowerCase().compareTo(b.bankName.toLowerCase());
                    case FDSortOption.amountDesc:
                      return b.fdAmount.compareTo(a.fdAmount);
                    case FDSortOption.amountAsc:
                      return a.fdAmount.compareTo(b.fdAmount);
                    case FDSortOption.maturityDate:
                    default:
                      return a.maturityDate.compareTo(b.maturityDate);
                  }
                });

                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: sortedList.length,
                  itemBuilder: (context, index) {
                    final f = sortedList[index];
                    final statusColor = _getStatusColor(f.status);
                    final isBroken = f.status == 'Broken';
                    final isCompleted = f.status == 'Completed';
                    final isInactive = isBroken || isCompleted;

                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    f.clientName,
                                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: statusColor.withOpacity(0.15),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(_getStatusIcon(f.status), size: 13, color: statusColor),
                                      const SizedBox(width: 4),
                                      Text(
                                        f.status,
                                        style: TextStyle(
                                          color: statusColor,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    const Icon(Icons.account_balance, size: 14, color: AppColors.textSecondaryLight),
                                    const SizedBox(width: 6),
                                    Text(f.bankName, style: const TextStyle(fontSize: 13, color: AppColors.textSecondaryLight)),
                                  ],
                                ),
                                Row(
                                  children: [
                                    const Icon(Icons.phone, size: 14, color: AppColors.textSecondaryLight),
                                    const SizedBox(width: 6),
                                    Text(f.phone, style: const TextStyle(fontSize: 13, color: AppColors.textSecondaryLight)),
                                  ],
                                ),
                              ],
                            ),
                            const Divider(height: 24, color: AppColors.borderLight),
                            // Row 1: FD Amount, Interest Rate, Maturity Date
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                _infoColumn('FD Amount', Formatters.formatCurrency(f.fdAmount)),
                                _infoColumn('Interest Rate', '${f.interestRate}%'),
                                _infoColumn('Maturity Date', Formatters.formatDate(f.maturityDate)),
                              ],
                            ),
                            const SizedBox(height: 12),
                            // Row 2: Monthly Interest, Total Interest, Maturity Amount
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppColors.success.withOpacity(0.06),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: AppColors.success.withOpacity(0.15)),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  _interestColumn('Monthly', Formatters.formatCurrency(f.monthlyInterest), AppColors.success),
                                  Container(width: 1, height: 30, color: AppColors.success.withOpacity(0.2)),
                                  _interestColumn('Total Interest', Formatters.formatCurrency(f.totalInterest), AppColors.warning),
                                  Container(width: 1, height: 30, color: AppColors.success.withOpacity(0.2)),
                                  _interestColumn('Maturity', Formatters.formatCurrency(f.maturityAmount), AppColors.primary),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                if (!isInactive) ...[
                                  // Renew button
                                  ElevatedButton.icon(
                                    onPressed: () {
                                      final now = DateTime.now();
                                      final today = DateTime(now.year, now.month, now.day);
                                      final maturity = DateTime(f.maturityDate.year, f.maturityDate.month, f.maturityDate.day);
                                      
                                      if (maturity.isAfter(today)) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(
                                            content: Text('Cannot renew before maturity date!'),
                                            backgroundColor: AppColors.warning,
                                          ),
                                        );
                                        return;
                                      }
                                      _showRenewDialog(f);
                                    },
                                    icon: const Icon(Icons.autorenew, size: 16),
                                    label: const Text('Renew'),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppColors.success,
                                      foregroundColor: Colors.white,
                                      elevation: 0,
                                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  // Break FD button
                                  OutlinedButton.icon(
                                    onPressed: () => _showBreakDialog(f),
                                    icon: Icon(Icons.cancel_outlined, size: 16, color: AppColors.pending),
                                    label: Text('Break', style: TextStyle(color: AppColors.pending)),
                                    style: OutlinedButton.styleFrom(
                                      side: BorderSide(color: AppColors.pending),
                                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                    ),
                                  ),
                                ],
                                const SizedBox(width: 8),
                                if (!isInactive)
                                  IconButton(
                                    icon: const Icon(Icons.edit_outlined, color: AppColors.primaryLight),
                                    onPressed: () => Navigator.of(context).push(
                                      MaterialPageRoute(builder: (_) => AddFDScreen(fd: f)),
                                    ),
                                  ),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline, color: AppColors.pending),
                                  onPressed: () => _confirmDelete(f.id, f.clientName),
                                ),
                              ],
                            )
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryMetric(String label, String value, IconData icon) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: Colors.white60, size: 13),
              const SizedBox(width: 4),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white60,
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 16,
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

  Widget _interestColumn(String label, String value, Color color) {
    return Column(
      children: [
        Text(label, style: const TextStyle(fontSize: 10, color: AppColors.textSecondaryLight)),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: color),
        ),
      ],
    );
  }
}
