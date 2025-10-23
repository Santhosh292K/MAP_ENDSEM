import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Event Manager',
      theme: ThemeData(
        primarySwatch: Colors.indigo,
        scaffoldBackgroundColor: Colors.grey[50],
      ),
      home: const HomePage(),
    );
  }
}

class Event {
  String name;
  String venue;
  DateTime dateTime;

  Event({required this.name, required this.venue, required this.dateTime});

  String get dateString =>
      '${dateTime.day.toString().padLeft(2, '0')}-${dateTime.month.toString().padLeft(2, '0')}-${dateTime.year}';

  String get timeString =>
      '${((dateTime.hour % 12) == 0 ? 12 : (dateTime.hour % 12))}:${dateTime.minute.toString().padLeft(2, '0')} ${dateTime.hour >= 12 ? 'PM' : 'AM'}';
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}
class _HomePageState extends State<HomePage> {
  final EventService _eventService = EventService();
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      setState(() {
        _searchQuery = _searchController.text.toLowerCase();
      });
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final crossAxisCount = MediaQuery.of(context).size.width > 800
        ? 4
        : (MediaQuery.of(context).size.width > 500 ? 3 : 2);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Event Manager'),
        centerTitle: true,
        elevation: 2,
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _openAddPage,
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search by name or venue...',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
          Expanded(
            child: StreamBuilder<List<Map<String, dynamic>>>(
              stream: _eventService.getEvents(),
              builder: (context, snapshot) {
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }

                var events = snapshot.data!;
                if (_searchQuery.isNotEmpty) {
                  events = events.where((data) {
                    final name = data['name'].toString().toLowerCase();
                    final venue = data['venue'].toString().toLowerCase();
                    return name.contains(_searchQuery) ||
                        venue.contains(_searchQuery);
                  }).toList();
                }

                if (events.isEmpty) {
                  return const Center(child: Text('No events found.'));
                }

                return Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: GridView.builder(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: crossAxisCount,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      childAspectRatio: 3 / 4,
                    ),
                    itemCount: events.length,
                    itemBuilder: (context, index) {
                      final data = events[index];
                      final e = Event(
                        name: data['name'],
                        venue: data['venue'],
                        dateTime: DateTime.parse(data['dateTime']),
                      );
                      final id = data['id'];
                      return _EventCard(
                        event: e,
                        heroTag: 'event-$id',
                        onEdit: () => _openEditPage(id, e),
                        onView: () => _showViewDialog(e),
                        onDelete: () => _eventService.deleteEvent(id),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  void _showViewDialog(Event e) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(e.name),
        content: Text('Venue: ${e.venue}\nDate: ${e.dateString}\nTime: ${e.timeString}'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Close')),
        ],
      ),
    );
  }

  Future<void> _openAddPage() async {
    final result =
        await Navigator.of(context).push<Event?>(_createRoute(AddEditEventPage()));
    if (result != null) {
      try {
        await _eventService.addEvent(result);
        Get.snackbar('Added', '${result.name} added', snackPosition: SnackPosition.BOTTOM);
      } catch (e) {
        Get.snackbar('Error', e.toString(), snackPosition: SnackPosition.BOTTOM);
      }
    }
  }

  Future<void> _openEditPage(String id, Event event) async {
    final result = await Navigator.of(context)
        .push<Event?>(_createRoute(AddEditEventPage(event: event)));
    if (result != null) {
      try {
        await _eventService.updateEvent(id, result);
        Get.snackbar('Updated', '${result.name} updated', snackPosition: SnackPosition.BOTTOM);
      } catch (e) {
        Get.snackbar('Error', e.toString(), snackPosition: SnackPosition.BOTTOM);
      }
    }
  }

  Route<T> _createRoute<T>(Widget page) {
    return PageRouteBuilder<T>(
      transitionDuration: const Duration(milliseconds: 350),
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final offsetAnimation = Tween<Offset>(
          begin: const Offset(0.0, 1.0),
          end: Offset.zero,
        ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOut));
        final fade = Tween<double>(begin: 0.0, end: 1.0)
            .animate(CurvedAnimation(parent: animation, curve: Curves.easeIn));
        return SlideTransition(
          position: offsetAnimation,
          child: FadeTransition(opacity: fade, child: child),
        );
      },
    );
  }
}

class _EventCard extends StatelessWidget {
  const _EventCard({
    required this.event,
    required this.heroTag,
    required this.onEdit,
    required this.onView,
    required this.onDelete,
  });

  final Event event;
  final String heroTag;
  final VoidCallback onEdit;
  final VoidCallback onView;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Hero(
      tag: heroTag,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onView,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.06),
                  blurRadius: 8,
                  offset: const Offset(0, 4),
                )
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Center(
                    child: Icon(Icons.event, size: 48, color: Colors.indigo[300]),
                  ),
                ),
                const SizedBox(height: 8),
                Text(event.name,
                    style:
                        const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                Text(event.venue, style: const TextStyle(color: Colors.black54)),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(event.dateString, style: const TextStyle(fontSize: 12)),
                        Text(event.timeString, style: const TextStyle(fontSize: 12)),
                      ],
                    ),
                    Row(
                      children: [
                        IconButton(onPressed: onEdit, icon: const Icon(Icons.edit)),
                        IconButton(onPressed: onDelete, icon: const Icon(Icons.delete)),
                      ],
                    )
                  ],
                )
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class AddEditEventPage extends StatefulWidget {
  final Event? event; // if null -> add, otherwise edit
  const AddEditEventPage({super.key, this.event});

  @override
  State<AddEditEventPage> createState() => _AddEditEventPageState();
}

class _AddEditEventPageState extends State<AddEditEventPage> {
  late final TextEditingController _nameCtl;
  late final TextEditingController _venueCtl;
  DateTime? _selectedDateTime;

  @override
  void initState() {
    super.initState();
    _nameCtl = TextEditingController(text: widget.event?.name ?? '');
    _venueCtl = TextEditingController(text: widget.event?.venue ?? '');
    _selectedDateTime = widget.event?.dateTime;
  }

  @override
  void dispose() {
    _nameCtl.dispose();
    _venueCtl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _selectedDateTime ?? now,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (d == null) return;
    final t = _selectedDateTime != null
        ? TimeOfDay(hour: _selectedDateTime!.hour, minute: _selectedDateTime!.minute)
        : const TimeOfDay(hour: 12, minute: 0);
    setState(() {
      _selectedDateTime = DateTime(d.year, d.month, d.day, t.hour, t.minute);
    });
  }

  Future<void> _pickTime() async {
    final t = await showTimePicker(
      context: context,
      initialTime: _selectedDateTime != null
          ? TimeOfDay(hour: _selectedDateTime!.hour, minute: _selectedDateTime!.minute)
          : const TimeOfDay(hour: 12, minute: 0),
    );
    if (t == null) return;
    final d = _selectedDateTime ?? DateTime.now();
    setState(() {
      _selectedDateTime = DateTime(d.year, d.month, d.day, t.hour, t.minute);
    });
  }

  void _save() {
    final name = _nameCtl.text.trim();
    final venue = _venueCtl.text.trim();
    final dt = _selectedDateTime;
    if (name.isEmpty || venue.isEmpty || dt == null) {
      Get.snackbar('Missing', 'Please fill all fields',
          snackPosition: SnackPosition.BOTTOM);
      return;
    }

    final event = Event(name: name, venue: venue, dateTime: dt);
    Navigator.of(context).pop(event);
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.event != null;
    return Scaffold(
      appBar: AppBar(title: Text(isEdit ? 'Edit Event' : 'Add Event')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TextField(
              controller: _nameCtl,
              decoration: const InputDecoration(
                labelText: 'Event name',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _venueCtl,
              decoration: const InputDecoration(
                labelText: 'Venue',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    readOnly: true,
                    decoration: InputDecoration(
                      labelText: 'Date',
                      border: const OutlineInputBorder(),
                      hintText: _selectedDateTime != null
                          ? '${_selectedDateTime!.day}-${_selectedDateTime!.month}-${_selectedDateTime!.year}'
                          : '',
                    ),
                    onTap: _pickDate,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    readOnly: true,
                    decoration: InputDecoration(
                      labelText: 'Time',
                      border: const OutlineInputBorder(),
                      hintText: _selectedDateTime != null
                          ? '${((_selectedDateTime!.hour % 12) == 0 ? 12 : (_selectedDateTime!.hour % 12))}:${_selectedDateTime!.minute.toString().padLeft(2, '0')} ${_selectedDateTime!.hour >= 12 ? 'PM' : 'AM'}'
                          : '',
                    ),
                    onTap: _pickTime,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _save,
                icon: const Icon(Icons.save),
                label: Text(isEdit ? 'Save Changes' : 'Add Event'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
