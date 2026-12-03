
import 'package:flutter/material.dart';

class MonthlyProductionScreen extends StatelessWidget {
  final List<Map<String, dynamic>> orders;
  final int selectedMonth;
  final int selectedYear;
  final ValueChanged<int> onMonthChanged;
  final ValueChanged<int> onYearChanged;
  final Function(Map<String, dynamic>) onViewDetails;

  const MonthlyProductionScreen({
    super.key,
    required this.orders,
    required this.selectedMonth,
    required this.selectedYear,
    required this.onMonthChanged,
    required this.onYearChanged,
    required this.onViewDetails,
  });

  DateTime? parseDate(dynamic value) {
    if (value == null || value.toString().trim().isEmpty) {
      return null;
    }
    return DateTime.tryParse(value.toString().trim());
  }

  String formatDate(DateTime? date) {
    if (date == null) return '-';
    return '${date.day.toString().padLeft(2, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.year}';
  }

  List<Map<String, dynamic>> get monthlyOrders {
    final monthStart = DateTime(selectedYear, selectedMonth, 1);
    final nextMonthStart = DateTime(selectedYear, selectedMonth + 1, 1);

    return orders.where((order) {
      final status =
          (order['schedulingStatus'] ?? 'Unscheduled').toString();

      if (status.toLowerCase() == 'unscheduled') return false;

      final start = parseDate(order['plannedStartDate']);
      final end = parseDate(order['plannedCompletionDate']);

      if (start == null || end == null) return false;

      // Include orders whose production period overlaps this month.
      return start.isBefore(nextMonthStart) &&
          !end.isBefore(monthStart);
    }).toList();
  }

  double get monthlyQuantity {
    return monthlyOrders.fold<double>(
      0,
      (total, order) =>
          total + ((order['totalQuantity'] as num?)?.toDouble() ?? 0),
    );
  }

  int countStatus(String status) {
    return monthlyOrders.where((order) {
      return order['schedulingStatus']
              .toString()
              .toLowerCase() ==
          status.toLowerCase();
    }).length;
  }

  Widget summaryCard(String title, String value, IconData icon) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: Colors.deepPurple, size: 25),
            const SizedBox(height: 10),
            Text(title, style: const TextStyle(color: Colors.grey)),
            const SizedBox(height: 5),
            Text(
              value,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'completed':
        return Colors.green;
      case 'in progress':
        return Colors.orange;
      case 'scheduled':
        return Colors.blue;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    final production = monthlyOrders;
    final monthName = [
      'January', 'February', 'March', 'April',
      'May', 'June', 'July', 'August',
      'September', 'October', 'November', 'December'
    ][selectedMonth - 1];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Monthly Production',
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        const Text(
          'Production schedule based on planned start and completion dates.',
          style: TextStyle(color: Colors.grey),
        ),
        const SizedBox(height: 18),

        // Month and year filters
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<int>(
                    value: selectedMonth,
                    decoration: const InputDecoration(
                      labelText: 'Select Month',
                      border: OutlineInputBorder(),
                    ),
                    items: List.generate(12, (index) {
                      return DropdownMenuItem(
                        value: index + 1,
                        child: Text([
                          'January', 'February', 'March', 'April',
                          'May', 'June', 'July', 'August',
                          'September', 'October', 'November', 'December'
                        ][index]),
                      );
                    }),
                    onChanged: (value) {
                      if (value != null) onMonthChanged(value);
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<int>(
                    value: selectedYear,
                    decoration: const InputDecoration(
                      labelText: 'Select Year',
                      border: OutlineInputBorder(),
                    ),
                    items: List.generate(7, (index) {
                      final year = DateTime.now().year - 2 + index;
                      return DropdownMenuItem(
                        value: year,
                        child: Text(year.toString()),
                      );
                    }),
                    onChanged: (value) {
                      if (value != null) onYearChanged(value);
                    },
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 15),

        Text(
          '$monthName $selectedYear Production Overview',
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),

        // Summary cards
        LayoutBuilder(
          builder: (context, constraints) {
            final cardWidth = (constraints.maxWidth - 24) / 3;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                SizedBox(
                  width: cardWidth,
                  child: summaryCard(
                    'Total Orders',
                    production.length.toString(),
                    Icons.shopping_cart,
                  ),
                ),
                SizedBox(
                  width: cardWidth,
                  child: summaryCard(
                    'Production Quantity',
                    monthlyQuantity.toStringAsFixed(0),
                    Icons.factory,
                  ),
                ),
                SizedBox(
                  width: cardWidth,
                  child: summaryCard(
                    'Completed',
                    countStatus('Completed').toString(),
                    Icons.check_circle,
                  ),
                ),
              ],
            );
          },
        ),

        const SizedBox(height: 20),

        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Production Schedule',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            Text(
              '${production.length} orders',
              style: const TextStyle(color: Colors.grey),
            ),
          ],
        ),
        const SizedBox(height: 12),

        if (production.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(25),
              child: Center(
                child: Text(
                  'No scheduled production found for this month.',
                ),
              ),
            ),
          )
        else
          Card(
            clipBehavior: Clip.antiAlias,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingRowColor:
                    WidgetStateProperty.all(Colors.deepPurple.shade50),
                columns: const [
                  DataColumn(label: Text('Sales Order')),
                  DataColumn(label: Text('Customer')),
                  DataColumn(label: Text('Start Date')),
                  DataColumn(label: Text('Completion Date')),
                  DataColumn(label: Text('Quantity')),
                  DataColumn(label: Text('Status')),
                  DataColumn(label: Text('Action')),
                ],
                rows: production.map((order) {
                  final status =
                      order['schedulingStatus'].toString();

                  return DataRow(
                    cells: [
                      DataCell(Text(order['orderNumber'].toString())),
                      DataCell(Text(order['customerName'].toString())),
                      DataCell(Text(formatDate(
                        parseDate(order['plannedStartDate']),
                      ))),
                      DataCell(Text(formatDate(
                        parseDate(order['plannedCompletionDate']),
                      ))),
                      DataCell(Text(
                        order['totalQuantity'].toString(),
                      )),
                      DataCell(
                        Text(
                          status,
                          style: TextStyle(
                            color: statusColor(status),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      DataCell(
                        TextButton(
                          onPressed: () => onViewDetails(order),
                          child: const Text('View Details'),
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
          ),
      ],
    );
  }
}
