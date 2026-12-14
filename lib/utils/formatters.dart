/// Small, dependency-free formatting helpers.
class Formatters {
  Formatters._();

  /// 95000 -> "95 000 ₸"
  static String kzt(num value) => '${groupThousands(value.round())} ₸';

  /// 1250000 -> "1 250 000"
  static String groupThousands(int value) {
    final negative = value < 0;
    final digits = value.abs().toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      final remaining = digits.length - i;
      buffer.write(digits[i]);
      if (remaining > 1 && remaining % 3 == 1) buffer.write(' ');
    }
    return negative ? '-$buffer' : buffer.toString();
  }

  /// 450 -> "450 W"
  static String watts(num value) => '${value.round()} W';

  static String dateTime(DateTime date) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(date.day)}.${two(date.month)}.${date.year} '
        '${two(date.hour)}:${two(date.minute)}';
  }

  /// Turns a camelCase specification key into a readable label:
  /// "maxGpuLength" -> "Max GPU length".
  static String specLabel(String key) {
    const special = {
      'tdp': 'TDP',
      'vram': 'VRAM',
      'gpu': 'GPU',
      'cpu': 'CPU',
      'psu': 'PSU',
      'm2': 'M.2',
      'sata': 'SATA',
      'pcie': 'PCIe',
      'ddr': 'DDR',
    };
    final words = key
        .replaceAllMapped(RegExp(r'([a-z0-9])([A-Z])'), (m) => '${m[1]} ${m[2]}')
        .split(' ')
        .map((w) => special[w.toLowerCase()] ?? w.toLowerCase())
        .toList();
    if (words.isEmpty) return key;
    final first = words.first;
    words[0] = first.isEmpty ? first : first[0].toUpperCase() + first.substring(1);
    return words.join(' ');
  }

  /// Formats a specification value for display (lists, booleans, units).
  static String specValue(String key, Object? value) {
    if (value == null) return '—';
    if (value is bool) return value ? 'Yes' : 'No';
    if (value is List) return value.join(', ');
    final lower = key.toLowerCase();
    if (value is num) {
      final n = value % 1 == 0 ? value.toInt().toString() : value.toString();
      if (lower.contains('clock')) return '$n GHz';
      if (lower == 'speed') return '$n MT/s';
      if (lower == 'readspeed') return '$n MB/s';
      if (lower.contains('length') || lower.contains('height') || lower.contains('radiator')) {
        return '$n mm';
      }
      if (lower == 'tdp' ||
          lower.contains('power') ||
          lower == 'wattage' ||
          lower.contains('psu') ||
          lower == 'tdprating') {
        return '$n W';
      }
      if (lower == 'vram' || lower == 'capacity' || lower == 'maxmemory') return '$n GB';
      return n;
    }
    return value.toString();
  }
}
