import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:spendwise/ui/budgets/widgets/budget_formatters.dart';
import 'package:spendwise/ui/budgets/widgets/budget_screen.dart';

Future<void> showSavingsCelebration(
  BuildContext context, {
  required double saved,
  String? periodLabel,
}) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierLabel: 'Selamat hemat',
    barrierColor: Colors.black54,
    transitionDuration: const Duration(milliseconds: 450),
    pageBuilder: (ctx, a1, a2) =>
        SavingsCelebrationDialog(saved: saved, periodLabel: periodLabel),
    transitionBuilder: (ctx, anim, secondary, child) {
      final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutBack);
      return FadeTransition(
        opacity: anim,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.7, end: 1).animate(curved),
          child: child,
        ),
      );
    },
  );
}

class SavingsCelebrationDialog extends StatefulWidget {
  const SavingsCelebrationDialog({
    super.key,
    required this.saved,
    this.periodLabel,
  });

  final double saved;
  final String? periodLabel;

  @override
  State<SavingsCelebrationDialog> createState() =>
      _SavingsCelebrationDialogState();
}

class _SavingsCelebrationDialogState extends State<SavingsCelebrationDialog>
    with TickerProviderStateMixin {
  late final AnimationController _intro;
  late final AnimationController _float;
  late final List<_Particle> _particles;

  @override
  void initState() {
    super.initState();
    _intro = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..forward();
    _float = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat();
    final random = math.Random(7);
    _particles = List.generate(
      26,
      (_) => _Particle(
        x: random.nextDouble(),
        phase: random.nextDouble(),
        speed: 0.6 + random.nextDouble() * 0.8,
        size: 5 + random.nextDouble() * 7,
        colorIndex: random.nextInt(5),
        isStar: random.nextBool(),
        sway: random.nextDouble() * 2 * math.pi,
      ),
    );
  }

  @override
  void dispose() {
    _intro.dispose();
    _float.dispose();
    super.dispose();
  }

  void _openBudget() {
    final navigator = Navigator.of(context);
    navigator.pop();
    navigator.push(
      MaterialPageRoute<void>(builder: (_) => const BudgetScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bounce = CurvedAnimation(parent: _intro, curve: Curves.elasticOut);
    final countCurve = CurvedAnimation(
      parent: _intro,
      curve: const Interval(0.2, 1.0, curve: Curves.easeOut),
    );
    final intro = widget.periodLabel == null
        ? 'Kamu berhasil menyisihkan'
        : 'Di ${widget.periodLabel} kamu berhasil menyisihkan';

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Stack(
          children: [
            Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFFDCEBFF), Colors.white],
                ),
              ),
              padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedBuilder(
                    animation: Listenable.merge([bounce, _float]),
                    builder: (context, child) {
                      final wiggle =
                          math.sin(_float.value * 2 * math.pi) * 0.07;
                      return Transform.rotate(
                        angle: wiggle,
                        child: Transform.scale(
                          scale: bounce.value.clamp(0.0, 1.4),
                          child: child,
                        ),
                      );
                    },
                    child: Container(
                      width: 108,
                      height: 108,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white,
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF2563EB).withValues(alpha: 0.25),
                            blurRadius: 24,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.savings_rounded,
                        size: 60,
                        color: Color(0xFF2563EB),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Kamu Berhemat! 🎉',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF1E3A8A),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    intro,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 15, color: Colors.black87),
                  ),
                  const SizedBox(height: 6),
                  AnimatedBuilder(
                    animation: countCurve,
                    builder: (context, _) => Text(
                      BudgetFormatters.formatRupiah(
                        widget.saved * countCurve.value,
                      ),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF16A34A),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Keren banget! Kamu berhasil menjaga pengeluaran tetap di bawah anggaran. Kebiasaan kecil seperti ini yang bikin keuanganmu makin sehat dan tenang.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.45,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Pertahankan ya! Yuk mulai tetapkan anggaran untuk bulan ini supaya pengeluaranmu tetap terkontrol.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.45,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF1E3A8A),
                    ),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _openBudget,
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: const Text(
                        'OK, Atur Anggaran',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _float,
                  builder: (context, _) => CustomPaint(
                    painter: _ConfettiPainter(_particles, _float.value),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Particle {
  const _Particle({
    required this.x,
    required this.phase,
    required this.speed,
    required this.size,
    required this.colorIndex,
    required this.isStar,
    required this.sway,
  });

  final double x;
  final double phase;
  final double speed;
  final double size;
  final int colorIndex;
  final bool isStar;
  final double sway;
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.particles, this.t);

  final List<_Particle> particles;
  final double t;

  static const List<Color> _colors = [
    Color(0xFFF59E0B),
    Color(0xFF2563EB),
    Color(0xFF16A34A),
    Color(0xFFEC4899),
    Color(0xFF8B5CF6),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in particles) {
      final progress = (t * p.speed + p.phase) % 1.0;
      final y = size.height * (1.05 - progress * 1.1);
      final x = size.width * p.x + math.sin(progress * 6 + p.sway) * 12;
      final fade = math.sin(progress * math.pi).clamp(0.0, 1.0);
      final paint = Paint()
        ..color = _colors[p.colorIndex].withValues(alpha: 0.85 * fade);
      if (p.isStar) {
        _drawStar(canvas, Offset(x, y), p.size, paint);
      } else {
        canvas.save();
        canvas.translate(x, y);
        canvas.rotate(progress * 8 + p.sway);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset.zero,
              width: p.size,
              height: p.size * 0.55,
            ),
            const Radius.circular(2),
          ),
          paint,
        );
        canvas.restore();
      }
    }
  }

  void _drawStar(Canvas canvas, Offset center, double radius, Paint paint) {
    final path = Path();
    for (int i = 0; i < 10; i++) {
      final r = i.isEven ? radius : radius * 0.45;
      final angle = -math.pi / 2 + i * math.pi / 5;
      final point = Offset(
        center.dx + r * math.cos(angle),
        center.dy + r * math.sin(angle),
      );
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) =>
      oldDelegate.t != t;
}