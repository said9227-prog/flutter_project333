import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../utilities/formatters.dart';

/// Re-renders once per second *only while it is on screen*. It is a UI ticker,
/// not a background timer.
class Countdown extends StatefulWidget {
  const Countdown({super.key, required this.target, this.style, this.onDone});

  final DateTime target;
  final TextStyle? style;
  final VoidCallback? onDone;

  @override
  State<Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<Countdown> {
  Timer? _timer;
  bool _doneFired = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (!widget.target.isAfter(DateTime.now()) && !_doneFired) {
        _doneFired = true;
        widget.onDone?.call();
      }
      setState(() {});
    });
  }

  @override
  void didUpdateWidget(Countdown old) {
    super.didUpdateWidget(old);
    if (old.target != widget.target) _doneFired = false;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final remaining = widget.target.difference(DateTime.now());
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Text(
        formatDuration(remaining),
        style: widget.style?.copyWith(
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
