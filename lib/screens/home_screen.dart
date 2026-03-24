import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';

import 'package:rent_room/models/room.dart';
import 'package:go_router/go_router.dart';
import 'package:rent_room/providers/auth_provider.dart';
import 'package:rent_room/providers/locale_provider.dart';
import 'package:rent_room/providers/rooms_provider.dart';
import 'package:rent_room/screens/add_room_screen.dart';
import 'package:rent_room/screens/bills_screen.dart';
import 'package:rent_room/screens/landlord_settings_screen.dart';
import 'package:rent_room/screens/room_detail_screen.dart';
import 'package:rent_room/screens/scan_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(roomsProvider.notifier).loadRooms());
  }

  Future<void> _onRefresh() async {
    await ref.read(roomsProvider.notifier).loadRooms();
  }

  void _openAddRoom() async {
    final l = AppLocalizations.of(context)!;
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const AddRoomScreen()),
    );
    if (result == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l.home_roomCreated)),
      );
    }
  }

  void _openScanNotebook() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const ScanScreen()),
    );
  }

  void _openBills() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const BillsScreen()),
    );
  }

  void _openSettings() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const LandlordSettingsScreen()),
    );
  }

  Future<void> _logout() async {
    final l = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.home_logout),
        content: Text(l.logout_confirm),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l.cancel)),
          TextButton(onPressed: () => Navigator.pop(context, true), child: Text(l.home_logout)),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await ref.read(authProvider.notifier).logout();
      if (mounted) context.go('/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final state = ref.watch(roomsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(l.home_title),
        actions: [
          IconButton(
            onPressed: () => ref.read(localeProvider.notifier).toggleLocale(),
            icon: const Icon(Icons.language),
            tooltip: 'EN/VI',
          ),
          IconButton(
            onPressed: _openBills,
            icon: const Icon(Icons.receipt_long),
            tooltip: l.home_generateBills,
          ),
          IconButton(
            onPressed: _openScanNotebook,
            icon: const Icon(Icons.document_scanner),
            tooltip: l.home_scanNotebook,
          ),
          IconButton(
            onPressed: _openSettings,
            icon: const Icon(Icons.settings),
            tooltip: l.home_settings,
          ),
          IconButton(
            onPressed: _logout,
            icon: const Icon(Icons.logout),
            tooltip: l.home_logout,
          ),
        ],
      ),
      body: Builder(
        builder: (context) {
          if (state.isLoading && state.rooms.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }
          if (state.error != null && state.rooms.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(state.error!, style: const TextStyle(color: Colors.red)),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: _onRefresh,
                    child: const Text('Retry'),
                  ),
                ],
              ),
            );
          }
          if (state.rooms.isEmpty) {
            return RefreshIndicator(
              onRefresh: _onRefresh,
              child: ListView(
                children: [
                  const SizedBox(height: 100),
                  Center(child: Text(l.home_noRooms)),
                ],
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: _onRefresh,
            child: ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: state.rooms.length,
              itemBuilder: (context, index) {
                final room = state.rooms[index];
                return GestureDetector(
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => RoomDetailScreen(room: room),
                      ),
                    );
                  },
                  child: RoomCard(room: room),
                );
              },
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _openAddRoom,
        child: const Icon(Icons.add),
      ),
    );
  }
}

class RoomCard extends StatelessWidget {
  final Room room;

  const RoomCard({super.key, required this.room});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final color = room.isOccupied ? Colors.orange : Colors.green;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: color, width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: color.withValues(alpha: 0.15),
              child: Text(
                room.roomNumber,
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l.home_room(room.roomNumber),
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l.home_rent(_formatPrice(room.roomPrice)),
                    style: const TextStyle(color: Colors.grey),
                  ),
                  Text(
                    l.home_electric(_formatPrice(room.electricPricePerUnit)),
                    style: const TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                  Text(
                    l.home_water(_formatPrice(room.waterPricePerUnit)),
                    style: const TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                  if (room.tenants.isNotEmpty)
                    Text(
                      l.home_tenants(room.tenants.map((t) => t.name.isNotEmpty ? t.name : t.phoneNumber).join(", ")),
                      style: const TextStyle(color: Colors.blueGrey),
                    ),
                ],
              ),
            ),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                room.isOccupied ? l.status_occupied : l.status_available,
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatPrice(double price) {
    final intPrice = price.toInt();
    final s = intPrice.toString();
    final buffer = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buffer.write(',');
      buffer.write(s[i]);
    }
    return buffer.toString();
  }
}
