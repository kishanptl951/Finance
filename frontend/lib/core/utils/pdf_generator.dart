import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'formatters.dart';
import '../../features/loans/borrower_provider.dart';
import '../../features/fds/fd_provider.dart';

class PdfGenerator {
  static Future<void> generateAndPrintBorrowerStatement(Borrower borrower) async {
    final pdf = pw.Document();

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (pw.Context context) {
          return [
            _buildHeader(borrower),
            pw.SizedBox(height: 20),
            _buildLoanSummary(borrower),
            pw.SizedBox(height: 20),
            pw.Text('Payment History', style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 10),
            _buildPaymentTable(borrower),
          ];
        },
      ),
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdf.save(),
      name: 'Statement_${borrower.name}.pdf',
    );
  }

  static pw.Widget _buildHeader(Borrower borrower) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text('FINANCE PORTFOLIO', style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold, color: PdfColors.purple800)),
        pw.SizedBox(height: 4),
        pw.Text('Account Statement', style: pw.TextStyle(fontSize: 16, color: PdfColors.grey700)),
        pw.SizedBox(height: 20),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text('Borrower Details:', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
                pw.Text(borrower.name, style: const pw.TextStyle(fontSize: 14)),
                pw.Text('Phone: ${borrower.phone}'),
                if (borrower.address != null && borrower.address!.isNotEmpty)
                  pw.Text('Address: ${borrower.address}'),
              ],
            ),
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Text('Statement Date: ${Formatters.formatDate(DateTime.now())}'),
                pw.Text('Status: ${borrower.status}', style: pw.TextStyle(
                  color: borrower.status == 'Completed' ? PdfColors.green700 : PdfColors.red700,
                  fontWeight: pw.FontWeight.bold,
                )),
              ],
            ),
          ],
        ),
        pw.Divider(color: PdfColors.grey400),
      ],
    );
  }

  static pw.Widget _buildLoanSummary(Borrower borrower) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        color: PdfColors.grey100,
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          _summaryColumn('Loan Amount', Formatters.formatCurrency(borrower.loanAmount)),
          _summaryColumn('Interest Rate', '${borrower.interestRate}% / month'),
          _summaryColumn('Loan Date', Formatters.formatDate(borrower.startDate)),
          _summaryColumn('Interest Earned', Formatters.formatCurrency(borrower.totalInterestEarned)),
        ],
      ),
    );
  }

  static pw.Widget _summaryColumn(String label, String value) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(label, style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey600)),
        pw.SizedBox(height: 4),
        pw.Text(value, style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
      ],
    );
  }

  static pw.Widget _buildPaymentTable(Borrower borrower) {
    if (borrower.payments.isEmpty) {
      return pw.Text('No payment history found.', style: const pw.TextStyle(color: PdfColors.grey600));
    }

    final headers = ['Date', 'Type', 'Amount'];
    final data = borrower.payments.map((p) {
      final dateStr = p['payment_date'] as String?;
      final type = p['payment_type'] ?? 'interest_only';
      final amount = double.tryParse(p['payment_amount']?.toString() ?? '0') ?? 0;
      
      String typeLabel = 'Interest Payment';
      if (type == 'full_settlement') typeLabel = 'Full Settlement';
      if (type == 'principal_return') typeLabel = 'Principal Return';

      return [
        dateStr != null ? Formatters.formatDateString(dateStr) : '',
        typeLabel,
        Formatters.formatCurrency(amount),
      ];
    }).toList();

    return pw.TableHelper.fromTextArray(
      headers: headers,
      data: data,
      border: pw.TableBorder.all(color: PdfColors.grey300),
      headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.white),
      headerDecoration: const pw.BoxDecoration(color: PdfColors.purple800),
      cellHeight: 30,
      cellAlignments: {
        0: pw.Alignment.centerLeft,
        1: pw.Alignment.centerLeft,
        2: pw.Alignment.centerRight,
      },
    );
  }

  static Future<void> generateOverallLoanReport(List<Borrower> borrowers, String agentName) async {
    final pdf = pw.Document();

    final activeBorrowers = borrowers.where((b) => b.status == 'Pending').toList();
    final double totalActiveLanded = activeBorrowers.fold(0, (sum, b) => sum + b.loanAmount);
    final double totalInterestEarned = borrowers.fold(0, (sum, b) => sum + b.totalInterestEarned);

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (pw.Context context) {
          return [
            pw.Text('FINANCE PORTFOLIO', style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold, color: PdfColors.purple800)),
            pw.SizedBox(height: 4),
            pw.Text('Overall Loan Portfolio Report', style: pw.TextStyle(fontSize: 16, color: PdfColors.grey700)),
            pw.SizedBox(height: 12),
            pw.Text('Agent: $agentName', style: const pw.TextStyle(fontSize: 12)),
            pw.Text('Date: ${Formatters.formatDate(DateTime.now())}', style: const pw.TextStyle(fontSize: 12)),
            pw.SizedBox(height: 20),
            
            pw.Container(
              padding: const pw.EdgeInsets.all(12),
              decoration: pw.BoxDecoration(
                color: PdfColors.grey100,
                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
                children: [
                  _summaryColumn('Total Active Landed', Formatters.formatCurrency(totalActiveLanded)),
                  _summaryColumn('Total Interest Earned', Formatters.formatCurrency(totalInterestEarned)),
                  _summaryColumn('Active Accounts', '${activeBorrowers.length}'),
                ],
              ),
            ),
            pw.SizedBox(height: 24),
            pw.Text('Active Borrowers List', style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 10),
            _buildBorrowersTable(activeBorrowers),
          ];
        }
      )
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdf.save(),
      name: 'Overall_Loan_Report.pdf',
    );
  }

  static pw.Widget _buildBorrowersTable(List<Borrower> borrowers) {
    if (borrowers.isEmpty) {
      return pw.Text('No active borrowers found.', style: const pw.TextStyle(color: PdfColors.grey600));
    }
    
    final headers = ['Name', 'Contact', 'Amount', 'Rate', 'Start Date'];
    final data = borrowers.map((b) => [
      b.name,
      '${b.phone}\n${b.address ?? ""}',
      Formatters.formatCurrency(b.loanAmount),
      '${b.interestRate}%',
      Formatters.formatDate(b.startDate)
    ]).toList();

    return pw.TableHelper.fromTextArray(
      headers: headers,
      data: data,
      border: pw.TableBorder.all(color: PdfColors.grey300),
      headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.white),
      headerDecoration: const pw.BoxDecoration(color: PdfColors.purple800),
      cellHeight: 35,
      cellAlignments: {
        0: pw.Alignment.centerLeft,
        1: pw.Alignment.centerLeft,
        2: pw.Alignment.centerRight,
        3: pw.Alignment.centerRight,
        4: pw.Alignment.center,
      },
    );
  }

  static Future<void> generateOverallFDReport(List<FixedDeposit> fds, String agentName) async {
    final pdf = pw.Document();

    final activeFds = fds.where((fd) => fd.status == 'Active').toList();
    final double totalFdAmount = activeFds.fold(0, (sum, fd) => sum + fd.fdAmount);
    final double totalMaturity = activeFds.fold(0, (sum, fd) => sum + fd.maturityAmount);

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (pw.Context context) {
          return [
            pw.Text('FINANCE PORTFOLIO', style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold, color: PdfColors.purple800)),
            pw.SizedBox(height: 4),
            pw.Text('Fixed Deposits (FDs) Report', style: pw.TextStyle(fontSize: 16, color: PdfColors.grey700)),
            pw.SizedBox(height: 12),
            pw.Text('Agent: $agentName', style: const pw.TextStyle(fontSize: 12)),
            pw.Text('Date: ${Formatters.formatDate(DateTime.now())}', style: const pw.TextStyle(fontSize: 12)),
            pw.SizedBox(height: 20),
            
            pw.Container(
              padding: const pw.EdgeInsets.all(12),
              decoration: pw.BoxDecoration(
                color: PdfColors.grey100,
                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
                children: [
                  _summaryColumn('Total Invested (FD)', Formatters.formatCurrency(totalFdAmount)),
                  _summaryColumn('Expected Maturity', Formatters.formatCurrency(totalMaturity)),
                  _summaryColumn('Active FDs', '${activeFds.length}'),
                ],
              ),
            ),
            pw.SizedBox(height: 24),
            pw.Text('Active Fixed Deposits', style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 10),
            _buildFDsTable(activeFds),
          ];
        }
      )
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdf.save(),
      name: 'Overall_FD_Report.pdf',
    );
  }

  static pw.Widget _buildFDsTable(List<FixedDeposit> fds) {
    if (fds.isEmpty) {
      return pw.Text('No active fixed deposits found.', style: const pw.TextStyle(color: PdfColors.grey600));
    }
    
    final headers = ['Bank', 'Client Name', 'Amount', 'Rate', 'Maturity'];
    final data = fds.map((fd) => [
      fd.bankName,
      '${fd.clientName}\n${fd.phone}',
      Formatters.formatCurrency(fd.fdAmount),
      '${fd.interestRate}%',
      Formatters.formatDate(fd.maturityDate)
    ]).toList();

    return pw.TableHelper.fromTextArray(
      headers: headers,
      data: data,
      border: pw.TableBorder.all(color: PdfColors.grey300),
      headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.white),
      headerDecoration: const pw.BoxDecoration(color: PdfColors.purple800),
      cellHeight: 35,
      cellAlignments: {
        0: pw.Alignment.centerLeft,
        1: pw.Alignment.centerLeft,
        2: pw.Alignment.centerRight,
        3: pw.Alignment.centerRight,
        4: pw.Alignment.center,
      },
    );
  }
}

