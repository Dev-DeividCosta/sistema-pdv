import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../widgets/itinerary_progress_header.dart';
import '../widgets/itinerary_user_tile.dart';
import '../../../customer/presentation/pages/customer_form_page.dart';
import '../../../customer/presentation/pages/customer_hub_page.dart';
import '../../../../core/widgets/forms/form_mode.dart';
import '../../../../core/widgets/navigation/app_app_bar.dart';
import '../../../../core/widgets/navigation/app_navigation_bar.dart';
import '../providers/itinerary_provider.dart';
import '../../domain/entities/itinerary_item.dart';

class ItineraryPlanningPage extends ConsumerStatefulWidget {
  final String cityId;
  final String cityName;

  const ItineraryPlanningPage({
    super.key,
    required this.cityId,
    required this.cityName,
  });

  @override
  ConsumerState<ItineraryPlanningPage> createState() => _ItineraryPlanningPageState();
}

class _ItineraryPlanningPageState extends ConsumerState<ItineraryPlanningPage> {
  final _searchController = TextEditingController();
  String _searchQuery = '';
  List<String>? _localOrderIds;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _confirmResetVisits(List<ItineraryItemEntity> items) {
    final visitedCount = items.where((u) => u.isVisited).length;
    if (visitedCount == 0) return;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF262626),
        title: const Text(
          'Desmarcar todos?',
          style: TextStyle(color: Colors.white, fontSize: 18),
        ),
        content: Text(
          'Você vai voltar os $visitedCount clientes visitados para a lista de pendentes.',
          style: const TextStyle(color: Color(0xFFA0A0A0)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFE2B93B),
              foregroundColor: Colors.black,
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              try {
                await ref.read(itineraryNotifierProvider.notifier).resetAllVisits(widget.cityId);
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Todos os clientes foram desmarcados!'),
                    backgroundColor: Color(0xFF86C5A6),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              } catch (_) {
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Não foi possível desmarcar os clientes.'),
                    backgroundColor: Colors.redAccent,
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            },
            child: const Text('Desmarcar', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  void _addNewClient() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const CustomerFormPage(mode: AppFormMode.create),
      ),
    );
  }

  Future<void> _toggleVisited(ItineraryItemEntity item) async {
    await ref.read(itineraryNotifierProvider.notifier).toggleVisited(item, widget.cityId);
  }

  Future<void> _confirmNewCustomer(ItineraryItemEntity item, int index) async {
    await ref.read(itineraryNotifierProvider.notifier).confirmNewCustomer(item, widget.cityId, index);
  }

  void _moveItem(
    int index,
    int offset,
    List<ItineraryItemEntity> currentList,
  ) {
    final targetIndex = index + offset;
    if (index < 0 ||
        index >= currentList.length ||
        targetIndex < 0 ||
        targetIndex >= currentList.length) {
      return;
    }
    final newList = List<ItineraryItemEntity>.from(currentList);
    final item = newList.removeAt(index);
    newList.insert(targetIndex, item);
    _applyOrder(newList);
  }

  void _reorderItems(
    int oldIndex,
    int newIndex,
    List<ItineraryItemEntity> currentList,
  ) {
    if (oldIndex == newIndex || oldIndex < 0 || oldIndex >= currentList.length) return;
    final newList = List<ItineraryItemEntity>.from(currentList);
    final item = newList.removeAt(oldIndex);
    newList.insert(newIndex.clamp(0, newList.length).toInt(), item);
    _applyOrder(newList);
  }

  void _applyOrder(List<ItineraryItemEntity> items) {
    setState(() {
      _localOrderIds = items.map((item) => item.customer.id).toList();
    });
    unawaited(_persistOrder(items));
  }

  Future<void> _persistOrder(List<ItineraryItemEntity> items) async {
    try {
      await ref.read(itineraryNotifierProvider.notifier).updateFullListOrder(items, widget.cityId);
    } catch (_) {
      if (!mounted) return;
      setState(() => _localOrderIds = null);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Não foi possível salvar a ordem dos clientes.'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final itineraryAsync = ref.watch(itineraryListProvider(widget.cityId));
    final isSaving = ref.watch(itineraryNotifierProvider).isLoading;

    return Scaffold(
      extendBody: true,
      backgroundColor: const Color(0xFF171717),
      appBar: AppAppBar(
        title: widget.cityName,
        backgroundColor: AppMenuColors.itinerary,
      ),
      bottomNavigationBar: AppNavigationBar(
        contextualAction: ContextualActionButton(
          icon: Icons.add,
          label: 'Cliente',
          backgroundColor: AppMenuColors.customer,
          onTap: _addNewClient,
        ),
      ),
      body: itineraryAsync.when(
        loading: () => const Center(child: CircularProgressIndicator(color: AppMenuColors.itinerary)),
        error: (err, stack) => Center(child: Text('Erro: $err', style: const TextStyle(color: Colors.white))),
        data: (items) {
          // O watcher PowerSync inclui alterações sincronizadas do cliente.
          final visibleItems = items.where((item) => item.customer.isActive).toList();
          final savedOrder = _localOrderIds;
          if (savedOrder != null) {
            final ranks = <String, int>{
              for (var index = 0; index < savedOrder.length; index++) savedOrder[index]: index,
            };
            visibleItems.sort((first, second) {
              final firstRank = ranks[first.customer.id];
              final secondRank = ranks[second.customer.id];
              if (firstRank == null) return secondRank == null ? 0 : 1;
              if (secondRank == null) return -1;
              return firstRank.compareTo(secondRank);
            });
          }
          final filteredItems = visibleItems.where((item) {
            final query = _searchQuery;
            return item.customer.name.toLowerCase().contains(query) ||
                (item.customer.nickname ?? '').toLowerCase().contains(query);
          }).toList();
          final visitedCount = visibleItems.where((u) => u.isVisited).length;
          final totalCount = visibleItems.length;

          if (visibleItems.isEmpty) {
            return const Center(
              child: Text(
                'Nenhum cliente encontrado para esta cidade.',
                style: TextStyle(color: Colors.grey)
              )
            );
          }

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 600),
                    child: TextField(
                      controller: _searchController,
                      onChanged: (value) => setState(() => _searchQuery = value.trim().toLowerCase()),
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        hintText: 'Buscar por nome ou apelido...',
                        hintStyle: TextStyle(color: Colors.grey[500]),
                        prefixIcon: const Icon(Icons.search, color: Colors.grey),
                        filled: true,
                        fillColor: const Color(0xFF262626),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                ),
              ),
              ItineraryProgressHeader(
                visitedCount: visitedCount,
                totalCount: totalCount,
                onReset: isSaving ? null : () => _confirmResetVisits(visibleItems),
              ),
              Expanded(
                child: filteredItems.isEmpty
                    ? Center(
                        child: Text(
                          _searchQuery.isEmpty
                              ? 'Nenhum cliente encontrado para esta cidade.'
                              : 'Nenhum cliente encontrado para "$_searchQuery".',
                          style: const TextStyle(color: Colors.grey),
                          textAlign: TextAlign.center,
                        ),
                      )
                    : ListView.builder(
                  padding: const EdgeInsets.only(top: 4.0, bottom: 110.0),
                  itemCount: filteredItems.length,
                  itemBuilder: (context, index) {
                    final item = filteredItems[index];
                    return DragTarget<int>(
                      key: ValueKey(item.customer.id),
                      onWillAcceptWithDetails: (details) =>
                          !isSaving &&
                          _searchQuery.isEmpty &&
                          details.data != index,
                      onAcceptWithDetails: (details) =>
                          _reorderItems(details.data, index, visibleItems),
                      builder: (context, candidateData, rejectedData) {
                        return SizedBox(
                          width: double.infinity,
                          child: Align(
                            alignment: Alignment.topCenter,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 600),
                              child: ItineraryUserTile(
                                index: index,
                                item: item,
                                enableReorder: !isSaving && _searchQuery.isEmpty,
                                onCardTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => CustomerHubPage(
                                        customer: item.customer,
                                        fromItinerary: true,
                                      ),
                                    ),
                                  );
                                },
                                onToggleVisited: isSaving ? () {} : () => _toggleVisited(item),
                                onConfirmNew: isSaving ? () {} : () => _confirmNewCustomer(item, index),
                                onMoveUp: !isSaving && _searchQuery.isEmpty && index > 0
                                    ? () => _moveItem(index, -1, visibleItems)
                                    : null,
                                onMoveDown: !isSaving &&
                                        _searchQuery.isEmpty &&
                                        index < visibleItems.length - 1
                                    ? () => _moveItem(index, 1, visibleItems)
                                    : null,
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}