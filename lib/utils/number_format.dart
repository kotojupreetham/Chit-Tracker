String formatIndianNumber(
  num value, {
  int maxFractionDigits = 2,
  int minFractionDigits = 0,
}) {
  final isNegative = value < 0;
  final absValue = value.abs();

  final fixed = absValue.toStringAsFixed(maxFractionDigits);
  final parts = fixed.split('.');
  final intPart = parts[0];
  var fracPart = parts.length > 1 ? parts[1] : '';

  while (fracPart.length > minFractionDigits && fracPart.endsWith('0')) {
    fracPart = fracPart.substring(0, fracPart.length - 1);
  }

  final formattedInt = _formatIndianInteger(intPart);
  final sign = isNegative ? '-' : '';

  if (fracPart.isEmpty) {
    return '$sign$formattedInt';
  }
  return '$sign$formattedInt.$fracPart';
}

String formatInr(
  num value, {
  int maxFractionDigits = 2,
  int minFractionDigits = 0,
}) {
  if (value < 0) {
    return '-₹${formatIndianNumber(
      value.abs(),
      maxFractionDigits: maxFractionDigits,
      minFractionDigits: minFractionDigits,
    )}';
  }
  return '₹${formatIndianNumber(
    value.abs(),
    maxFractionDigits: maxFractionDigits,
    minFractionDigits: minFractionDigits,
  )}';
}

String _formatIndianInteger(String digits) {
  if (digits.length <= 3) return digits;

  final lastThree = digits.substring(digits.length - 3);
  final prefix = digits.substring(0, digits.length - 3);

  final chunks = <String>[];
  var i = prefix.length;
  while (i > 0) {
    final start = (i - 2) < 0 ? 0 : i - 2;
    chunks.insert(0, prefix.substring(start, i));
    i = start;
  }

  return '${chunks.join(',')},$lastThree';
}
