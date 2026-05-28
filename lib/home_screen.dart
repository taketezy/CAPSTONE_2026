import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'firestore_service.dart';
import 'calendar_list_screen.dart';
import 'item_management_screen.dart';
import 'memo_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final FirestoreService _service = FirestoreService();

  static const List<Color> _categoryColors = [
    Color(0xFFFF6B35),
    Color(0xFF4A9EFF),
    Color(0xFFFF4081),
    Color(0xFF4CAF50),
    Color(0xFF9C27B0),
    Color(0xFFFF9800),
  ];

  static const Color _calendarItemColor = Color(0xFF26C6DA);

  List<Map<String, dynamic>> _getCategoriesForToday(
    List<Map<String, dynamic>> categories,
  ) {
    final today = DateTime.now();
    final dayIndex = today.weekday - 1;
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

  List<Map<String, dynamic>> _getCalendarItemsForToday(
    List<Map<String, dynamic>> calendarItems,
  ) {
    final today = DateTime.now();
    final dateStr =
        '${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
    return calendarItems
        .where((item) => item['calendarDate'] == dateStr)
        .map(
          (item) => {...item, 'color': _calendarItemColor, 'type': 'calendar'},
        )
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final formattedDate = DateFormat('yyyy년 M월 d일').format(now);
    final weekdays = ['월', '화', '수', '목', '금', '토', '일'];
    final weekday = weekdays[now.weekday - 1];

    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),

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
              IconButton(
                onPressed:
                    () => Navigator.pushReplacementNamed(context, '/calendar'),
                icon: const Icon(
                  Icons.calendar_today_outlined,
                  color: Color(0xFFAAAAAA),
                ),
              ),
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
                    Icon(Icons.home, color: Colors.white, size: 20),
                    SizedBox(width: 4),
                    Text(
                      'Home',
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

      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            children: [
              // 1. 상단 일정 카드
              StreamBuilder<QuerySnapshot>(
                stream: _service.categoriesStream(),
                builder: (context, categorySnapshot) {
                  final categories =
                      categorySnapshot.hasData
                          ? categorySnapshot.data!.docs.map((doc) {
                            final data = doc.data() as Map<String, dynamic>;
                            return {
                              'doc_id': doc.id,
                              'days': List<int>.from(data['days'] ?? []),
                              'startTime': data['startTime'] ?? '',
                              'endTime': data['endTime'] ?? '',
                            };
                          }).toList()
                          : <Map<String, dynamic>>[];

                  return StreamBuilder<QuerySnapshot>(
                    stream: _service.calendarItemsStream(),
                    builder: (context, calendarSnapshot) {
                      final calendarItems =
                          calendarSnapshot.hasData
                              ? calendarSnapshot.data!.docs.map((doc) {
                                final data = doc.data() as Map<String, dynamic>;
                                return {
                                  'doc_id': doc.id,
                                  'calendarDate': data['calendarDate'] ?? '',
                                  'startTime': data['startTime'] ?? '',
                                  'endTime': data['endTime'] ?? '',
                                };
                              }).toList()
                              : <Map<String, dynamic>>[];

                      final todayItems = [
                        ..._getCategoriesForToday(categories),
                        ..._getCalendarItemsForToday(calendarItems),
                      ];

                      return InkWell(
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const CalendarListScreen(),
                          ),
                        ),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16.0),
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
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // 날짜 헤더
                            Row(
                              children: [
                                const Icon(
                                  Icons.calendar_today,
                                  color: Color(0xFF4A9EFF),
                                  size: 18,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '오늘, $formattedDate ($weekday)',
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF333333),
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(height: 12),

                            // 일정 목록
                            if (todayItems.isEmpty)
                              const Center(
                                child: Text(
                                  '등록된 일정이 없습니다.',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: Color(0xFFAAAAAA),
                                  ),
                                ),
                              )
                            else
                              ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxHeight: 200, // 카드 1개 약 60px × 3개
                                ),
                                child: ListView.builder(
                                  shrinkWrap: true,
                                  physics:
                                      todayItems.length > 3
                                          ? const AlwaysScrollableScrollPhysics()
                                          : const NeverScrollableScrollPhysics(),
                                  itemCount: todayItems.length,
                                  itemBuilder: (context, i) {
                                    final item = todayItems[i];
                                    final color = item['color'] as Color;
                                    final isCalendarType =
                                        item['type'] == 'calendar';
                                    final startTime =
                                        item['startTime'] as String;
                                    final endTime = item['endTime'] as String;

                                    return Container(
                                      margin: const EdgeInsets.only(bottom: 8),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 10,
                                      ),
                                      decoration: BoxDecoration(
                                        color: color.withValues(alpha: 0.1),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color: color.withValues(alpha: 0.3),
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Container(
                                            width: 4,
                                            height: 36,
                                            decoration: BoxDecoration(
                                              color: color,
                                              borderRadius:
                                                  BorderRadius.circular(2),
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          Icon(
                                            isCalendarType
                                                ? Icons.event
                                                : Icons.folder_outlined,
                                            color: color,
                                            size: 18,
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  children: [
                                                    Text(
                                                      item['doc_id'] as String,
                                                      style: TextStyle(
                                                        fontSize: 13,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color: color,
                                                      ),
                                                    ),
                                                    if (isCalendarType) ...[
                                                      const SizedBox(width: 6),
                                                      Container(
                                                        padding:
                                                            const EdgeInsets.symmetric(
                                                              horizontal: 4,
                                                              vertical: 1,
                                                            ),
                                                        decoration: BoxDecoration(
                                                          color: color
                                                              .withValues(
                                                                alpha: 0.15,
                                                              ),
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                3,
                                                              ),
                                                        ),
                                                        child: Text(
                                                          '일회성',
                                                          style: TextStyle(
                                                            fontSize: 9,
                                                            color: color,
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ],
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  '$startTime ~ $endTime',
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    color: color.withValues(
                                                      alpha: 0.7,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                              ),

                            const SizedBox(height: 4),
                          ],
                        ),
                      ),
                      );
                    },
                  );
                },
              ),

              const SizedBox(height: 16),

              // 2. 등록하기 버튼
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () => Navigator.pushNamed(context, '/register'),
                  icon: const Icon(
                    Icons.add,
                    color: Color(0xFFFF4081),
                    size: 20,
                  ),
                  label: const Text(
                    '등록하기',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFFFF4081),
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFFE4EE),
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // 3. 중간 그리드 카드
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      children: [
                        // 등록 물품 관리
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) =>
                                    const ItemManagementScreen(),
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.all(16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.list_alt,
                                  color: Color(0xFFFF4081),
                                  size: 24,
                                ),
                                SizedBox(height: 8),
                                Text(
                                  '등록 물품 관리',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF333333),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                      ],
                    ),
                  ),

                  const SizedBox(width: 12),

                  // 오른쪽: 메모
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const MemoListScreen(),
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.all(16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.description_outlined,
                                color: Color(0xFF4A9EFF),
                                size: 20,
                              ),
                              SizedBox(width: 6),
                              Text(
                                '메모',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF333333),
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: 12),
                          Center(
                            child: Text(
                              '메모가 없습니다.',
                              style: TextStyle(
                                fontSize: 12,
                                color: Color(0xFFAAAAAA),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
