part of '../employee_workspace.dart';

/// The check-in ring on the navy header: time worked against the shift.
class _HeroRing extends StatefulWidget {
  const _HeroRing({required this.attendance, required this.size});

  final Attendance? attendance;
  final double size;

  @override
  State<_HeroRing> createState() => _HeroRingState();
}

class _HeroRingState extends State<_HeroRing> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(covariant _HeroRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.attendance != widget.attendance) _sync();
  }

  void _sync() {
    _ticker?.cancel();
    if (widget.attendance?.checkedIn == true) {
      _ticker = Timer.periodic(
        const Duration(seconds: 30),
        (_) => setState(() {}),
      );
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final attendance = widget.attendance;
    final worked = attendance?.workDuration;
    final schedule = attendance?.scheduledMinutes ?? 0;
    final progress = schedule > 0 && worked != null
        ? (worked.inSeconds / (schedule * 60)).clamp(0.0, 1.0)
        : 0.0;
    final label = worked == null
        ? '—'
        : '${worked.inHours.toString().padLeft(2, '0')}:${(worked.inMinutes % 60).toString().padLeft(2, '0')}';
    final big = widget.size > 110;
    return Semantics(
      label: worked == null
          ? 'Time at work unavailable'
          : 'Worked ${worked.inHours} hours ${worked.inMinutes % 60} minutes',
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: widget.size,
        child: CustomPaint(
          painter: _RingPainter(
            progress: progress,
            track: const Color(0x1fffffff),
            foreground: Ei.lime,
            width: big ? 10 : 8,
            tip: Colors.white,
          ),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: big ? 30 : 20,
                    fontWeight: big ? FontWeight.w600 : FontWeight.w700,
                    letterSpacing: -.5,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (schedule > 0)
                  Text(
                    'of ${schedule ~/ 60}h${schedule % 60 == 0 ? '' : ' ${schedule % 60}m'}',
                    style: TextStyle(
                      fontSize: big ? 11 : 10,
                      color: Ei.onNavyMuted,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WorkRing extends StatefulWidget {
  const _WorkRing({
    required this.attendance,
    required this.ios,
    required this.muted,
  });

  final Attendance? attendance;
  final bool ios;
  final Color muted;

  @override
  State<_WorkRing> createState() => _WorkRingState();
}

class _WorkRingState extends State<_WorkRing> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant _WorkRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.attendance != widget.attendance) _syncTicker();
  }

  void _syncTicker() {
    _ticker?.cancel();
    final attendance = widget.attendance;
    if (attendance?.checkedIn == true && attendance?.workedMinutes != null) {
      _ticker = Timer.periodic(
        const Duration(seconds: 1),
        (_) => setState(() {}),
      );
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  String _clock(Duration span) => [
    span.inHours,
    span.inMinutes % 60,
    span.inSeconds % 60,
  ].map((amount) => amount.toString().padLeft(2, '0')).join(':');

  String _scheduled(int minutes) => [
    if (minutes >= 60) '${minutes ~/ 60}h',
    if (minutes % 60 != 0) '${minutes % 60}m',
  ].join(' ');

  @override
  Widget build(BuildContext context) {
    final attendance = widget.attendance;
    final worked = attendance?.workDuration;
    final schedule = attendance?.scheduledMinutes ?? 0;
    final remaining = schedule * 60 - (worked?.inSeconds ?? 0);
    final progress = schedule > 0 && worked != null
        ? (worked.inSeconds / (schedule * 60)).clamp(0.0, 1.0)
        : 0.0;
    final track = widget.ios
        ? CupertinoColors.systemGrey5.resolveFrom(context)
        : Theme.of(context).colorScheme.surfaceContainerHighest;
    final accent = widget.ios
        ? CupertinoDynamicColor.resolve(
            CupertinoTheme.of(context).primaryColor,
            context,
          )
        : Theme.of(context).colorScheme.primary;
    final label = worked == null ? 'Time unavailable' : _clock(worked);
    final denominator = schedule > 0
        ? 'of ${_scheduled(schedule)} scheduled'
        : 'Shift length unavailable';
    return Column(
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 220),
            child: AspectRatio(
              aspectRatio: 1,
              child: Semantics(
                label: 'Time at work, $label, $denominator',
                excludeSemantics: true,
                child: CustomPaint(
                  painter: _RingPainter(
                    progress: progress,
                    track: track,
                    foreground: accent,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(23),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            worked == null ? '—' : label,
                            style: const TextStyle(
                              fontSize: 34,
                              fontFeatures: [FontFeature.tabularFigures()],
                              fontWeight: FontWeight.w800,
                              letterSpacing: -1,
                            ),
                          ),
                        ),
                        Text(
                          denominator,
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 12, color: widget.muted),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        if (schedule > 0 && worked != null) ...[
          const SizedBox(height: 9),
          Text(
            remaining > 0
                ? '${_scheduled((remaining / 60).ceil())} remaining'
                : 'Scheduled time reached',
            style: TextStyle(color: widget.muted, fontSize: 13),
          ),
        ],
      ],
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.progress,
    required this.track,
    required this.foreground,
    this.width = 13,
    this.tip = workspaceLime,
  });

  final double progress;
  final Color track;
  final Color foreground;
  final double width;
  final Color tip;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.shortestSide - width) / 2;
    final border = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, border..color = track);
    if (progress == 0) return;
    const start = -math.pi / 2;
    final sweep = math.pi * 2 * progress;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      start,
      sweep,
      false,
      border..color = foreground,
    );
    final tipCenter =
        center +
        Offset(math.cos(start + sweep), math.sin(start + sweep)) * radius;
    canvas.drawCircle(tipCenter, width / 2, Paint()..color = tip);
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.track != track ||
      oldDelegate.foreground != foreground ||
      oldDelegate.width != width ||
      oldDelegate.tip != tip;
}
