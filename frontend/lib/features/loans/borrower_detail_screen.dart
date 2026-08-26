import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/pdf_generator.dart';
import 'borrower_provider.dart';

class BorrowerDetailScreen extends StatelessWidget {
  final Borrower borrower;

  const BorrowerDetailScreen({super.key, required this.borrower});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Borrower Profile'),
        actions: [
          IconButton(
            icon: const Icon(Icons.picture_as_pdf),
            tooltip: 'Download/Print Statement',
            onPressed: () => PdfGenerator.generateAndPrintBorrowerStatement(borrower),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildProfileHeader(context),
            const SizedBox(height: 24),
            _buildLoanDetails(),
            const SizedBox(height: 24),
            _buildFinancialSummary(),
            const SizedBox(height: 24),
            const Text('Payment History', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            _buildPaymentHistory(),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileHeader(BuildContext context) {
    final statusColor = borrower.status == 'Pending' ? AppColors.pending : AppColors.success;

    return Row(
      children: [
        CircleAvatar(
          radius: 32,
          backgroundColor: AppColors.primary.withValues(alpha: 0.1),
          child: Text(
            borrower.name.isNotEmpty ? borrower.name[0].toUpperCase() : '?',
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: AppColors.primary),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      borrower.name,
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      borrower.status == 'Pending' ? 'Active' : 'Completed',
                      style: TextStyle(
                        color: statusColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  const Icon(Icons.phone, size: 14, color: AppColors.textSecondaryLight),
                  const SizedBox(width: 6),
                  Text(borrower.phone, style: const TextStyle(color: AppColors.textSecondaryLight)),
                ],
              ),
              if (borrower.address != null && borrower.address!.isNotEmpty) ...[
                const SizedBox(height: 4),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.location_on, size: 14, color: AppColors.textSecondaryLight),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        borrower.address!,
                        style: const TextStyle(color: AppColors.textSecondaryLight),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLoanDetails() {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppColors.borderLight),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Loan Information', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const Divider(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _infoColumn('Principal Amount', Formatters.formatCurrency(borrower.loanAmount)),
                _infoColumn('Interest Rate', '${borrower.interestRate}% monthly'),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _infoColumn('Started On', Formatters.formatDate(borrower.startDate)),
                _infoColumn('Renewals', '${borrower.renewalCount}'),
              ],
            ),
            if (borrower.status == 'Pending' && borrower.nextDueDate != null) ...[
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _infoColumn('Next Collection Due', Formatters.formatDate(borrower.nextDueDate!)),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// ─── Comprehensive Financial Summary ───
  Widget _buildFinancialSummary() {
    final bool isCompleted = borrower.status == 'Completed';
    final double totalCollected = borrower.loanAmount + borrower.totalInterestEarned;

    return Column(
      children: [
        // Interest Earned Card (gradient)
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AppColors.primary, AppColors.primaryLight],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: AppColors.primary.withValues(alpha: 0.3),
                blurRadius: 8,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Total Interest Earned', style: TextStyle(color: Colors.white70, fontSize: 14)),
                      SizedBox(height: 4),
                      Text('Till Now', style: TextStyle(color: Colors.white, fontSize: 12)),
                    ],
                  ),
                  Text(
                    Formatters.formatCurrency(borrower.totalInterestEarned),
                    style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              if (!isCompleted) ...[
                const SizedBox(height: 16),
                const Divider(color: Colors.white24, height: 1),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _gradientInfo('Monthly Collection', Formatters.formatCurrency(borrower.monthlyInterest)),
                  ],
                ),
              ],
            ],
          ),
        ),

        const SizedBox(height: 16),

        // Detailed breakdown card
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: AppColors.borderLight),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      isCompleted ? Icons.check_circle : Icons.analytics,
                      size: 18,
                      color: isCompleted ? AppColors.success : AppColors.primary,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      isCompleted ? 'Collection Summary' : 'Expected Returns',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                  ],
                ),
                const Divider(height: 24),
                _detailRow('Principal Amount', Formatters.formatCurrency(borrower.loanAmount), AppColors.primary),
                _detailRow('Interest Earned', Formatters.formatCurrency(borrower.totalInterestEarned), AppColors.success),
                if (!isCompleted) ...[
                  _detailRow('Monthly Interest', Formatters.formatCurrency(borrower.monthlyInterest), AppColors.primaryLight),
                ],
                if (isCompleted) ...[
                  const Divider(height: 16),
                  _detailRow(
                    'Total Collected Back',
                    Formatters.formatCurrency(totalCollected),
                    AppColors.success,
                    bold: true,
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _gradientInfo(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Colors.white60, fontSize: 12)),
        const SizedBox(height: 2),
        Text(value, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
      ],
    );
  }

  Widget _detailRow(String label, String value, Color color, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
              const SizedBox(width: 8),
              Text(label, style: const TextStyle(fontSize: 13, color: AppColors.textSecondaryLight)),
            ],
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

  Widget _buildPaymentHistory() {
    if (borrower.payments.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24.0),
          child: Text('No payment history found.', style: TextStyle(color: AppColors.textSecondaryLight)),
        ),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: borrower.payments.length,
      itemBuilder: (context, index) {
        final payment = borrower.payments[index];
        final amount = double.tryParse(payment['payment_amount']?.toString() ?? '0') ?? 0;
        final dateStr = payment['payment_date'] as String?;
        final date = dateStr != null ? DateTime.parse(dateStr) : DateTime.now();
        final type = payment['payment_type'] ?? 'interest_only';
        
        final isFullSettlement = type == 'full_settlement';
        
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: AppColors.borderLight),
          ),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: isFullSettlement ? AppColors.success.withValues(alpha: 0.1) : Colors.orange.withValues(alpha: 0.1),
              child: Icon(
                isFullSettlement ? Icons.task_alt : Icons.autorenew,
                color: isFullSettlement ? AppColors.success : Colors.orange,
              ),
            ),
            title: Text(isFullSettlement ? 'Full Settlement' : 'Interest Payment', style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(Formatters.formatDate(date)),
            trailing: Text(
              '+${Formatters.formatCurrency(amount)}',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppColors.success),
            ),
          ),
        );
      },
    );
  }

  Widget _infoColumn(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 12, color: AppColors.textSecondaryLight)),
        const SizedBox(height: 4),
        Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
      ],
    );
  }
}
