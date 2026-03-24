import 'package:flutter/material.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';

import 'package:rent_room/models/bill.dart';
import 'package:rent_room/screens/qr_payment_screen.dart';

class BillDetailScreen extends StatefulWidget {
  final Bill bill;
  final bool isTenant;

  const BillDetailScreen(
      {super.key, required this.bill, this.isTenant = false});

  @override
  State<BillDetailScreen> createState() => _BillDetailScreenState();
}

class _BillDetailScreenState extends State<BillDetailScreen> {
  late String _currentStatus;

  @override
  void initState() {
    super.initState();
    _currentStatus = widget.bill.status;
  }

  bool _statusChanged = false;

  Future<void> _openPaymentScreen() async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
          builder: (_) => QrPaymentScreen(bill: widget.bill)),
    );
    if (changed == true && mounted) {
      setState(() {
        _currentStatus = 'PENDING_PAYMENT';
        _statusChanged = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final bill = widget.bill;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          Navigator.of(context).pop(_statusChanged);
        }
      },
      child: Scaffold(
      appBar: AppBar(
        title: Text(l.billDetail_title(bill.roomNumber ?? bill.roomId.substring(0, 8))),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _SectionHeader(
              title: l.billDetail_overview,
              trailing: _StatusBadge(status: _currentStatus),
            ),
            _InfoRow(label: l.billDetail_billingMonth, value: bill.billingMonth),
            _InfoRow(
                label: l.billDetail_room,
                value: l.home_room(bill.roomNumber ?? bill.roomId.substring(0, 8))),
            if (bill.tenantName != null)
              _InfoRow(label: l.billDetail_tenant, value: bill.tenantName!),
            const Divider(height: 24),
            _SectionHeader(title: l.billDetail_roomRent),
            _InfoRow(
                label: l.billDetail_roomPrice,
                value: '${_fmt(bill.roomPrice)} VND'),
            const Divider(height: 24),
            _SectionHeader(title: l.billDetail_electricity),
            _InfoRow(
                label: l.billDetail_prevReading,
                value: '${bill.electricOld.toStringAsFixed(1)} kWh'),
            _InfoRow(
                label: l.billDetail_currReading,
                value: '${bill.electricNew.toStringAsFixed(1)} kWh'),
            _InfoRow(
                label: l.billDetail_unitsUsed,
                value: '${bill.electricUsed.toStringAsFixed(1)} kWh'),
            _InfoRow(
                label: l.billDetail_unitPrice,
                value: '${_fmt(bill.electricUnitPrice)} VND/kWh'),
            _InfoRow(
                label: l.billDetail_subtotal,
                value: '${_fmt(bill.electricTotal)} VND',
                bold: true),
            const Divider(height: 24),
            _SectionHeader(title: l.billDetail_waterSection),
            _InfoRow(
                label: l.billDetail_prevReading,
                value: '${bill.waterOld.toStringAsFixed(1)} m\u00B3'),
            _InfoRow(
                label: l.billDetail_currReading,
                value: '${bill.waterNew.toStringAsFixed(1)} m\u00B3'),
            _InfoRow(
                label: l.billDetail_unitsUsed,
                value: '${bill.waterUsed.toStringAsFixed(1)} m\u00B3'),
            _InfoRow(
                label: l.billDetail_unitPrice,
                value: '${_fmt(bill.waterUnitPrice)} VND/m\u00B3'),
            _InfoRow(
                label: l.billDetail_subtotal,
                value: '${_fmt(bill.waterTotal)} VND',
                bold: true),
            const Divider(height: 24),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.blue.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.blue.withValues(alpha: 0.3)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    l.billDetail_totalAmount,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 18),
                  ),
                  Text(
                    '${_fmt(bill.totalAmount)} VND',
                    style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                        color: Colors.blue),
                  ),
                ],
              ),
            ),
            if (widget.isTenant && _currentStatus == 'UNPAID') ...[
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _openPaymentScreen,
                  icon: const Icon(Icons.qr_code),
                  label: Text(
                    l.billDetail_payNow,
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    ),
    );
  }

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
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final Widget? trailing;

  const _SectionHeader({required this.title, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 15,
                color: Colors.blueGrey),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  final bool bold;

  const _InfoRow({required this.label, required this.value, this.bold = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Colors.grey)),
          Text(
            value,
            style: TextStyle(
              fontWeight: bold ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final String status;

  const _StatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    Color color;
    switch (status) {
      case 'UNPAID':
        color = Colors.red;
      case 'PENDING_PAYMENT':
        color = Colors.orange;
      case 'PAID':
        color = Colors.green;
      default:
        color = Colors.grey;
    }
    String label;
    switch (status) {
      case 'PENDING_PAYMENT':
        label = l.bills_statusPending;
      case 'PAID':
        label = l.bills_statusPaid;
      case 'UNPAID':
        label = l.bills_statusUnpaid;
      default:
        label = status;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        label,
        style: TextStyle(
            color: color, fontWeight: FontWeight.bold, fontSize: 12),
      ),
    );
  }
}
