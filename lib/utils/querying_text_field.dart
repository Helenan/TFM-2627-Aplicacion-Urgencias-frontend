import 'dart:async';

import 'package:flutter/material.dart';

import 'tree_options_list.dart';

String? _defaultValidator(String? value) => null;

class QueryingTextField<T extends Object> extends StatefulWidget {
  final TextEditingController controller;
  final Future<({List<T> items, bool hasMore})> Function(String value)
  queryMethod;
  final String Function(T item) displayItem;
  final String Function(T item)? selectedText;
  final void Function(T item) onSelected;
  final void Function(String value) onChanged;
  final String hintText;
  final Duration timerDuration;
  final int minQueryLength;
  final String? Function(String? value) validator;
  final List<T> Function(T item)? childrenOf;
  final double optionsMaxHeight;
  final String Function(T item)? subtitle;
  final Widget? Function(List<T> items, int index)? separatorBefore;

  const QueryingTextField({
    super.key,
    required this.controller,
    required this.queryMethod,
    required this.displayItem,
    this.selectedText,
    required this.onSelected,
    required this.onChanged,
    this.hintText = "",
    this.timerDuration = const Duration(milliseconds: 350),
    this.minQueryLength = 3,
    String? Function(String? value)? validator,
    this.childrenOf,
    this.optionsMaxHeight = 150,
    this.subtitle,
    this.separatorBefore,
  }) : validator = validator ?? _defaultValidator;

  @override
  State<StatefulWidget> createState() => _QueryingTextFieldState<T>();
}

class _QueryingTextFieldState<T extends Object>
    extends State<QueryingTextField<T>> {
  Timer? _patientQueryTimer;
  final FocusNode _focusNode = FocusNode();
  final ValueNotifier<bool> _isLoading = ValueNotifier(false);
  final ValueNotifier<bool> _hasError = ValueNotifier(false);
  final ValueNotifier<bool> _hasMore = ValueNotifier(false);
  Completer<Iterable<T>>? _currentRequest;
  String? _currentQuery;
  Key _autocompleteKey = UniqueKey();
  bool _skipQuery = false;

  @override
  void dispose() {
    _patientQueryTimer?.cancel();
    _isLoading.dispose();
    _hasError.dispose();
    _hasMore.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _resetAutocomplete() {
    _skipQuery = true;
    widget.controller.selection = const TextSelection.collapsed(offset: -1);
    _skipQuery = false;

    setState(() => _autocompleteKey = UniqueKey());
  }

  void _retryAfterError(TextEditingController controller) {
    if (!_hasError.value) return;

    controller.selection = TextSelection.collapsed(
      offset: controller.text.length,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Autocomplete<T>(
      key: _autocompleteKey,
      textEditingController: widget.controller,
      focusNode: _focusNode,
      displayStringForOption: widget.selectedText ?? widget.displayItem,
      optionsBuilder: (textEditingValue) async {
        if (_skipQuery) return [];

        final queryValue = textEditingValue.text.trim();
        final pendingRequest = _currentRequest;

        if (queryValue == _currentQuery &&
            pendingRequest != null &&
            !pendingRequest.isCompleted) {
          return await pendingRequest.future;
        }

        _patientQueryTimer?.cancel();
        _currentQuery = queryValue;
        _hasError.value = false;
        _hasMore.value = false;

        if (queryValue.length < widget.minQueryLength) {
          _currentRequest = null;
          _isLoading.value = false;
          return [];
        }

        final completer = Completer<Iterable<T>>();
        _currentRequest = completer;
        _isLoading.value = true;

        bool isCurrent() => identical(_currentRequest, completer);

        _patientQueryTimer = Timer(widget.timerDuration, () async {
          try {
            final results = await widget.queryMethod(queryValue);

            if (isCurrent()) _hasMore.value = results.hasMore;

            completer.complete(results.items);
          } catch (e) {
            completer.complete(const []);

            if (isCurrent() && mounted) {
              _hasError.value = true;
              _resetAutocomplete();
            }
          } finally {
            if (isCurrent()) _isLoading.value = false;
          }
        });

        return await completer.future;
      },
      onSelected: widget.onSelected,
      optionsViewOpenDirection: OptionsViewOpenDirection.mostSpace,
      fieldViewBuilder: (context, controller, focusNode, onFieldSubmitted) {
        return ListenableBuilder(
          listenable: Listenable.merge([_isLoading, _hasError]),
          builder: (context, _) {
            return TextFormField(
              controller: controller,
              focusNode: focusNode,
              validator: widget.validator,
              onChanged: widget.onChanged,
              onTap: () => _retryAfterError(controller),
              decoration: InputDecoration(
                hintText: widget.hintText,
                errorText: _hasError.value
                    ? 'No se ha podido cargar la lista.'
                    : null,
                suffixIcon: _isLoading.value
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : null,
              ),
            );
          },
        );
      },
      optionsViewBuilder: (context, onSelected, options) {
        return Align(
          alignment: Alignment.topLeft,
          heightFactor: 1,
          child: Material(
            elevation: 4,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: widget.optionsMaxHeight),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(child: _buildOptions(onSelected, options)),
                  ValueListenableBuilder<bool>(
                    valueListenable: _hasMore,
                    builder: (context, hasMore, _) => hasMore
                        ? const Padding(
                            padding: EdgeInsets.all(8),
                            child: Text(
                              'Hay más resultados. Afina la búsqueda para verlos.',
                              textAlign: TextAlign.center,
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildOptions(
    AutocompleteOnSelected<T> onSelected,
    Iterable<T> options,
  ) {
    final childrenOf = widget.childrenOf;

    if (childrenOf != null) {
      return TreeOptionsList<T>(
        items: options,
        childrenOf: childrenOf,
        displayItem: widget.displayItem,
        onSelected: onSelected,
      );
    }

    final items = options.toList();

    return ListView.builder(
      padding: EdgeInsets.zero,
      shrinkWrap: true,
      itemCount: items.length,
      itemBuilder: (context, index) {
        final option = items[index];

        final subtitle = widget.subtitle?.call(option);
        final separator = widget.separatorBefore?.call(items, index);
        final tile = ListTile(
          title: Text(widget.displayItem(option)),
          subtitle: subtitle == null ? null : Text(subtitle),
          onTap: () => onSelected(option),
        );

        if (separator == null) return tile;

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [separator, tile],
        );
      },
    );
  }
}
