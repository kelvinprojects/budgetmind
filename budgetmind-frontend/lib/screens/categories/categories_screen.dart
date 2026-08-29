import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/models.dart';
import '../../providers/category_provider.dart';
import '../../theme/theme.dart';

class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({super.key});

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<CategoryProvider>().fetchCategories();
    });
  }

  void _showAddCategoryDialog() {
    final nameController = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: BudgetMindColors.surface,
          title: const Text('New Category'),
          content: TextField(
            controller: nameController,
            autofocus: true,
            decoration: const InputDecoration(
              hintText: 'e.g. Entertainment, Health, Internet',
              labelText: 'Category Name',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                final name = nameController.text.trim();
                if (name.isNotEmpty) {
                  Navigator.of(ctx).pop();
                  final provider = context.read<CategoryProvider>();
                  await provider.createCategory(name);
                  if (mounted && provider.error != null) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(provider.error!)),
                    );
                  }
                }
              },
              child: const Text('Add'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Categories'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => context.read<CategoryProvider>().fetchCategories(),
          ),
        ],
      ),
      body: Consumer<CategoryProvider>(
        builder: (context, provider, _) {
          if (provider.isLoading && provider.categories.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }

          final defaultCategories = provider.defaultCategories;
          final customCategories = provider.customCategories;

          return RefreshIndicator(
            onRefresh: () => provider.fetchCategories(),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (customCategories.isNotEmpty) ...[
                  Text(
                    'Custom Categories',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 12),
                  ...customCategories.map((cat) => _buildCategoryCard(cat, isCustom: true)),
                  const SizedBox(height: 24),
                ],
                Text(
                  'Standard Categories',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 12),
                if (defaultCategories.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(32),
                    alignment: Alignment.center,
                    child: Text(
                      'No categories found',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  )
                else
                  ...defaultCategories.map((cat) => _buildCategoryCard(cat, isCustom: false)),
              ],
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddCategoryDialog,
        icon: const Icon(Icons.add),
        label: const Text('Add Category'),
      ),
    );
  }

  Widget _buildCategoryCard(Category cat, {required bool isCustom}) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: (isCustom ? BudgetMindColors.accent : BudgetMindColors.primary).withOpacity(0.15),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                isCustom ? Icons.label : Icons.category,
                color: isCustom ? BudgetMindColors.accent : BudgetMindColors.primary,
                size: 20,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                cat.name,
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
            if (isCustom)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: BudgetMindColors.accent.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'Custom',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: BudgetMindColors.accent,
                        fontSize: 10,
                      ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
