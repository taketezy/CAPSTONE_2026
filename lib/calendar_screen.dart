import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'firestore_service.dart';
import 'calendar_list_screen.dart';
import 'repeat_picker_widget.dart';

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  final FirestoreService _service = FirestoreService();

  DateTime _focusedDay = DateTime.now();
  DateTime _selectedDay = DateTime.now();

  static const List<Color> _categoryColors = [
    Color(0xFFFF6B35),
    Color(0xFF4A9EFF),
    Color(0xFFFF4081),
    Color(0xFF4CAF50),
    Color(0xFF9C27B0),
    Color(0xFFFF9800),
  ];

  static const Color _calendarItemColor = Color(0xFF26C6DA);

  void _previousMonth() {
    setState(() {
      _focusedDay = DateTime(_focusedDay.year, _focusedDay.month - 1);
    });
  }

  void _nextMonth() {
    setState(() {
      _focusedDay = DateTime(_focusedDay.year, _focusedDay.month + 1);
    });
  }

  List<DateTime?> _getDaysInMonth() {
    final firstDay = DateTime(_focusedDay.year, _focusedDay.month, 1);
    final lastDay = DateTime(_focusedDay.year, _focusedDay.month + 1, 0);
    final List<DateTime?> days = [];
    for (int i = 0; i < firstDay.weekday % 7; i++) {
      days.add(null);
    }
    for (int i = 1; i <= lastDay.day; i++) {
      days.add(DateTime(_focusedDay.year, _focusedDay.month, i));
    }
    return days;
  }

  // ─── 카테고리 → 해당 날짜 반환 ────────────────────────────
  List<Map<String, dynamic>> _getCategoriesForDay(
    DateTime day,
    List<Map<String, dynamic>> categories,
  ) {
    final dayIndex = day.weekday - 1;
    return categories
        .asMap()
        .entries
        .where((e) => (e.value['days'] as List<int>).contains(dayIndex))
        .map(
          (e) => {
            ...e.value,
            'color': _categoryColors[e.key % _categoryColors.length],
            'type': 'category',
          },
        )
        .toList();
  }

  // ─── calendar 컬렉션 → 반복 포함 해당 날짜 아이템 반환 ────
  List<Map<String, dynamic>> _getCalendarItemsForDay(
    DateTime day,
    List<Map<String, dynamic>> calendarItems,
  ) {
    final dayStr = RepeatDateExpander.toDateStr(day);
    final List<Map<String, dynamic>> result = [];

    for (final item in calendarItems) {
      final baseDateStr = item['calendarDate'] as String? ?? '';
      final repeat =
          item['repeat'] as Map<String, dynamic>? ?? {'type': 'none'};

      final expandedDates = RepeatDateExpander.expand(
        baseDateStr: baseDateStr,
        repeat: repeat,
      );

      final matches = expandedDates.any(
        (d) => RepeatDateExpander.toDateStr(d) == dayStr,
      );

      if (matches) {
        result.add({
          ...item,
          'color': _calendarItemColor,
          'type': 'calendar',
          'displayDate': dayStr,
        });
      }
    }

    return result;
  }

  // ─── 두 소스 합치기 (하단 카드용) ─────────────────────────
  List<Map<String, dynamic>> _getAllItemsForDay(
    DateTime day,
    List<Map<String, dynamic>> categories,
    List<Map<String, dynamic>> calendarItems,
  ) {
    return [
      ..._getCategoriesForDay(day, categories),
      ..._getCalendarItemsForDay(day, calendarItems),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final weekdays = ['일', '월', '화', '수', '목', '금', '토'];
    final selectedWeekday =
        ['일', '월', '화', '수', '목', '금', '토'][_selectedDay.weekday % 7];

    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),

      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        title: const Text(
          'CALENDAR',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Color(0xFF333333),
          ),
        ),
        leading: Builder(
          builder:
              (context) => IconButton(
                onPressed: () => Scaffold.of(context).openDrawer(),
                icon: const Icon(Icons.menu, color: Color(0xFFFF4081)),
              ),
        ),
        actions: [
          IconButton(
            onPressed: () => Navigator.pushNamed(context, '/calendar_event'),
            icon: const Icon(Icons.add, color: Color(0xFFFF4081)),
          ),
        ],
      ),

      // ─── 드로어 ─────────────────────────────────────────────
      drawer: Drawer(
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
                color: const Color(0xFFFF4081),
                child: const Text(
                  'CALENDAR',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              ListTile(
                leading: const Icon(Icons.event_note, color: Color(0xFFFF4081)),
                title: const Text(
                  '일정 관리',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF333333),
                  ),
                ),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const CalendarListScreen(),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),

      bottomNavigationBar: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Container(
          height: 64,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: const Color(0x19000000),
                blurRadius: 6,
                offset: const Offset(0, 4),
                spreadRadius: -4,
              ),
              BoxShadow(
                color: const Color(0x19000000),
                blurRadius: 15,
                offset: const Offset(0, 10),
                spreadRadius: -3,
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFFF4081),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.calendar_today, color: Colors.white, size: 20),
                    SizedBox(width: 4),
                    Text(
                      'Event',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed:
                    () => Navigator.pushReplacementNamed(context, '/home'),
                icon: const Icon(Icons.home_outlined, color: Color(0xFFAAAAAA)),
              ),
              IconButton(
                onPressed:
                    () => Navigator.pushReplacementNamed(context, '/category'),
                icon: const Icon(
                  Icons.person_outline,
                  color: Color(0xFFAAAAAA),
                ),
              ),
            ],
          ),
        ),
      ),

      body: StreamBuilder<QuerySnapshot>(
        stream: _service.categoriesStream(),
        builder: (context, categorySnapshot) {
          if (categorySnapshot.hasError) {
            return const Center(child: Text('오류 발생'));
          }

          final categories =
              categorySnapshot.hasData
                  ? categorySnapshot.data!.docs.map((doc) {
                    final data = doc.data() as Map<String, dynamic>;
                    return {
                      'doc_id': doc.id,
                      'days': List<int>.from(data['days'] ?? []),
                      'startTime': data['startTime'] ?? '',
                      'endTime': data['endTime'] ?? '',
                      'repeat':
                          data['repeat'] as Map<String, dynamic>? ??
                          {'type': 'none'},
                    };
                  }).toList()
                  : <Map<String, dynamic>>[];

          return StreamBuilder<QuerySnapshot>(
            stream: _service.calendarItemsStream(),
            builder: (context, calendarSnapshot) {
              if (calendarSnapshot.hasError) {
                return const Center(child: Text('오류 발생'));
              }

              final calendarItems =
                  calendarSnapshot.hasData
                      ? calendarSnapshot.data!.docs.map((doc) {
                        final data = doc.data() as Map<String, dynamic>;
                        return {
                          'doc_id': doc.id,
                          'calendarDate': data['calendarDate'] ?? '',
                          'startTime': data['startTime'] ?? '',
                          'endTime': data['endTime'] ?? '',
                          'tags': List<String>.from(data['tags'] ?? []),
                          'isEssential': data['isEssential'] ?? false,
                          'repeat':
                              data['repeat'] as Map<String, dynamic>? ??
                              {'type': 'none'},
                        };
                      }).toList()
                      : <Map<String, dynamic>>[];

              final selectedItems = _getAllItemsForDay(
                _selectedDay,
                categories,
                calendarItems,
              );

              return Column(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          // 캘린더 카드
                          Container(
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.05),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              children: [
                                // 월 네비게이션
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      '${_focusedDay.year} ${_focusedDay.month}월',
                                      style: const TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF333333),
                                      ),
                                    ),
                                    Row(
                                      children: [
                                        IconButton(
                                          onPressed: _previousMonth,
                                          icon: const Icon(
                                            Icons.chevron_left,
                                            color: Color(0xFF888888),
                                          ),
                                          padding: EdgeInsets.zero,
                                          constraints: const BoxConstraints(),
                                        ),
                                        const SizedBox(width: 8),
                                        IconButton(
                                          onPressed: _nextMonth,
                                          icon: const Icon(
                                            Icons.chevron_right,
                                            color: Color(0xFF888888),
                                          ),
                                          padding: EdgeInsets.zero,
                                          constraints: const BoxConstraints(),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),

                                const SizedBox(height: 8),

                                // 요일 헤더
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceAround,
                                  children:
                                      weekdays.map((day) {
                                        return SizedBox(
                                          width: 36,
                                          child: Center(
                                            child: Text(
                                              day,
                                              style: TextStyle(
                                                fontSize: 12,
                                                color:
                                                    day == '일'
                                                        ? Colors.red
                                                        : day == '토'
                                                        ? Colors.blue
                                                        : Colors.grey,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ),
                                        );
                                      }).toList(),
                                ),

                                const SizedBox(height: 8),

                                // 날짜 그리드
                                GridView.builder(
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                  gridDelegate:
                                      const SliverGridDelegateWithFixedCrossAxisCount(
                                        crossAxisCount: 7,
                                        childAspectRatio: 0.8,
                                      ),
                                  itemCount: _getDaysInMonth().length,
                                  itemBuilder: (context, index) {
                                    final day = _getDaysInMonth()[index];
                                    if (day == null) return const SizedBox();

                                    final isToday =
                                        day.year == DateTime.now().year &&
                                        day.month == DateTime.now().month &&
                                        day.day == DateTime.now().day;
                                    final isSelected =
                                        day.year == _selectedDay.year &&
                                        day.month == _selectedDay.month &&
                                        day.day == _selectedDay.day;

                                    // 카테고리 색상 선
                                    final categoryColors =
                                        _getCategoriesForDay(day, categories)
                                            .map((c) => c['color'] as Color)
                                            .toList();

                                    // 캘린더 아이템 반투명 원
                                    final calItems = _getCalendarItemsForDay(
                                      day,
                                      calendarItems,
                                    );
                                    final hasCalItem = calItems.isNotEmpty;
                                    final calColor =
                                        hasCalItem
                                            ? calItems.first['color'] as Color
                                            : null;

                                    return InkWell(
                                      onTap: () {
                                        setState(() {
                                          _selectedDay = day;
                                        });
                                      },
                                      customBorder: const CircleBorder(),
                                      child: Center(
                                        child: Stack(
                                          clipBehavior: Clip.none,
                                          alignment: Alignment.center,
                                          children: [
                                            // 캘린더 아이템 반투명 원
                                            if (hasCalItem)
                                              Container(
                                                width: 36,
                                                height: 36,
                                                decoration: BoxDecoration(
                                                  shape: BoxShape.circle,
                                                  color: calColor!.withValues(
                                                    alpha: 0.15,
                                                  ),
                                                ),
                                              ),

                                            // 날짜 숫자
                                            Container(
                                              width: 36,
                                              height: 36,
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                border:
                                                    isToday
                                                        ? Border.all(
                                                          color: const Color(
                                                            0xFFFF4081,
                                                          ),
                                                          width: 1.5,
                                                        )
                                                        : isSelected
                                                        ? Border.all(
                                                          color: const Color(
                                                            0xFFFF4081,
                                                          ),
                                                          width: 1.5,
                                                        )
                                                        : null,
                                                color:
                                                    isSelected && !isToday
                                                        ? const Color(
                                                          0xFFFF4081,
                                                        ).withValues(alpha: 0.1)
                                                        : null,
                                              ),
                                              child: Center(
                                                child: Text(
                                                  '${day.day}',
                                                  style: TextStyle(
                                                    fontSize: 13,
                                                    color:
                                                        isToday
                                                            ? const Color(
                                                              0xFFFF4081,
                                                            )
                                                            : day.weekday == 7
                                                            ? Colors.red
                                                            : day.weekday == 6
                                                            ? Colors.blue
                                                            : const Color(
                                                              0xFF333333,
                                                            ),
                                                    fontWeight:
                                                        isToday
                                                            ? FontWeight.bold
                                                            : FontWeight.normal,
                                                  ),
                                                ),
                                              ),
                                            ),

                                            // 카테고리 색상 선
                                            if (categoryColors.isNotEmpty)
                                              Positioned(
                                                bottom: -4,
                                                child: Row(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment.center,
                                                  children:
                                                      categoryColors
                                                          .take(3)
                                                          .map(
                                                            (
                                                              color,
                                                            ) => Container(
                                                              width: 6,
                                                              height: 3,
                                                              margin:
                                                                  const EdgeInsets.symmetric(
                                                                    horizontal:
                                                                        1,
                                                                  ),
                                                              decoration:
                                                                  BoxDecoration(
                                                                    color:
                                                                        color,
                                                                    borderRadius:
                                                                        BorderRadius.circular(
                                                                          2,
                                                                        ),
                                                                  ),
                                                            ),
                                                          )
                                                          .toList(),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 16),

                          // 선택된 날짜 표시
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              '${_selectedDay.year}년 ${_selectedDay.month}월 ${_selectedDay.day}일 $selectedWeekday요일',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF333333),
                              ),
                            ),
                          ),

                          const SizedBox(height: 12),

                          // 아이템 카드 목록
                          selectedItems.isEmpty
                              ? Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(24),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Center(
                                  child: Text(
                                    '일정이 없습니다.',
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: Color(0xFFAAAAAA),
                                    ),
                                  ),
                                ),
                              )
                              : Column(
                                children:
                                    selectedItems.map((item) {
                                      final color = item['color'] as Color;
                                      final startTime =
                                          item['startTime'] as String;
                                      final endTime = item['endTime'] as String;
                                      final isCalendarType =
                                          item['type'] == 'calendar';
                                      final repeat =
                                          item['repeat']
                                              as Map<String, dynamic>?;
                                      final repeatType =
                                          repeat?['type'] as String? ?? 'none';
                                      final hasRepeat = repeatType != 'none';

                                      return Container(
                                        width: double.infinity,
                                        margin: const EdgeInsets.only(
                                          bottom: 12,
                                        ),
                                        padding: const EdgeInsets.all(16),
                                        decoration: BoxDecoration(
                                          color: color,
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            Icon(
                                              isCalendarType
                                                  ? Icons.event
                                                  : Icons.folder_outlined,
                                              color: Colors.white,
                                              size: 24,
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Row(
                                                    children: [
                                                      Text(
                                                        item['doc_id']
                                                            as String,
                                                        style: const TextStyle(
                                                          fontSize: 16,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                          color: Colors.white,
                                                        ),
                                                      ),
                                                      if (isCalendarType) ...[
                                                        const SizedBox(
                                                          width: 8,
                                                        ),
                                                        Container(
                                                          padding:
                                                              const EdgeInsets.symmetric(
                                                                horizontal: 6,
                                                                vertical: 2,
                                                              ),
                                                          decoration: BoxDecoration(
                                                            color:
                                                                Colors.white24,
                                                            borderRadius:
                                                                BorderRadius.circular(
                                                                  4,
                                                                ),
                                                          ),
                                                          child: Text(
                                                            hasRepeat
                                                                ? '반복'
                                                                : '일회성',
                                                            style:
                                                                const TextStyle(
                                                                  fontSize: 10,
                                                                  color:
                                                                      Colors
                                                                          .white,
                                                                ),
                                                          ),
                                                        ),
                                                      ],
                                                    ],
                                                  ),
                                                  const SizedBox(height: 4),
                                                  Row(
                                                    children: [
                                                      const Icon(
                                                        Icons.access_time,
                                                        color: Colors.white70,
                                                        size: 12,
                                                      ),
                                                      const SizedBox(width: 4),
                                                      Text(
                                                        '$startTime ~ $endTime',
                                                        style: const TextStyle(
                                                          fontSize: 12,
                                                          color: Colors.white70,
                                                        ),
                                                      ),
                                                      if (hasRepeat) ...[
                                                        const SizedBox(
                                                          width: 8,
                                                        ),
                                                        const Icon(
                                                          Icons.repeat,
                                                          color: Colors.white70,
                                                          size: 12,
                                                        ),
                                                      ],
                                                    ],
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                    }).toList(),
                              ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}
