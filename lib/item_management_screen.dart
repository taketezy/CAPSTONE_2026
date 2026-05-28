import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'firestore_service.dart';

// ─── 1. ItemManagementScreen ──────────────────────────────────────────────────

class ItemManagementScreen extends StatefulWidget {
  const ItemManagementScreen({super.key});

  @override
  State<ItemManagementScreen> createState() => _ItemManagementScreenState();
}

class _ItemManagementScreenState extends State<ItemManagementScreen>
    with SingleTickerProviderStateMixin {
  final FirestoreService _service = FirestoreService();
  final TextEditingController _searchController = TextEditingController();
  late TabController _tabController;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> _filterItems(
    List<Map<String, dynamic>> items,
    int tabIndex,
  ) {
    var filtered = items;
    if (tabIndex == 1) {
      filtered =
          filtered.where((item) => item['isEssential'] == true).toList();
    } else if (tabIndex == 2) {
      filtered = filtered
          .where((item) => item['assignType'] == 'unassigned')
          .toList();
    }
    if (_searchQuery.isNotEmpty) {
      filtered = filtered
          .where((item) => (item['doc_id'] as String)
              .toLowerCase()
              .contains(_searchQuery.toLowerCase()))
          .toList();
    }
    return filtered;
  }

  Future<void> _confirmDelete(String itemName) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('물품 삭제'),
        content: Text('"$itemName"을(를) 삭제할까요?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('취소'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('삭제', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _service.deleteItem(itemName);
    }
  }

  String _assignTypeLabel(String assignType) {
    switch (assignType) {
      case 'category':
        return '카테고리';
      case 'calendar':
        return '캘린더';
      case 'unassigned':
        return '미분류';
      default:
        return assignType.isEmpty ? '미분류' : assignType;
    }
  }

  Color _assignTypeColor(String assignType) {
    switch (assignType) {
      case 'category':
        return const Color(0xFF4A9EFF);
      case 'calendar':
        return const Color(0xFF26C6DA);
      default:
        return const Color(0xFFAAAAAA);
    }
  }

  Widget _buildItemList(List<Map<String, dynamic>> allItems, int tabIndex) {
    final items = _filterItems(allItems, tabIndex);

    if (items.isEmpty) {
      return Center(
        child: Text(
          _searchQuery.isNotEmpty
              ? '"$_searchQuery" 검색 결과가 없습니다.'
              : '등록된 물품이 없습니다.',
          style: const TextStyle(fontSize: 14, color: Color(0xFFAAAAAA)),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        final itemName = item['doc_id'] as String;
        final isEssential = item['isEssential'] as bool? ?? false;
        final assignType = item['assignType'] as String? ?? 'unassigned';
        final category = item['category'] as String? ?? '';
        final calendarDate = item['calendarDate'] as String? ?? '';
        final typeColor = _assignTypeColor(assignType);

        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              itemName,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF333333),
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (isEssential) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFF4081)
                                    .withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text(
                                '필수품',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: Color(0xFFFF4081),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: typeColor.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              _assignTypeLabel(assignType),
                              style: TextStyle(
                                fontSize: 11,
                                color: typeColor,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          if (assignType == 'category' &&
                              category.isNotEmpty) ...[
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                category,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFFAAAAAA),
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                          if (assignType == 'calendar' &&
                              calendarDate.isNotEmpty) ...[
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                calendarDate,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFFAAAAAA),
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => ItemEditScreen(item: item),
                    ),
                  ),
                  icon: const Icon(
                    Icons.edit_outlined,
                    color: Color(0xFF888888),
                  ),
                  tooltip: '수정',
                ),
                IconButton(
                  onPressed: () => _confirmDelete(itemName),
                  icon: const Icon(
                    Icons.delete_outline,
                    color: Color(0xFF888888),
                  ),
                  tooltip: '삭제',
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        title: const Text(
          '등록 물품 관리',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Color(0xFF333333),
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF333333)),
          onPressed: () => Navigator.pop(context),
        ),
        bottom: TabBar(
          controller: _tabController,
          labelColor: const Color(0xFFFF4081),
          unselectedLabelColor: const Color(0xFFAAAAAA),
          indicatorColor: const Color(0xFFFF4081),
          tabs: const [
            Tab(text: '전체'),
            Tab(text: '필수품'),
            Tab(text: '미분류'),
          ],
        ),
      ),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: TextField(
              controller: _searchController,
              onChanged: (v) => setState(() => _searchQuery = v),
              decoration: InputDecoration(
                hintText: '물품 이름 검색',
                hintStyle: const TextStyle(color: Color(0xFFAAAAAA)),
                prefixIcon:
                    const Icon(Icons.search, color: Color(0xFFAAAAAA)),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(
                          Icons.clear,
                          color: Color(0xFFAAAAAA),
                        ),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        },
                      )
                    : null,
                filled: true,
                fillColor: const Color(0xFFF5F5F5),
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _service.allItemsStream(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Center(child: Text('오류가 발생했습니다.'));
                }
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                final allItems = (snapshot.data?.docs ?? [])
                    .map((doc) {
                      final data = doc.data() as Map<String, dynamic>;
                      return {'doc_id': doc.id, ...data};
                    })
                    .toList()
                  ..sort((a, b) =>
                      (a['doc_id'] as String).compareTo(b['doc_id'] as String));

                return TabBarView(
                  controller: _tabController,
                  children: [
                    _buildItemList(allItems, 0),
                    _buildItemList(allItems, 1),
                    _buildItemList(allItems, 2),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ─── 2. ItemEditScreen ────────────────────────────────────────────────────────

class ItemEditScreen extends StatefulWidget {
  final Map<String, dynamic> item;
  const ItemEditScreen({super.key, required this.item});

  @override
  State<ItemEditScreen> createState() => _ItemEditScreenState();
}

class _ItemEditScreenState extends State<ItemEditScreen> {
  final FirestoreService _service = FirestoreService();
  late bool _isEssential;
  late String _assignType;
  late String _category;
  late String _calendarDate;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _isEssential = widget.item['isEssential'] as bool? ?? false;
    _assignType = widget.item['assignType'] as String? ?? 'unassigned';
    _category = widget.item['category'] as String? ?? '';
    _calendarDate = widget.item['calendarDate'] as String? ?? '';
  }

  bool _canSave() {
    if (_isEssential) return true;
    if (_assignType.isEmpty) return false;
    if (_assignType == 'category') return _category.isNotEmpty;
    if (_assignType == 'calendar') return _calendarDate.isNotEmpty;
    return true;
  }

  Future<void> _save() async {
    if (!_canSave() || _isSaving) return;
    setState(() => _isSaving = true);
    try {
      final itemName = widget.item['doc_id'] as String;
      if (_isEssential) {
        await _service.setItemAsEssential(itemName);
      } else {
        await _service.unsetItemAsEssential(
          itemName: itemName,
          assignType: _assignType,
          category: _assignType == 'category' ? _category : '',
          calendarDate: _assignType == 'calendar' ? _calendarDate : '',
        );
      }
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => ItemEditCompleteScreen(
              itemName: widget.item['doc_id'] as String,
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('저장 실패: $e')));
        setState(() => _isSaving = false);
      }
    }
  }

  Widget _buildOptionCard({
    required String value,
    required IconData icon,
    required String title,
    required String desc,
  }) {
    final isSelected = _assignType == value;
    return InkWell(
      onTap: () => setState(() {
        _assignType = value;
        if (value != 'category') _category = '';
        if (value != 'calendar') _calendarDate = '';
      }),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected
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
                color: isSelected
                    ? const Color(0xFFFF4081)
                    : const Color(0xFFF0F0F0),
              ),
              child: Icon(
                icon,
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
                    title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    desc,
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
                  color: isSelected ? const Color(0xFFFF4081) : Colors.grey,
                  width: 2,
                ),
                color: isSelected
                    ? const Color(0xFFFF4081)
                    : Colors.transparent,
              ),
              child: isSelected
                  ? const Icon(Icons.check, size: 12, color: Colors.white)
                  : null,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSubSelectRow({
    required IconData icon,
    required String placeholder,
    required String value,
    required VoidCallback onTap,
  }) {
    final hasValue = value.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10, left: 16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFF8F8F8),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: hasValue
                  ? const Color(0xFFFF4081)
                  : const Color(0xFFE0E0E0),
            ),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                color: hasValue ? const Color(0xFFFF4081) : Colors.grey,
                size: 18,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  hasValue ? value : placeholder,
                  style: TextStyle(
                    fontSize: 14,
                    color: hasValue
                        ? const Color(0xFF333333)
                        : const Color(0xFFAAAAAA),
                  ),
                ),
              ),
              const Icon(Icons.chevron_right, color: Color(0xFFCCCCCC)),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final itemName = widget.item['doc_id'] as String;

    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        title: const Text(
          '물품 수정',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Color(0xFF333333),
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF333333)),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Item name header
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.inventory_2_outlined,
                          color: Color(0xFFFF4081),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            itemName,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF333333),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Essential toggle
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.star_outline,
                          color: Color(0xFFFF4081),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '필수품',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF333333),
                                ),
                              ),
                              Text(
                                '설정 시 매 외출마다 감지합니다.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFFAAAAAA),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Switch(
                          value: _isEssential,
                          onChanged: (val) => setState(() {
                            _isEssential = val;
                            if (!val) {
                              _assignType = '';
                              _category = '';
                              _calendarDate = '';
                            }
                          }),
                          activeColor: const Color(0xFFFF4081),
                        ),
                      ],
                    ),
                  ),

                  if (!_isEssential) ...[
                    const SizedBox(height: 24),

                    const Text(
                      '분류 선택',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF333333),
                      ),
                    ),
                    const SizedBox(height: 8),

                    _buildOptionCard(
                      value: 'category',
                      icon: Icons.folder_outlined,
                      title: '카테고리에 지정',
                      desc: '반복 사용 · 카테고리 스케줄 적용',
                    ),
                    if (_assignType == 'category')
                      _buildSubSelectRow(
                        icon: _category.isNotEmpty
                            ? Icons.folder
                            : Icons.folder_outlined,
                        placeholder: '카테고리를 선택하세요',
                        value: _category,
                        onTap: () async {
                          final result = await Navigator.push<String>(
                            context,
                            MaterialPageRoute(
                              builder: (context) => ItemSelectCategoryScreen(
                                selected: _category,
                              ),
                            ),
                          );
                          if (result != null) {
                            setState(() => _category = result);
                          }
                        },
                      ),

                    _buildOptionCard(
                      value: 'calendar',
                      icon: Icons.calendar_today_outlined,
                      title: '캘린더에 지정',
                      desc: '일회성 · 특정 날짜에만 필요',
                    ),
                    if (_assignType == 'calendar')
                      _buildSubSelectRow(
                        icon: Icons.calendar_today,
                        placeholder: '날짜를 선택하세요',
                        value: _calendarDate,
                        onTap: () async {
                          final result = await Navigator.push<String>(
                            context,
                            MaterialPageRoute(
                              builder: (context) => ItemSelectCalendarScreen(
                                selectedDate: _calendarDate,
                              ),
                            ),
                          );
                          if (result != null) {
                            setState(() => _calendarDate = result);
                          }
                        },
                      ),

                    _buildOptionCard(
                      value: 'unassigned',
                      icon: Icons.bookmark_outline,
                      title: '미분류',
                      desc: '나중에 분류 · 미분류 보관함에 저장',
                    ),
                  ],
                ],
              ),
            ),
          ),
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _canSave() && !_isSaving ? _save : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFF4081),
                  disabledBackgroundColor: const Color(0xFFE0E0E0),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: _isSaving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : const Text(
                        '저장하기',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── 3. ItemSelectCategoryScreen ──────────────────────────────────────────────

class ItemSelectCategoryScreen extends StatelessWidget {
  final String selected;
  const ItemSelectCategoryScreen({super.key, required this.selected});

  @override
  Widget build(BuildContext context) {
    final service = FirestoreService();
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        title: const Text(
          '카테고리 선택',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Color(0xFF333333),
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF333333)),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: service.categoriesStream(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('오류가 발생했습니다.'));
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final docs = snapshot.data?.docs ?? [];
          if (docs.isEmpty) {
            return const Center(
              child: Text(
                '등록된 카테고리가 없습니다.',
                style: TextStyle(fontSize: 14, color: Color(0xFFAAAAAA)),
              ),
            );
          }

          final sortedDocs = List.of(docs)
            ..sort((a, b) {
              final aOrder =
                  (a.data() as Map<String, dynamic>)['order'] as int? ?? 999;
              final bOrder =
                  (b.data() as Map<String, dynamic>)['order'] as int? ?? 999;
              return aOrder.compareTo(bOrder);
            });

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: sortedDocs.length,
            itemBuilder: (context, index) {
              final docId = sortedDocs[index].id;
              final isSelected = docId == selected;
              return InkWell(
                onTap: () => Navigator.pop(context, docId),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isSelected
                          ? const Color(0xFFFF4081)
                          : const Color(0xFFE0E0E0),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.folder_outlined,
                        color: isSelected
                            ? const Color(0xFFFF4081)
                            : Colors.grey,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          docId,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                            color: isSelected
                                ? const Color(0xFFFF4081)
                                : const Color(0xFF333333),
                          ),
                        ),
                      ),
                      if (isSelected)
                        const Icon(
                          Icons.check_circle,
                          color: Color(0xFFFF4081),
                        ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

// ─── 4. ItemSelectCalendarScreen ──────────────────────────────────────────────

class ItemSelectCalendarScreen extends StatefulWidget {
  final String selectedDate;
  const ItemSelectCalendarScreen({super.key, required this.selectedDate});

  @override
  State<ItemSelectCalendarScreen> createState() =>
      _ItemSelectCalendarScreenState();
}

class _ItemSelectCalendarScreenState extends State<ItemSelectCalendarScreen> {
  late String _selectedDate;
  late int _viewYear;
  late int _viewMonth;

  @override
  void initState() {
    super.initState();
    _selectedDate = widget.selectedDate;
    final now = DateTime.now();
    if (_selectedDate.isNotEmpty) {
      try {
        final parts = _selectedDate.split('-').map(int.parse).toList();
        _viewYear = parts[0];
        _viewMonth = parts[1];
      } catch (_) {
        _viewYear = now.year;
        _viewMonth = now.month;
      }
    } else {
      _viewYear = now.year;
      _viewMonth = now.month;
    }
  }

  String _fmt2(int n) => n.toString().padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final firstDay = DateTime(_viewYear, _viewMonth, 1);
    final lastDay = DateTime(_viewYear, _viewMonth + 1, 0);
    final startOffset = firstDay.weekday % 7;
    const weekdays = ['일', '월', '화', '수', '목', '금', '토'];

    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        title: const Text(
          '날짜 선택',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Color(0xFF333333),
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF333333)),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE0E0E0)),
                ),
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    // Month navigation
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          onPressed: () => setState(() {
                            if (_viewMonth == 1) {
                              _viewYear--;
                              _viewMonth = 12;
                            } else {
                              _viewMonth--;
                            }
                          }),
                          icon: const Icon(Icons.chevron_left),
                        ),
                        Text(
                          '$_viewYear년 $_viewMonth월',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        IconButton(
                          onPressed: () => setState(() {
                            if (_viewMonth == 12) {
                              _viewYear++;
                              _viewMonth = 1;
                            } else {
                              _viewMonth++;
                            }
                          }),
                          icon: const Icon(Icons.chevron_right),
                        ),
                      ],
                    ),
                    // Weekday headers
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: weekdays.map((d) {
                        return SizedBox(
                          width: 36,
                          child: Center(
                            child: Text(
                              d,
                              style: TextStyle(
                                fontSize: 12,
                                color: d == '일'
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
                    // Date grid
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
                            '$_viewYear-${_fmt2(_viewMonth)}-${_fmt2(day)}';
                        final isSelected = _selectedDate == dateStr;
                        final isToday = _viewYear == now.year &&
                            _viewMonth == now.month &&
                            day == now.day;
                        return InkWell(
                          onTap: () =>
                              setState(() => _selectedDate = dateStr),
                          customBorder: const CircleBorder(),
                          child: Container(
                            margin: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isSelected
                                  ? const Color(0xFFFF4081)
                                  : null,
                              border: isToday && !isSelected
                                  ? Border.all(
                                      color: const Color(0xFFFF4081),
                                    )
                                  : null,
                            ),
                            child: Center(
                              child: Text(
                                '$day',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: isSelected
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
                    if (_selectedDate.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Center(
                        child: Text(
                          '선택된 날짜: $_selectedDate',
                          style: const TextStyle(
                            fontSize: 13,
                            color: Color(0xFF666666),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _selectedDate.isNotEmpty
                    ? () => Navigator.pop(context, _selectedDate)
                    : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFF4081),
                  disabledBackgroundColor: const Color(0xFFE0E0E0),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: const Text(
                  '선택 완료',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── 5. ItemEditCompleteScreen ────────────────────────────────────────────────

class ItemEditCompleteScreen extends StatelessWidget {
  final String itemName;
  const ItemEditCompleteScreen({super.key, required this.itemName});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        automaticallyImplyLeading: false,
        title: const Text(
          '수정 완료',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Color(0xFF333333),
          ),
        ),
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
                '수정 완료!',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '"$itemName" 정보가 수정되었습니다.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  color: Color(0xFFAAAAAA),
                ),
              ),
              const SizedBox(height: 32),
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
                    '목록으로 돌아가기',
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
