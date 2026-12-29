import 'package:flutter/widgets.dart';

/// Mount a tab on its first visit and preserve its state on subsequent visits.
class LazyDestinationStack extends StatefulWidget {
  const LazyDestinationStack({
    required this.index,
    required this.children,
    super.key,
  });

  final int index;
  final List<Widget> children;

  @override
  State<LazyDestinationStack> createState() => _LazyDestinationStackState();
}

class _LazyDestinationStackState extends State<LazyDestinationStack> {
  late final Set<int> _visited = {widget.index};

  @override
  void didUpdateWidget(LazyDestinationStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    _visited.add(widget.index);
  }

  @override
  Widget build(BuildContext context) => IndexedStack(
    index: widget.index,
    children: [
      for (int i = 0; i < widget.children.length; i++)
        // IndexedStack retains state but does not stop hidden animations.
        TickerMode(
          enabled: i == widget.index,
          child: _visited.contains(i) ? widget.children[i] : const SizedBox.shrink(),
        ),
    ],
  );
}
