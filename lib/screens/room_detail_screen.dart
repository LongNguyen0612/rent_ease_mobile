import 'package:flutter/material.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:rent_room/models/room.dart';
import 'package:rent_room/providers/rooms_provider.dart';
import 'package:rent_room/screens/room_bills_screen.dart';
import 'package:rent_room/screens/tenant_documents_screen.dart';

class RoomDetailScreen extends ConsumerStatefulWidget {
  final Room room;

  const RoomDetailScreen({super.key, required this.room});

  @override
  ConsumerState<RoomDetailScreen> createState() => _RoomDetailScreenState();
}

class _RoomDetailScreenState extends ConsumerState<RoomDetailScreen> {
  late Room _room;

  @override
  void initState() {
    super.initState();
    _room = widget.room;
  }

  void _syncRoom() {
    final rooms = ref.read(roomsProvider).rooms;
    final updated = rooms.where((r) => r.id == _room.id).firstOrNull;
    if (updated != null && mounted) {
      setState(() => _room = updated);
    }
  }

  Future<void> _showAssignDialog() async {
    final phoneController = TextEditingController();
    final nameController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final l = AppLocalizations.of(context)!;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.roomDetail_addTenant),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: nameController,
                decoration: InputDecoration(
                  labelText: l.roomDetail_tenantName,
                  hintText: l.roomDetail_tenantNameHint,
                  prefixIcon: const Icon(Icons.person),
                ),
                textCapitalization: TextCapitalization.words,
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return l.roomDetail_nameRequired;
                  if (v.trim().length < 2) return l.roomDetail_nameMinLength;
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: phoneController,
                decoration: InputDecoration(
                  labelText: l.roomDetail_phoneLabel,
                  hintText: l.roomDetail_phoneHint,
                  prefixIcon: const Icon(Icons.phone),
                ),
                keyboardType: TextInputType.phone,
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return l.roomDetail_phoneRequired;
                  final phone = v.trim();
                  final valid =
                      RegExp(r'^0\d{9}$').hasMatch(phone) ||
                      RegExp(r'^\+84\d{9}$').hasMatch(phone);
                  if (!valid) return l.roomDetail_phoneInvalid;
                  return null;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l.cancel),
          ),
          ElevatedButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.of(ctx).pop(true);
              }
            },
            child: Text(l.roomDetail_add),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final error = await ref.read(roomsProvider.notifier).assignTenant(
          roomId: _room.id,
          tenantPhone: phoneController.text.trim(),
          tenantName: nameController.text.trim(),
        );

    if (!mounted) return;

    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error), backgroundColor: Colors.red),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l.roomDetail_tenantAdded)),
      );
      _syncRoom();
    }
  }

  Future<void> _showUnassignDialog(RoomTenant tenant) async {
    final l = AppLocalizations.of(context)!;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.roomDetail_removeTenant),
        content: Text(
          l.roomDetail_removeConfirm(
            tenant.name.isNotEmpty ? tenant.name : tenant.phoneNumber,
            _room.roomNumber,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l.cancel),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l.roomDetail_remove),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final error = await ref
        .read(roomsProvider.notifier)
        .unassignTenant(roomId: _room.id, tenantPhone: tenant.phoneNumber);

    if (!mounted) return;

    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error), backgroundColor: Colors.red),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l.roomDetail_tenantRemoved)),
      );
      _syncRoom();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;

    ref.listen<RoomsState>(roomsProvider, (_, next) {
      final updated = next.rooms.where((r) => r.id == _room.id).firstOrNull;
      if (updated != null && mounted) {
        setState(() => _room = updated);
      }
    });

    final color = _room.isOccupied ? Colors.orange : Colors.green;

    return Scaffold(
      appBar: AppBar(title: Text(l.home_room(_room.roomNumber))),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: color, width: 1.5),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          l.home_room(_room.roomNumber),
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            _room.isOccupied ? l.status_occupied : l.status_available,
                            style: TextStyle(
                              color: color,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(l.home_rent(_formatPrice(_room.roomPrice))),
                    Text(l.home_electric(_formatPrice(_room.electricPricePerUnit))),
                    Text(l.home_water(_formatPrice(_room.waterPricePerUnit))),
                    const SizedBox(height: 12),
                    const Divider(),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          l.roomDetail_tenantsCount(_room.tenants.length),
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        IconButton(
                          onPressed: _showAssignDialog,
                          icon: const Icon(Icons.person_add),
                          tooltip: l.roomDetail_addTenant,
                        ),
                      ],
                    ),
                    if (_room.tenants.isEmpty)
                      Text(
                        l.roomDetail_noTenants,
                        style: const TextStyle(color: Colors.grey),
                      )
                    else
                      ..._room.tenants.map((t) => ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.person, color: Colors.blueGrey),
                            title: Text(t.name.isNotEmpty ? t.name : t.phoneNumber),
                            subtitle: t.name.isNotEmpty ? Text(t.phoneNumber) : null,
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.folder_outlined, size: 20),
                                  tooltip: l.roomDetail_documents,
                                  onPressed: () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) => TenantDocumentsScreen(
                                          tenantId: t.id,
                                          tenantName: t.name.isNotEmpty ? t.name : null,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                                IconButton(
                                  icon: const Icon(Icons.person_remove, color: Colors.red, size: 20),
                                  tooltip: l.roomDetail_removeTenant,
                                  onPressed: () => _showUnassignDialog(t),
                                ),
                              ],
                            ),
                          )),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => RoomBillsScreen(
                        roomId: _room.id,
                        roomNumber: _room.roomNumber,
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.receipt_long),
                label: Text(l.roomDetail_billingHistory),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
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
