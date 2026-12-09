import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_colors.dart';

import '../../../../core/widgets/list/app_grouped_list_page.dart';
import '../../../../core/widgets/status_tag.dart';
import '../../domain/entities/city.dart';
import '../../domain/utils/city_name_utils.dart';
import '../providers/city_form_provider.dart';
import 'city_form_page.dart';
import 'city_hub_page.dart';

class CityListPage extends ConsumerWidget {
  const CityListPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AppGroupedListPage<CityEntity>(
      title: 'Lista de Cidades',
      appBarColor: AppMenuColors.city,
      searchHint: 'Buscar por nome ou estado...',
      emptyMessage: 'Nenhuma cidade cadastrada.',
      noResultsMessage: 'Nenhuma cidade encontrada para',
      loadingErrorLabel: 'Erro ao carregar cidades',
      itemsAsync: ref.watch(citiesStreamProvider),
      actionLabel: 'Cidade',
      actionBackgroundColor: AppMenuColors.city,
      searchFields: (city) => [city.name, city.state],
      groupKey: (city) => CityNameUtils.groupKey(city.name),
      itemComparator: (first, second) => CityNameUtils.compare(first.name, second.name),
      groupComparator: CityNameUtils.compare,
      onAdd: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const CityFormPage()),
      ),
      itemBuilder: (context, city, index, totalItems) {
        return InkWell(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => CityHubPage(city: city)),
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            decoration: BoxDecoration(
              border: Border(
                bottom: index < totalItems - 1
                    ? BorderSide(color: Colors.grey.withValues(alpha: 0.1))
                    : BorderSide.none,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        city.name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Estado: ${city.state}',
                        style: TextStyle(color: Colors.grey[400], fontSize: 14),
                      ),
                    ],
                  ),
                ),
                StatusTag(
                  text: city.isActive ? 'Ativo' : 'Inativo',
                  color: city.isActive
                      ? const Color(0xFF86C5A6)
                      : Colors.redAccent,
                ),
                const SizedBox(width: 12),
                const Icon(Icons.chevron_right, color: Colors.grey),
              ],
            ),
          ),
        );
      },
    );
  }
}
