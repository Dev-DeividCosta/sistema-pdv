import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/auth/access_control.dart';
import '../../../../core/widgets/list/app_grouped_list_page.dart';
import '../../../../core/widgets/status_tag.dart';
import '../../../city/domain/entities/city.dart';
import '../../../city/domain/utils/city_name_utils.dart';
import '../../../city/presentation/pages/city_form_page.dart';
import '../../../city/presentation/providers/city_form_provider.dart';
import 'itinerary_planning_page.dart';

class ItineraryCitiesPage extends ConsumerWidget {
  final Set<String>? allowedCityIds;

  const ItineraryCitiesPage({super.key, this.allowedCityIds});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final citiesAsync = ref.watch(citiesStreamProvider).whenData(
          (cities) => cities
              .where((c) => c.isActive)
              .where((c) => AccessControl.current.isAdmin ||
                  (allowedCityIds ?? AccessControl.current.cityIds).contains(c.id))
              .toList(),
        );

    return AppGroupedListPage<CityEntity>(
      title: 'Negociar por Cidade',
      appBarColor: AppMenuColors.itinerary,
      searchHint: 'Buscar por nome ou estado...',
      emptyMessage: 'Nenhuma cidade cadastrada para o roteiro.',
      noResultsMessage: 'Nenhuma cidade encontrada para',
      loadingErrorLabel: 'Erro ao carregar cidades',
      itemsAsync: citiesAsync,
      actionLabel: 'Cidade',
      actionBackgroundColor: AppMenuColors.city,
      searchFields: (city) => [city.name, city.state],
      groupKey: (city) => CityNameUtils.groupKey(city.name),
      itemComparator: (first, second) => CityNameUtils.compare(first.name, second.name),
      groupComparator: CityNameUtils.compare,
      onAdd: () => AccessControl.pushIfAllowed(
        context,
        AppPermissions.accessCitiesMenu,
        (_) => const CityFormPage(),
      ),
      itemBuilder: (context, city, index, totalItems) {
        return InkWell(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ItineraryPlanningPage(
                cityId: city.id,
                cityName: '${city.name}/${city.state}',
              ),
            ),
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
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
                        '${city.name}/${city.state}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                        overflow: TextOverflow.ellipsis,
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
