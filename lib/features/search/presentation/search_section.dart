import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/l10n/generated/app_localizations.dart';

/// Results of one kind, below a title that collapses and expands them.
class SearchSection extends StatelessWidget {
  const SearchSection({
    required this.title,
    required this.expanded,
    required this.onToggle,
    required this.itemCount,
    required this.itemBuilder,
    this.after = const [],
    super.key,
  });

  final String title;
  final bool expanded;
  final VoidCallback onToggle;

  final int itemCount;
  final Widget Function(int index) itemBuilder;

  /// What comes below the results.
  final List<Widget> after;

  @override
  Widget build(BuildContext context) {
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(child: _header(context)),
        if (expanded) ...[
          SliverList.builder(
            itemCount: itemCount,
            itemBuilder: (_, index) => itemBuilder(index),
          ),
          SliverList.list(children: after),
        ],
      ],
    );
  }

  Widget _header(BuildContext context) {
    final theme = Theme.of(context);

    return Semantics(
      container: true,
      header: true,
      button: true,
      expanded: expanded,
      child: InkWell(
        onTap: onToggle,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(
              children: [
                Expanded(child: Text(title, style: theme.textTheme.titleSmall)),
                Icon(expanded ? Icons.expand_less : Icons.expand_more),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A text in a section.
class SearchMessage extends StatelessWidget {
  const SearchMessage({required this.text, this.onRetry, super.key});

  final String text;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Wrap(
        spacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Semantics(liveRegion: true, child: Text(text)),
          if (onRetry != null)
            TextButton(
              onPressed: onRetry,
              child: Text(AppLocalizations.of(context).retry),
            ),
        ],
      ),
    );
  }
}

/// Shows that results are on the way.
class SearchProgress extends StatelessWidget {
  const SearchProgress({required this.label, super.key});

  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(16),
    child: LinearProgressIndicator(semanticsLabel: label),
  );
}

/// Shows more results.
class SearchMoreButton extends StatelessWidget {
  const SearchMoreButton({
    required this.text,
    required this.onPressed,
    super.key,
  });

  final String text;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 4),
    child: Align(
      alignment: AlignmentDirectional.centerStart,
      child: TextButton(onPressed: onPressed, child: Text(text)),
    ),
  );
}
