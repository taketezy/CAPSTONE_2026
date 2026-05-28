import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'firestore_service.dart';
import 'repeat_picker_widget.dart';

class ItemFormData {
  String itemName = '';
  String tagId = '';
  bool isEssential = false;
  String assignType = '';
  String category = '';
  String calendarDate = '';
  List<int> selectedDays = [];
  int startHour = 0;
  int startMinute = 0;
  int endHour = 0;
  int endMinute = 0;
}

class ItemRegisterScreen extends StatefulWidget {
  const ItemRegisterScreen({super.key});

  @override
  State<ItemRegisterScreen> createState() => _ItemRegisterScreenState();
}

class _ItemRegisterScreenState extends State<ItemRegisterScreen> {
  final FirestoreService _service = FirestoreService();
  final ItemFormData _formData = ItemFormData();

  int _currentStep = 0;
  bool _isSubmitted = false;
  bool _isWaitingForTag = false;
  bool _registrationStarted = false;
  String _baseTagValue = '';
  StreamSubscription? _tagSub;

  String _fmt(int h, int m) =>
      '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';

  String _stepTitle(int step) {
    switch (step) {
      case 1:
        return '물품 정보';
      case 2:
        return '분류 선택';
      case 3:
        return '분류 설정';
      case 4:
        return '시간 설정';
      default:
        return '';
    }
  }

  Future<void> _safeRestoreMonitoring() async {
    if (_registrationStarted) {
      await _service.setRpiMode('monitoring');
      _registrationStarted = false;
    }
  }

  Future<void> _handleBack() async {
    _tagSub?.cancel();
    await _safeRestoreMonitoring();
    if (mounted) Navigator.pop(context);
  }

  Future<void> _startTagDetection() async {
    setState(() => _isWaitingForTag = true);
    _baseTagValue = await _service.getCurrentTagNew();
    await _service.setRpiMode('registration');
    _registrationStarted = true;

    _tagSub = _service.tagNewStream().listen((docSnapshot) {
      final data = docSnapshot.data() as Map<String, dynamic>?;
      final newValue = data?['new'] as String? ?? '';
      if (newValue.isNotEmpty && newValue != _baseTagValue) {
        _tagSub?.cancel();
        _onTagDetected(newValue);
      }
    });
  }

  void _onTagDetected(String tagId) {
    setState(() {
      _formData.tagId = tagId;
      _isWaitingForTag = false;
      _currentStep = 1;
    });
  }

  Future<void> _cancelTagDetection() async {
    _tagSub?.cancel();
    await _safeRestoreMonitoring();
    if (mounted) Navigator.pop(context);
  }

  // 카테고리 선택 시 저장 (Step 4 생략)
  Future<void> _submitWithCategory() async {
    try {
      // 선택한 카테고리 정보 가져오기
      final categories = await _service.getCategoriesList();
      final selected = categories.firstWhere(
        (c) => c['doc_id'] == _formData.category,
        orElse: () => {},
      );

      await _service.addItem(
        itemName: _formData.itemName,
        tagId: _formData.tagId,
        isEssential: _formData.isEssential,
        assignType: _formData.assignType,
        category: _formData.category,
        calendarDate: _formData.calendarDate,
        selectedDays: List<int>.from(selected['days'] ?? []),
        startTime: selected['startTime'] ?? '',
        endTime: selected['endTime'] ?? '',
      );

      // 카테고리 tags 배열에 물품 이름 추가
      await _service.addTagToCategory(
        categoryId: _formData.category,
        itemName: _formData.itemName,
      );

      await _safeRestoreMonitoring();
      setState(() => _isSubmitted = true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('저장 실패: $e')));
      }
    }
  }

  Future<void> _submit() async {
    try {
      if (_formData.isEssential) {
        await _service.addItem(
          itemName: _formData.itemName,
          tagId: _formData.tagId,
          isEssential: true,
          assignType: 'category',
          category: 'essential',
          calendarDate: '',
          selectedDays: const [],
          startTime: '',
          endTime: '',
        );
        await _service.setItemAsEssential(_formData.itemName);
      } else {
        await _service.addItem(
          itemName: _formData.itemName,
          tagId: _formData.tagId,
          isEssential: false,
          assignType: _formData.assignType,
          category: _formData.category,
          calendarDate: _formData.calendarDate,
          selectedDays: _formData.selectedDays,
          startTime: _fmt(_formData.startHour, _formData.startMinute),
          endTime: _fmt(_formData.endHour, _formData.endMinute),
        );

        // 캘린더 모드면 calendar 컬렉션에도 저장
        if (_formData.assignType == 'calendar') {
          await _service.addCalendarItem(
            itemName: _formData.itemName,
            tagId: _formData.tagId,
            isEssential: false,
            calendarDate: _formData.calendarDate,
            selectedDays: _formData.selectedDays,
            startTime: _fmt(_formData.startHour, _formData.startMinute),
            endTime: _fmt(_formData.endHour, _formData.endMinute),
          );
        }
      }

      await _safeRestoreMonitoring();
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
    // Step 1: 필수품이면 바로 저장
    if (_currentStep == 1 && _formData.isEssential) {
      _submit();
      return;
    }
    // Step 2: unassigned면 바로 저장
    if (_currentStep == 2 && _formData.assignType == 'unassigned') {
      _submit();
      return;
    }
    // Step 3: 카테고리 선택 시 Step 4 생략하고 바로 저장
    if (_currentStep == 3 && _formData.assignType == 'category') {
      _submitWithCategory();
      return;
    }
    // Step 3: 캘린더 모드면 요일 자동 지정 후 Step 4
    if (_currentStep == 3 && _formData.assignType == 'calendar') {
      if (_formData.calendarDate.isNotEmpty) {
        final parts = _formData.calendarDate.split('-').map(int.parse).toList();
        final date = DateTime(parts[0], parts[1], parts[2]);
        _formData.selectedDays = [(date.weekday - 1) % 7];
      }
    }
    if (_currentStep < 4) {
      setState(() => _currentStep++);
    } else {
      _submit();
    }
  }

  void _prevStep() {
    if (_currentStep > 1) setState(() => _currentStep--);
  }

  bool _canProceed() {
    switch (_currentStep) {
      case 1:
        return _formData.itemName.trim().isNotEmpty;
      case 2:
        return _formData.assignType.isNotEmpty;
      case 3:
        if (_formData.assignType == 'category')
          return _formData.category.isNotEmpty;
        if (_formData.assignType == 'calendar')
          return _formData.calendarDate.isNotEmpty;
        return true;
      case 4:
        return _formData.selectedDays.isNotEmpty;
      default:
        return true;
    }
  }

  // ─── 새 카테고리 추가 다이얼로그 ──────────────────────────
  void _showAddCategoryDialog() {
    final idController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    Map<String, dynamic> repeat = {'type': 'none'};
    int startHour = 0, startMinute = 0;
    int endHour = 0, endMinute = 0;
    List<String> allTagIds = [];
    List<String> selectedTags = [];
    bool tagsLoading = true;

    showDialog(
      context: context,
      builder:
          (context) => StatefulBuilder(
            builder: (context, setDialogState) {
              if (tagsLoading) {
                _service.getAllTagIds().then((ids) {
                  setDialogState(() {
                    allTagIds = ids;
                    tagsLoading = false;
                  });
                });
              }

              return AlertDialog(
                title: const Text('새 카테고리 추가'),
                content: SingleChildScrollView(
                  child: Form(
                    key: formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextFormField(
                          controller: idController,
                          decoration: const InputDecoration(
                            labelText: '카테고리 이름',
                            hintText: 'ex) 학교, 운동',
                          ),
                          validator:
                              (v) =>
                                  (v == null || v.trim().isEmpty)
                                      ? '이름을 입력해주세요'
                                      : null,
                        ),
                        const SizedBox(height: 20),
                        _timePickerWidget(
                          label: '시작 시간',
                          hour: startHour,
                          minute: startMinute,
                          onHourChanged:
                              (v) => setDialogState(() => startHour = v),
                          onMinuteChanged:
                              (v) => setDialogState(() => startMinute = v),
                        ),
                        const SizedBox(height: 16),
                        _timePickerWidget(
                          label: '종료 시간',
                          hour: endHour,
                          minute: endMinute,
                          onHourChanged:
                              (v) => setDialogState(() => endHour = v),
                          onMinuteChanged:
                              (v) => setDialogState(() => endMinute = v),
                        ),
                        const SizedBox(height: 20),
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
                                            if (val) {
                                              selectedTags.add(id);
                                            } else {
                                              selectedTags.remove(id);
                                            }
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
                        final newCategoryId = idController.text.trim();
                        await _service.addCategory(
                          categoryId: newCategoryId,
                          days: List<int>.from(repeat['days'] ?? []),
                          startTime: _fmt(startHour, startMinute),
                          endTime: _fmt(endHour, endMinute),
                          tags: selectedTags,
                          repeat: repeat,
                        );
                        // 새로 만든 카테고리를 바로 선택 상태로
                        setState(() => _formData.category = newCategoryId);
                        if (context.mounted) Navigator.pop(context);
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(
                            context,
                          ).showSnackBar(SnackBar(content: Text('추가 실패: $e')));
                        }
                      }
                    },
                    child: const Text('추가'),
                  ),
                ],
              );
            },
          ),
    );
  }

  // 시간 피커 위젯 (다이얼로그용)
  Widget _timePickerWidget({
    required String label,
    required int hour,
    required int minute,
    required ValueChanged<int> onHourChanged,
    required ValueChanged<int> onMinuteChanged,
  }) {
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
            SizedBox(
              width: 48,
              height: 80,
              child: ListWheelScrollView.useDelegate(
                itemExtent: 32,
                perspective: 0.003,
                diameterRatio: 1.5,
                physics: const FixedExtentScrollPhysics(),
                controller: FixedExtentScrollController(initialItem: hour),
                onSelectedItemChanged: onHourChanged,
                childDelegate: ListWheelChildBuilderDelegate(
                  childCount: 24,
                  builder:
                      (context, index) => Center(
                        child: Text(
                          index.toString().padLeft(2, '0'),
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                            color:
                                index == hour
                                    ? const Color(0xFFFF4081)
                                    : Colors.black54,
                          ),
                        ),
                      ),
                ),
              ),
            ),
            const Text(
              ' : ',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            SizedBox(
              width: 48,
              height: 80,
              child: ListWheelScrollView.useDelegate(
                itemExtent: 32,
                perspective: 0.003,
                diameterRatio: 1.5,
                physics: const FixedExtentScrollPhysics(),
                controller: FixedExtentScrollController(initialItem: minute),
                onSelectedItemChanged: onMinuteChanged,
                childDelegate: ListWheelChildBuilderDelegate(
                  childCount: 60,
                  builder:
                      (context, index) => Center(
                        child: Text(
                          index.toString().padLeft(2, '0'),
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                            color:
                                index == minute
                                    ? const Color(0xFFFF4081)
                                    : Colors.black54,
                          ),
                        ),
                      ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  @override
  void dispose() {
    _tagSub?.cancel();
    if (_registrationStarted) {
      _service.setRpiMode('monitoring');
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isSubmitted) return _buildSuccessScreen();
    if (_currentStep == 0) return _buildTagWaitingScreen();

    return WillPopScope(
      onWillPop: () async {
        await _handleBack();
        return false;
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F5F5),
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Color(0xFF333333)),
            onPressed: _handleBack,
          ),
          title: const Text(
            '물품 등록',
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
            // 진행 상태 헤더
            Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(4, (i) {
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
                          if (i < 3)
                            Container(
                              width: 40,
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
                      value: _currentStep / 4,
                      backgroundColor: const Color(0xFFE0E0E0),
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        Color(0xFFFF4081),
                      ),
                      minHeight: 6,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Step $_currentStep / 4: ${_stepTitle(_currentStep)}',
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
                child: _buildCurrentStep(),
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
                        (_currentStep == 3 &&
                                    _formData.assignType == 'category') ||
                                _currentStep == 4 ||
                                (_currentStep == 1 && _formData.isEssential) ||
                                (_currentStep == 2 &&
                                    _formData.assignType == 'unassigned')
                            ? '저장하기'
                            : '다음',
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
      ),
    );
  }

  // ─── 태그 대기 화면 ───────────────────────────────────────
  Widget _buildTagWaitingScreen() {
    return WillPopScope(
      onWillPop: () async {
        await _cancelTagDetection();
        return false;
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F5F5),
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Color(0xFF333333)),
            onPressed: _cancelTagDetection,
          ),
          title: const Text(
            '물품 등록',
            style: TextStyle(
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
                if (_isWaitingForTag) ...[
                  const CircularProgressIndicator(
                    color: Color(0xFFFF4081),
                    strokeWidth: 3,
                  ),
                  const SizedBox(height: 32),
                  const Text(
                    '태그를 리더기에 갖다 대세요',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF333333),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'RFID 태그가 인식되면\n자동으로 다음 단계로 넘어갑니다.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: Color(0xFFAAAAAA)),
                  ),
                  const SizedBox(height: 48),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: _cancelTagDetection,
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        side: const BorderSide(color: Color(0xFFFF4081)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: const Text(
                        '취소',
                        style: TextStyle(color: Color(0xFFFF4081)),
                      ),
                    ),
                  ),
                ] else ...[
                  const Icon(Icons.nfc, size: 80, color: Color(0xFFFF4081)),
                  const SizedBox(height: 32),
                  const Text(
                    '물품 태그 등록',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF333333),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    '아래 버튼을 누른 후\nRFID 태그를 리더기에 갖다 대세요.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: Color(0xFFAAAAAA)),
                  ),
                  const SizedBox(height: 48),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _startTagDetection,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFFF4081),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: const Text(
                        '태그 인식 시작',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCurrentStep() {
    switch (_currentStep) {
      case 1:
        return _buildStep1();
      case 2:
        return _buildStep2();
      case 3:
        return _buildStep3();
      case 4:
        return _buildStep4();
      default:
        return const SizedBox();
    }
  }

  // ─── Step 1: 물품 정보 ────────────────────────────────────
  Widget _buildStep1() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '물품 정보',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        const Text(
          '물품의 기본 정보를 입력해주세요.',
          style: TextStyle(fontSize: 13, color: Color(0xFFAAAAAA)),
        ),
        const SizedBox(height: 24),

        // 인식된 태그 표시
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFE8F5E9),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xFF4CAF50)),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.check_circle,
                color: Color(0xFF4CAF50),
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '태그 인식 완료: ${_formData.tagId}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF2E7D32),
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),

        const Text(
          '물품 이름 *',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        TextField(
          onChanged: (v) => setState(() => _formData.itemName = v),
          decoration: InputDecoration(
            hintText: '예: 지갑, 열쇠, 가방',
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

        const Text(
          '필수품 유무',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Switch(
              value: _formData.isEssential,
              onChanged: (val) => setState(() => _formData.isEssential = val),
              activeColor: const Color(0xFFFF4081),
            ),
            Text(
              _formData.isEssential ? 'On' : 'Off (기본)',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
            ),
          ],
        ),
        const SizedBox(height: 6),
        const Text(
          '※ 이 기능을 선택 할 시 설정과 상관없이 매 외출 시 감지합니다.',
          style: TextStyle(fontSize: 11, color: Color(0xFFAAAAAA)),
        ),
      ],
    );
  }

  // ─── Step 2: 분류 선택 ────────────────────────────────────
  Widget _buildStep2() {
    final options = [
      {
        'value': 'category',
        'icon': Icons.folder_outlined,
        'title': '카테고리에 지정',
        'desc': '반복 사용하는 물품 · 카테고리 스케줄 적용',
      },
      {
        'value': 'calendar',
        'icon': Icons.calendar_today_outlined,
        'title': '캘린더에 지정',
        'desc': '일회성 일정 · 특정 날짜에만 필요한 물품',
      },
      {
        'value': 'unassigned',
        'icon': Icons.bookmark_outline,
        'title': '일단 등록',
        'desc': '나중에 분류 · 미분류 보관함에 저장',
      },
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '분류 선택',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        const Text(
          '이 물품을 어디에 분류할까요?',
          style: TextStyle(fontSize: 13, color: Color(0xFFAAAAAA)),
        ),
        const SizedBox(height: 24),
        ...options.map((opt) {
          final isSelected = _formData.assignType == opt['value'];
          return InkWell(
            onTap:
                () => setState(
                  () => _formData.assignType = opt['value'] as String,
                ),
            borderRadius: BorderRadius.circular(10),
            child: Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color:
                      isSelected
                          ? const Color(0xFFFF4081)
                          : const Color(0xFFE0E0E0),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color:
                          isSelected
                              ? const Color(0xFFFF4081)
                              : const Color(0xFFF0F0F0),
                    ),
                    child: Icon(
                      opt['icon'] as IconData,
                      color: isSelected ? Colors.white : Colors.grey,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          opt['title'] as String,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          opt['desc'] as String,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFFAAAAAA),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color:
                            isSelected ? const Color(0xFFFF4081) : Colors.grey,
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
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  // ─── Step 3: 분류 설정 ────────────────────────────────────
  Widget _buildStep3() {
    if (_formData.assignType == 'category') return _buildCategoryPicker();
    if (_formData.assignType == 'calendar') return _buildCalendarPicker();
    return const SizedBox();
  }

  // 카테고리 피커 (새 카테고리 추가 버튼 포함)
  Widget _buildCategoryPicker() {
    return StreamBuilder<QuerySnapshot>(
      stream: _service.categoriesStream(),
      builder: (context, snapshot) {
        final categories =
            snapshot.hasData
                ? snapshot.data!.docs.map((doc) {
                    final data = doc.data() as Map<String, dynamic>;
                    return {'doc_id': doc.id, ...data};
                  }).toList()
                : <Map<String, dynamic>>[];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '카테고리 선택',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            const Text(
              '물품이 속할 카테고리를 선택하세요.',
              style: TextStyle(fontSize: 13, color: Color(0xFFAAAAAA)),
            ),
            const SizedBox(height: 24),
            if (snapshot.connectionState == ConnectionState.waiting)
              const Center(child: CircularProgressIndicator())
            else if (snapshot.hasError)
              Center(child: Text('오류: ${snapshot.error}'))
            else ...[
              // 기존 카테고리 목록
              ...categories.map((cat) {
                final docId = cat['doc_id'] as String;
                final isSelected = _formData.category == docId;
                return InkWell(
                  onTap: () => setState(() => _formData.category = docId),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color:
                            isSelected
                                ? const Color(0xFFFF4081)
                                : const Color(0xFFE0E0E0),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.folder_outlined,
                          color:
                              isSelected
                                  ? const Color(0xFFFF4081)
                                  : Colors.grey,
                        ),
                        const SizedBox(width: 12),
                        Text(
                          docId,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color:
                                isSelected
                                    ? const Color(0xFFFF4081)
                                    : const Color(0xFF333333),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),

              // 새 카테고리 추가 버튼
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _showAddCategoryDialog,
                    icon: const Icon(
                      Icons.add_circle_outline,
                      color: Color(0xFFFF4081),
                    ),
                    label: const Text(
                      '새 카테고리 추가',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFFFF4081),
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: const Color(0xFFFFF0F5),
                      side: const BorderSide(color: Color(0xFFFF4081)),
                      padding: const EdgeInsets.all(14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      alignment: Alignment.centerLeft,
                    ),
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _buildCalendarPicker() {
    final now = DateTime.now();
    int viewYear = now.year;
    int viewMonth = now.month;

    if (_formData.calendarDate.isNotEmpty) {
      final parts = _formData.calendarDate.split('-').map(int.parse).toList();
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
              '날짜 선택',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            const Text(
              '이 물품이 필요한 날짜를 선택하세요.',
              style: TextStyle(fontSize: 13, color: Color(0xFFAAAAAA)),
            ),
            const SizedBox(height: 24),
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
                      final isSelected = _formData.calendarDate == dateStr;
                      final isToday =
                          viewYear == now.year &&
                          viewMonth == now.month &&
                          day == now.day;
                      return InkWell(
                        onTap:
                            () => setState(
                              () => _formData.calendarDate = dateStr,
                            ),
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
            if (_formData.calendarDate.isNotEmpty) ...[
              const SizedBox(height: 12),
              Center(
                child: Text(
                  '선택된 날짜: ${_formData.calendarDate}',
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

  // ─── Step 4: 시간 설정 (캘린더 모드만 사용) ──────────────
  Widget _buildStep4() {
    const dayLabels = ['월', '화', '수', '목', '금', '토', '일'];
    final isCalendarMode = _formData.assignType == 'calendar';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          isCalendarMode ? '시간 설정' : '요일 및 시간 설정',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        Text(
          isCalendarMode
              ? '선택한 날짜에 따라 요일이 자동 지정되었습니다.'
              : '카테고리가 적용될 요일과 시간대를 설정하세요.',
          style: const TextStyle(fontSize: 13, color: Color(0xFFAAAAAA)),
        ),
        const SizedBox(height: 24),

        const Text(
          '요일 설정 *',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          children: List.generate(7, (i) {
            final isSelected = _formData.selectedDays.contains(i);
            return FilterChip(
              label: Text(dayLabels[i]),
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
              onSelected:
                  isCalendarMode
                      ? null
                      : (val) => setState(() {
                        if (val) {
                          _formData.selectedDays.add(i);
                        } else {
                          _formData.selectedDays.remove(i);
                        }
                      }),
            );
          }),
        ),

        if (isCalendarMode && _formData.selectedDays.isNotEmpty) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF5F5F5),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFE0E0E0)),
            ),
            child: Text(
              '${_formData.calendarDate} 날짜 기준으로 '
              '${dayLabels[_formData.selectedDays.first]}요일이 자동 설정되었습니다.',
              style: const TextStyle(fontSize: 12, color: Color(0xFF666666)),
            ),
          ),
        ],

        const SizedBox(height: 24),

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
                    selected: _formData.startHour,
                    onChanged: (v) => setState(() => _formData.startHour = v),
                  ),
                  const Text(
                    ' : ',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  _scrollPicker(
                    count: 60,
                    selected: _formData.startMinute,
                    onChanged: (v) => setState(() => _formData.startMinute = v),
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
                    selected: _formData.endHour,
                    onChanged: (v) => setState(() => _formData.endHour = v),
                  ),
                  const Text(
                    ' : ',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  _scrollPicker(
                    count: 60,
                    selected: _formData.endMinute,
                    onChanged: (v) => setState(() => _formData.endMinute = v),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                '${_fmt(_formData.startHour, _formData.startMinute)} ~ ${_fmt(_formData.endHour, _formData.endMinute)}',
                style: const TextStyle(fontSize: 13, color: Color(0xFFAAAAAA)),
              ),
            ],
          ),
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
        title: const Text(
          '물품 등록',
          style: TextStyle(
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
              const Text(
                '등록 완료!',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                '물품이 성공적으로 등록되었습니다.',
                style: TextStyle(fontSize: 14, color: Color(0xFFAAAAAA)),
              ),
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () {
                    setState(() {
                      _isSubmitted = false;
                      _currentStep = 0;
                      _registrationStarted = false;
                      _formData.itemName = '';
                      _formData.tagId = '';
                      _formData.isEssential = false;
                      _formData.assignType = '';
                      _formData.category = '';
                      _formData.calendarDate = '';
                      _formData.selectedDays = [];
                      _formData.startHour = 0;
                      _formData.startMinute = 0;
                      _formData.endHour = 0;
                      _formData.endMinute = 0;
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
                    '새 물품 등록',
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
                  child: const Text(
                    '홈으로 돌아가기',
                    style: TextStyle(color: Colors.white),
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
