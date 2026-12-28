import 'package:flutter/material.dart';

class AppCustomerCard extends StatelessWidget {
  final String name;
  final String taxId;
  final String phone;
  final String? pending;
  
  final List<Widget>? topTags;
  
  final Widget? leading;
  
  final Widget? trailing;
  
  final VoidCallback? onTap;
  final bool isVisited;
  final bool isNew;
  final bool showChevron;
  final bool strikeThroughVisited;

  const AppCustomerCard({
    super.key,
    required this.name,
    required this.taxId,
    required this.phone,
    this.pending,
    this.topTags,
    this.leading,
    this.trailing,
    this.onTap,
    this.isVisited = false,
    this.isNew = false,
    this.showChevron = true,
    this.strikeThroughVisited = true,
  });

  @override
  Widget build(BuildContext context) {
    final cardBg = isVisited ? const Color(0xFF1A1A1A) : const Color(0xFF222222);
    final textOpacity = isVisited ? 0.4 : 1.0;
    final hasTags = topTags != null && topTags!.isNotEmpty;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16.0),
        border: isNew
            ? Border.all(color: const Color(0xFFE2B93B).withValues(alpha: 0.5), width: 1.5)
            : isVisited
                ? Border.all(color: const Color(0xFF86C5A6).withValues(alpha: 0.2), width: 1)
                : null,
        boxShadow: isVisited
            ? []
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.4),
                  blurRadius: 6,
                  offset: const Offset(0, 3),
                ),
              ],
      ),
      child: Material(
        color: cardBg,
        borderRadius: BorderRadius.circular(16.0),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.only(left: 4.0, right: 12.0, top: 8.0, bottom: 8.0),
            child: Row(
              children: [
                if (leading != null) ...[
                  leading!,
                  const SizedBox(width: 8),
                ],

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (hasTags) ...[
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: topTags!,
                        ),
                        const SizedBox(height: 4),
                      ],

                      Opacity(
                        opacity: textOpacity,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              name,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w500,
                                decoration: isVisited && strikeThroughVisited
                                    ? TextDecoration.lineThrough
                                    : null,
                                decorationColor: Colors.grey.shade600,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 4),
                            if (pending == null)
                              Text(
                                'CPF: $taxId',
                                style: TextStyle(
                                  color: Colors.grey.shade400,
                                  fontSize: 11,
                                ),
                                overflow: TextOverflow.ellipsis,
                              )
                            else
                              ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 210),
                                child: Container(
                                  margin: const EdgeInsets.only(top: 2),
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: (pending == 'Em dia'
                                            ? const Color(0xFF86C5A6)
                                            : pending == 'Sem compras'
                                                ? const Color(0xFF7DB6D8)
                                                : const Color(0xFFE2B93B))
                                        .withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(7),
                                    border: Border.all(
                                      color: (pending == 'Em dia'
                                              ? const Color(0xFF86C5A6)
                                              : pending == 'Sem compras'
                                                  ? const Color(0xFF7DB6D8)
                                                  : const Color(0xFFE2B93B))
                                          .withValues(alpha: 0.45),
                                    ),
                                  ),
                                  child: Text(
                                    pending!,
                                    maxLines: 1,
                                    softWrap: false,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: pending == 'Em dia'
                                          ? const Color(0xFF9EE0BA)
                                          : pending == 'Sem compras'
                                              ? const Color(0xFF9BD5F4)
                                              : const Color(0xFFFFD86B),
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            if (pending == null) ...[
                              const SizedBox(height: 1),
                              Text(
                                'Tel: $phone',
                                style: TextStyle(
                                  color: Colors.grey.shade400,
                                  fontSize: 11,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                if (showChevron) ...[
                  const SizedBox(width: 8),
                  Icon(
                    Icons.chevron_right,
                    color: Colors.grey.shade700,
                    size: 18,
                  ),
                ],
                if (trailing != null) ...[
                  const SizedBox(width: 4),
                  trailing!,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
