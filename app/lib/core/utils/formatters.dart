import 'package:intl/intl.dart';

class Formatters {
  const Formatters._();

  static final NumberFormat _rupiahFormat = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  static const List<String> _monthsId = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];

  static String rupiah(int amount, {bool withSign = false}) {
    final abs = _rupiahFormat.format(amount.abs());
    if (amount < 0) return '-$abs';
    if (withSign && amount > 0) return '+$abs';
    return abs;
  }

  static String monthName(int month) {
    if (month < 1 || month > 12) return 'Bulan $month';
    return _monthsId[month - 1];
  }

  static String periodLabel(int year, int month) => '${monthName(month)} $year';

  /// Formats `YYYY-MM-DD` to `13 Des 2026`.
  static String accountingDate(String isoDate) {
    final parts = isoDate.split('-');
    if (parts.length != 3) return isoDate;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null || m < 1 || m > 12) return isoDate;
    final shortMonth = _monthsId[m - 1].substring(0, 3);
    return '$d $shortMonth $y';
  }

  /// Formats UTC ISO-8601 timestamp into WIB (UTC+7) readable text.
  static String timestampWib(String isoTimestamp) {
    final parsed = DateTime.tryParse(isoTimestamp);
    if (parsed == null) return isoTimestamp;
    final wib = parsed.toUtc().add(const Duration(hours: 7));
    final d = wib.day;
    final m = _monthsId[wib.month - 1].substring(0, 3);
    final hh = wib.hour.toString().padLeft(2, '0');
    final mm = wib.minute.toString().padLeft(2, '0');
    return '$d $m ${wib.year}, $hh:$mm WIB';
  }

  static String todayIsoWib() {
    final wib = DateTime.now().toUtc().add(const Duration(hours: 7));
    final y = wib.year.toString().padLeft(4, '0');
    final m = wib.month.toString().padLeft(2, '0');
    final d = wib.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }
}
