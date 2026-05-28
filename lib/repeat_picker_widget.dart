import 'package:flutter/material.dart';

/// 반복 주기 선택 위젯
/// repeat 값 구조:
/// { 'type': 'none' }
/// { 'type': 'weekly', 'interval': 1, 'days': [0,2,4] }
/// { 'type': 'monthly', 'interval': 1 }
/// { 'type': 'yearly', 'interval': 1 }

class RepeatPickerWidget extends StatefulWidget {
  final Map<String, dynamic> initialRepeat;
  final ValueChanged<Map<String, dynamic>> onChanged;

  const RepeatPickerWidget({
    super.key,
    required this.initialRepeat,
    required this.onChanged,
  });

  @override
  State<RepeatPickerWidget> createState() => _RepeatPickerWidgetState();
}

class _RepeatPickerWidgetState extends State<RepeatPickerWidget> {
  late String _type;
  late int _interval;
  late List<int> _days;

  static const List<String> _dayLabels = ['월', '화', '수', '목', '금', '토', '일'];

  @override
  void initState() {
    super.initState();
    _type = widget.initialRepeat['type'] as String? ?? 'none';
    _interval = widget.initialRepeat['interval'] as int? ?? 1;
    _days = List<int>.from(widget.initialRepeat['days'] ?? []);
  }

  void _notify() {
    final repeat = <String, dynamic>{'type': _type};
    if (_type != 'none') repeat['interval'] = _interval;
    if (_type == 'weekly') repeat['days'] = _days;
    widget.onChanged(repeat);
  }

  String _repeatSummary() {
    switch (_type) {
      case 'none':
        return '반복되지 않는 일정입니다.';
      case 'weekly':
        if (_days.isEmpty) return '요일을 선택해주세요.';
        final dayStr = _days.map((d) => _dayLabels[d]).join(', ');
        return '매주 $dayStr에 반복됩니다.';
      case 'monthly':
        return '매 $_interval개월마다 반복됩니다.';
      case 'yearly':
        return '매 $_interval년마다 반복됩니다.';
      default:
        return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 요약 텍스트
        Text(
          _repeatSummary(),
          style: const TextStyle(fontSize: 12, color: Color(0xFFAAAAAA)),
        ),
        const SizedBox(height: 12),

        // 반복 옵션 목록
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE0E0E0)),
          ),
          child: Column(
            children: [
              _repeatOption('none', '반복 안 함', isLast: false),
              _repeatOptionWithInterval('weekly', 'N주마다', isLast: false),
              if (_type == 'weekly') _weekdaySelector(),
              _repeatOptionWithInterval('monthly', 'N개월마다', isLast: false),
              _repeatOptionWithInterval('yearly', 'N년마다', isLast: true),
            ],
          ),
        ),
      ],
    );
  }

  Widget _repeatOption(String type, String label, {required bool isLast}) {
    final isSelected = _type == type;
    return Column(
      children: [
        InkWell(
          onTap: () {
            setState(() => _type = type);
            _notify();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                // 라디오 버튼
                Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isSelected ? const Color(0xFFFF4081) : Colors.grey,
                      width: 2,
                    ),
                    color:
                        isSelected
                            ? const Color(0xFFFF4081)
                            : Colors.transparent,
                  ),
                  child:
                      isSelected
                          ? const Icon(
                            Icons.check,
                            size: 12,
                            color: Colors.white,
                          )
                          : null,
                ),
                const SizedBox(width: 12),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 15,
                    color:
                        isSelected
                            ? const Color(0xFFFF4081)
                            : const Color(0xFF333333),
                    fontWeight:
                        isSelected ? FontWeight.w600 : FontWeight.normal,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (!isLast) const Divider(height: 1, color: Color(0xFFF0F0F0)),
      ],
    );
  }

  Widget _repeatOptionWithInterval(
    String type,
    String label, {
    required bool isLast,
  }) {
    final isSelected = _type == type;
    return Column(
      children: [
        InkWell(
          onTap: () {
            setState(() => _type = type);
            _notify();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                // 라디오 버튼
                Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isSelected ? const Color(0xFFFF4081) : Colors.grey,
                      width: 2,
                    ),
                    color:
                        isSelected
                            ? const Color(0xFFFF4081)
                            : Colors.transparent,
                  ),
                  child:
                      isSelected
                          ? const Icon(
                            Icons.check,
                            size: 12,
                            color: Colors.white,
                          )
                          : null,
                ),
                const SizedBox(width: 12),
                // interval 숫자
                if (isSelected)
                  Row(
                    children: [
                      // - 버튼
                      IconButton(
                        onPressed: () {
                          if (_interval > 1) {
                            setState(() => _interval--);
                            _notify();
                          }
                        },
                        padding: EdgeInsets.zero,
                        iconSize: 16,
                        style: IconButton.styleFrom(
                          backgroundColor: const Color(0xFFF0F0F0),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          minimumSize: const Size(28, 28),
                          maximumSize: const Size(28, 28),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        icon: const Icon(Icons.remove, color: Color(0xFF666666)),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '$_interval',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFFFF4081),
                        ),
                      ),
                      const SizedBox(width: 8),
                      // + 버튼
                      IconButton(
                        onPressed: () {
                          final max = type == 'yearly' ? 5 : 12;
                          if (_interval < max) {
                            setState(() => _interval++);
                            _notify();
                          }
                        },
                        padding: EdgeInsets.zero,
                        iconSize: 16,
                        style: IconButton.styleFrom(
                          backgroundColor: const Color(0xFFF0F0F0),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          minimumSize: const Size(28, 28),
                          maximumSize: const Size(28, 28),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        icon: const Icon(Icons.add, color: Color(0xFF666666)),
                      ),
                      const SizedBox(width: 8),
                    ],
                  )
                else
                  Text(
                    '1',
                    style: TextStyle(fontSize: 15, color: Colors.grey[400]),
                  ),
                const SizedBox(width: 4),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 15,
                    color:
                        isSelected
                            ? const Color(0xFFFF4081)
                            : const Color(0xFF333333),
                    fontWeight:
                        isSelected ? FontWeight.w600 : FontWeight.normal,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (!isLast) const Divider(height: 1, color: Color(0xFFF0F0F0)),
      ],
    );
  }

  // 요일 선택 (weekly 선택 시)
  Widget _weekdaySelector() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Wrap(
        spacing: 6,
        children: List.generate(7, (i) {
          final isSelected = _days.contains(i);
          return FilterChip(
            label: Text(_dayLabels[i]),
            selected: isSelected,
            selectedColor: const Color(0xFFFF4081),
            backgroundColor: const Color(0xFFF0F0F0),
            showCheckmark: false,
            labelStyle: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: isSelected ? Colors.white : Colors.grey,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            side: BorderSide.none,
            padding: EdgeInsets.zero,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            onSelected: (val) {
              setState(() {
                if (val) {
                  _days.add(i);
                } else {
                  _days.remove(i);
                }
              });
              _notify();
            },
          );
        }),
      ),
    );
  }
}

/// 반복 일정 날짜 계산 유틸
class RepeatDateExpander {
  static List<DateTime> expand({
    required String baseDateStr,
    required Map<String, dynamic> repeat,
    int rangeDays = 180,
  }) {
    final type = repeat['type'] as String? ?? 'none';
    if (type == 'none') {
      final base = _parse(baseDateStr);
      return base != null ? [base] : [];
    }

    final base = _parse(baseDateStr);
    if (base == null) return [];

    final interval = repeat['interval'] as int? ?? 1;
    final now = DateTime.now();
    final rangeStart = now.subtract(Duration(days: rangeDays));
    final rangeEnd = now.add(Duration(days: rangeDays));
    final List<DateTime> dates = [];

    switch (type) {
      case 'weekly':
        final days = List<int>.from(repeat['days'] ?? []);
        if (days.isEmpty) return [base];
        // 범위 내 모든 날짜 순회
        var cursor = rangeStart;
        while (cursor.isBefore(rangeEnd)) {
          // weekday: 월=1~일=7, days: 월=0~일=6
          final dayIndex = cursor.weekday - 1;
          if (days.contains(dayIndex) && !cursor.isBefore(base)) {
            dates.add(DateTime(cursor.year, cursor.month, cursor.day));
          }
          cursor = cursor.add(Duration(days: interval * 7 ~/ days.length));
          // 주 단위로 순회 개선
          break;
        }
        // 올바른 weekly 계산
        dates.clear();
        for (
          var d = DateTime(rangeStart.year, rangeStart.month, rangeStart.day);
          d.isBefore(rangeEnd);
          d = d.add(const Duration(days: 1))
        ) {
          final dayIndex = d.weekday - 1;
          if (days.contains(dayIndex) && !d.isBefore(base)) {
            // interval 주마다 반복
            final weeksDiff = (d.difference(base).inDays / 7).floor();
            if (weeksDiff % interval == 0) {
              dates.add(d);
            }
          }
        }
        break;

      case 'monthly':
        var current = base;
        while (current.isBefore(rangeEnd)) {
          if (!current.isBefore(rangeStart)) dates.add(current);
          current = DateTime(
            current.year,
            current.month + interval,
            current.day,
          );
        }
        break;

      case 'yearly':
        var current = base;
        while (current.isBefore(rangeEnd)) {
          if (!current.isBefore(rangeStart)) dates.add(current);
          current = DateTime(
            current.year + interval,
            current.month,
            current.day,
          );
        }
        break;
    }

    return dates;
  }

  static DateTime? _parse(String dateStr) {
    try {
      final parts = dateStr.split('-').map(int.parse).toList();
      return DateTime(parts[0], parts[1], parts[2]);
    } catch (_) {
      return null;
    }
  }

  static String toDateStr(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}
