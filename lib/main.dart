import 'dart:typed_data';
import 'screens/monthly_production_screen.dart';
import 'screens/inventory_management_screen.dart';

import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:excel/excel.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'PMU Dammam',
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: Colors.deepPurple,
        scaffoldBackgroundColor: const Color(0xFFF7F7F9),
      ),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int selectedCategory = 0;
  int selectedMonth = 11;
int selectedYear = 2026;

  List<String> headers = [];
  List<Map<String, String>> allRecords = [];
  List<String> uploadedFiles = [];

  // Stores scheduling information separately from sales orders.
  Map<String, Map<String, String>> schedulingRecords = {};

  final TextEditingController searchController =
      TextEditingController();

  final List<String> categories = [
    'Upload Data',
    'View All',
    'Sales Orders',
    'Unscheduled Order',
    'Monthly Production',
    'Inventory Management',
    'Purchase Order Requisition (POR)',
  ];

  // Find a field using possible column names.
  String getField(
    Map<String, String> record,
    List<String> possibleNames,
  ) {
    for (final name in possibleNames) {
      for (final key in record.keys) {
        if (key.trim().toLowerCase() ==
            name.trim().toLowerCase()) {
          return record[key] ?? '';
        }
      }
    }

    return '';
  }

  // Convert quantity into a number.
  double parseQuantity(String value) {
    return double.tryParse(
          value.replaceAll(',', '').trim(),
        ) ??
        0;
  }

  // Convert Excel worksheet into a list of records.
  List<Map<String, String>> readWorksheet(
    Excel excel,
    String worksheetName,
  ) {
    final sheet = excel.tables[worksheetName];

    if (sheet == null || sheet.rows.length < 2) {
      return [];
    }

    final rows = sheet.rows;

    final fileHeaders = rows.first
        .map((cell) => cell?.value?.toString().trim() ?? '')
        .toList();

    final records = <Map<String, String>>[];

    for (final row in rows.skip(1)) {
      final record = <String, String>{};

      for (int i = 0; i < fileHeaders.length; i++) {
        final header = fileHeaders[i];

        if (header.isEmpty) continue;

        record[header] =
            i < row.length ? row[i]?.value?.toString() ?? '' : '';
      }

      if (record.values.any(
        (value) => value.trim().isNotEmpty,
      )) {
        records.add(record);
      }
    }

    return records;
  }

  // Import scheduling worksheet.
  void importSchedulingRecords(List<Map<String, String>> records) {
    for (final record in records) {
      final orderNumber = getField(
        record,
        ['Sales Order Number', 'Sales Order No', 'Order Number'],
      ).trim();

      if (orderNumber.isEmpty) continue;

      schedulingRecords[orderNumber] = {
        'Planned Start Date': getField(
          record,
          ['Planned Start Date'],
        ),
        'Planned Completion Date': getField(
          record,
          ['Planned Completion Date'],
        ),
        'Scheduling Status': getField(
          record,
          ['Scheduling Status', 'Status'],
        ).trim().isEmpty
            ? 'Unscheduled'
            : getField(
                record,
                ['Scheduling Status', 'Status'],
              ).trim(),
      };
    }
  }

  // Upload Excel files.
  Future<void> _pickExcelFile() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xlsx'],
        withData: true,
        allowMultiple: true,
      );

      if (result == null) return;

      int uploadedCount = 0;

      for (final file in result.files) {
        final Uint8List? bytes = file.bytes;

        if (bytes == null) continue;

        Excel excel;

        try {
          excel = Excel.decodeBytes(bytes);
        } catch (e) {
          debugPrint('Excel decoding failed: $e');

          if (!mounted) return;

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Unable to read ${file.name}: $e'),
            ),
          );

          continue;
        }

        // Read Sales_Orders worksheet.
        // Fallback to the first worksheet if it does not exist.
        String? salesSheetName;

        for (final sheetName in excel.tables.keys) {
          if (sheetName.toLowerCase() == 'sales_orders') {
            salesSheetName = sheetName;
            break;
          }
        }

        salesSheetName ??= excel.tables.keys.firstOrNull;

        if (salesSheetName == null) continue;

        final salesRecords = readWorksheet(
          excel,
          salesSheetName,
        );

        if (salesRecords.isEmpty) continue;

        // Add sales order records.
        for (final record in salesRecords) {
          for (final header in record.keys) {
            if (!headers.contains(header)) {
              headers.add(header);
            }
          }

          allRecords.add(record);
        }

        // Read Scheduling worksheet separately.
        String? schedulingSheetName;

        for (final sheetName in excel.tables.keys) {
          if (sheetName.toLowerCase() == 'scheduling') {
            schedulingSheetName = sheetName;
            break;
          }
        }

        if (schedulingSheetName != null) {
          final scheduleData = readWorksheet(
            excel,
            schedulingSheetName,
          );

          importSchedulingRecords(scheduleData);
        }

        uploadedFiles.add(file.name);
        uploadedCount++;
      }

      if (!mounted) return;

      setState(() {});

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            uploadedCount > 0
                ? '$uploadedCount Excel file(s) uploaded successfully'
                : 'No valid sales order records found',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }

  // Group line items by Sales Order Number.
  List<Map<String, dynamic>> get groupedSalesOrders {
    final Map<String, List<Map<String, String>>> grouped = {};

    for (final record in allRecords) {
      final orderNumber = getField(
        record,
        ['Sales Order Number', 'Sales Order No', 'Order Number'],
      ).trim();

      if (orderNumber.isEmpty) continue;

      grouped.putIfAbsent(orderNumber, () => []);
      grouped[orderNumber]!.add(record);
    }

    final orders = <Map<String, dynamic>>[];

    grouped.forEach((orderNumber, items) {
      final firstItem = items.first;

      double totalQuantity = 0;

      for (final item in items) {
        totalQuantity += parseQuantity(
          getField(item, ['Quantity', 'Order Quantity']),
        );
      }

      final schedule = schedulingRecords[orderNumber] ?? {};

      orders.add({
        'orderNumber': orderNumber,
        'customerName': getField(
          firstItem,
          ['Customer Name', 'Customer'],
        ),
        'orderDate': getField(firstItem, ['Order Date']),
        'dueDate': getField(firstItem, ['Due Date']),
        'orderStatus': getField(
          firstItem,
          ['Order Status', 'Status'],
        ),
        'totalQuantity': totalQuantity,
        'items': items,
        'plannedStartDate':
            schedule['Planned Start Date'] ?? '',
        'plannedCompletionDate':
            schedule['Planned Completion Date'] ?? '',
        'schedulingStatus':
            schedule['Scheduling Status'] ?? 'Unscheduled',
      });
    });

    return orders;
  }

  // Search original records.
  List<Map<String, String>> get filteredRecords {
    final query = searchController.text.trim().toLowerCase();

    if (query.isEmpty) return allRecords;

    return allRecords.where((record) {
      return record.values.any(
        (value) => value.toLowerCase().contains(query),
      );
    }).toList();
  }

  // Search grouped orders.
  List<Map<String, dynamic>> get filteredSalesOrders {
    final query = searchController.text.trim().toLowerCase();

    if (query.isEmpty) return groupedSalesOrders;

    return groupedSalesOrders.where((order) {
      return order['orderNumber']
                  .toString()
                  .toLowerCase()
                  .contains(query) ||
          order['customerName']
                  .toString()
                  .toLowerCase()
                  .contains(query) ||
          order['schedulingStatus']
                  .toString()
                  .toLowerCase()
                  .contains(query);
    }).toList();
  }

  // Identify unscheduled orders.
  List<Map<String, dynamic>> get unscheduledOrders {
    return groupedSalesOrders.where((order) {
      return order['schedulingStatus']
          .toString()
          .toLowerCase() == 'unscheduled';
    }).toList();
  }

  List<Map<String, dynamic>> get filteredUnscheduledOrders {
    final query = searchController.text.trim().toLowerCase();

    if (query.isEmpty) return unscheduledOrders;

    return unscheduledOrders.where((order) {
      return order['orderNumber']
                  .toString()
                  .toLowerCase()
                  .contains(query) ||
          order['customerName']
                  .toString()
                  .toLowerCase()
                  .contains(query);
    }).toList();
  }

  // Show sales order details.
  void showOrderDetails(Map<String, dynamic> order) {
    final items =
        order['items'] as List<Map<String, String>>;

    showDialog(
      context: context,
      builder: (context) {
        return Dialog(
          insetPadding: const EdgeInsets.all(16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: 900,
              maxHeight: 650,
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Sales Order Details',
                          style: TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),

                  const Divider(),

                  Text(
                    'Order Number: ${order['orderNumber']}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),

                  const SizedBox(height: 10),

                  Text('Customer: ${order['customerName']}'),
                  Text('Order Date: ${order['orderDate']}'),
                  Text('Due Date: ${order['dueDate']}'),
                  Text('Order Status: ${order['orderStatus']}'),
                  Text('Total Quantity: ${order['totalQuantity']}'),

                  const SizedBox(height: 8),

                  Text(
                    'Scheduling Status: ${order['schedulingStatus']}',
                  ),
                  Text(
                    'Planned Start: ${order['plannedStartDate']}',
                  ),
                  Text(
                    'Planned Completion: ${order['plannedCompletionDate']}',
                  ),

                  const SizedBox(height: 15),

                  const Text(
                    'Order Line Items',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 10),

                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: SingleChildScrollView(
                        child: DataTable(
                          columns: const [
                            DataColumn(label: Text('Item Code')),
                            DataColumn(label: Text('Description')),
                            DataColumn(label: Text('Quantity')),
                            DataColumn(label: Text('UOM')),
                            DataColumn(label: Text('Required Delivery')),
                          ],
                          rows: items.map((item) {
                            return DataRow(
                              cells: [
                                DataCell(
                                  Text(getField(item, ['Item Code'])),
                                ),
                                DataCell(
                                  Text(getField(
                                    item,
                                    ['Item Description', 'Description'],
                                  )),
                                ),
                                DataCell(
                                  Text(getField(item, ['Quantity'])),
                                ),
                                DataCell(
                                  Text(getField(
                                    item,
                                    ['Unit of Measure', 'UOM'],
                                  )),
                                ),
                                DataCell(
                                  Text(getField(
                                    item,
                                    [
                                      'Required Delivery Date',
                                      'Delivery Date',
                                    ],
                                  )),
                                ),
                              ],
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // Convert a date string into DateTime.
  DateTime? parseDate(String value) {
    if (value.trim().isEmpty) return null;

    return DateTime.tryParse(value.trim());
  }

  // Format date as yyyy-MM-dd.
  String formatDate(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');

    return '${date.year}-$month-$day';
  }

  // Schedule an order.
  Future<void> scheduleOrder(
    Map<String, dynamic> order,
  ) async {
    DateTime? startDate = parseDate(
      order['plannedStartDate'].toString(),
    );

    DateTime? completionDate = parseDate(
      order['plannedCompletionDate'].toString(),
    );

    startDate ??= DateTime.now();
    completionDate ??= DateTime.now().add(
      const Duration(days: 1),
    );

    String selectedStatus = 'Scheduled';

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(
                'Schedule ${order['orderNumber']}',
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Planned Start Date'),

                    const SizedBox(height: 6),

                    OutlinedButton.icon(
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: dialogContext,
                          initialDate: startDate!,
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2100),
                        );

                        if (picked != null) {
                          setDialogState(() {
                            startDate = picked;
                          });
                        }
                      },
                      icon: const Icon(Icons.calendar_today),
                      label: Text(formatDate(startDate!)),
                    ),

                    const SizedBox(height: 15),

                    const Text('Planned Completion Date'),

                    const SizedBox(height: 6),

                    OutlinedButton.icon(
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: dialogContext,
                          initialDate: completionDate!,
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2100),
                        );

                        if (picked != null) {
                          setDialogState(() {
                            completionDate = picked;
                          });
                        }
                      },
                      icon: const Icon(Icons.calendar_today),
                      label: Text(formatDate(completionDate!)),
                    ),

                    const SizedBox(height: 15),

                    const Text('Scheduling Status'),

                    const SizedBox(height: 6),

                    DropdownButtonFormField<String>(
                      value: selectedStatus,
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        'Scheduled',
                        'In Progress',
                        'Completed',
                      ].map((status) {
                        return DropdownMenuItem(
                          value: status,
                          child: Text(status),
                        );
                      }).toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setDialogState(() {
                            selectedStatus = value;
                          });
                        }
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.pop(dialogContext, false);
                  },
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () {
                    Navigator.pop(dialogContext, true);
                  },
                  child: const Text('Save Schedule'),
                ),
              ],
            );
          },
        );
      },
    );

    if (result != true) return;

    if (completionDate!.isBefore(startDate!)) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Completion date cannot be before the start date.',
          ),
        ),
      );

      return;
    }

    final orderNumber = order['orderNumber'].toString();

    setState(() {
      schedulingRecords[orderNumber] = {
        'Planned Start Date': formatDate(startDate!),
        'Planned Completion Date': formatDate(completionDate!),
        'Scheduling Status': selectedStatus,
      };
    });

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '$orderNumber updated to $selectedStatus',
        ),
      ),
    );
  }

  // Display all uploaded records.
  Widget buildViewAllTable({bool showSearch = true}) {
    final records = filteredRecords;

    if (allRecords.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: Center(
            child: Text('No uploaded records found.'),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showSearch) ...[
          searchField('Search uploaded records...'),
          const SizedBox(height: 15),
        ],

        Text(
          'Showing ${records.length} of ${allRecords.length} records',
          style: const TextStyle(color: Colors.grey),
        ),

        const SizedBox(height: 12),

        if (records.isEmpty)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Text('No matching records found.'),
            ),
          )
        else
          Card(
            clipBehavior: Clip.antiAlias,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingRowColor: WidgetStateProperty.all(
                  Colors.deepPurple.shade50,
                ),
                border: TableBorder.all(
                  color: Colors.grey.shade300,
                ),
                columns: [
                  const DataColumn(label: Text('SL NO')),
                  ...headers.map(
                    (header) => DataColumn(
                      label: Text(
                        header,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
                rows: List.generate(records.length, (index) {
                  final record = records[index];

                  return DataRow(
                    cells: [
                      DataCell(Text('${index + 1}')),
                      ...headers.map(
                        (header) => DataCell(
                          Text(record[header] ?? ''),
                        ),
                      ),
                    ],
                  );
                }),
              ),
            ),
          ),
      ],
    );
  }

  // Common search field.
  Widget searchField(String hint) {
    return TextField(
      controller: searchController,
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: const Icon(Icons.search),
        suffixIcon: searchController.text.isNotEmpty
            ? IconButton(
                icon: const Icon(Icons.clear),
                onPressed: () {
                  searchController.clear();
                  setState(() {});
                },
              )
            : null,
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  // Sales orders section.
  Widget buildSalesOrders() {
    final orders = filteredSalesOrders;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Sales Order Management',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),

        const SizedBox(height: 15),

        Row(
          children: [
            Expanded(
              child: _buildSummaryCard(
                'Total Orders',
                groupedSalesOrders.length.toString(),
                Icons.shopping_cart,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildSummaryCard(
                'Total Line Items',
                allRecords.length.toString(),
                Icons.list_alt,
              ),
            ),
          ],
        ),

        const SizedBox(height: 20),

        searchField('Search order number or customer...'),

        const SizedBox(height: 15),

        Card(
          clipBehavior: Clip.antiAlias,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowColor: WidgetStateProperty.all(
                Colors.deepPurple.shade50,
              ),
              columns: const [
                DataColumn(label: Text('Order Number')),
                DataColumn(label: Text('Customer')),
                DataColumn(label: Text('Order Date')),
                DataColumn(label: Text('Due Date')),
                DataColumn(label: Text('Order Status')),
                DataColumn(label: Text('Scheduling Status')),
                DataColumn(label: Text('Total Quantity')),
                DataColumn(label: Text('Action')),
              ],
              rows: orders.map((order) {
                return DataRow(
                  cells: [
                    DataCell(Text(order['orderNumber'].toString())),
                    DataCell(Text(order['customerName'].toString())),
                    DataCell(Text(order['orderDate'].toString())),
                    DataCell(Text(order['dueDate'].toString())),
                    DataCell(Text(order['orderStatus'].toString())),
                    DataCell(
                      Text(order['schedulingStatus'].toString()),
                    ),
                    DataCell(
                      Text(order['totalQuantity'].toString()),
                    ),
                    DataCell(
                      ElevatedButton(
                        onPressed: () => showOrderDetails(order),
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

  // Unscheduled orders section.
  Widget buildUnscheduledOrders() {
    final orders = filteredUnscheduledOrders;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Unscheduled Orders',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),

        const SizedBox(height: 8),

        const Text(
          'Sales orders that do not have an assigned production schedule.',
          style: TextStyle(color: Colors.grey),
        ),

        const SizedBox(height: 18),

        Row(
          children: [
            Expanded(
              child: _buildSummaryCard(
                'Unscheduled Orders',
                unscheduledOrders.length.toString(),
                Icons.pending_actions,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildSummaryCard(
                'Total Orders',
                groupedSalesOrders.length.toString(),
                Icons.shopping_cart,
              ),
            ),
          ],
        ),

        const SizedBox(height: 20),

        searchField('Search unscheduled orders...'),

        const SizedBox(height: 15),

        Text(
          'Showing ${orders.length} unscheduled orders',
          style: const TextStyle(
            color: Colors.grey,
            fontWeight: FontWeight.w500,
          ),
        ),

        const SizedBox(height: 12),

        if (orders.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(25),
              child: Center(
                child: Text(
                  'No unscheduled orders found.',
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
                headingRowColor: WidgetStateProperty.all(
                  Colors.deepPurple.shade50,
                ),
                columns: const [
                  DataColumn(label: Text('Order Number')),
                  DataColumn(label: Text('Customer')),
                  DataColumn(label: Text('Order Date')),
                  DataColumn(label: Text('Due Date')),
                  DataColumn(label: Text('Total Quantity')),
                  DataColumn(label: Text('Action')),
                ],
                rows: orders.map((order) {
                  return DataRow(
                    cells: [
                      DataCell(
                        Text(order['orderNumber'].toString()),
                      ),
                      DataCell(
                        Text(order['customerName'].toString()),
                      ),
                      DataCell(
                        Text(order['orderDate'].toString()),
                      ),
                      DataCell(
                        Text(order['dueDate'].toString()),
                      ),
                      DataCell(
                        Text(order['totalQuantity'].toString()),
                      ),
                      DataCell(
                        Row(
                          children: [
                            TextButton(
                              onPressed: () {
                                showOrderDetails(order);
                              },
                              child: const Text('Details'),
                            ),
                            const SizedBox(width: 5),
                            ElevatedButton(
                              onPressed: () {
                                scheduleOrder(order);
                              },
                              child: const Text('Schedule'),
                            ),
                          ],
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

  // Coming soon sections.
  Widget buildComingSoon(String title) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: Text(
            '$title - Coming Soon',
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'Hello, Afal 👋',
          style: TextStyle(
            fontSize: 14,
            color: Colors.grey,
          ),
        ),
      ),

      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: const TextField(
                  decoration: InputDecoration(
                    icon: Icon(Icons.search),
                    hintText: 'Search...',
                    border: InputBorder.none,
                  ),
                ),
              ),

              const SizedBox(height: 28),

              // Category navigation.
              SizedBox(
                height: 45,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: categories.length,
                  itemBuilder: (context, index) {
                    final isSelected = selectedCategory == index;

                    return GestureDetector(
                      onTap: () {
                        setState(() {
                          selectedCategory = index;
                          searchController.clear();
                        });

                        if (index == 0) {
                          _pickExcelFile();
                        }
                      },
                      child: Container(
                        margin: const EdgeInsets.only(right: 10),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? Colors.deepPurple
                              : Colors.white,
                          borderRadius: BorderRadius.circular(25),
                        ),
                        child: Center(
                          child: Text(
                            categories[index],
                            style: TextStyle(
                              color: isSelected
                                  ? Colors.white
                                  : Colors.black87,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),

              const SizedBox(height: 30),

              // View All.
              if (selectedCategory == 1) ...[
                const Text(
                  'All Uploaded Data',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 15),

                Row(
                  children: [
                    Expanded(
                      child: _buildSummaryCard(
                        'Total Files',
                        uploadedFiles.length.toString(),
                        Icons.folder,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildSummaryCard(
                        'Total Records',
                        allRecords.length.toString(),
                        Icons.table_chart,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 20),

                buildViewAllTable(),
              ],

              // Sales Orders.
              if (selectedCategory == 2)
                buildSalesOrders(),

              // Unscheduled Orders.
              if (selectedCategory == 3)
                buildUnscheduledOrders(),

              if (selectedCategory == 4)
  MonthlyProductionScreen(
    orders: groupedSalesOrders,
    selectedMonth: selectedMonth,
    selectedYear: selectedYear,
    onMonthChanged: (month) {
      setState(() {
        selectedMonth = month;
      });
    },
    onYearChanged: (year) {
      setState(() {
        selectedYear = year;
      });
    },
    onViewDetails: showOrderDetails,
  ),

              if (selectedCategory == 5)
  const InventoryManagementScreen(),

              if (selectedCategory == 6)
                buildComingSoon(
                  'Purchase Order Requisition (POR)',
                ),

              // Upload section.
              if (selectedCategory == 0) ...[
                const Text(
                  'Upload Excel Data',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 15),

                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.upload_file,
                          size: 45,
                          color: Colors.deepPurple,
                        ),

                        const SizedBox(height: 12),

                        const Text(
                          'Upload Excel Files',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        const SizedBox(height: 8),

                        const Text(
                          'Select an Excel workbook containing '
                          'Sales_Orders and Scheduling worksheets.',
                        ),

                        const SizedBox(height: 15),

                        ElevatedButton.icon(
                          onPressed: _pickExcelFile,
                          icon: const Icon(Icons.upload),
                          label: const Text('Choose Excel Files'),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 15),

                Text(
                  'Uploaded Files: ${uploadedFiles.length}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 10),

                ...uploadedFiles.map(
                  (file) => ListTile(
                    leading: const Icon(
                      Icons.description,
                      color: Colors.green,
                    ),
                    title: Text(file),
                    dense: true,
                  ),
                ),

                const SizedBox(height: 15),

                buildViewAllTable(showSearch: false),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // Summary cards.
  Widget _buildSummaryCard(
    String title,
    String value,
    IconData icon,
  ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              icon,
              color: Colors.deepPurple,
              size: 25,
            ),
            const SizedBox(height: 10),
            Text(
              title,
              style: const TextStyle(
                color: Colors.grey,
                fontSize: 13,
              ),
            ),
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
}
