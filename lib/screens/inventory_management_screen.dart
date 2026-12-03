
import 'package:flutter/material.dart';

class InventoryManagementScreen extends StatefulWidget {
  const InventoryManagementScreen({super.key});

  @override
  State<InventoryManagementScreen> createState() =>
      _InventoryManagementScreenState();
}

class _InventoryManagementScreenState
    extends State<InventoryManagementScreen> {
  final List<Map<String, dynamic>> inventory = [];

  final TextEditingController searchController = TextEditingController();

  String searchText = '';
  String filter = 'All';

  List<Map<String, dynamic>> get filteredInventory {
    return inventory.where((item) {
      final matchesSearch =
          item['code'].toString().toLowerCase().contains(searchText) ||
          item['description'].toString().toLowerCase().contains(searchText);

      final isLowStock =
          (item['quantity'] as num) <= (item['minimum'] as num);

      final matchesFilter = filter == 'All' ||
          (filter == 'Low Stock' && isLowStock) ||
          (filter == 'Available' && !isLowStock);

      return matchesSearch && matchesFilter;
    }).toList();
  }

  int get lowStockCount {
    return inventory.where((item) {
      return (item['quantity'] as num) <= (item['minimum'] as num);
    }).length;
  }

  void showItemDialog({Map<String, dynamic>? existingItem}) {
    final isEditing = existingItem != null;

    final codeController = TextEditingController(
      text: existingItem?['code']?.toString() ?? '',
    );
    final descriptionController = TextEditingController(
      text: existingItem?['description']?.toString() ?? '',
    );
    final quantityController = TextEditingController(
      text: existingItem?['quantity']?.toString() ?? '',
    );
    final minimumController = TextEditingController(
      text: existingItem?['minimum']?.toString() ?? '',
    );
    final uomController = TextEditingController(
      text: existingItem?['uom']?.toString() ?? '',
    );

    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(isEditing ? 'Edit Inventory Item' : 'Add Inventory Item'),
          content: SizedBox(
            width: 450,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: codeController,
                      decoration: const InputDecoration(
                        labelText: 'Item Code',
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Enter item code';
                        }

                        final duplicate = inventory.any((item) =>
                            item['code'].toString().toLowerCase() ==
                                value.trim().toLowerCase() &&
                            item != existingItem);

                        if (duplicate) return 'Item code already exists';
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: descriptionController,
                      decoration: const InputDecoration(
                        labelText: 'Item Description',
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                              ? 'Enter description'
                              : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: quantityController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Available Quantity',
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) {
                        final number = num.tryParse(value ?? '');
                        if (number == null || number < 0) {
                          return 'Enter a valid quantity';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: minimumController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Minimum Stock Level',
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) {
                        final number = num.tryParse(value ?? '');
                        if (number == null || number < 0) {
                          return 'Enter a valid minimum level';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: uomController,
                      decoration: const InputDecoration(
                        labelText: 'Unit of Measurement (UOM)',
                        hintText: 'Example: Nos, Kg, Meter',
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                              ? 'Enter UOM'
                              : null,
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                if (!formKey.currentState!.validate()) return;

                final item = <String, dynamic>{
                  'code': codeController.text.trim(),
                  'description': descriptionController.text.trim(),
                  'quantity': num.parse(quantityController.text),
                  'minimum': num.parse(minimumController.text),
                  'uom': uomController.text.trim(),
                };

                setState(() {
                  if (isEditing) {
                    final index = inventory.indexOf(existingItem);
                    if (index != -1) inventory[index] = item;
                  } else {
                    inventory.add(item);
                  }
                });

                Navigator.pop(dialogContext);
              },
              child: Text(isEditing ? 'Update' : 'Save Item'),
            ),
          ],
        );
      },
    ).then((_) {
      codeController.dispose();
      descriptionController.dispose();
      quantityController.dispose();
      minimumController.dispose();
      uomController.dispose();
    });
  }

  void deleteItem(Map<String, dynamic> item) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Inventory Item'),
        content: Text('Delete ${item['code']} from inventory?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              setState(() {
                inventory.remove(item);
              });
              Navigator.pop(dialogContext);
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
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

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final items = filteredInventory;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Inventory Management',
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        const Text(
          'Manage materials, available quantities and minimum stock levels.',
          style: TextStyle(color: Colors.grey),
        ),
        const SizedBox(height: 18),

        Row(
          children: [
            Expanded(
              child: summaryCard(
                'Total Items',
                inventory.length.toString(),
                Icons.inventory_2,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: summaryCard(
                'Low Stock',
                lowStockCount.toString(),
                Icons.warning_amber,
              ),
            ),
          ],
        ),

        const SizedBox(height: 18),

        Wrap(
          spacing: 12,
          runSpacing: 10,
          children: [
            ElevatedButton.icon(
              onPressed: () => showItemDialog(),
              icon: const Icon(Icons.add),
              label: const Text('Add Inventory Item'),
            ),
            SizedBox(
              width: 180,
              child: DropdownButtonFormField<String>(
                value: filter,
                decoration: const InputDecoration(
                  labelText: 'Filter',
                  border: OutlineInputBorder(),
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                ),
                items: const [
                  DropdownMenuItem(value: 'All', child: Text('All Items')),
                  DropdownMenuItem(value: 'Low Stock', child: Text('Low Stock')),
                  DropdownMenuItem(value: 'Available', child: Text('Available')),
                ],
                onChanged: (value) {
                  if (value != null) {
                    setState(() => filter = value);
                  }
                },
              ),
            ),
          ],
        ),

        const SizedBox(height: 15),

        TextField(
          controller: searchController,
          decoration: InputDecoration(
            hintText: 'Search item code or description...',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: IconButton(
              icon: const Icon(Icons.clear),
              onPressed: () {
                searchController.clear();
                setState(() => searchText = '');
              },
            ),
            border: const OutlineInputBorder(),
          ),
          onChanged: (value) {
            setState(() {
              searchText = value.toLowerCase().trim();
            });
          },
        ),

        const SizedBox(height: 15),

        const Text(
          'Inventory Items',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 10),

        if (items.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(25),
              child: Center(
                child: Text('No inventory items found. Add an item to begin.'),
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
                  DataColumn(label: Text('Item Code')),
                  DataColumn(label: Text('Description')),
                  DataColumn(label: Text('Available Qty')),
                  DataColumn(label: Text('Minimum Qty')),
                  DataColumn(label: Text('UOM')),
                  DataColumn(label: Text('Stock Status')),
                  DataColumn(label: Text('Actions')),
                ],
                rows: items.map((item) {
                  final quantity = item['quantity'] as num;
                  final minimum = item['minimum'] as num;
                  final isLowStock = quantity <= minimum;

                  return DataRow(
                    cells: [
                      DataCell(Text(item['code'].toString())),
                      DataCell(Text(item['description'].toString())),
                      DataCell(Text(quantity.toString())),
                      DataCell(Text(minimum.toString())),
                      DataCell(Text(item['uom'].toString())),
                      DataCell(
                        Text(
                          isLowStock ? 'Low Stock' : 'Available',
                          style: TextStyle(
                            color: isLowStock ? Colors.red : Colors.green,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      DataCell(
                        Row(
                          children: [
                            IconButton(
                              tooltip: 'Edit',
                              icon: const Icon(Icons.edit, color: Colors.blue),
                              onPressed: () =>
                                  showItemDialog(existingItem: item),
                            ),
                            IconButton(
                              tooltip: 'Delete',
                              icon: const Icon(Icons.delete, color: Colors.red),
                              onPressed: () => deleteItem(item),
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
}
