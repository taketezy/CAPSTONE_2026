import 'package:cloud_firestore/cloud_firestore.dart';

class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  static const String tagsCollection = 'Tags';
  static const String calendarCollection = 'calendar';
  static const String categoriesCollection = 'categories';
  static const String systemControlCollection = 'system_control';
  static const String allCollection = 'All';
  static const String memosCollection = 'memos';

  // ─── Tags ─────────────────────────────────────────────────
  Future<List<Map<String, dynamic>>> getTags() async {
    final snapshot = await _db.collection(tagsCollection).get();
    return snapshot.docs.map((doc) {
      final data = doc.data();
      Map<String, dynamic> result = {'doc_id': doc.id};
      data.forEach((key, value) {
        result[key] = value is Timestamp ? value.toDate() : value;
      });
      return result;
    }).toList();
  }

  // ─── Calendar ─────────────────────────────────────────────
  Future<List<Map<String, dynamic>>> getCalendar() async {
    final snapshot = await _db.collection(calendarCollection).get();
    return snapshot.docs.map((doc) {
      final data = doc.data();
      Map<String, dynamic> belongings = {};
      if (data.containsKey('belongings') && data['belongings'] != null) {
        (data['belongings'] as Map<String, dynamic>).forEach((key, value) {
          belongings[key] = value is Timestamp ? value.toDate() : value;
        });
      }
      return {'doc_id': doc.id, 'belongings': belongings};
    }).toList();
  }

  Stream<QuerySnapshot> calendarItemsStream() {
    return _db.collection(calendarCollection).snapshots();
  }

  // 캘린더 일정 추가 (repeat 포함)
  Future<void> addCalendarEvent({
    required String eventName,
    required List<String> tags,
    required String calendarDate,
    required String startTime,
    required String endTime,
    Map<String, dynamic>? repeat,
  }) async {
    await _db.collection(calendarCollection).doc(eventName).set({
      'tags': tags,
      'calendarDate': calendarDate,
      'startTime': startTime,
      'endTime': endTime,
      'assignType': 'calendar',
      'isEssential': false,
      'repeat': repeat ?? {'type': 'none'},
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  // 캘린더 일정 수정 (repeat 포함)
  Future<void> updateCalendarEvent({
    required String eventName,
    required List<String> tags,
    required String calendarDate,
    required String startTime,
    required String endTime,
    Map<String, dynamic>? repeat,
  }) async {
    await _db.collection(calendarCollection).doc(eventName).update({
      'tags': tags,
      'calendarDate': calendarDate,
      'startTime': startTime,
      'endTime': endTime,
      'repeat': repeat ?? {'type': 'none'},
    });
  }

  // 캘린더 일정 삭제
  Future<void> deleteCalendarEvent(String eventName) async {
    await _db.collection(calendarCollection).doc(eventName).delete();
  }

  // ─── Categories ───────────────────────────────────────────
  Stream<QuerySnapshot> categoriesStream() {
    return _db.collection(categoriesCollection).snapshots();
  }

  // 카테고리 추가 (repeat 포함)
  Future<void> addCategory({
    required String categoryId,
    required List<int> days,
    required String startTime,
    required String endTime,
    required List<String> tags,
    Map<String, dynamic>? repeat,
  }) async {
    await _db.collection(categoriesCollection).doc(categoryId).set({
      'days': days,
      'startTime': startTime,
      'endTime': endTime,
      'tags': tags,
      'repeat': repeat ?? {'type': 'none'},
    });
  }

  // 카테고리 수정 (repeat 포함)
  Future<void> updateCategory({
    required String categoryId,
    required List<int> days,
    required String startTime,
    required String endTime,
    required List<String> tags,
    Map<String, dynamic>? repeat,
  }) async {
    await _db.collection(categoriesCollection).doc(categoryId).update({
      'days': days,
      'startTime': startTime,
      'endTime': endTime,
      'tags': tags,
      'repeat': repeat ?? {'type': 'none'},
    });
  }

  // 카테고리 이름 변경
  Future<void> renameCategory({
    required String oldCategoryId,
    required String newCategoryId,
    required List<int> days,
    required String startTime,
    required String endTime,
    required List<String> tags,
    Map<String, dynamic>? repeat,
  }) async {
    await _db.collection(categoriesCollection).doc(newCategoryId).set({
      'days': days,
      'startTime': startTime,
      'endTime': endTime,
      'tags': tags,
      'repeat': repeat ?? {'type': 'none'},
    });
    await _db.collection(categoriesCollection).doc(oldCategoryId).delete();
  }

  // 카테고리 삭제
  Future<void> deleteCategory(String categoryId) async {
    await _db.collection(categoriesCollection).doc(categoryId).delete();
  }

  // 카테고리 순서 업데이트
  Future<void> updateCategoryOrder(String categoryId, int order) async {
    await _db.collection(categoriesCollection).doc(categoryId).update({
      'order': order,
    });
  }

  // 카테고리 태그 배열에 물품 추가
  Future<void> addTagToCategory({
    required String categoryId,
    required String itemName,
  }) async {
    await _db.collection(categoriesCollection).doc(categoryId).update({
      'tags': FieldValue.arrayUnion([itemName]),
    });
  }

  // categories 전체 조회 (캘린더/물품 등록용)
  Future<List<Map<String, dynamic>>> getCategoriesList() async {
    final snapshot = await _db.collection(categoriesCollection).get();
    return snapshot.docs.map((doc) {
      final data = doc.data();
      return {
        'doc_id': doc.id,
        'days': List<int>.from(data['days'] ?? []),
        'startTime': data['startTime'] ?? '',
        'endTime': data['endTime'] ?? '',
        'tags': List<String>.from(data['tags'] ?? []),
        'repeat': data['repeat'] as Map<String, dynamic>? ?? {'type': 'none'},
      };
    }).toList();
  }

  // ─── All 컬렉션 ───────────────────────────────────────────
  Future<List<String>> getAllTagIds() async {
    final snapshot = await _db.collection(allCollection).get();
    return snapshot.docs.map((doc) => doc.id).toList();
  }

  Stream<QuerySnapshot> allItemsStream() {
    return _db.collection(allCollection).snapshots();
  }

  Future<void> deleteItem(String itemName) async {
    await _db.collection(allCollection).doc(itemName).delete();
  }

  Future<void> updateItem({
    required String itemName,
    required bool isEssential,
    required String assignType,
    String category = '',
    String calendarDate = '',
  }) async {
    await _db.collection(allCollection).doc(itemName).update({
      'isEssential': isEssential,
      'assignType': assignType,
      'category': category,
      'calendarDate': calendarDate,
    });
  }

  Future<void> setItemAsEssential(String itemName) async {
    final batch = _db.batch();
    batch.update(_db.collection(allCollection).doc(itemName), {
      'isEssential': true,
      'assignType': 'category',
      'category': 'essential',
      'calendarDate': '',
    });
    batch.update(_db.collection(categoriesCollection).doc('essential'), {
      'tags': FieldValue.arrayUnion([itemName]),
    });
    await batch.commit();
  }

  Future<void> unsetItemAsEssential({
    required String itemName,
    required String assignType,
    required String category,
    required String calendarDate,
  }) async {
    final batch = _db.batch();
    batch.update(_db.collection(allCollection).doc(itemName), {
      'isEssential': false,
      'assignType': assignType,
      'category': category,
      'calendarDate': calendarDate,
    });
    batch.update(_db.collection(categoriesCollection).doc('essential'), {
      'tags': FieldValue.arrayRemove([itemName]),
    });
    await batch.commit();
  }

  Future<void> syncEssentialTags(List<String> newTags) async {
    final batch = _db.batch();

    // categories/essential.tags 갱신
    batch.update(_db.collection(categoriesCollection).doc('essential'), {
      'tags': newTags,
    });

    // newTags에 포함된 물품 → isEssential: true
    for (final itemName in newTags) {
      batch.update(_db.collection(allCollection).doc(itemName), {
        'isEssential': true,
        'assignType': 'category',
        'category': 'essential',
      });
    }

    // 기존 essential 물품 중 newTags에서 제거된 물품 → isEssential: false
    final snapshot = await _db
        .collection(allCollection)
        .where('isEssential', isEqualTo: true)
        .get();
    for (final doc in snapshot.docs) {
      if (!newTags.contains(doc.id)) {
        batch.update(doc.reference, {
          'isEssential': false,
          'assignType': 'unassigned',
          'category': '',
        });
      }
    }

    await batch.commit();
  }

  // 물품 추가
  Future<void> addItem({
    required String itemName,
    required String tagId,
    required bool isEssential,
    required String assignType,
    String category = '',
    String calendarDate = '',
    List<int> selectedDays = const [],
    String startTime = '',
    String endTime = '',
  }) async {
    await _db.collection(allCollection).doc(itemName).set({
      'tag_id': tagId,
      'isEssential': isEssential,
      'assignType': assignType,
      'category': category,
      'calendarDate': calendarDate,
      'selectedDays': selectedDays,
      'startTime': startTime,
      'endTime': endTime,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  // ─── system_control ───────────────────────────────────────
  Future<List<Map<String, dynamic>>> getSystemControl() async {
    final snapshot = await _db.collection(systemControlCollection).get();
    return snapshot.docs.map((doc) {
      final data = doc.data();
      Map<String, dynamic> result = {'doc_id': doc.id};
      data.forEach((key, value) {
        result[key] = value is Timestamp ? value.toDate() : value;
      });
      return result;
    }).toList();
  }

  Future<void> setRpiMode(String mode) async {
    await _db.collection(systemControlCollection).doc('rpi_01').update({
      'mode': mode,
    });
  }

  Future<String> getCurrentTagNew() async {
    final doc =
        await _db.collection(systemControlCollection).doc('Tag_ID').get();
    return doc.data()?['new'] ?? '';
  }

  Stream<DocumentSnapshot> tagNewStream() {
    return _db.collection(systemControlCollection).doc('Tag_ID').snapshots();
  }

  // ─── Memos ────────────────────────────────────────────────
  Stream<QuerySnapshot> memosStream() {
    return _db
        .collection(memosCollection)
        .orderBy('updatedAt', descending: true)
        .snapshots();
  }

  Future<void> addMemo({
    required String title,
    required String content,
  }) async {
    final now = Timestamp.now();
    await _db.collection(memosCollection).add({
      'title': title,
      'content': content,
      'createdAt': now,
      'updatedAt': now,
    });
  }

  Future<void> updateMemo({
    required String docId,
    required String title,
    required String content,
  }) async {
    await _db.collection(memosCollection).doc(docId).update({
      'title': title,
      'content': content,
      'updatedAt': Timestamp.now(),
    });
  }

  Future<void> deleteMemo(String docId) async {
    await _db.collection(memosCollection).doc(docId).delete();
  }

  // calendar 일정 추가 (캘린더 등록)
  Future<void> addCalendarItem({
    required String itemName,
    required String tagId,
    required bool isEssential,
    required String calendarDate,
    required List<int> selectedDays,
    required String startTime,
    required String endTime,
  }) async {
    await _db.collection(calendarCollection).doc(itemName).set({
      'tag_id': tagId,
      'isEssential': isEssential,
      'assignType': 'calendar',
      'category': '',
      'calendarDate': calendarDate,
      'selectedDays': selectedDays,
      'startTime': startTime,
      'endTime': endTime,
      'repeat': {'type': 'none'},
      'createdAt': FieldValue.serverTimestamp(),
    });
  }
}
