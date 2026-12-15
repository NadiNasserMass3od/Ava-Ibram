import 'package:flutter/material.dart';

import '../theme.dart';
import '../ui.dart';

/// بحث نص حر + صف فلاتر أفقي بيتسحب — بيتحط فوق قايمة كل تبويب.
class SearchFilterBar extends StatelessWidget {
  const SearchFilterBar({
    super.key,
    required this.controller,
    required this.hint,
    required this.onChanged,
    this.filters = const [],
    this.selected,
    this.onFilter,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;

  /// أسماء الفلاتر، أول واحد «الكل»
  final List<String> filters;
  final String? selected;
  final ValueChanged<String>? onFilter;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          child: ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (context, value, _) => TextField(
              controller: controller,
              onChanged: onChanged,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: hint,
                isDense: true,
                prefixIcon: const Icon(Icons.search, size: 20),
                suffixIcon: value.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'مسح',
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () {
                          controller.clear();
                          onChanged('');
                        },
                      ),
              ),
            ),
          ),
        ),
        if (filters.isNotEmpty)
          SizedBox(
            height: 40,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: filters.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                final name = filters[i];
                final active = name == selected;
                return ChoiceChip(
                  label: Text(name),
                  selected: active,
                  showCheckmark: false,
                  onSelected: (_) => onFilter?.call(name),
                  labelStyle: TextStyle(
                    fontSize: AppFontSize.caption,
                    fontWeight: active ? FontWeight.bold : FontWeight.normal,
                    color: active ? context.scheme.onPrimary : context.scheme.onSurface,
                  ),
                  selectedColor: context.scheme.primary,
                  backgroundColor: context.scheme.surface,
                  side: BorderSide(color: context.hairline),
                );
              },
            ),
          ),
        const SizedBox(height: 4),
      ],
    );
  }
}

/// سطر «مفيش نتايج» بعد البحث/الفلتر
class NoMatches extends StatelessWidget {
  const NoMatches({super.key, this.text = 'مفيش نتايج مطابقة للبحث أو الفلتر'});
  final String text;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 40),
        Icon(Icons.search_off, size: 40, color: context.faintText),
        const SizedBox(height: 8),
        Text(text, textAlign: TextAlign.center, style: TextStyle(color: context.mutedText)),
      ],
    );
  }
}
