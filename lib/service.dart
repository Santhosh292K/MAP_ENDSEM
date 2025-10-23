import 'package:cloud_firestore/cloud_firestore.dart';
import './main.dart';

class EventService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final String _collection = 'events';

  /// Add new event
  Future<void> addEvent(Event event) async {
    await _db.collection(_collection).add({
      'name': event.name,
      'venue': event.venue,
      'dateTime': event.dateTime.toIso8601String(),
    });
  }

  /// Update existing event
  Future<void> updateEvent(String id, Event event) async {
    await _db.collection(_collection).doc(id).update({
      'name': event.name,
      'venue': event.venue,
      'dateTime': event.dateTime.toIso8601String(),
    });
  }

  /// Delete an event
  Future<void> deleteEvent(String id) async {
    await _db.collection(_collection).doc(id).delete();
  }

  /// Fetch all events (real-time)
  Stream<List<Map<String, dynamic>>> getEvents() {
    return _db.collection(_collection).orderBy('dateTime').snapshots().map((snapshot) {
      return snapshot.docs.map((doc) {
        final data = doc.data();
        data['id'] = doc.id;
        return data;
      }).toList();
    });
  }
}
