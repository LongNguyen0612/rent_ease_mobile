import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';

import 'package:rent_room/models/bill.dart';
import 'package:rent_room/providers/bills_provider.dart';
import 'package:rent_room/screens/bill_detail_screen.dart';

Map<String, String> _getFilterLabels(AppLocalizations l) => {
  'ALL': l.bills_all,
  'UNPAID': l.bills_unpaid,
  'PENDING_PAYMENT': l.bills_pending,
  'PAID': l.bills_paid,
};

class BillsScreen extends ConsumerStatefulWidget {
  const BillsScreen({super.key});

  @override
  ConsumerState<BillsScreen> createState() => _BillsScreenState();
}

class _BillsScreenState extends ConsumerState<BillsScreen> {
  late int _selectedYear;
  late int _selectedMonth;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedYear = now.year;
    _selectedMonth = now.month;
    Future.microtask(() => _loadBills());
  }

  String get _billingMonth =>
      '$_selectedYear-${_selectedMonth.toString().padLeft(2, '0')}';

  Future<void> _loadBills({String? filter}) async {
    final activeFilter = filter ?? ref.read(billsProvider).activeFilter;
    await ref.read(billsProvider.notifier).loadBills(_billingMonth, filter: activeFilter);
  }

  Future<void> _setFilter(String filter) async {
    await _loadBills(filter: filter);
  }

  Future<void> _pickMonth() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(_selectedYear, _selectedMonth),
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 1),
      helpText: 'Select billing month',
      fieldLabelText: 'Month',
      initialEntryMode: DatePickerEntryMode.calendarOnly,
      selectableDayPredicate: (date) => date.day == 1,
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedYear = picked.year;
        _selectedMonth = picked.month;
      });
      await _loadBills();
    }
  }

  Future<void> _confirmPayment(Bill bill) async {
    final l = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.bills_confirmPayment),
        content: Text(
            l.bills_confirmPaymentMsg(bill.tenantName ?? 'tenant', bill.roomNumber ?? '?')),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(l.cancel)),
          ElevatedButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(l.bills_confirm)),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final error = await ref
        .read(billsProvider.notifier)
        .confirmPayment(bill.id, _billingMonth);
    if (mounted && error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _generateBills() async {
    final l = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.bills_generateTitle),
        content: Text(
            l.bills_generateMsg(_billingMonth)),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(l.cancel)),
          ElevatedButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(l.bills_generate)),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final error =
        await ref.read(billsProvider.notifier).generateBills(_billingMonth);
    if (mounted && error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error), backgroundColor: Colors.red),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final state = ref.watch(billsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(l.bills_title),
        actions: [
          IconButton(
            onPressed: _pickMonth,
            icon: const Icon(Icons.calendar_month),
            tooltip: l.bills_selectMonth,
          ),
          IconButton(
            onPressed: state.isLoading ? null : _generateBills,
            icon: const Icon(Icons.receipt_long),
            tooltip: l.bills_generateTitle,
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _MonthHeader(
            billingMonth: _billingMonth,
            onTap: _pickMonth,
          ),
          _FilterTabs(
            activeFilter: state.activeFilter,
            onFilterChanged: _setFilter,
            filterLabels: _getFilterLabels(l),
          ),
          if (state.generateSummary != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.green.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                      color: Colors.green.withValues(alpha: 0.4)),
                ),
                child: Text(
                  state.generateSummary!,
                  style: const TextStyle(color: Colors.green, fontSize: 13),
                ),
              ),
            ),
          if (state.error != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Text(state.error!,
                  style: const TextStyle(color: Colors.red)),
            ),
          Expanded(
            child: _BillList(
              bills: state.bills,
              isLoading: state.isLoading,
              onRefresh: _loadBills,
              onConfirmPayment: _confirmPayment,
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterTabs extends StatelessWidget {
  final String activeFilter;
  final void Function(String) onFilterChanged;
  final Map<String, String> filterLabels;

  const _FilterTabs({required this.activeFilter, required this.onFilterChanged, required this.filterLabels});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Row(
        children: filterLabels.entries.map((entry) {
          final isActive = activeFilter == entry.key;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(entry.value),
              selected: isActive,
              onSelected: (_) => onFilterChanged(entry.key),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _MonthHeader extends StatelessWidget {
  final String billingMonth;
  final VoidCallback onTap;

  const _MonthHeader({required this.billingMonth, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: GestureDetector(
        onTap: onTap,
        child: Row(
          children: [
            Text(
              l.bills_month(billingMonth),
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(width: 6),
            const Icon(Icons.edit_calendar, size: 18, color: Colors.blueGrey),
          ],
        ),
      ),
    );
  }
}

class _BillList extends StatelessWidget {
  final List<Bill> bills;
  final bool isLoading;
  final Future<void> Function() onRefresh;
  final Future<void> Function(Bill) onConfirmPayment;

  const _BillList({
    required this.bills,
    required this.isLoading,
    required this.onRefresh,
    required this.onConfirmPayment,
  });

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    if (isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (bills.isEmpty) {
      return RefreshIndicator(
        onRefresh: onRefresh,
        child: ListView(
          children: [
            const SizedBox(height: 80),
            Center(
              child: Text(
                l.bills_noData,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.grey),
              ),
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: bills.length,
        itemBuilder: (context, index) {
          final bill = bills[index];
          return _BillCard(bill: bill, onConfirmPayment: onConfirmPayment);
        },
      ),
    );
  }
}

class _BillCard extends StatelessWidget {
  final Bill bill;
  final Future<void> Function(Bill) onConfirmPayment;

  const _BillCard({required this.bill, required this.onConfirmPayment});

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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l.home_room(bill.roomNumber ?? '?'),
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
              if (bill.status == 'PENDING_PAYMENT')
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () => onConfirmPayment(bill),
                      icon: const Icon(Icons.check_circle_outline, size: 18),
                      label: Text(l.bills_confirmPayment),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ),
                ),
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
