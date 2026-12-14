// Mise en forme des montants et des dates (en français).

String _two(int n) => n.toString().padLeft(2, '0');

/// 1500000 -> "1 500 000 GNF"
String money(num value, [String currency = 'GNF']) {
  final neg = value < 0;
  final digits = value.abs().round().toString();
  final b = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) b.write(' ');
    b.write(digits[i]);
  }
  return '${neg ? '-' : ''}$b${currency.isEmpty ? '' : ' $currency'}';
}

const weekdayNames = [
  'lundi',
  'mardi',
  'mercredi',
  'jeudi',
  'vendredi',
  'samedi',
  'dimanche',
];

const _monthNames = [
  'janvier',
  'février',
  'mars',
  'avril',
  'mai',
  'juin',
  'juillet',
  'août',
  'septembre',
  'octobre',
  'novembre',
  'décembre',
];

String weekdayName(int weekday) => weekdayNames[weekday - 1];

String monthName(int month) => _monthNames[month - 1];

String date(DateTime d) => '${_two(d.day)}/${_two(d.month)}/${d.year}';

String dateTime(DateTime d) => '${date(d)} ${_two(d.hour)}h${_two(d.minute)}';

/// "lundi 14/12/2026 à 18h00"
String longDue(DateTime d) =>
    '${weekdayName(d.weekday)} ${date(d)} à ${_two(d.hour)}h${_two(d.minute)}';
