/// Bangla calendar (Bangabda), using the revised Bangladesh calendar:
/// 1 Boishakh is 14 April, the first six months have 31 days, the rest 30,
/// and Falgun has 29 days (30 when it contains 29 February).

const _months = [
  'বৈশাখ', 'জ্যৈষ্ঠ', 'আষাঢ়', 'শ্রাবণ', 'ভাদ্র', 'আশ্বিন',
  'কার্তিক', 'অগ্রহায়ণ', 'পৌষ', 'মাঘ', 'ফাল্গুন', 'চৈত্র',
];
const _digits = ['০', '১', '২', '৩', '৪', '৫', '৬', '৭', '৮', '৯'];

String banglaDigits(int n) => n.toString().split('').map((c) => _digits[int.parse(c)]).join();

bool _isLeap(int y) => (y % 4 == 0 && y % 100 != 0) || y % 400 == 0;

/// e.g. "১১ কার্তিক ১৪৩৩"
String banglaDate(DateTime date) {
  final d = DateTime.utc(date.year, date.month, date.day);
  final startYear = d.isBefore(DateTime.utc(d.year, 4, 14)) ? d.year - 1 : d.year;
  var days = d.difference(DateTime.utc(startYear, 4, 14)).inDays;
  final lengths = [31, 31, 31, 31, 31, 31, 30, 30, 30, 30, _isLeap(startYear + 1) ? 30 : 29, 30];
  var m = 0;
  while (m < 11 && days >= lengths[m]) {
    days -= lengths[m];
    m++;
  }
  return '${banglaDigits(days + 1)} ${_months[m]} ${banglaDigits(startYear - 593)}';
}

/// Roughly Bangladesh, to decide whether to show the Bangla date.
bool inBangladesh(double lat, double lng) => lat > 20.5 && lat < 26.7 && lng > 88.0 && lng < 92.7;
