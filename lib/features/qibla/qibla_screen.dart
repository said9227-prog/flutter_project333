import 'dart:math' as math;

import 'package:flutter_compass/flutter_compass.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/app_localization.dart';
import '../../app/app_router.dart';
import '../../core/utilities/geo_math.dart';
import '../../core/widgets/ui.dart';
import '../prayer_times/presentation/prayer_controller.dart';

/// Qibla compass. The great-circle bearing is calculated offline from the saved
/// coordinates; the device compass is only used to rotate the dial.
class QiblaScreen extends StatefulWidget {
  const QiblaScreen({super.key});

  @override
  State<QiblaScreen> createState() => _QiblaScreenState();
}

class _QiblaScreenState extends State<QiblaScreen> {
  double? _smoothed;

  double _smooth(double heading) {
    final prev = _smoothed;
    if (prev == null) return _smoothed = heading;
    final delta = GeoMath.angleDelta(prev, heading);
    return _smoothed = GeoMath.normalizeDegrees(prev + delta * 0.25);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<PrayerController>();
    final loc = c.location;
    if (loc == null) {
      return Scaffold(
        appBar: AppBar(title: Text(context.tr('القبلة', 'Qibla'))),
        body: EmptyState(
          icon: Icons.explore_outlined,
          message: context.tr(
            'حدّد موقعك أولاً لحساب اتجاه القبلة. بعد ذلك يعمل الحساب بلا إنترنت.',
            'Set your location first to calculate the Qibla direction. After that it works offline.',
          ),
          actionLabel: context.tr('تحديد الموقع', 'Set location'),
          onAction: () => Navigator.pushNamed(context, Routes.locations),
        ),
      );
    }
    final bearing = c.engine.qiblaBearing(loc.latitude, loc.longitude);
    final distance = GeoMath.distanceKm(
      loc.latitude,
      loc.longitude,
      21.4225241,
      39.8261818,
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('اتجاه القبلة', 'Qibla direction')),
      ),
      body: PageList(
        children: [
          StreamBuilder<CompassEvent>(
            stream: FlutterCompass.events,
            builder: (context, snap) {
              final raw = snap.data?.heading;
              final heading = raw == null
                  ? null
                  : _smooth(raw < 0 ? raw + 360 : raw);
              final accuracy = snap.data?.accuracy;
              final diff = heading == null
                  ? null
                  : GeoMath.angleDelta(heading, bearing);
              final aligned = diff != null && diff.abs() < 4;
              return Column(
                children: [
                  AspectRatio(
                    aspectRatio: 1,
                    child: CustomPaint(
                      painter: _CompassPainter(
                        heading: heading ?? 0,
                        qibla: bearing,
                        hasHeading: heading != null,
                        primary: context.cs.primary,
                        gold: context.cs.tertiary,
                        text: context.cs.onSurface,
                        aligned: aligned,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (heading == null)
                    NoticeBanner(
                      context.tr(
                        'لا يتوفر حساس البوصلة (أو لم يبدأ بعد). الاتجاه الجغرافي أدناه يبقى صحيحاً: وجّه الجهاز نحو ${bearing.round()}° من الشمال الحقيقي.',
                        'The compass sensor is unavailable (or not ready). The geographic bearing below is still valid: face ${bearing.round()}° from true north.',
                      ),
                      kind: NoticeKind.warning,
                    )
                  else
                    NoticeBanner(
                      aligned
                          ? context.tr(
                              'أنت متجه نحو القبلة (ضمن حدود دقة الحساس).',
                              'You are facing the Qibla (within the sensor accuracy).',
                            )
                          : context.tr(
                              'أدر الجهاز ${diff!.abs().round()}° نحو ${diff > 0 ? 'اليمين' : 'اليسار'}.',
                              'Turn ${diff.abs().round()}° to the ${diff > 0 ? 'right' : 'left'}.',
                            ),
                      kind: aligned ? NoticeKind.success : NoticeKind.info,
                      icon: aligned
                          ? Icons.check_circle_outline
                          : Icons.rotate_right,
                    ),
                  if (accuracy != null && accuracy > 25) ...[
                    const SizedBox(height: 8),
                    NoticeBanner(
                      context.tr(
                        'دقة الحساس منخفضة. عايِر البوصلة بتحريك الجهاز على شكل رقم 8 وابتعد عن المعادن والمغناطيس.',
                        'Sensor accuracy is low. Calibrate by moving the device in a figure-8 and keep away from metal and magnets.',
                      ),
                      kind: NoticeKind.warning,
                    ),
                  ],
                ],
              );
            },
          ),
          SectionHeader(context.tr('التفاصيل', 'Details')),
          AppCard(
            child: Column(
              children: [
                InfoRow(
                  context.tr('الموقع', 'Location'),
                  '${loc.name}\n${loc.latitude.toStringAsFixed(4)}, ${loc.longitude.toStringAsFixed(4)}',
                ),
                InfoRow(
                  context.tr('اتجاه القبلة', 'Qibla bearing'),
                  '${bearing.round()}° (${GeoMath.compassPoint(bearing)}) ${context.tr('من الشمال الحقيقي', 'from true north')}',
                ),
                InfoRow(
                  context.tr('المسافة إلى الكعبة', 'Distance to the Kaaba'),
                  '${distance.round()} km',
                ),
                InfoRow(
                  context.tr('ملاحظة', 'Note'),
                  context.tr(
                    'الاتجاه محسوب بدقة، أما دقة الجهاز فتعتمد على حساس البوصلة وليست مضمونة.',
                    'The bearing is calculated precisely; on-device accuracy depends on your compass sensor and is not guaranteed.',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            icon: const Icon(Icons.map_outlined),
            label: Text(
              context.tr(
                'عرض المسار إلى الكعبة في الخرائط',
                'Show the route to the Kaaba in Maps',
              ),
            ),
            onPressed: () => launchUrl(
              Uri.parse(
                'https://www.google.com/maps/dir/?api=1&origin=${loc.latitude},${loc.longitude}&destination=21.4225241,39.8261818',
              ),
              mode: LaunchMode.externalApplication,
            ),
          ),
        ],
      ),
    );
  }
}

class _CompassPainter extends CustomPainter {
  _CompassPainter({
    required this.heading,
    required this.qibla,
    required this.hasHeading,
    required this.primary,
    required this.gold,
    required this.text,
    required this.aligned,
  });

  final double heading;
  final double qibla;
  final bool hasHeading;
  final Color primary;
  final Color gold;
  final Color text;
  final bool aligned;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 8;
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = aligned ? primary : text.withValues(alpha: 0.25);
    canvas.drawCircle(c, r, ring);
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(-heading * math.pi / 180);
    final tick = Paint()
      ..color = text.withValues(alpha: 0.5)
      ..strokeWidth = 2;
    for (var d = 0; d < 360; d += 15) {
      final a = d * math.pi / 180;
      final len = d % 90 == 0 ? 16.0 : 8.0;
      canvas.drawLine(
        Offset(math.sin(a) * (r - len), -math.cos(a) * (r - len)),
        Offset(math.sin(a) * r, -math.cos(a) * r),
        tick,
      );
    }
    for (final e in {'N': 0, 'E': 90, 'S': 180, 'W': 270}.entries) {
      final a = e.value * math.pi / 180;
      final tp = TextPainter(
        text: TextSpan(
          text: e.key,
          style: TextStyle(
            color: e.key == 'N' ? Colors.redAccent : text,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
        canvas,
        Offset(
          math.sin(a) * (r - 34) - tp.width / 2,
          -math.cos(a) * (r - 34) - tp.height / 2,
        ),
      );
    }
    // Qibla marker on the rotating dial.
    final qa = qibla * math.pi / 180;
    final tip = Offset(math.sin(qa) * (r - 6), -math.cos(qa) * (r - 6));
    canvas.drawLine(
      Offset.zero,
      tip,
      Paint()
        ..color = gold
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(tip, 14, Paint()..color = gold);
    final kaaba = TextPainter(
      text: const TextSpan(text: '🕋', style: TextStyle(fontSize: 18)),
      textDirection: TextDirection.ltr,
    )..layout();
    kaaba.paint(canvas, tip - Offset(kaaba.width / 2, kaaba.height / 2));
    canvas.restore();
    // Fixed phone-forward indicator.
    final tri = Path()
      ..moveTo(c.dx, c.dy - r - 4)
      ..lineTo(c.dx - 9, c.dy - r + 14)
      ..lineTo(c.dx + 9, c.dy - r + 14)
      ..close();
    canvas.drawPath(tri, Paint()..color = primary);
    canvas.drawCircle(c, 6, Paint()..color = primary);
  }

  @override
  bool shouldRepaint(_CompassPainter old) =>
      old.heading != heading ||
      old.qibla != qibla ||
      old.aligned != aligned ||
      old.hasHeading != hasHeading;
}
