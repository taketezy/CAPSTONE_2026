import 'package:flutter/material.dart';
import 'firestore_service.dart';
import 'repeat_picker_widget.dart';

class CalendarEventScreen extends StatefulWidget {
  final Map<String, dynamic>? existingItem;

  const CalendarEventScreen({super.key, this.existingItem});

  @override
  State<CalendarEventScreen> createState() => _CalendarEventScreenState();
}

class _CalendarEventScreenState extends State<CalendarEventScreen> {
  final FirestoreService _service = FirestoreService();

  String _eventName = '';
  String _calendarDate = '';
  int _startHour = 0, _startMinute = 0;
  int _endHour = 0, _endMinute = 0;
  List<String> _selectedTags = [];
  List<String> _allTagIds = [];
  bool _tagsLoading = true;
  bool _isSubmitted = false;
  int _currentStep = 1;
  Map<String, dynamic> _repeat = {'type': 'none'};

  bool get _isEditMode => widget.existingItem != null;

  String _fmt(int h, int m) =>
      '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';

  @override
  void initState() {
    super.initState();
    _loadTags();
    if (_isEditMode) {
      final item = widget.existingItem!;
      _eventName = item['doc_id'] as String? ?? '';
      _calendarDate = item['calendarDate'] as String? ?? '';
      _selectedTags = List<String>.from(item['tags'] ?? []);
      _repeat = Map<String, dynamic>.from(
        item['repeat'] as Map? ?? {'type': 'none'},
      );
      final startTime = item['startTime'] as String? ?? '00:00';
      final endTime = item['endTime'] as String? ?? '00:00';
      _startHour = int.tryParse(startTime.split(':').first) ?? 0;
      _startMinute = int.tryParse(startTime.split(':').last) ?? 0;
      _endHour = int.tryParse(endTime.split(':').first) ?? 0;
      _endMinute = int.tryParse(endTime.split(':').last) ?? 0;
    }
  }

  Future<void> _loadTags() async {
    final ids = await _service.getAllTagIds();
    setState(() {
      _allTagIds = ids;
      _tagsLoading = false;
    });
  }

  bool _canProceed() {
    switch (_currentStep) {
      case 1:
        return _eventName.trim().isNotEmpty && _calendarDate.isNotEmpty;
      case 2:
        return true;
      default:
        return false;
    }
  }

  Future<void> _submit() async {
    try {
      if (_isEditMode) {
        await _service.updateCalendarEvent(
          eventName: _eventName.trim(),
          tags: _selectedTags,
          calendarDate: _calendarDate,
          startTime: _fmt(_startHour, _startMinute),
          endTime: _fmt(_endHour, _endMinute),
          repeat: _repeat,
        );
      } else {
        await _service.addCalendarEvent(
          eventName: _eventName.trim(),
          tags: _selectedTags,
          calendarDate: _calendarDate,
          startTime: _fmt(_startHour, _startMinute),
          endTime: _fmt(_endHour, _endMinute),
          repeat: _repeat,
        );
      }
      setState(() => _isSubmitted = true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('저장 실패: $e')));
      }
    }
  }

  void _nextStep() {
    if (_currentStep < 2) {
      setState(() => _currentStep++);
    } else {
      _submit();
    }
  }

  void _prevStep() {
    if (_currentStep > 1) setState(() => _currentStep--);
  }

  @override
  Widget build(BuildContext context) {
    if (_isSubmitted) return _buildSuccessScreen();

    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF333333)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          _isEditMode ? '일정 수정' : '일정 등록',
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Color(0xFF333333),
          ),
        ),
        centerTitle: true,
      ),
      body: Column(
        children: [
          // 진행 상태 헤더
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(2, (i) {
                    final step = i + 1;
                    final isActive = step == _currentStep;
                    final isDone = step < _currentStep;
                    return Row(
                      children: [
                        Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color:
                                (isActive || isDone)
                                    ? const Color(0xFFFF4081)
                                    : const Color(0xFFE0E0E0),
                          ),
                          child: Center(
                            child: Text(
                              '$step',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color:
                                    (isActive || isDone)
                                        ? Colors.white
                                        : Colors.grey,
                              ),
                            ),
                          ),
                        ),
                        if (i < 1)
                          Container(
                            width: 60,
                            height: 2,
                            color:
                                isDone
                                    ? const Color(0xFFFF4081)
                                    : const Color(0xFFE0E0E0),
                          ),
                      ],
                    );
                  }),
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: _currentStep / 2,
                    backgroundColor: const Color(0xFFE0E0E0),
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      Color(0xFFFF4081),
                    ),
                    minHeight: 6,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _currentStep == 1
                      ? 'Step 1 / 2: 일정 정보'
                      : 'Step 2 / 2: 시간 · 반복 · 태그',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFFAAAAAA),
                  ),
                ),
              ],
            ),
          ),

          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: _currentStep == 1 ? _buildStep1() : _buildStep2(),
            ),
          ),

          // 하단 버튼
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            child: Row(
              children: [
                if (_currentStep > 1) ...[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _prevStep,
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        side: const BorderSide(color: Color(0xFFFF4081)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: const Text(
                        '이전',
                        style: TextStyle(color: Color(0xFFFF4081)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: ElevatedButton(
                    onPressed: _canProceed() ? _nextStep : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFFF4081),
                      disabledBackgroundColor: const Color(0xFFE0E0E0),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: Text(
                      _currentStep == 2 ? '저장하기' : '다음',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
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

  // ─── Step 1: 일정 이름 + 날짜 ─────────────────────────────
  Widget _buildStep1() {
    final now = DateTime.now();
    int viewYear = now.year;
    int viewMonth = now.month;

    if (_calendarDate.isNotEmpty) {
      final parts = _calendarDate.split('-').map(int.parse).toList();
      viewYear = parts[0];
      viewMonth = parts[1];
    }

    return StatefulBuilder(
      builder: (context, setLocalState) {
        final firstDay = DateTime(viewYear, viewMonth, 1);
        final lastDay = DateTime(viewYear, viewMonth + 1, 0);
        final startOffset = firstDay.weekday % 7;
        final weekdays = ['일', '월', '화', '수', '목', '금', '토'];

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '일정 정보',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            const Text(
              '일정 이름과 날짜를 입력해주세요.',
              style: TextStyle(fontSize: 13, color: Color(0xFFAAAAAA)),
            ),
            const SizedBox(height: 24),

            // 일정 이름
            const Text(
              '일정 이름 *',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: TextEditingController(
                text: _eventName,
              )..selection = TextSelection.collapsed(offset: _eventName.length),
              onChanged: (v) => setState(() => _eventName = v),
              decoration: InputDecoration(
                hintText: '예: 병원, 출장, 여행',
                hintStyle: const TextStyle(color: Color(0xFFAAAAAA)),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: Color(0xFFE0E0E0)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: Color(0xFFE0E0E0)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: Color(0xFFFF4081)),
                ),
              ),
            ),

            const SizedBox(height: 24),

            // 날짜 선택
            const Text(
              '날짜 선택 *',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE0E0E0)),
              ),
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        onPressed:
                            () => setLocalState(() {
                              if (viewMonth == 1) {
                                viewYear--;
                                viewMonth = 12;
                              } else {
                                viewMonth--;
                              }
                            }),
                        icon: const Icon(Icons.chevron_left),
                      ),
                      Text(
                        '$viewYear년 $viewMonth월',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      IconButton(
                        onPressed:
                            () => setLocalState(() {
                              if (viewMonth == 12) {
                                viewYear++;
                                viewMonth = 1;
                              } else {
                                viewMonth++;
                              }
                            }),
                        icon: const Icon(Icons.chevron_right),
                      ),
                    ],
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children:
                        weekdays.map((d) {
                          return SizedBox(
                            width: 36,
                            child: Center(
                              child: Text(
                                d,
                                style: TextStyle(
                                  fontSize: 12,
                                  color:
                                      d == '일'
                                          ? Colors.red
                                          : d == '토'
                                          ? Colors.blue
                                          : Colors.grey,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                  ),
                  const SizedBox(height: 8),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 7,
                          childAspectRatio: 1,
                        ),
                    itemCount: startOffset + lastDay.day,
                    itemBuilder: (context, index) {
                      if (index < startOffset) return const SizedBox();
                      final day = index - startOffset + 1;
                      final dateStr =
                          '$viewYear-${viewMonth.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';
                      final isSelected = _calendarDate == dateStr;
                      final isToday =
                          viewYear == now.year &&
                          viewMonth == now.month &&
                          day == now.day;
                      return InkWell(
                        onTap: () => setState(() => _calendarDate = dateStr),
                        customBorder: const CircleBorder(),
                        child: Container(
                          margin: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isSelected ? const Color(0xFFFF4081) : null,
                            border:
                                isToday && !isSelected
                                    ? Border.all(color: const Color(0xFFFF4081))
                                    : null,
                          ),
                          child: Center(
                            child: Text(
                              '$day',
                              style: TextStyle(
                                fontSize: 13,
                                color:
                                    isSelected
                                        ? Colors.white
                                        : isToday
                                        ? const Color(0xFFFF4081)
                                        : Colors.black87,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
            if (_calendarDate.isNotEmpty) ...[
              const SizedBox(height: 12),
              Center(
                child: Text(
                  '선택된 날짜: $_calendarDate',
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF666666),
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  // ─── Step 2: 시간 + 반복 + 태그 ──────────────────────────
  Widget _buildStep2() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '시간 · 반복 · 태그',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        const Text(
          '시간대, 반복 주기, 태그를 설정해주세요.',
          style: TextStyle(fontSize: 13, color: Color(0xFFAAAAAA)),
        ),
        const SizedBox(height: 24),

        // 시간 설정
        const Text(
          '시간 설정',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 4),
        const Text(
          '각 숫자마다 위아래로 스크롤',
          style: TextStyle(fontSize: 11, color: Color(0xFFAAAAAA)),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE0E0E0)),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _scrollPicker(
                    count: 24,
                    selected: _startHour,
                    onChanged: (v) => setState(() => _startHour = v),
                  ),
                  const Text(
                    ' : ',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  _scrollPicker(
                    count: 60,
                    selected: _startMinute,
                    onChanged: (v) => setState(() => _startMinute = v),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12),
                    child: Text(
                      '~',
                      style: TextStyle(fontSize: 16, color: Color(0xFFAAAAAA)),
                    ),
                  ),
                  _scrollPicker(
                    count: 24,
                    selected: _endHour,
                    onChanged: (v) => setState(() => _endHour = v),
                  ),
                  const Text(
                    ' : ',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  _scrollPicker(
                    count: 60,
                    selected: _endMinute,
                    onChanged: (v) => setState(() => _endMinute = v),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                '${_fmt(_startHour, _startMinute)} ~ ${_fmt(_endHour, _endMinute)}',
                style: const TextStyle(fontSize: 13, color: Color(0xFFAAAAAA)),
              ),
            ],
          ),
        ),

        const SizedBox(height: 24),

        // 반복 주기
        const Text(
          '반복 주기',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        RepeatPickerWidget(
          initialRepeat: _repeat,
          onChanged: (repeat) => setState(() => _repeat = repeat),
        ),

        const SizedBox(height: 24),

        // 태그 선택
        const Text(
          '태그 선택',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        _tagsLoading
            ? const Center(child: CircularProgressIndicator())
            : _allTagIds.isEmpty
            ? Center(
              child: Text(
                '등록된 태그가 없습니다.',
                style: TextStyle(fontSize: 13, color: Colors.grey[500]),
              ),
            )
            : Wrap(
              spacing: 8,
              runSpacing: 8,
              children:
                  _allTagIds.map((id) {
                    final selected = _selectedTags.contains(id);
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
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      onSelected:
                          (val) => setState(() {
                            if (val) {
                              _selectedTags.add(id);
                            } else {
                              _selectedTags.remove(id);
                            }
                          }),
                    );
                  }).toList(),
            ),
      ],
    );
  }

  Widget _scrollPicker({
    required int count,
    required int selected,
    required ValueChanged<int> onChanged,
  }) {
    return SizedBox(
      width: 44,
      height: 120,
      child: ListWheelScrollView.useDelegate(
        itemExtent: 40,
        perspective: 0.003,
        diameterRatio: 1.5,
        physics: const FixedExtentScrollPhysics(),
        controller: FixedExtentScrollController(initialItem: selected),
        onSelectedItemChanged: onChanged,
        childDelegate: ListWheelChildBuilderDelegate(
          childCount: count,
          builder:
              (context, index) => Center(
                child: Text(
                  index.toString().padLeft(2, '0'),
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color:
                        index == selected
                            ? const Color(0xFFFF4081)
                            : Colors.black38,
                  ),
                ),
              ),
        ),
      ),
    );
  }

  // ─── 완료 화면 ─────────────────────────────────────────────
  Widget _buildSuccessScreen() {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF333333)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          _isEditMode ? '일정 수정' : '일정 등록',
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Color(0xFF333333),
          ),
        ),
        centerTitle: true,
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.check_circle_outline,
                color: Color(0xFF4CAF50),
                size: 80,
              ),
              const SizedBox(height: 16),
              Text(
                _isEditMode ? '수정 완료!' : '등록 완료!',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _isEditMode ? '일정이 성공적으로 수정되었습니다.' : '일정이 성공적으로 등록되었습니다.',
                style: const TextStyle(fontSize: 14, color: Color(0xFFAAAAAA)),
              ),
              const SizedBox(height: 32),
              if (!_isEditMode)
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () {
                      setState(() {
                        _isSubmitted = false;
                        _currentStep = 1;
                        _eventName = '';
                        _calendarDate = '';
                        _startHour = 0;
                        _startMinute = 0;
                        _endHour = 0;
                        _endMinute = 0;
                        _selectedTags = [];
                        _repeat = {'type': 'none'};
                      });
                    },
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      side: const BorderSide(color: Color(0xFFFF4081)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text(
                      '새 일정 등록',
                      style: TextStyle(color: Color(0xFFFF4081)),
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFF4081),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: Text(
                    _isEditMode ? '돌아가기' : '캘린더로 돌아가기',
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
