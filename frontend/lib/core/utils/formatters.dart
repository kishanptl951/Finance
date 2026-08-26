import 'package:intl/intl.dart';

class Formatters {
  static final _currencyFormat = NumberFormat.currency(
    locale: 'en_IN', // Formats correctly as ₹1,00,000.00
    symbol: '₹',
    decimalDigits: 2,
  );

  static final _dateFormat = DateFormat('dd MMM yyyy');

  static String formatCurrency(double amount) {
    final formatted = _currencyFormat.format(amount);
    return formatted.replaceAll('\$', '₹');
  }

  static String formatDate(DateTime date) {
    return _dateFormat.format(date);
  }

  static String formatDateString(String dateStr) {
    try {
      final parsed = DateTime.parse(dateStr);
      return formatDate(parsed);
    } catch (_) {
      return dateStr;
    }
  }
}
