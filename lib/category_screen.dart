import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'firestore_service.dart';
import 'repeat_picker_widget.dart';

class CategoryScreen extends StatefulWidget {
  const CategoryScreen({super.key});

  @override
  State<CategoryScreen> createState() => _CategoryScreenState();
}

class _CategoryScreenState extends State<CategoryScreen> {
  final FirestoreService _service = FirestoreService();

  static const List<String> _fixedCategories = ['essential', 'unassigned'];
  static const List<String> _dayLabels = ['월', '화', '수', '목', '금', '토', '일'];

  final List<Color> _cardColors = [
    const Color(0xFFFFE4E4),
    const Color(0xFFE4F0FF),
    const Color(0xFFE4FFE9),
    const Color(0xFFFFFBE4),
    const Color(0xFFF5E4FF),
    const Color(0xFFFFEDE4),
  ];

  String _fmt(int h, int m) =>
      '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';

  int _parseHour(String time) => int.tryParse(time.split(':').first) ?? 0;

  int _parseMinute(String time) => int.tryParse(time.split(':').last) ?? 0;

  // ─── 스크롤 시간 피커 ──────────────────────────────────────
  Widget _timePicker({
    required String label,
    required int hour,
    required int minute,
    required ValueChanged<int> onHourChanged,
    required ValueChanged<int> onMinuteChanged,
  }) {
    Widget wheel(int count, int selected, ValueChanged<int> onChange) =>
        SizedBox(
          width: 48,
          height: 80,
          child: ListWheelScrollView.useDelegate(
            itemExtent: 32,
            perspective: 0.003,
            diameterRatio: 1.5,
            physics: const FixedExtentScrollPhysics(),
            controller: FixedExtentScrollController(initialItem: selected),
            onSelectedItemChanged: onChange,
            childDelegate: ListWheelChildBuilderDelegate(
              childCount: count,
              builder:
                  (context, index) => Center(
                    child: Text(
                      index.toString().padLeft(2, '0'),
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                        color:
                            index == selected
                                ? const Color(0xFFFF4081)
                                : Colors.black54,
                      ),
                    ),
                  ),
            ),
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            wheel(24, hour, onHourChanged),
            const Text(
              ' : ',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            wheel(60, minute, onMinuteChanged),
          ],
        ),
      ],
    );
  }

  // ─── 카테고리 수정 다이얼로그 ──────────────────────────────
  void _showEditDialog(String docId, Map<String, dynamic> data) {
    final isEssential = docId == 'essential';
    final nameController = TextEditingController(text: docId);
    final existingStart = data['startTime'] ?? '00:00';
    final existingEnd = data['endTime'] ?? '00:00';
    int startHour = _parseHour(existingStart);
    int startMinute = _parseMinute(existingStart);
    int endHour = _parseHour(existingEnd);
    int endMinute = _parseMinute(existingEnd);
    final selectedTags = List<String>.from(data['tags'] ?? []);
    final List<String> allTagIds = [];
    bool tagsLoading = true;
    Map<String, dynamic> repeat = Map<String, dynamic>.from(
      data['repeat'] as Map? ?? {'type': 'none'},
    );
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder:
          (context) => StatefulBuilder(
            builder: (context, setDialogState) {
              if (tagsLoading) {
                _service.getAllTagIds().then((ids) {
                  setDialogState(() {
                    allTagIds.addAll(ids);
                    tagsLoading = false;
                  });
                });
              }

              return AlertDialog(
                title: Text(isEssential ? 'essential 수정' : '카테고리 수정'),
                content: SingleChildScrollView(
                  child: Form(
                    key: formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // essential이 아닐 때만 이름/시간/반복 표시
                        if (!isEssential) ...[
                          TextFormField(
                            controller: nameController,
                            decoration: const InputDecoration(
                              labelText: '카테고리 이름',
                            ),
                            validator:
                                (v) =>
                                    (v == null || v.trim().isEmpty)
                                        ? '이름을 입력해주세요'
                                        : null,
                          ),
                          const SizedBox(height: 20),
                          _timePicker(
                            label: '시작 시간',
                            hour: startHour,
                            minute: startMinute,
                            onHourChanged:
                                (v) => setDialogState(() => startHour = v),
                            onMinuteChanged:
                                (v) => setDialogState(() => startMinute = v),
                          ),
                          const SizedBox(height: 16),
                          _timePicker(
                            label: '종료 시간',
                            hour: endHour,
                            minute: endMinute,
                            onHourChanged:
                                (v) => setDialogState(() => endHour = v),
                            onMinuteChanged:
                                (v) => setDialogState(() => endMinute = v),
                          ),
                          const SizedBox(height: 20),

                          // 반복 주기 (weekly 선택 시 내부에서 요일 선택)
                          const Text(
                            '반복 주기',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 8),
                          RepeatPickerWidget(
                            initialRepeat: repeat,
                            onChanged: (r) => setDialogState(() => repeat = r),
                          ),
                          const SizedBox(height: 20),
                        ],

                        // 태그 (항상 표시)
                        const Text(
                          '태그',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        tagsLoading
                            ? const Center(child: CircularProgressIndicator())
                            : allTagIds.isEmpty
                            ? Text(
                              '등록된 태그가 없습니다.',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey[500],
                              ),
                            )
                            : Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children:
                                  allTagIds.map((id) {
                                    final selected = selectedTags.contains(id);
                                    return FilterChip(
                                      label: Text(id),
                                      selected: selected,
                                      selectedColor: const Color(0xFFFF4081),
                                      backgroundColor: Colors.white,
                                      showCheckmark: false,
                                      labelStyle: TextStyle(
                                        color:
                                            selected
                                                ? Colors.white
                                                : const Color(0xFF333333),
                                        fontSize: 13,
                                        fontWeight: FontWeight.w500,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius:
                                            BorderRadius.circular(10),
                                        side: BorderSide(
                                          color:
                                              selected
                                                  ? const Color(0xFFFF4081)
                                                  : const Color(0xFFE0E0E0),
                                        ),
                                      ),
                                      onSelected:
                                          (val) => setDialogState(() {
                                            val
                                                ? selectedTags.add(id)
                                                : selectedTags.remove(id);
                                          }),
                                    );
                                  }).toList(),
                            ),
                      ],
                    ),
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('취소'),
                  ),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFFF4081),
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () async {
                      if (!formKey.currentState!.validate()) return;
                      try {
                        if (isEssential) {
                          await _service.syncEssentialTags(selectedTags);
                        } else {
                          final newName = nameController.text.trim();
                          final days = List<int>.from(repeat['days'] ?? []);
                          final startTime = _fmt(startHour, startMinute);
                          final endTime = _fmt(endHour, endMinute);
                          if (newName != docId) {
                            await _service.renameCategory(
                              oldCategoryId: docId,
                              newCategoryId: newName,
                              days: days,
                              startTime: startTime,
                              endTime: endTime,
                              tags: selectedTags,
                              repeat: repeat,
                            );
                          } else {
                            await _service.updateCategory(
                              categoryId: docId,
                              days: days,
                              startTime: startTime,
                              endTime: endTime,
                              tags: selectedTags,
                              repeat: repeat,
                            );
                          }
                        }
                        if (context.mounted) Navigator.pop(context);
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(
                            context,
                          ).showSnackBar(SnackBar(content: Text('수정 실패: $e')));
                        }
                      }
                    },
                    child: const Text('저장'),
                  ),
                ],
              );
            },
          ),
    );
  }

  // ─── 카테고리 삭제 다이얼로그 ──────────────────────────────
  void _showDeleteDialog(String docId) {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('카테고리 삭제'),
            content: Text('"$docId" 카테고리를 삭제할까요?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('취소'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                onPressed: () async {
                  try {
                    await _service.deleteCategory(docId);
                    if (context.mounted) Navigator.pop(context);
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(
                        context,
                      ).showSnackBar(SnackBar(content: Text('삭제 실패: $e')));
                    }
                  }
                },
                child: const Text('삭제', style: TextStyle(color: Colors.white)),
              ),
            ],
          ),
    );
  }

  // ─── UI ───────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        title: const Text(
          'Category Management',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Color(0xFF333333),
          ),
        ),
        actions: [
          IconButton(
            onPressed: () => Navigator.pushNamed(context, '/category_add'),
            icon: const Icon(Icons.add, color: Color(0xFFFF4081), size: 28),
          ),
        ],
      ),
      bottomNavigationBar: _buildBottomNav(),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 카테고리 목록
              Expanded(
                child: StreamBuilder<QuerySnapshot>(
                  stream: _service.categoriesStream(),
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return Center(child: Text('오류: ${snapshot.error}'));
                    }
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    final docs = snapshot.data!.docs;
                    if (docs.isEmpty) {
                      return const Center(
                        child: Text(
                          '카테고리가 없습니다.',
                          style: TextStyle(
                            fontSize: 14,
                            color: Color(0xFFAAAAAA),
                          ),
                        ),
                      );
                    }

                    // order 기준 정렬
                    final sortedDocs = List.of(docs)..sort((a, b) {
                      final aOrder =
                          (a.data() as Map<String, dynamic>)['order'] as int? ??
                          999;
                      final bOrder =
                          (b.data() as Map<String, dynamic>)['order'] as int? ??
                          999;
                      return aOrder.compareTo(bOrder);
                    });

                    return ReorderableListView.builder(
                      itemCount: sortedDocs.length,
                      buildDefaultDragHandles: false,
                      onReorder: (oldIndex, newIndex) async {
                        if (newIndex > oldIndex) newIndex--;
                        final reordered = List.of(sortedDocs);
                        final item = reordered.removeAt(oldIndex);
                        reordered.insert(newIndex, item);
                        for (int i = 0; i < reordered.length; i++) {
                          await _service.updateCategoryOrder(
                            reordered[i].id,
                            i,
                          );
                        }
                      },
                      itemBuilder: (context, index) {
                        final doc = sortedDocs[index];
                        final data = doc.data() as Map<String, dynamic>;
                        final docId = doc.id;
                        final color = _cardColors[index % _cardColors.length];
                        final isFixed = _fixedCategories.contains(docId);
                        return _buildCategoryCard(
                          key: ValueKey(docId),
                          docId: docId,
                          data: data,
                          color: color,
                          isFixed: isFixed,
                          index: index,
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─── 하단 네비게이션 바 ────────────────────────────────────
  Widget _buildBottomNav() {
    return Padding(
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
            IconButton(
              onPressed: () => Navigator.pushReplacementNamed(context, '/home'),
              icon: const Icon(Icons.home_outlined, color: Color(0xFFAAAAAA)),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFFF4081),
                borderRadius: BorderRadius.circular(24),
              ),
              child: const Row(
                children: [
                  Icon(Icons.person, color: Colors.white, size: 20),
                  SizedBox(width: 4),
                  Text(
                    'Profile',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── 카테고리 카드 ─────────────────────────────────────────
  Widget _buildCategoryCard({
    required Key key,
    required String docId,
    required Map<String, dynamic> data,
    required Color color,
    required bool isFixed,
    required int index,
  }) {
    final days = List<int>.from(data['days'] ?? []);
    final startTime = data['startTime'] ?? '';
    final endTime = data['endTime'] ?? '';
    final timeRange =
        (startTime.isNotEmpty && endTime.isNotEmpty)
            ? '$startTime ~ $endTime'
            : '';
    final isEssential = docId == 'essential';
    final repeat = data['repeat'] as Map<String, dynamic>? ?? {'type': 'none'};
    final repeatType = repeat['type'] as String? ?? 'none';

    // 반복 요약 텍스트
    String repeatSummary = '';
    if (repeatType == 'weekly') {
      final repeatDays = List<int>.from(repeat['days'] ?? []);
      final interval = repeat['interval'] as int? ?? 1;
      if (repeatDays.isNotEmpty) {
        final dayStr = repeatDays.map((d) => _dayLabels[d]).join(', ');
        repeatSummary = '매 $interval주 $dayStr';
      }
    } else if (repeatType == 'monthly') {
      final interval = repeat['interval'] as int? ?? 1;
      repeatSummary = '매 $interval개월';
    } else if (repeatType == 'yearly') {
      final interval = repeat['interval'] as int? ?? 1;
      repeatSummary = '매 $interval년';
    }

    return Container(
      key: key,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          ReorderableDragStartListener(
            index: index,
            child: const Icon(
              Icons.drag_handle,
              color: Color(0xFFAAAAAA),
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  docId,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF333333),
                  ),
                ),
                if (!isEssential) ...[
                  const SizedBox(height: 4),
                  if (days.isNotEmpty)
                    Text(
                      days.map((d) => _dayLabels[d]).join(', '),
                      style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                    ),
                  if (timeRange.isNotEmpty)
                    Text(
                      timeRange,
                      style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                    ),
                  if (repeatSummary.isNotEmpty)
                    Row(
                      children: [
                        Icon(Icons.repeat, size: 12, color: Colors.grey[500]),
                        const SizedBox(width: 4),
                        Text(
                          repeatSummary,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[500],
                          ),
                        ),
                      ],
                    ),
                ],
              ],
            ),
          ),
          IconButton(
            onPressed: () => _showEditDialog(docId, data),
            icon: const Icon(
              Icons.edit_outlined,
              color: Color(0xFF888888),
              size: 20,
            ),
          ),
          IconButton(
            onPressed: isFixed ? null : () => _showDeleteDialog(docId),
            icon: Icon(
              Icons.delete_outline,
              color:
                  isFixed ? const Color(0xFFCCCCCC) : const Color(0xFF888888),
              size: 20,
            ),
          ),
        ],
      ),
    );
  }
}
