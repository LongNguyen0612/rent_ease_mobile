import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:rent_room/models/bill.dart';
import 'package:rent_room/providers/auth_provider.dart';
import 'package:rent_room/screens/bill_detail_screen.dart';

final _roomBillsProvider = FutureProvider.family<List<Bill>, String>((ref, roomId) async {
  final api = ref.watch(apiServiceProvider);
  final response = await api.get<dynamic>('/api/rooms/$roomId/bills');
  final data = response.data as List<dynamic>;
  return data.map((e) => Bill.fromJson(e as Map<String, dynamic>)).toList();
});

class RoomBillsScreen extends ConsumerWidget {
  final String roomId;
  final String roomNumber;

  const RoomBillsScreen({
    super.key,
    required this.roomId,
    required this.roomNumber,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context)!;
    final billsAsync = ref.watch(_roomBillsProvider(roomId));

    return Scaffold(
      appBar: AppBar(title: Text(l.roomBills_title(roomNumber))),
      body: billsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) {
          String message = l.roomBills_failed;
          if (err is DioException) {
            final data = err.response?.data;
            if (data is Map && data.containsKey('detail')) {
              message = data['detail'].toString();
            }
          }
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(message, style: const TextStyle(color: Colors.red)),
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: () =>
                      ref.invalidate(_roomBillsProvider(roomId)),
                  child: Text(l.roomBills_retry),
                ),
              ],
            ),
          );
        },
        data: (bills) {
          if (bills.isEmpty) {
            return Center(
              child: Text(
                l.roomBills_empty,
                style: const TextStyle(color: Colors.grey),
              ),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: bills.length,
            itemBuilder: (context, index) {
              return _RoomBillCard(bill: bills[index]);
            },
          );
        },
      ),
    );
  }
}

class _RoomBillCard extends StatelessWidget {
  final Bill bill;

  const _RoomBillCard({required this.bill});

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
  Widget build(BuildContext context) {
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
    final statusLabel =
        bill.status == 'PENDING_PAYMENT' ? l.bills_statusPending : (bill.status == 'PAID' ? l.bills_statusPaid : bill.status);

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: statusColor.withValues(alpha: 0.4)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => BillDetailScreen(bill: bill)),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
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
                    if (bill.tenantName != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          bill.tenantName!,
                          style: const TextStyle(color: Colors.blueGrey),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        '${_fmt(bill.totalAmount)} VND',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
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
                      fontSize: 12),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
