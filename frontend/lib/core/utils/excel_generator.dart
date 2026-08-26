import 'dart:convert';
import 'dart:typed_data';
import 'package:file_saver/file_saver.dart';
import '../../features/loans/borrower_provider.dart';
import '../../features/fds/fd_provider.dart';
import 'formatters.dart';

class ExcelGenerator {
  static Future<void> exportData(List<Borrower> borrowers, List<FixedDeposit> fds) async {
    final buffer = StringBuffer();
    
    // --- Loans Section ---
    buffer.writeln('LOANS AND BORROWERS');
    buffer.writeln('Name,Phone,Status,Loan Amount,Interest Rate (%),Monthly Interest,Start Date,Total Earned');
    
    for (var b in borrowers) {
      buffer.writeln('${_escape(b.name)},${_escape(b.phone)},${_escape(b.status)},${b.loanAmount},${b.interestRate},${b.monthlyInterest},${Formatters.formatDate(b.startDate)},${b.totalInterestEarned}');
    }
    
    buffer.writeln('');
    buffer.writeln('');
    
    // --- FDs Section ---
    buffer.writeln('FIXED DEPOSITS');
    buffer.writeln('Client Name,Bank Name,Status,FD Amount,Interest Rate (%),Monthly Interest,Start Date,Maturity Date');
    
    for (var f in fds) {
      buffer.writeln('${_escape(f.clientName)},${_escape(f.bankName)},${_escape(f.status)},${f.fdAmount},${f.interestRate},${f.monthlyInterest},${Formatters.formatDate(f.startDate)},${Formatters.formatDate(f.maturityDate)}');
    }
    
    // Save as CSV (Excel opens this automatically)
    final fileBytes = utf8.encode(buffer.toString());
    
    await FileSaver.instance.saveFile(
      name: 'Finance_Backup_${DateTime.now().millisecondsSinceEpoch}.csv',
      bytes: Uint8List.fromList(fileBytes),
    );
  }

  static String _escape(String input) {
    if (input.contains(',') || input.contains('"') || input.contains('\n')) {
      return '"${input.replaceAll('"', '""')}"';
    }
    return input;
  }
}
