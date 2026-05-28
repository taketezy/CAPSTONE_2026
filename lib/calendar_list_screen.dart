import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'firestore_service.dart';
import 'calendar_event_screen.dart';

class CalendarListScreen extends StatefulWidget {
  const CalendarListScreen({super.key});

  @override
  State<CalendarListScreen> createState() => _CalendarListScreenState();
}

class _CalendarListScreenState extends State<CalendarListScreen> {
  final FirestoreService _service = FirestoreService();
  final ScrollController _scrollController = ScrollController();

  String _formatDate(String dateStr) {
    try {
      final parts = dateStr.split('-').map(int.parse).toList();
      final date = DateTime(parts[0], parts[1], parts[2]);
      const weekdays = ['월', '화', '수', '목', '금', '토', '일'];
      final weekday = weekdays[date.weekday - 1];
      return '${date.month}월 ${date.day}일 ($weekday)';
    } catch (_) {
      return dateStr;
    }
  }

  void _showDeleteDialog(String eventName) {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('일정 삭제'),
            content: Text('"$eventName" 일정을 삭제할까요?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('취소'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                onPressed: () async {
                  await _service.deleteCalendarEvent(eventName);
                  if (context.mounted) Navigator.pop(context);
                },
                child: const Text('삭제', style: TextStyle(color: Colors.white)),
              ),
            ],
          ),
    );
  }

  void _showDetailScreen(Map<String, dynamic> item) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder:
            (context) => _CalendarDetailScreen(item: item, service: _service),
      ),
    );
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF333333)),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          '일정 관리',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Color(0xFF333333),
          ),
        ),
        centerTitle: true,
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: const Color(0xFFFF4081),
        onPressed:
            () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const CalendarEventScreen(),
              ),
            ),
        child: const Icon(Icons.add, color: Colors.white),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: _service.calendarItemsStream(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('오류 발생'));
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final docs = snapshot.data!.docs;

          if (docs.isEmpty) {
            return const Center(
              child: Text(
                '등록된 일정이 없습니다.',
                style: TextStyle(fontSize: 14, color: Color(0xFFAAAAAA)),
              ),
            );
          }

          // 날짜 기준 오름차순 정렬 (과거 → 미래)
          final items =
              docs.map((doc) {
                  final data = doc.data() as Map<String, dynamic>;
                  return {'doc_id': doc.id, ...data};
                }).toList()
                ..sort((a, b) {
                  final aDate = a['calendarDate'] as String? ?? '';
                  final bDate = b['calendarDate'] as String? ?? '';
                  return aDate.compareTo(bDate);
                });

          // 날짜별 그룹핑
          final Map<String, List<Map<String, dynamic>>> grouped = {};
          for (final item in items) {
            final date = item['calendarDate'] as String? ?? '';
            grouped.putIfAbsent(date, () => []).add(item);
          }

          // 날짜 오름차순 정렬 (과거 → 미래 순서 유지)
          final sortedDates =
              grouped.keys.toList()..sort((a, b) => a.compareTo(b));

          // 오늘 날짜
          final today = DateTime.now();
          final todayStr =
              '${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';

          // 오늘 날짜 인덱스 찾기 (스크롤 위치 계산용)
          int todayGroupIndex = sortedDates.indexWhere(
            (d) => d.compareTo(todayStr) >= 0,
          );
          if (todayGroupIndex < 0) todayGroupIndex = sortedDates.length - 1;

          // 오늘 위치로 자동 스크롤
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (_scrollController.hasClients && todayGroupIndex > 0) {
              // 그룹 하나당 약 100px 높이로 추정
              final offset = todayGroupIndex * 100.0;
              _scrollController.animateTo(
                offset.clamp(0.0, _scrollController.position.maxScrollExtent),
                duration: const Duration(milliseconds: 400),
                curve: Curves.easeOut,
              );
            }
          });

          return ListView.builder(
            controller: _scrollController,
            padding: const EdgeInsets.all(16),
            itemCount: sortedDates.length,
            itemBuilder: (context, index) {
              final date = sortedDates[index];
              final dateItems = grouped[date]!;
              final isToday = date == todayStr;
              final isPast = date.compareTo(todayStr) < 0;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 날짜 헤더
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8, top: 4),
                    child: Row(
                      children: [
                        Text(
                          _formatDate(date),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color:
                                isToday
                                    ? const Color(0xFFFF4081)
                                    : isPast
                                    ? Colors.grey
                                    : const Color(0xFF333333),
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (isToday)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFF4081),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const Text(
                              '오늘',
                              style: TextStyle(
                                fontSize: 10,
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          )
                        else if (isPast)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.grey[300],
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const Text(
                              '지난 일정',
                              style: TextStyle(
                                fontSize: 10,
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),

                  // 일정 카드들
                  ...dateItems.map((item) {
                    final eventName = item['doc_id'] as String;
                    final startTime = item['startTime'] as String? ?? '';
                    final endTime = item['endTime'] as String? ?? '';

                    return InkWell(
                      onTap: () => _showDetailScreen(item),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color:
                              isPast
                                  ? Colors.white.withValues(alpha: 0.6)
                                  : Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.04),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 4,
                              height: 40,
                              decoration: BoxDecoration(
                                color:
                                    isPast
                                        ? Colors.grey[300]
                                        : const Color(0xFF26C6DA),
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Icon(
                              Icons.event,
                              color:
                                  isPast
                                      ? Colors.grey[400]
                                      : const Color(0xFF26C6DA),
                              size: 20,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    eventName,
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                      color:
                                          isPast
                                              ? Colors.grey[500]
                                              : const Color(0xFF333333),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '$startTime ~ $endTime',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color:
                                          isPast
                                              ? Colors.grey[400]
                                              : const Color(0xFFAAAAAA),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right,
                              color: Color(0xFFCCCCCC),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),

                  const SizedBox(height: 8),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

// ─── 일정 상세 화면 ────────────────────────────────────────
class _CalendarDetailScreen extends StatelessWidget {
  final Map<String, dynamic> item;
  final FirestoreService service;

  const _CalendarDetailScreen({required this.item, required this.service});

  String _formatDate(String dateStr) {
    try {
      final parts = dateStr.split('-').map(int.parse).toList();
      final date = DateTime(parts[0], parts[1], parts[2]);
      const weekdays = ['월', '화', '수', '목', '금', '토', '일'];
      final weekday = weekdays[date.weekday - 1];
      return '${date.year}년 ${date.month}월 ${date.day}일 ($weekday)';
    } catch (_) {
      return dateStr;
    }
  }

  String _formatRepeat(Map<String, dynamic>? repeat) {
    if (repeat == null) return '반복 안함';
    final type = repeat['type'] as String? ?? 'none';
    if (type == 'none') return '반복 안함';

    final interval = repeat['interval'] as int? ?? 1;

    if (type == 'weekly') {
      const dayNames = ['월', '화', '수', '목', '금', '토', '일'];
      final days = List<int>.from(repeat['days'] ?? [])..sort();
      if (days.isEmpty) return '매주';
      final dayStr = days.map((d) => dayNames[d]).join('·');
      return '매주 $dayStr';
    }
    if (type == 'monthly') return interval == 1 ? '매달' : '$interval달마다';
    if (type == 'yearly') return interval == 1 ? '매년' : '$interval년마다';
    return '반복 안함';
  }

  void _showDeleteDialog(BuildContext context, String eventName) {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('일정 삭제'),
            content: Text('"$eventName" 일정을 삭제할까요?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('취소'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                onPressed: () async {
                  await service.deleteCalendarEvent(eventName);
                  if (context.mounted) {
                    Navigator.pop(context); // 다이얼로그 닫기
                    Navigator.pop(context); // 상세 화면 닫기
                  }
                },
                child: const Text('삭제', style: TextStyle(color: Colors.white)),
              ),
            ],
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final eventName = item['doc_id'] as String;
    final calendarDate = item['calendarDate'] as String? ?? '';
    final startTime = item['startTime'] as String? ?? '';
    final endTime = item['endTime'] as String? ?? '';
    final repeat = item['repeat'] as Map<String, dynamic>?;
    final tags = List<String>.from(item['tags'] ?? []);

    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF333333)),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          '일정 상세',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Color(0xFF333333),
          ),
        ),
        centerTitle: true,
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Container(
                width: double.infinity,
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
                  children: [
                    // 일정 이름
                    _detailRow(
                      icon: Icons.event,
                      iconColor: const Color(0xFF26C6DA),
                      content: Text(
                        eventName,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF333333),
                        ),
                      ),
                    ),
                    _divider(),

                    // 날짜
                    _detailRow(
                      icon: Icons.calendar_today,
                      iconColor: const Color(0xFF4A9EFF),
                      content: Text(
                        _formatDate(calendarDate),
                        style: const TextStyle(
                          fontSize: 15,
                          color: Color(0xFF333333),
                        ),
                      ),
                    ),
                    _divider(),

                    // 시간
                    _detailRow(
                      icon: Icons.access_time,
                      iconColor: const Color(0xFFFF9800),
                      content: Text(
                        '$startTime ~ $endTime',
                        style: const TextStyle(
                          fontSize: 15,
                          color: Color(0xFF333333),
                        ),
                      ),
                    ),
                    _divider(),

                    // 반복 주기
                    _detailRow(
                      icon: Icons.repeat,
                      iconColor: const Color(0xFF4CAF50),
                      content: Text(
                        _formatRepeat(repeat),
                        style: const TextStyle(
                          fontSize: 15,
                          color: Color(0xFF333333),
                        ),
                      ),
                    ),

                    // 태그
                    if (tags.isNotEmpty) ...[
                      _divider(),
                      _detailRow(
                        icon: Icons.label_outline,
                        iconColor: const Color(0xFF9C27B0),
                        content: Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children:
                              tags
                                  .map(
                                    (tag) => Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFF5E4FF),
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(
                                          color: const Color(
                                            0xFF9C27B0,
                                          ).withValues(alpha: 0.3),
                                        ),
                                      ),
                                      child: Text(
                                        tag,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: Color(0xFF9C27B0),
                                        ),
                                      ),
                                    ),
                                  )
                                  .toList(),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),

          // 하단 버튼
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder:
                              (context) =>
                                  CalendarEventScreen(existingItem: item),
                        ),
                      );
                    },
                    icon: const Icon(
                      Icons.edit_outlined,
                      color: Color(0xFFFF4081),
                      size: 18,
                    ),
                    label: const Text(
                      '수정',
                      style: TextStyle(color: Color(0xFFFF4081)),
                    ),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      side: const BorderSide(color: Color(0xFFFF4081)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => _showDeleteDialog(context, eventName),
                    icon: const Icon(
                      Icons.delete_outline,
                      color: Colors.white,
                      size: 18,
                    ),
                    label: const Text(
                      '삭제',
                      style: TextStyle(color: Colors.white),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _detailRow({
    required IconData icon,
    required Color iconColor,
    required Widget content,
  }) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: iconColor, size: 22),
          const SizedBox(width: 16),
          Expanded(child: content),
        ],
      ),
    );
  }

  Widget _divider() => const Divider(height: 1, color: Color(0xFFF0F0F0));
}
