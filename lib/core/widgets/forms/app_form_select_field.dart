import 'package:flutter/material.dart';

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
  final String label;
  final T? value;
  final Map<T, String> options;
  final ValueChanged<T?>? onChanged;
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

  void _showSingleBottomSheet(
    BuildContext context,
    FormFieldState<T> fieldState,
  ) {
    final activeColor = primaryColor ?? const Color(0xFFB71C1C);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF383838),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        return _sheetContainer(
          context: context,
          title: sheetTitle ?? label,
          child: Expanded(
            child: ListView.builder(
              itemCount: options.length,
              itemBuilder: (context, index) {
                final entry = options.entries.elementAt(index);
                final isSelected = entry.key == value;
                final isDisabled = disabledOptions.contains(entry.key);
                final optionColor = optionColorBuilder?.call(entry.key);
                return ListTile(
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
                          : (isSelected ? activeColor : Colors.white),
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
                  trailing: isDisabled
                      ? const Icon(
                          Icons.lock_outline,
                          color: Colors.orangeAccent,
                        )
                      : (isSelected
                          ? Icon(Icons.check_circle, color: activeColor)
                          : null),
                  onTap: () {
                    if (isDisabled) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            disabledOptionMessage ??
                                'Esta opção não está disponível.',
                          ),
                        ),
                      );
                      return;
                    }
                    onChanged?.call(entry.key);
                    fieldState.didChange(entry.key);
                    Navigator.pop(context);
                  },
                );
              },
            ),
          ),
        );
      },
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
        return TextField(
          controller: TextEditingController(text: selectedText),
          readOnly: true,
          onTap: readOnly
              ? onReadOnlyTap
              : () => _showSingleBottomSheet(context, fieldState),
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
            suffixIcon: Icon(
              readOnly ? Icons.lock_outline : Icons.arrow_drop_down,
              color: Colors.white54,
            ),
          ),
        );
      },
    );
  }
}