import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class AppFormSelectAction {
  final String label;
  final IconData icon;
  final VoidCallback onPressed;
  final Color? backgroundColor;

  const AppFormSelectAction({
    required this.label,
    required this.icon,
    required this.onPressed,
    this.backgroundColor,
  });
}

class AppFormSelectField<T> extends StatelessWidget {
  static const OutlineInputBorder _focusBorder = OutlineInputBorder(
    borderRadius: BorderRadius.all(Radius.circular(8)),
    borderSide: BorderSide(color: Color(0xB310B981), width: 2),
  );

  final String label;
  final T? value;
  final Map<T, String> options;
  final ValueChanged<T?>? onChanged;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final FormFieldValidator<T>? validator;
  final bool readOnly;
  final VoidCallback? onReadOnlyTap;
  final String? sheetTitle;
  final AppFormSelectAction? action;
  final Color? primaryColor;
  final Color? Function(T value)? optionColorBuilder;
  final Set<T> disabledOptions;
  final String? disabledOptionMessage;
  final bool multiSelect;
  final Set<T> selectedValues;
  final ValueChanged<Set<T>>? onMultiChanged;
  final FormFieldValidator<Set<T>>? multiValidator;

  const AppFormSelectField({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    this.onChanged,
    this.textInputAction,
    this.onSubmitted,
    this.validator,
    this.readOnly = false,
    this.onReadOnlyTap,
    this.sheetTitle,
    this.action,
    this.primaryColor,
    this.optionColorBuilder,
    this.disabledOptions = const {},
    this.disabledOptionMessage,
    this.multiSelect = false,
    this.selectedValues = const {},
    this.onMultiChanged,
    this.multiValidator,
  });

  Future<void> _showSingleBottomSheet(
    BuildContext context,
    FormFieldState<T> fieldState, {
    String initialQuery = '',
  }) async {
    final activeColor = primaryColor ?? const Color(0xFFB71C1C);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) => _SingleSelectBottomSheet<T>(
        title: sheetTitle ?? label,
        initialQuery: initialQuery,
        options: options,
        selectedValue: value,
        activeColor: activeColor,
        disabledOptions: disabledOptions,
        disabledOptionMessage: disabledOptionMessage,
        optionColorBuilder: optionColorBuilder,
        onSelected: (selectedValue, selectedLabel, fromKeyboard) {
          onChanged?.call(selectedValue);
          fieldState.didChange(selectedValue);
          Navigator.of(sheetContext).pop();
          if (!fromKeyboard) return;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (onSubmitted != null) {
              onSubmitted!(selectedLabel);
            } else {
              FocusScope.of(context).nextFocus();
            }
          });
        },
      ),
    );
  }

  void _showMultiBottomSheet(
    BuildContext context,
    FormFieldState<Set<T>> fieldState,
  ) {
    final activeColor = primaryColor ?? const Color(0xFFB71C1C);
    final selected = {...selectedValues};

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF383838),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return _sheetContainer(
              context: context,
              title: sheetTitle ?? label,
              headerAction: action == null
                  ? null
                  : Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.pop(context);
                            action!.onPressed();
                          },
                          icon: Icon(action!.icon, size: 18),
                          label: Text(action!.label),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(46),
                            backgroundColor: action!.backgroundColor,
                            foregroundColor: Colors.white,
                            side: action!.backgroundColor != null
                                ? BorderSide.none
                                : BorderSide(
                                    color: Colors.white.withValues(
                                      alpha: 0.35,
                                    ),
                                  ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                      ),
                    ),
              child: Expanded(
                child: Column(
                  children: [
                    Expanded(
                      child: ListView.builder(
                        itemCount: options.length,
                        itemBuilder: (context, index) {
                          final entry = options.entries.elementAt(index);
                          final isSelected = selected.contains(entry.key);
                          final isDisabled = disabledOptions.contains(entry.key);
                          return CheckboxListTile(
                            value: isSelected,
                            activeColor: activeColor,
                            checkColor: Colors.white,
                            controlAffinity: ListTileControlAffinity.trailing,
                            title: Text(
                              entry.value,
                              style: TextStyle(
                                color: isDisabled
                                    ? Colors.orangeAccent
                                    : Colors.white,
                              ),
                            ),
                            subtitle: isDisabled && disabledOptionMessage != null
                                ? Text(
                                    disabledOptionMessage!,
                                    style: const TextStyle(
                                      color: Colors.white54,
                                      fontSize: 12,
                                    ),
                                  )
                                : null,
                            onChanged: isDisabled
                                ? (_) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          disabledOptionMessage ??
                                              'Esta opção não está disponível.',
                                        ),
                                      ),
                                    );
                                  }
                                : (_) {
                                    setSheetState(() {
                                      if (isSelected) {
                                        selected.remove(entry.key);
                                      } else {
                                        selected.add(entry.key);
                                      }
                                    });
                                  },
                          );
                        },
                      ),
                    ),
                    SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                        child: SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: () {
                              final result = Set<T>.unmodifiable(selected);
                              onMultiChanged?.call(result);
                              fieldState.didChange(result);
                              Navigator.pop(context);
                            },
                            style: FilledButton.styleFrom(
                              backgroundColor: activeColor,
                              minimumSize: const Size.fromHeight(46),
                            ),
                            child: Text(
                              selected.isEmpty
                                  ? 'CONFIRMAR'
                                  : 'CONFIRMAR (${selected.length})',
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _sheetContainer({
    required BuildContext context,
    required String title,
    required Widget child,
    Widget? headerAction,
  }) {
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.7,
      ),
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40,
            height: 4,
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(
              color: Colors.white30,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Text(
            title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const Divider(color: Colors.white12),
          ?headerAction,
          child,
        ],
      ),
    );
  }

  String _selectedText() {
    if (selectedValues.isEmpty) return '';
    if (selectedValues.length == 1) {
      return options[selectedValues.first] ?? '';
    }
    return '${selectedValues.length} selecionadas';
  }

  @override
  Widget build(BuildContext context) {
    if (multiSelect) {
      return FormField<Set<T>>(
        initialValue: selectedValues,
        validator: multiValidator,
        builder: (fieldState) {
          return TextField(
            controller: TextEditingController(text: _selectedText()),
            readOnly: true,
            textInputAction: textInputAction,
            onSubmitted: onSubmitted,
            onTap: readOnly
                ? onReadOnlyTap
                : () => _showMultiBottomSheet(context, fieldState),
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              labelText: label,
              labelStyle: const TextStyle(color: Colors.white70),
              filled: true,
              fillColor: readOnly
                  ? Colors.white.withValues(alpha: 0.05)
                  : const Color(0xFF424242),
              errorText: fieldState.errorText,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide.none,
              ),
              focusedBorder: _focusBorder,
              suffixIcon: Icon(
                readOnly ? Icons.lock_outline : Icons.arrow_drop_down,
                color: Colors.white54,
              ),
            ),
          );
        },
      );
    }

    final currentValue = value;
    final selectedText = currentValue != null ? options[currentValue] : '';
    final prefixColor = currentValue != null
        ? optionColorBuilder?.call(currentValue)
        : null;

    return FormField<T>(
      initialValue: value,
      validator: validator,
      builder: (fieldState) {
        return _KeyboardSelectTrigger(
          enabled: !readOnly,
          onOpen: (query) => _showSingleBottomSheet(
            context,
            fieldState,
            initialQuery: query,
          ),
          builder: (open) => TextField(
            controller: TextEditingController(text: selectedText),
            readOnly: true,
            textInputAction: textInputAction,
            onSubmitted: onSubmitted,
            onTap: readOnly
                ? onReadOnlyTap
                : () => open(''),
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              labelText: label,
              labelStyle: const TextStyle(color: Colors.white70),
              filled: true,
              fillColor: readOnly
                  ? Colors.white.withValues(alpha: 0.05)
                  : const Color(0xFF424242),
              errorText: fieldState.errorText,
              prefixIcon: prefixColor == null
                  ? null
                  : Padding(
                      padding: const EdgeInsets.only(left: 12, right: 8),
                      child: Center(
                        widthFactor: 1,
                        child: Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            color: prefixColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide.none,
              ),
              focusedBorder: _focusBorder,
              suffixIcon: Icon(
                readOnly ? Icons.lock_outline : Icons.arrow_drop_down,
                color: Colors.white54,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _KeyboardSelectTrigger extends StatefulWidget {
  final bool enabled;
  final Future<void> Function(String query) onOpen;
  final Widget Function(void Function(String query) open) builder;

  const _KeyboardSelectTrigger({
    required this.enabled,
    required this.onOpen,
    required this.builder,
  });

  @override
  State<_KeyboardSelectTrigger> createState() => _KeyboardSelectTriggerState();
}

class _KeyboardSelectTriggerState extends State<_KeyboardSelectTrigger> {
  bool _isOpen = false;

  void _open(String query) {
    if (!widget.enabled || _isOpen) return;
    _isOpen = true;
    widget.onOpen(query).whenComplete(() {
      if (mounted) _isOpen = false;
    });
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (!widget.enabled || _isOpen || event is! KeyDownEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowDown ||
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      _open('');
      return KeyEventResult.handled;
    }
    final character = event.character;
    if (character != null &&
        character.isNotEmpty &&
        character.codeUnits.every((unit) => unit >= 0x20 && unit != 0x7f)) {
      _open(character);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      onKeyEvent: _handleKeyEvent,
      child: widget.builder(_open),
    );
  }
}

class _SingleSelectBottomSheet<T> extends StatefulWidget {
  final String title;
  final String initialQuery;
  final Map<T, String> options;
  final T? selectedValue;
  final Color activeColor;
  final Set<T> disabledOptions;
  final String? disabledOptionMessage;
  final Color? Function(T value)? optionColorBuilder;
  final void Function(T value, String label, bool fromKeyboard) onSelected;

  const _SingleSelectBottomSheet({
    required this.title,
    required this.initialQuery,
    required this.options,
    required this.selectedValue,
    required this.activeColor,
    required this.disabledOptions,
    required this.disabledOptionMessage,
    required this.optionColorBuilder,
    required this.onSelected,
  });

  @override
  State<_SingleSelectBottomSheet<T>> createState() =>
      _SingleSelectBottomSheetState<T>();
}

class _SingleSelectBottomSheetState<T>
    extends State<_SingleSelectBottomSheet<T>> {
  static const OutlineInputBorder _focusBorder = OutlineInputBorder(
    borderRadius: BorderRadius.all(Radius.circular(8)),
    borderSide: BorderSide(color: Color(0xB310B981), width: 2),
  );

  late final TextEditingController _searchController;
  late final FocusNode _searchFocusNode;
  int _highlightedIndex = -1;

  List<MapEntry<T, String>> get _filteredEntries {
    final query = _searchController.text.trim().toLowerCase();
    return widget.options.entries
        .where((entry) => entry.value.toLowerCase().contains(query))
        .toList();
  }

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(text: widget.initialQuery);
    _searchFocusNode = FocusNode()..onKeyEvent = _handleSearchKeyEvent;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _searchFocusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _searchFocusNode.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _moveHighlight(int direction) {
    final entries = _filteredEntries;
    if (entries.isEmpty) return;
    setState(() {
      var candidate = _highlightedIndex;
      for (var i = 0; i < entries.length; i++) {
        if (candidate < 0) candidate = direction > 0 ? -1 : 0;
        candidate = (candidate + direction + entries.length) % entries.length;
        if (!widget.disabledOptions.contains(entries[candidate].key)) {
          _highlightedIndex = candidate;
          break;
        }
      }
    });
  }

  KeyEventResult _handleSearchKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
      _moveHighlight(1);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
      _moveHighlight(-1);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.numpadEnter) {
      _selectHighlighted(fromKeyboard: true);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _selectHighlighted({bool fromKeyboard = false}) {
    final entries = _filteredEntries;
    if (_highlightedIndex < 0 || _highlightedIndex >= entries.length) {
      if (fromKeyboard && entries.length == 1) {
        _highlightedIndex = 0;
      } else {
        return;
      }
    }
    _select(entries[_highlightedIndex], fromKeyboard: fromKeyboard);
  }

  void _select(MapEntry<T, String> entry, {bool fromKeyboard = false}) {
    if (widget.disabledOptions.contains(entry.key)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.disabledOptionMessage ?? 'Esta opção não está disponível.',
          ),
        ),
      );
      return;
    }
    widget.onSelected(entry.key, entry.value, fromKeyboard);
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final availableHeight = (media.size.height - media.viewInsets.bottom)
        .clamp(0.0, media.size.height)
        .toDouble();
    final entries = _filteredEntries;
    if (_highlightedIndex >= entries.length) _highlightedIndex = -1;

    return AnimatedPadding(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: SizedBox(
        height: availableHeight * 0.82,
        child: Material(
          color: const Color(0xFF383838),
          clipBehavior: Clip.antiAlias,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Column(
                children: [
                  Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: Colors.white30,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Text(
                    widget.title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const Divider(color: Colors.white12),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: TextField(
                      controller: _searchController,
                      focusNode: _searchFocusNode,
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        hintText: 'Digite para buscar',
                        hintStyle: const TextStyle(color: Colors.white54),
                        prefixIcon: const Icon(Icons.search, color: Colors.white54),
                        filled: true,
                        fillColor: const Color(0xFF424242),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide.none,
                        ),
                        focusedBorder: _focusBorder,
                      ),
                      onChanged: (_) => setState(() => _highlightedIndex = -1),
                    ),
                  ),
                  Expanded(
                    child: entries.isEmpty
                        ? const Center(
                            child: Text(
                              'Nenhuma opção encontrada.',
                              style: TextStyle(color: Colors.white70),
                            ),
                          )
                        : ListView.builder(
                            itemCount: entries.length,
                            itemBuilder: (context, index) {
                              final entry = entries[index];
                              final isSelected = entry.key == widget.selectedValue;
                              final isDisabled =
                                  widget.disabledOptions.contains(entry.key);
                              final isHighlighted = index == _highlightedIndex;
                              final optionColor =
                                  widget.optionColorBuilder?.call(entry.key);
                              return ListTile(
                                selected: isHighlighted,
                                selectedTileColor:
                                    widget.activeColor.withValues(alpha: 0.2),
                                leading: optionColor == null
                                    ? null
                                    : Container(
                                        width: 12,
                                        height: 12,
                                        decoration: BoxDecoration(
                                          color: optionColor,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                title: Text(
                                  entry.value,
                                  style: TextStyle(
                                    color: isDisabled
                                        ? Colors.orangeAccent
                                        : (isSelected
                                            ? widget.activeColor
                                            : Colors.white),
                                  ),
                                ),
                                subtitle:
                                    isDisabled && widget.disabledOptionMessage != null
                                        ? Text(
                                            widget.disabledOptionMessage!,
                                            style: const TextStyle(
                                              color: Colors.white54,
                                              fontSize: 12,
                                            ),
                                          )
                                        : null,
                                trailing: isDisabled
                                    ? const Icon(
                                        Icons.lock_outline,
                                        color: Colors.orangeAccent,
                                      )
                                    : (isSelected
                                        ? Icon(
                                            Icons.check_circle,
                                            color: widget.activeColor,
                                          )
                                        : null),
                                onTap: () => _select(entry),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
