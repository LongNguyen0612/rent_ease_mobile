import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';

import 'package:rent_room/models/bill.dart';
import 'package:rent_room/models/room.dart';
import 'package:rent_room/providers/tenant_bills_provider.dart';
import 'package:rent_room/providers/tenant_room_provider.dart';
import 'package:rent_room/providers/locale_provider.dart';
import 'package:rent_room/screens/bill_detail_screen.dart';
import 'package:go_router/go_router.dart';
import 'package:rent_room/providers/auth_provider.dart';
import 'package:rent_room/screens/documents_screen.dart';
import 'package:rent_room/screens/profile_screen.dart';

class TenantHomeScreen extends ConsumerStatefulWidget {
  const TenantHomeScreen({super.key});

  @override
  ConsumerState<TenantHomeScreen> createState() => _TenantHomeScreenState();
}

class _TenantHomeScreenState extends ConsumerState<TenantHomeScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    Future.microtask(() {
      ref.read(tenantRoomProvider.notifier).loadRoom();
      ref.read(tenantBillsProvider.notifier).loadBills();
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _onRefresh() async {
    await Future.wait([
      ref.read(tenantRoomProvider.notifier).loadRoom(),
      ref.read(tenantBillsProvider.notifier).loadBills(),
    ]);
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
    final state = ref.watch(tenantBillsProvider);
    final roomState = ref.watch(tenantRoomProvider);

    // Find the latest unpaid bill for the prominent banner
    final unpaidBills =
        state.bills.where((b) => b.status == 'UNPAID').toList();
    final latestUnpaid = unpaidBills.isNotEmpty ? unpaidBills.first : null;

    return Scaffold(
      appBar: AppBar(
        title: Text(l.appTitle),
        actions: [
          IconButton(
            onPressed: () => ref.read(localeProvider.notifier).toggleLocale(),
            icon: const Icon(Icons.language),
            tooltip: 'EN/VI',
          ),
          IconButton(
            icon: const Icon(Icons.account_circle_outlined),
            tooltip: l.tenant_profileSettings,
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ProfileScreen()),
              );
            },
          ),
          IconButton(
            onPressed: _logout,
            icon: const Icon(Icons.logout),
            tooltip: l.home_logout,
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: [
            Tab(text: l.tenant_home, icon: const Icon(Icons.home_outlined)),
            Tab(text: l.tenant_history, icon: const Icon(Icons.history)),
            Tab(text: l.tenant_documents, icon: const Icon(Icons.folder_outlined)),
          ],
        ),
      ),
      body: Builder(
        builder: (context) {
          if (state.isLoading && state.bills.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }
          if (state.error != null && state.bills.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(state.error!,
                      style: const TextStyle(color: Colors.red)),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: _onRefresh,
                    child: Text(l.roomBills_retry),
                  ),
                ],
              ),
            );
          }
          return TabBarView(
            controller: _tabController,
            children: [
              // Home tab: room info + latest unpaid banner + recent bills
              RefreshIndicator(
                onRefresh: _onRefresh,
                child: CustomScrollView(
                  slivers: [
                    if (roomState.room != null)
                      SliverToBoxAdapter(
                        child: _RoomInfoCard(room: roomState.room!),
                      ),
                    if (roomState.room == null && !roomState.isLoading)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Card(
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Text(
                                l.tenant_noRoom,
                                style: const TextStyle(color: Colors.grey),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (latestUnpaid != null)
                      SliverToBoxAdapter(
                        child: _UnpaidBillBanner(bill: latestUnpaid),
                      ),
                    if (state.bills.isEmpty)
                      SliverFillRemaining(
                        child: Center(child: Text(l.tenant_noBills)),
                      )
                    else
                      SliverPadding(
                        padding: const EdgeInsets.all(12),
                        sliver: SliverList(
                          delegate: SliverChildBuilderDelegate(
                            (context, index) {
                              final bill = state.bills[index];
                              return _BillCard(bill: bill);
                            },
                            childCount: state.bills.length,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              // History tab: all bills sorted by month (newest first)
              _HistoryTab(bills: state.bills, onRefresh: _onRefresh),
              // Documents tab
              const DocumentsScreen(),
            ],
          );
        },
      ),
    );
  }
}

class _HistoryTab extends StatelessWidget {
  final List<Bill> bills;
  final Future<void> Function() onRefresh;

  const _HistoryTab({required this.bills, required this.onRefresh});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    if (bills.isEmpty) {
      return RefreshIndicator(
        onRefresh: onRefresh,
        child: ListView(
          children: [
            const SizedBox(height: 80),
            Center(
              child: Text(
                l.tenant_noBillingHistory,
                style: const TextStyle(color: Colors.grey),
              ),
            ),
          ],
        ),
      );
    }
    // Bills are already sorted by billing_month desc from the API
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: bills.length,
        itemBuilder: (context, index) {
          return _BillCard(bill: bills[index]);
        },
      ),
    );
  }
}

class _UnpaidBillBanner extends ConsumerWidget {
  final Bill bill;

  const _UnpaidBillBanner({required this.bill});

  String _fmt(double value) {
    final intVal = value.toInt();
    final s = intVal.toString();
    final buffer = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buffer.write(',');
      buffer.write(s[i]);
    }
    return buffer.toString();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context)!;
    return GestureDetector(
      onTap: () async {
        final changed = await Navigator.of(context).push<bool>(
          MaterialPageRoute(
                builder: (_) =>
                    BillDetailScreen(bill: bill, isTenant: true)),
        );
        if (changed == true && context.mounted) {
          ref.read(tenantBillsProvider.notifier).loadBills();
        }
      },
      child: Container(
        margin: const EdgeInsets.all(16),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.red.shade50,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.red.shade300, width: 1.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.warning_amber_rounded,
                    color: Colors.red, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l.tenant_unpaidBill(bill.billingMonth),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: Colors.red,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            if (bill.roomNumber != null) ...[
              const SizedBox(height: 8),
              Text(l.home_room(bill.roomNumber!),
                  style: const TextStyle(color: Colors.black87)),
            ],
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(l.tenant_totalDue,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 15)),
                Text(
                  '${_fmt(bill.totalAmount)} VND',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                    color: Colors.red,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              l.tenant_tapToView,
              style: const TextStyle(color: Colors.grey, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoomInfoCard extends StatelessWidget {
  final Room room;

  const _RoomInfoCard({required this.room});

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

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.blue.shade50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.blue.shade300, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.meeting_room, color: Colors.blue.shade700, size: 24),
              const SizedBox(width: 8),
              Text(
                l.home_room(room.roomNumber),
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                  color: Colors.blue.shade700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _InfoChip(
                  label: l.tenant_rent, value: '${_formatPrice(room.roomPrice)} VND'),
              _InfoChip(
                  label: l.tenant_electric, value: '${_formatPrice(room.electricPricePerUnit)} VND/kWh'),
              _InfoChip(
                  label: l.tenant_water, value: '${_formatPrice(room.waterPricePerUnit)} VND/m\u00B3'),
            ],
          ),
        ],
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  final String label;
  final String value;

  const _InfoChip({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          Text(label,
              style: const TextStyle(fontSize: 11, color: Colors.grey)),
          const SizedBox(height: 2),
          Text(value,
              style:
                  const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
        ],
      ),
    );
  }
}

class _BillCard extends ConsumerWidget {
  final Bill bill;

  const _BillCard({required this.bill});

  String _fmt(double value) {
    final intVal = value.toInt();
    final s = intVal.toString();
    final buffer = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buffer.write(',');
      buffer.write(s[i]);
    }
    return buffer.toString();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context)!;
    Color statusColor;
    switch (bill.status) {
      case 'UNPAID':
        statusColor = Colors.red;
      case 'PENDING_PAYMENT':
        statusColor = Colors.orange;
      case 'PAID':
        statusColor = Colors.green;
      default:
        statusColor = Colors.grey;
    }
    String statusLabel;
    switch (bill.status) {
      case 'PENDING_PAYMENT':
        statusLabel = l.bills_statusPending;
      case 'PAID':
        statusLabel = l.bills_statusPaid;
      case 'UNPAID':
        statusLabel = l.bills_statusUnpaid;
      default:
        statusLabel = bill.status;
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
            color: statusColor.withValues(alpha: 0.4), width: 1.2),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () async {
          final changed = await Navigator.of(context).push<bool>(
            MaterialPageRoute(
                builder: (_) =>
                    BillDetailScreen(bill: bill, isTenant: true)),
          );
          if (changed == true && context.mounted) {
            ref.read(tenantBillsProvider.notifier).loadBills();
          }
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      bill.billingMonth,
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    if (bill.roomNumber != null)
                      Text(l.home_room(bill.roomNumber!),
                          style: const TextStyle(color: Colors.grey)),
                    const SizedBox(height: 4),
                    Text(
                      '${_fmt(bill.totalAmount)} VND',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                      color: statusColor.withValues(alpha: 0.4)),
                ),
                child: Text(
                  statusLabel,
                  style: TextStyle(
                    color: statusColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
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
