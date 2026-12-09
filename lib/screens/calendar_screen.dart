import 'dart:convert';
import 'package:device_calendar/device_calendar.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:table_calendar/table_calendar.dart';
import '../theme/app_theme.dart';

class _CalendarItem {
  final String id;
  final String title;
  final DateTime date;
  final String? startTime;
  final String? endTime;
  final bool allDay;
  final String? location;
  final String? notes;
  final int colorValue;
  final bool isDeviceEvent;

  const _CalendarItem({
    required this.id,
    required this.title,
    required this.date,
    this.startTime,
    this.endTime,
    this.allDay = false,
    this.location,
    this.notes,
    required this.colorValue,
    this.isDeviceEvent = false,
  });

  factory _CalendarItem.fromJson(Map<String, dynamic> json) {
    return _CalendarItem(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? 'Ohne Titel').toString(),
      date: DateTime.tryParse(json['date']?.toString() ?? '') ?? DateTime.now(),
      startTime: json['startTime']?.toString(),
      endTime: json['endTime']?.toString(),
      allDay: json['allDay'] == true,
      location: json['location']?.toString(),
      notes: json['notes']?.toString(),
      colorValue: (json['colorValue'] is int)
          ? json['colorValue'] as int
          : AppColors.primary.toARGB32(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'date': DateTime(date.year, date.month, date.day).toIso8601String(),
    'startTime': startTime,
    'endTime': endTime,
    'allDay': allDay,
    'location': location,
    'notes': notes,
    'colorValue': colorValue,
  };
}

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  static const String _localEventsKey = 'aether_local_calendar_events';

  static const List<String> _monthNames = [
    'Januar',
    'Februar',
    'März',
    'April',
    'Mai',
    'Juni',
    'Juli',
    'August',
    'September',
    'Oktober',
    'November',
    'Dezember',
  ];

  static const List<String> _weekdayNames = [
    'Montag',
    'Dienstag',
    'Mittwoch',
    'Donnerstag',
    'Freitag',
    'Samstag',
    'Sonntag',
  ];

  static const List<Color> _eventColors = [
    AppColors.primary,
    AppColors.accent,
    AppColors.success,
    AppColors.warning,
    AppColors.danger,
  ];

  CalendarFormat _calendarFormat = CalendarFormat.month;
  DateTime _focusedDay = DateTime.now();
  DateTime _selectedDay = DateTime.now();

  bool _syncCalendar = false;
  final DeviceCalendarPlugin _deviceCalendarPlugin = DeviceCalendarPlugin();
  List<Calendar> _calendars = [];
  List<_CalendarItem> _localEvents = [];
  Map<DateTime, List<_CalendarItem>> _deviceEvents = {};

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  DateTime _dayKey(DateTime d) => DateTime(d.year, d.month, d.day);

  Future<void> _loadAll() async {
    await Future.wait([_loadLocalEvents(), _loadDeviceSettingsAndEvents()]);
  }

  Future<void> _loadLocalEvents() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_localEventsKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw) as List<dynamic>;
        final loaded = decoded
            .whereType<Map<String, dynamic>>()
            .map(_CalendarItem.fromJson)
            .toList();
        if (mounted) {
          setState(() => _localEvents = loaded);
        }
      }
    } catch (_) {}
  }

  Future<void> _saveLocalEvents() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _localEventsKey,
        jsonEncode(_localEvents.map((e) => e.toJson()).toList()),
      );
    } catch (_) {}
  }

  Future<void> _loadDeviceSettingsAndEvents() async {
    final prefs = await SharedPreferences.getInstance();
    final sync = prefs.getBool('sync_calendar') ?? false;
    if (!mounted) return;
    setState(() => _syncCalendar = sync);

    if (_syncCalendar) {
      try {
        final permissionsGranted = await _deviceCalendarPlugin.hasPermissions();
        if (permissionsGranted.isSuccess && (permissionsGranted.data ?? false)) {
          final calendarsResult = await _deviceCalendarPlugin
              .retrieveCalendars();
          if (calendarsResult.isSuccess && calendarsResult.data != null) {
            _calendars = calendarsResult.data!.toList();
            await _loadDeviceEventsForMonth(_focusedDay);
          }
        }
      } catch (_) {}
    }
  }

  Future<void> _loadDeviceEventsForMonth(DateTime month) async {
    if (!_syncCalendar || _calendars.isEmpty) return;

    final startDate = DateTime(month.year, month.month - 1, 1);
    final endDate = DateTime(month.year, month.month + 2, 0);
    final Map<DateTime, List<_CalendarItem>> newEvents = {};

    for (final calendar in _calendars) {
      if (calendar.id == null) continue;
      final eventsResult = await _deviceCalendarPlugin.retrieveEvents(
        calendar.id,
        RetrieveEventsParams(startDate: startDate, endDate: endDate),
      );
      if (eventsResult.isSuccess && eventsResult.data != null) {
        for (final event in eventsResult.data!) {
          if (event.start != null) {
            final startDt = event.start!;
            final endDt = event.end;
            final key = _dayKey(startDt);
            final startStr =
                '${startDt.hour.toString().padLeft(2, '0')}:${startDt.minute.toString().padLeft(2, '0')}';
            final endStr = endDt != null
                ? '${endDt.hour.toString().padLeft(2, '0')}:${endDt.minute.toString().padLeft(2, '0')}'
                : null;
            newEvents
                .putIfAbsent(key, () => [])
                .add(
                  _CalendarItem(
                    id: event.eventId ?? '${startDt.millisecondsSinceEpoch}',
                    title: event.title ?? 'Ohne Titel',
                    date: key,
                    startTime: startStr,
                    endTime: endStr,
                    allDay: event.allDay == true,
                    location: event.location,
                    notes: event.description,
                    colorValue: AppColors.accent.toARGB32(),
                    isDeviceEvent: true,
                  ),
                );
          }
        }
      }
    }

    if (!mounted) return;
    setState(() => _deviceEvents = newEvents);
  }

  List<_CalendarItem> _getEventsForDay(DateTime day) {
    final key = _dayKey(day);
    final locals = _localEvents.where((e) => _dayKey(e.date) == key).toList();
    final devices = _deviceEvents[key] ?? const [];
    final combined = [...locals, ...devices];
    combined.sort((a, b) {
      if (a.allDay != b.allDay) return a.allDay ? -1 : 1;
      return (a.startTime ?? '').compareTo(b.startTime ?? '');
    });
    return combined;
  }

  int _countEventsInMonth(DateTime month) {
    int count = _localEvents
        .where((e) => e.date.year == month.year && e.date.month == month.month)
        .length;
    for (final entry in _deviceEvents.entries) {
      if (entry.key.year == month.year && entry.key.month == month.month) {
        count += entry.value.length;
      }
    }
    return count;
  }

  Future<void> _openCreateEventDialog() async {
    final titleController = TextEditingController();
    final locationController = TextEditingController();
    final notesController = TextEditingController();
    bool allDay = false;
    TimeOfDay startTime = const TimeOfDay(hour: 9, minute: 0);
    TimeOfDay endTime = const TimeOfDay(hour: 10, minute: 0);
    Color selectedColor = _eventColors.first;

    String fmtTime(TimeOfDay t) =>
        '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

    final created = await showDialog<_CalendarItem>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text(
                'Neuer Termin',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              content: SizedBox(
                width: 400,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${_weekdayNames[_selectedDay.weekday - 1]}, ${_selectedDay.day}. ${_monthNames[_selectedDay.month - 1]} ${_selectedDay.year}',
                        style: const TextStyle(
                          color: AppColors.primaryLight,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: titleController,
                        autofocus: true,
                        decoration: const InputDecoration(
                          labelText: 'Titel',
                          prefixIcon: Icon(Icons.title_rounded),
                        ),
                      ),
                      const SizedBox(height: 12),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Ganztägig'),
                        value: allDay,
                        activeThumbColor: AppColors.primary,
                        onChanged: (v) => setDialogState(() => allDay = v),
                      ),
                      if (!allDay) ...[
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                icon: const Icon(
                                  Icons.schedule_rounded,
                                  size: 18,
                                ),
                                label: Text('Von ${fmtTime(startTime)}'),
                                onPressed: () async {
                                  final picked = await showTimePicker(
                                    context: context,
                                    initialTime: startTime,
                                  );
                                  if (picked != null) {
                                    setDialogState(() => startTime = picked);
                                  }
                                },
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                icon: const Icon(
                                  Icons.schedule_rounded,
                                  size: 18,
                                ),
                                label: Text('Bis ${fmtTime(endTime)}'),
                                onPressed: () async {
                                  final picked = await showTimePicker(
                                    context: context,
                                    initialTime: endTime,
                                  );
                                  if (picked != null) {
                                    setDialogState(() => endTime = picked);
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                      ],
                      TextField(
                        controller: locationController,
                        decoration: const InputDecoration(
                          labelText: 'Ort (optional)',
                          prefixIcon: Icon(Icons.location_on_outlined),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: notesController,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Notizen (optional)',
                          prefixIcon: Icon(Icons.notes_rounded),
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'Farbe',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: _eventColors.map((color) {
                          final active =
                              color.toARGB32() == selectedColor.toARGB32();
                          return Padding(
                            padding: const EdgeInsets.only(right: 10),
                            child: GestureDetector(
                              onTap: () =>
                                  setDialogState(() => selectedColor = color),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 150),
                                width: 30,
                                height: 30,
                                decoration: BoxDecoration(
                                  color: color,
                                  shape: BoxShape.circle,
                                  border: active
                                      ? Border.all(
                                          color: Theme.of(
                                            context,
                                          ).colorScheme.onSurface,
                                          width: 2.5,
                                        )
                                      : null,
                                ),
                                child: active
                                    ? const Icon(
                                        Icons.check_rounded,
                                        size: 16,
                                        color: Colors.white,
                                      )
                                    : null,
                              ),
                            ),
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
                  child: const Text('Abbrechen'),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () {
                    final title = titleController.text.trim();
                    if (title.isEmpty) return;
                    Navigator.pop(
                      context,
                      _CalendarItem(
                        id: DateTime.now().microsecondsSinceEpoch.toString(),
                        title: title,
                        date: _dayKey(_selectedDay),
                        allDay: allDay,
                        startTime: allDay ? null : fmtTime(startTime),
                        endTime: allDay ? null : fmtTime(endTime),
                        location: locationController.text.trim().isEmpty
                            ? null
                            : locationController.text.trim(),
                        notes: notesController.text.trim().isEmpty
                            ? null
                            : notesController.text.trim(),
                        colorValue: selectedColor.toARGB32(),
                      ),
                    );
                  },
                  child: const Text('Speichern'),
                ),
              ],
            );
          },
        );
      },
    );

    titleController.dispose();
    locationController.dispose();
    notesController.dispose();

    if (created != null && mounted) {
      setState(() {
        _localEvents.add(created);
      });
      await _saveLocalEvents();
    }
  }

  Future<void> _deleteLocalEvent(_CalendarItem item) async {
    setState(() {
      _localEvents.removeWhere((e) => e.id == item.id);
    });
    await _saveLocalEvents();
  }

  void _jumpToToday() {
    final now = DateTime.now();
    setState(() {
      _focusedDay = now;
      _selectedDay = now;
    });
    _loadDeviceEventsForMonth(now);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 900;

        return Scaffold(
          appBar: AppBar(
            title: const Text(
              'Kalender',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            actions: [
              TextButton.icon(
                onPressed: _jumpToToday,
                icon: const Icon(Icons.today_rounded, size: 18),
                label: const Text('Heute'),
              ),
              IconButton(
                icon: const Icon(Icons.refresh_rounded),
                tooltip: 'Aktualisieren',
                onPressed: _loadAll,
              ),
              const SizedBox(width: 8),
            ],
          ),
          floatingActionButton: isWide
              ? null
              : DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: AppColors.brandGradient,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primary.withValues(alpha: 0.35),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: FloatingActionButton.extended(
                    onPressed: _openCreateEventDialog,
                    backgroundColor: Colors.transparent,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    icon: const Icon(Icons.add_rounded),
                    label: const Text(
                      'Termin',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
          body: isWide
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 440,
                        child: SingleChildScrollView(
                          child: Column(
                            children: [
                              _buildCalendarCard(),
                              const SizedBox(height: 14),
                              _buildSummaryCard(),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 18),
                      Expanded(child: _buildAgendaPane(showAddButton: true)),
                    ],
                  ),
                )
              : Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
                      child: _buildCalendarCard(),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: _buildAgendaPane(showAddButton: false),
                      ),
                    ),
                  ],
                ),
        );
      },
    );
  }

  Widget _buildCalendarCard() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final surface = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return Container(
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          // Gradient month header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: const BoxDecoration(gradient: AppColors.brandGradient),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${_monthNames[_focusedDay.month - 1]} ${_focusedDay.year}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${_countEventsInMonth(_focusedDay)} Termine in diesem Monat',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.85),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(
                    Icons.chevron_left_rounded,
                    color: Colors.white,
                  ),
                  onPressed: () {
                    final prev = DateTime(
                      _focusedDay.year,
                      _focusedDay.month - 1,
                      1,
                    );
                    setState(() => _focusedDay = prev);
                    _loadDeviceEventsForMonth(prev);
                  },
                ),
                IconButton(
                  icon: const Icon(
                    Icons.chevron_right_rounded,
                    color: Colors.white,
                  ),
                  onPressed: () {
                    final next = DateTime(
                      _focusedDay.year,
                      _focusedDay.month + 1,
                      1,
                    );
                    setState(() => _focusedDay = next);
                    _loadDeviceEventsForMonth(next);
                  },
                ),
              ],
            ),
          ),

          // Format switcher pills
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _formatPill('Monat', CalendarFormat.month),
                const SizedBox(width: 6),
                _formatPill('2 Wochen', CalendarFormat.twoWeeks),
                const SizedBox(width: 6),
                _formatPill('Woche', CalendarFormat.week),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
            child: TableCalendar<_CalendarItem>(
              firstDay: DateTime.utc(2020, 1, 1),
              lastDay: DateTime.utc(2030, 12, 31),
              focusedDay: _focusedDay,
              calendarFormat: _calendarFormat,
              startingDayOfWeek: StartingDayOfWeek.monday,
              headerVisible: false,
              eventLoader: _getEventsForDay,
              selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
              onDaySelected: (selectedDay, focusedDay) {
                setState(() {
                  _selectedDay = selectedDay;
                  _focusedDay = focusedDay;
                });
              },
              onPageChanged: (focusedDay) {
                setState(() => _focusedDay = focusedDay);
                _loadDeviceEventsForMonth(focusedDay);
              },
              daysOfWeekStyle: DaysOfWeekStyle(
                weekdayStyle: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                ),
                weekendStyle: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primaryLight.withValues(alpha: 0.8),
                ),
              ),
              calendarStyle: CalendarStyle(
                defaultTextStyle: TextStyle(
                  color: onSurface,
                  fontWeight: FontWeight.w500,
                ),
                weekendTextStyle: TextStyle(
                  color: isDark ? Colors.grey.shade300 : Colors.grey.shade700,
                ),
                outsideTextStyle: TextStyle(
                  color: isDark ? Colors.grey.shade700 : Colors.grey.shade400,
                ),
                todayDecoration: BoxDecoration(
                  color: AppColors.accent.withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.accent, width: 1.5),
                ),
                todayTextStyle: const TextStyle(
                  color: AppColors.accent,
                  fontWeight: FontWeight.w700,
                ),
                selectedDecoration: BoxDecoration(
                  gradient: AppColors.brandGradient,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.35),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                selectedTextStyle: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
                markersMaxCount: 3,
                markerSize: 5.5,
                markerMargin: const EdgeInsets.symmetric(horizontal: 1),
              ),
              calendarBuilders: CalendarBuilders(
                singleMarkerBuilder: (context, day, event) {
                  return Container(
                    width: 6,
                    height: 6,
                    margin: const EdgeInsets.symmetric(horizontal: 1),
                    decoration: BoxDecoration(
                      color: Color(event.colorValue),
                      shape: BoxShape.circle,
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _formatPill(String label, CalendarFormat format) {
    final active = _calendarFormat == format;
    return GestureDetector(
      onTap: () => setState(() => _calendarFormat = format),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: active
              ? AppColors.primary.withValues(alpha: 0.16)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            color: active ? AppColors.primaryLight : Colors.grey,
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryCard() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final todayCount = _getEventsForDay(DateTime.now()).length;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: AppColors.success.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.event_available_rounded,
              color: AppColors.success,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  todayCount == 0
                      ? 'Heute keine Termine'
                      : '$todayCount ${todayCount == 1 ? 'Termin' : 'Termine'} heute',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _syncCalendar
                      ? 'Geräte-Kalender synchronisiert'
                      : 'Lokale Termine aktiv',
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAgendaPane({required bool showAddButton}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final selectedEvents = _getEventsForDay(_selectedDay);
    final weekday = _weekdayNames[_selectedDay.weekday - 1];
    final monthName = _monthNames[_selectedDay.month - 1];

    return Container(
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: border),
      ),
      child: Column(
        children: [
          // Agenda header
          Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    gradient: AppColors.brandGradient,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '${_selectedDay.day}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        weekday,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                        ),
                      ),
                      Text(
                        '$monthName ${_selectedDay.year}',
                        style: TextStyle(
                          fontSize: 13,
                          color: isDark
                              ? Colors.grey.shade400
                              : Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),
                if (showAddButton)
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: AppColors.brandGradient,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: ElevatedButton.icon(
                      onPressed: _openCreateEventDialog,
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text(
                        'Neuer Termin',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Divider(height: 1, color: border),
          Expanded(
            child: selectedEvents.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.1),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.wb_sunny_outlined,
                              size: 30,
                              color: AppColors.primaryLight,
                            ),
                          ),
                          const SizedBox(height: 14),
                          const Text(
                            'Freier Tag',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Keine Termine für den ${_selectedDay.day}. $monthName geplant.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.grey,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 16),
                          OutlinedButton.icon(
                            onPressed: _openCreateEventDialog,
                            icon: const Icon(Icons.add_rounded, size: 18),
                            label: const Text('Termin hinzufügen'),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: selectedEvents.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final item = selectedEvents[index];
                      final color = Color(item.colorValue);
                      final timeLabel = item.allDay
                          ? 'Ganztägig'
                          : (item.endTime != null
                                ? '${item.startTime} – ${item.endTime}'
                                : '${item.startTime ?? ''} Uhr');

                      return Container(
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppColors.darkSurfaceElevated
                              : AppColors.lightCanvas,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: border),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: IntrinsicHeight(
                          child: Row(
                            children: [
                              Container(width: 5, color: color),
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 12,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 3,
                                            ),
                                            decoration: BoxDecoration(
                                              color: color.withValues(
                                                alpha: 0.14,
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              timeLabel,
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w700,
                                                color: color,
                                              ),
                                            ),
                                          ),
                                          const Spacer(),
                                          if (!item.isDeviceEvent)
                                            IconButton(
                                              icon: const Icon(
                                                Icons.delete_outline_rounded,
                                                size: 18,
                                                color: Colors.grey,
                                              ),
                                              visualDensity:
                                                  VisualDensity.compact,
                                              tooltip: 'Termin löschen',
                                              onPressed: () =>
                                                  _deleteLocalEvent(item),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        item.title,
                                        style: const TextStyle(
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      if (item.location != null) ...[
                                        const SizedBox(height: 4),
                                        Row(
                                          children: [
                                            const Icon(
                                              Icons.location_on_outlined,
                                              size: 14,
                                              color: Colors.grey,
                                            ),
                                            const SizedBox(width: 4),
                                            Expanded(
                                              child: Text(
                                                item.location!,
                                                style: const TextStyle(
                                                  fontSize: 12.5,
                                                  color: Colors.grey,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                      if (item.notes != null) ...[
                                        const SizedBox(height: 4),
                                        Text(
                                          item.notes!,
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            color: isDark
                                                ? Colors.grey.shade400
                                                : Colors.grey.shade700,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
