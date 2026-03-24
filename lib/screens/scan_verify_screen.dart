import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:rent_room/models/room.dart';
import 'package:rent_room/models/scan_result.dart';
import 'package:rent_room/providers/auth_provider.dart';
import 'package:rent_room/providers/rooms_provider.dart';

class _RowData {
  String? selectedRoomId;
  final TextEditingController electricCtrl;
  final TextEditingController waterCtrl;
  final double confidence;
  double? prevElectric;
  double? prevWater;

  _RowData({
    required this.selectedRoomId,
    required String electricValue,
    required String waterValue,
    required this.confidence,
  })  : electricCtrl = TextEditingController(text: electricValue),
        waterCtrl = TextEditingController(text: waterValue);

  void dispose() {
    electricCtrl.dispose();
    waterCtrl.dispose();
  }
}

class ScanVerifyScreen extends ConsumerStatefulWidget {
  final ScanExtractResult result;

  const ScanVerifyScreen({super.key, required this.result});

  @override
  ConsumerState<ScanVerifyScreen> createState() => _ScanVerifyScreenState();
}

class _ScanVerifyScreenState extends ConsumerState<ScanVerifyScreen> {
  final List<_RowData> _rows = [];
  bool _isSaving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      List<Room> rooms = ref.read(roomsProvider).rooms;
      if (rooms.isEmpty) {
        await ref.read(roomsProvider.notifier).loadRooms();
        rooms = ref.read(roomsProvider).rooms;
      }
      if (mounted) {
        _initRows(rooms);
      }
    });
  }

  void _initRows(List<Room> rooms) {
    if (_rows.isNotEmpty) return;
    final newRows = <_RowData>[];
    for (final reading in widget.result.readings) {
      String? roomId;
      for (final room in rooms) {
        if (room.roomNumber.toLowerCase() == reading.roomNumber.toLowerCase()) {
          roomId = room.id;
          break;
        }
      }
      newRows.add(_RowData(
        selectedRoomId: roomId,
        electricValue: reading.electricReading != null
            ? reading.electricReading!.toStringAsFixed(1)
            : '',
        waterValue: reading.waterReading != null
            ? reading.waterReading!.toStringAsFixed(1)
            : '',
        confidence: reading.confidence,
      ));
    }
    setState(() {
      _rows.addAll(newRows);
    });
    _fetchAllPreviousReadings();
  }

  Future<void> _fetchAllPreviousReadings() async {
    for (int i = 0; i < _rows.length; i++) {
      await _fetchPreviousForRow(i);
    }
  }

  Future<void> _fetchPreviousForRow(int index) async {
    if (index >= _rows.length) return;
    final roomId = _rows[index].selectedRoomId;
    if (roomId == null) return;
    final api = ref.read(apiServiceProvider);
    try {
      final resp = await api.get<dynamic>(
        '/api/meter-readings/latest',
        queryParameters: {'room_id': roomId},
      );
      final data = resp.data as Map<String, dynamic>;
      if (mounted && index < _rows.length) {
        setState(() {
          _rows[index].prevElectric =
              (data['electric_reading'] as num?)?.toDouble();
          _rows[index].prevWater =
              (data['water_reading'] as num?)?.toDouble();
        });
      }
    } catch (_) {
      // Endpoint not yet available or no previous reading — show N/A
    }
  }

  Future<void> _saveReadings() async {
    final l = AppLocalizations.of(context)!;
    for (int i = 0; i < _rows.length; i++) {
      final row = _rows[i];
      if (row.selectedRoomId == null) {
        setState(() => _error = l.scanVerify_selectRoom(i + 1));
        return;
      }
      if (row.electricCtrl.text.isEmpty || row.waterCtrl.text.isEmpty) {
        setState(() =>
            _error = l.scanVerify_fillAll);
        return;
      }
    }

    setState(() {
      _isSaving = true;
      _error = null;
    });

    try {
      final api = ref.read(apiServiceProvider);
      final now = DateTime.now();
      final dateStr =
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      final payload = _rows
          .map((row) => {
                'room_id': row.selectedRoomId,
                'reading_date': dateStr,
                'electric_reading':
                    double.tryParse(row.electricCtrl.text) ?? 0.0,
                'water_reading': double.tryParse(row.waterCtrl.text) ?? 0.0,
                'scan_image_url': widget.result.scanImageUrl,
              })
          .toList();

      await api.post<dynamic>('/api/meter-readings', data: payload);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l.scanVerify_saved)),
        );
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    } on DioException catch (e) {
      final data = e.response?.data;
      final msg = data is Map && data.containsKey('detail')
          ? data['detail'].toString()
          : l.scanVerify_saveFailed;
      if (mounted) {
        setState(() {
          _isSaving = false;
          _error = msg;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _error = l.scan_unexpectedError;
        });
      }
    }
  }

  void _removeRow(int index) {
    setState(() {
      _rows[index].dispose();
      _rows.removeAt(index);
    });
  }

  @override
  void dispose() {
    for (final row in _rows) {
      row.dispose();
    }
    super.dispose();
  }

  Color _confidenceColor(double c) {
    if (c >= 0.7) return Colors.green;
    if (c >= 0.4) return Colors.amber;
    return Colors.red;
  }

  String _confidenceLabel(BuildContext context, double c) {
    final l = AppLocalizations.of(context)!;
    if (c >= 0.7) return l.scanVerify_confidenceHigh;
    if (c >= 0.4) return l.scanVerify_confidenceMed;
    return l.scanVerify_confidenceLow;
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final roomsState = ref.watch(roomsProvider);
    final rooms = roomsState.rooms;

    return Scaffold(
      appBar: AppBar(
        title: Text(l.scanVerify_title),
      ),
      body: (_rows.isEmpty && roomsState.isLoading)
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                if (_error != null)
                  Container(
                    width: double.infinity,
                    color: Colors.red.shade50,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 8),
                    child: Text(
                      _error!,
                      style: const TextStyle(color: Colors.red),
                    ),
                  ),
                Expanded(
                  child: _rows.isEmpty
                      ? Center(
                          child: Text(l.scanVerify_noReadings),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(12),
                          itemCount: _rows.length,
                          itemBuilder: (context, index) =>
                              _buildReadingRow(context, index, rooms),
                        ),
                ),
                _buildSaveButton(),
              ],
            ),
    );
  }

  Widget _buildReadingRow(
      BuildContext context, int index, List<Room> rooms) {
    final l = AppLocalizations.of(context)!;
    final row = _rows[index];
    final confColor = _confidenceColor(row.confidence);
    final confLabel = _confidenceLabel(context, row.confidence);
    final validRoomId =
        rooms.any((r) => r.id == row.selectedRoomId) ? row.selectedRoomId : null;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    l.scanVerify_reading(index + 1),
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: confColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '$confLabel (${(row.confidence * 100).toStringAsFixed(0)}%)',
                    style: TextStyle(
                        color: confColor,
                        fontSize: 11,
                        fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                  onPressed: () => _removeRow(index),
                  tooltip: l.scanVerify_removeRow,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
              ],
            ),
            const SizedBox(height: 10),
            InputDecorator(
              decoration: InputDecoration(
                labelText: l.scanVerify_roomLabel,
                border: const OutlineInputBorder(),
                isDense: true,
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: validRoomId,
                  hint: Text(l.scanVerify_selectRoomHint),
                  isDense: true,
                  isExpanded: true,
                  items: rooms
                      .map((r) => DropdownMenuItem(
                            value: r.id,
                            child: Text(l.home_room(r.roomNumber)),
                          ))
                      .toList(),
                  onChanged: (value) {
                    setState(() {
                      row.selectedRoomId = value;
                      row.prevElectric = null;
                      row.prevWater = null;
                    });
                    _fetchPreviousForRow(index);
                  },
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: row.electricCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                        decimal: true),
                    decoration: InputDecoration(
                      labelText: l.scanVerify_electricLabel,
                      border: const OutlineInputBorder(),
                      isDense: true,
                      helperText: row.prevElectric != null
                          ? l.scanVerify_prev(row.prevElectric!.toStringAsFixed(1))
                          : l.scanVerify_prevNA,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: row.waterCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                        decimal: true),
                    decoration: InputDecoration(
                      labelText: l.scanVerify_waterLabel,
                      border: const OutlineInputBorder(),
                      isDense: true,
                      helperText: row.prevWater != null
                          ? l.scanVerify_prev(row.prevWater!.toStringAsFixed(1))
                          : l.scanVerify_prevNA,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSaveButton() {
    final l = AppLocalizations.of(context)!;
    return Container(
      padding: const EdgeInsets.all(16),
      child: ElevatedButton.icon(
        onPressed: (_isSaving || _rows.isEmpty) ? null : _saveReadings,
        icon: _isSaving
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.save),
        label: Text(_isSaving ? l.scanVerify_saving : l.scanVerify_saveReadings),
        style: ElevatedButton.styleFrom(
          minimumSize: const Size(double.infinity, 48),
          backgroundColor: Theme.of(context).colorScheme.primary,
          foregroundColor: Theme.of(context).colorScheme.onPrimary,
        ),
      ),
    );
  }
}
