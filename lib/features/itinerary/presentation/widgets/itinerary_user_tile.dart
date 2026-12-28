import 'package:flutter/material.dart';
import '../../../../core/widgets/cards/app_customer_card.dart';
import '../../domain/entities/itinerary_item.dart';
import 'status_tag.dart';

class ItineraryUserTile extends StatefulWidget {
  final int index;
  final ItineraryItemEntity item;
  final VoidCallback onToggleVisited;
  final VoidCallback onConfirmNew;
  final bool enableReorder;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;
  final VoidCallback? onCardTap;

  const ItineraryUserTile({
    super.key,
    required this.index,
    required this.item,
    required this.onToggleVisited,
    required this.onConfirmNew,
    this.enableReorder = true,
    this.onMoveUp,
    this.onMoveDown,
    this.onCardTap,
  });

  @override
  State<ItineraryUserTile> createState() => _ItineraryUserTileState();
}

class _ItineraryUserTileState extends State<ItineraryUserTile> {
  final GlobalKey _cardKey = GlobalKey();
  bool _isDragging = false;

  @override
  void didUpdateWidget(covariant ItineraryUserTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enableReorder && _isDragging) {
      _isDragging = false;
    }
  }

  void _setDragging(bool value) {
    if (!mounted || _isDragging == value) return;
    setState(() => _isDragging = value);
  }

  /// Mantém o card flutuante alinhado à posição exata do card original,
  /// mesmo quando o arraste começa pela alça na direita.
  Offset _cardAnchorStrategy(
    Draggable<Object> draggable,
    BuildContext context,
    Offset position,
  ) {
    final cardBox = _cardKey.currentContext?.findRenderObject() as RenderBox?;
    if (cardBox != null && cardBox.hasSize) {
      return cardBox.globalToLocal(position);
    }
    return pointerDragAnchorStrategy(draggable, context, position);
  }

  /// Reaproveitando a mesma lógica de formatação de CPF da página de clientes.
  String _formatTaxId(String? taxId) {
    if (taxId == null || taxId.trim().isEmpty) return 'Não informado';
    final clean = taxId.replaceAll(RegExp(r'\D'), '');
    if (clean.length == 11) {
      return '${clean.substring(0, 3)}.${clean.substring(3, 6)}.${clean.substring(6, 9)}-${clean.substring(9)}';
    }
    return taxId;
  }

  Widget _buildHandleIcon({required Color color}) {
    return MetaData(
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Icon(
          Icons.drag_handle,
          color: color,
          size: 22,
        ),
      ),
    );
  }

  Widget _buildDragHandle({
    required bool useTouchDrag,
    required Widget feedback,
  }) {
    final activeColor =
        widget.enableReorder ? const Color(0xFF86C5A6) : Colors.grey;

    final dragHandleChild = MouseRegion(
      cursor: !widget.enableReorder
          ? SystemMouseCursors.basic
          : (_isDragging
              ? SystemMouseCursors.grabbing
              : SystemMouseCursors.grab),
      child: _buildHandleIcon(color: activeColor),
    );

    final childWhenDragging = _buildHandleIcon(color: Colors.grey);

    if (useTouchDrag) {
      return LongPressDraggable<int>(
        data: widget.index,
        axis: Axis.vertical,
        delay: const Duration(milliseconds: 150),
        maxSimultaneousDrags: widget.enableReorder ? 1 : 0,
        dragAnchorStrategy: _cardAnchorStrategy,
        onDragStarted: () => _setDragging(true),
        onDragEnd: (_) => _setDragging(false),
        feedback: feedback,
        childWhenDragging: childWhenDragging,
        child: dragHandleChild,
      );
    }

    return Draggable<int>(
      data: widget.index,
      axis: Axis.vertical,
      affinity: Axis.vertical,
      maxSimultaneousDrags: widget.enableReorder ? 1 : 0,
      dragAnchorStrategy: _cardAnchorStrategy,
      onDragStarted: () => _setDragging(true),
      onDragEnd: (_) => _setDragging(false),
      feedback: feedback,
      childWhenDragging: childWhenDragging,
      child: dragHandleChild,
    );
  }

  Widget _buildCard({
    required String displayName,
    required String phone,
    required bool isVisited,
    required bool isNew,
    required double textOpacity,
    required bool isFeedback,
    Widget? dragHandle,
  }) {
    final statusTag = StatusTag(
      text: 'Novo',
      color: const Color(0xFFE2B93B),
      icon: Icons.check,
      onTap: widget.onConfirmNew,
    );

    return AppCustomerCard(
      name: displayName,
      taxId: _formatTaxId(widget.item.customer.taxId),
      phone: phone,
      pending: _formatPending(widget.item),
      isVisited: isVisited,
      isNew: isNew,
      strikeThroughVisited: false,
      showChevron: false,
      onTap: isFeedback ? null : widget.onCardTap,

      // -- TAGS SUPERIORES --
      topTags: [
        if (isNew) ...[
          if (isFeedback)
            statusTag
          else
            Tooltip(
              message: 'Confirmar posição na lista',
              child: statusTag,
            ),
          const SizedBox(width: 6),
        ],
      ],

      // -- ESQUERDA (Botão de check + Ordem numérica) --
      leading: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            onPressed: widget.onToggleVisited,
            tooltip: isFeedback
                ? null
                : (isVisited
                    ? 'Desmarcar como visitado'
                    : 'Marcar como visitado'),
            icon: Icon(
              isVisited
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_unchecked_rounded,
              color:
                  isVisited ? const Color(0xFF86C5A6) : Colors.grey.shade600,
              size: 28,
            ),
            padding: const EdgeInsets.all(12),
            constraints: const BoxConstraints(),
            visualDensity: VisualDensity.compact,
          ),
          SizedBox(
            width: 22,
            child: Text(
              isNew ? '#' : (widget.index + 1).toString(),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: (isNew
                        ? const Color(0xFFE2B93B)
                        : const Color(0xFF86C5A6))
                    .withValues(alpha: textOpacity),
                fontSize: isNew ? 18 : 15,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),

      // -- DIREITA: subir, alça de arraste, descer --
      trailing: Opacity(
        opacity: textOpacity,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              onPressed: widget.onMoveUp,
              tooltip: isFeedback ? null : 'Mover para cima',
              icon: const Icon(Icons.keyboard_arrow_up),
              iconSize: 20,
              visualDensity: VisualDensity.compact,
              color: const Color(0xFF86C5A6),
              disabledColor: Colors.grey.shade800,
              constraints: const BoxConstraints(minWidth: 28, minHeight: 24),
              padding: EdgeInsets.zero,
            ),
            if (isFeedback)
              _buildHandleIcon(color: const Color(0xFF86C5A6))
            else
              IgnorePointer(
                ignoring: !widget.enableReorder,
                child: dragHandle!,
              ),
            IconButton(
              onPressed: widget.onMoveDown,
              tooltip: isFeedback ? null : 'Mover para baixo',
              icon: const Icon(Icons.keyboard_arrow_down),
              iconSize: 20,
              visualDensity: VisualDensity.compact,
              color: const Color(0xFF86C5A6),
              disabledColor: Colors.grey.shade800,
              constraints: const BoxConstraints(minWidth: 28, minHeight: 24),
              padding: EdgeInsets.zero,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final customer = widget.item.customer;
    final isVisited = widget.item.isVisited;
    final isNew = widget.item.isNew;

    // Resolução do telefone
    final phone = customer.mobilePhone?.isNotEmpty == true
        ? customer.mobilePhone!
        : (customer.landlinePhone?.isNotEmpty == true
            ? customer.landlinePhone!
            : 'Não informado');

    // Resolução do nome/apelido
    final displayName =
        customer.nickname != null && customer.nickname!.isNotEmpty
            ? '${customer.nickname} - ${customer.name}'
            : customer.name;

    final textOpacity = isVisited ? 0.4 : 1.0;
    final platform = Theme.of(context).platform;
    final useTouchDrag = platform == TargetPlatform.android ||
        platform == TargetPlatform.iOS;

    return LayoutBuilder(
      builder: (context, constraints) {
        final feedbackWidth = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width.clamp(1.0, 600.0).toDouble();

        final feedback = _DragFeedbackCard(
          width: feedbackWidth,
          child: _buildCard(
            displayName: displayName,
            phone: phone,
            isVisited: isVisited,
            isNew: isNew,
            textOpacity: textOpacity,
            isFeedback: true,
          ),
        );

        final dragHandle = _buildDragHandle(
          useTouchDrag: useTouchDrag,
          feedback: feedback,
        );

        return AnimatedOpacity(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
          opacity: _isDragging ? 0.25 : 1.0,
          child: KeyedSubtree(
            key: _cardKey,
            child: _buildCard(
              displayName: displayName,
              phone: phone,
              isVisited: isVisited,
              isNew: isNew,
              textOpacity: textOpacity,
              isFeedback: false,
              dragHandle: dragHandle,
            ),
          ),
        );
      },
    );
  }

  String _formatPending(ItineraryItemEntity item) {
    if (item.pendingAmountCents <= 0) return 'Em dia';
    if (item.purchaseCount == 0 || item.pendingReferenceAt == null) {
      return 'Sem compras';
    }
    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);
    final referenceDate = item.pendingReferenceAt!;
    final referenceDay = DateTime(
      referenceDate.year,
      referenceDate.month,
      referenceDate.day,
    );
    final days = todayDate.difference(referenceDay).inDays.clamp(0, 1000000);
    return 'Cobrança há ${days}d';
  }
}

class _DragFeedbackCard extends StatefulWidget {
  final double width;
  final Widget child;

  const _DragFeedbackCard({
    required this.width,
    required this.child,
  });

  @override
  State<_DragFeedbackCard> createState() => _DragFeedbackCardState();
}

class _DragFeedbackCardState extends State<_DragFeedbackCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CurvedAnimation _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 180),
    )..forward();
    _animation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _animation.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        final t = _animation.value;
        return Transform.scale(
          scale: 1.0 + (0.03 * t),
          alignment: Alignment.center,
          child: Opacity(
            opacity: 1.0 - (0.04 * t),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.28 * t),
                    blurRadius: 18 * t,
                    offset: Offset(0, 8 * t),
                  ),
                ],
              ),
              child: child,
            ),
          ),
        );
      },
      child: Material(
        type: MaterialType.transparency,
        child: SizedBox(
          width: widget.width,
          child: IgnorePointer(
            child: widget.child,
          ),
        ),
      ),
    );
  }
}