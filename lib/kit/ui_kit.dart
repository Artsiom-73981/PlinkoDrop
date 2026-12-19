import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../engine/lingo.dart';
import '../minted/ph.dart';
import '../minted/prop.dart';
import 'audio_service.dart';

abstract final class AppPalette {
  static const Color deepBg = Color(0xFF0E021A);
  static const Color darkPanel = Color(0xFF1A062E);
  static const Color cardBg = Color(0xCC22083B);
  static const Color cardBorder = Color(0xFF8C24BA);
  static const Color neonPink = Color(0xFFFF1EE6);
  static const Color neonMagenta = Color(0xFFE0129B);
  static const Color neonPurple = Color(0xFF9E2BFF);
  static const Color neonCyan = Color(0xFF00F0FF);
  static const Color gold = Color(0xFFFFD43B);
  static const Color goldDeep = Color(0xFFFF8C00);
  static const Color emerald = Color(0xFF00E676);
  static const Color crimson = Color(0xFFFF2E55);
  static const Color textSoft = Color(0xFFE5C6FF);
}

class NeonBackground extends StatelessWidget {
  const NeonBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        Image.asset(
          Lingo.unmask(Prop.artBg),
          fit: BoxFit.cover,
          alignment: Alignment.center,
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[
                Color(0x55080012),
                Color(0x22080012),
                Color(0x88080012),
              ],
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class StrokedText extends StatelessWidget {
  const StrokedText(
    this.text, {
    super.key,
    this.size = 18,
    this.color = Colors.white,
    this.strokeColor = const Color(0xFF160029),
    this.strokeWidth = 3.5,
    this.weight = FontWeight.w900,
    this.letterSpacing = 0.6,
    this.align = TextAlign.center,
    this.maxLines = 1,
  });

  final String text;
  final double size;
  final Color color;
  final Color strokeColor;
  final double strokeWidth;
  final FontWeight weight;
  final double letterSpacing;
  final TextAlign align;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: <Widget>[
        Text(
          text,
          textAlign: align,
          maxLines: maxLines,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: size,
            fontWeight: weight,
            letterSpacing: letterSpacing,
            height: 1.12,
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = strokeWidth
              ..strokeJoin = StrokeJoin.round
              ..color = strokeColor,
            decoration: TextDecoration.none,
          ),
        ),
        Text(
          text,
          textAlign: align,
          maxLines: maxLines,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: size,
            fontWeight: weight,
            letterSpacing: letterSpacing,
            height: 1.12,
            color: color,
            shadows: const <Shadow>[
              Shadow(
                color: Color(0x99000000),
                offset: Offset(0, 2),
                blurRadius: 4,
              ),
            ],
            decoration: TextDecoration.none,
          ),
        ),
      ],
    );
  }
}

class PlaqueButton extends StatelessWidget {
  const PlaqueButton({
    super.key,
    required this.label,
    required this.onTap,
    this.pink = true,
    this.height = 54,
    this.width,
    this.fontSize = 16,
    this.icon,
    this.badge,
    this.enabled = true,
  });

  final String label;
  final VoidCallback onTap;
  final bool pink;
  final double height;
  final double? width;
  final double fontSize;
  final IconData? icon;
  final String? badge;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final String asset = Lingo.unmask(
      pink ? Prop.artPlaquePink : Prop.artPlaquePurple,
    );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: enabled
          ? () {
              AudioService.shared.click();
              onTap();
            }
          : null,
      child: Opacity(
        opacity: enabled ? 1.0 : 0.5,
        child: SizedBox(
          width: width,
          height: height,
          child: Stack(
            fit: StackFit.expand,
            alignment: Alignment.center,
            children: <Widget>[
              Image.asset(asset, fit: BoxFit.fill),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    if (icon != null) ...<Widget>[
                      Icon(icon, color: Colors.white, size: fontSize + 4),
                      const SizedBox(width: 8),
                    ],
                    Flexible(
                      child: StrokedText(
                        label,
                        size: fontSize,
                        color: Colors.white,
                        strokeWidth: 3.2,
                      ),
                    ),
                  ],
                ),
              ),
              if (badge != null && badge!.isNotEmpty)
                Positioned(
                  top: 2,
                  right: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppPalette.gold,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.white, width: 1.2),
                    ),
                    child: Text(
                      badge!,
                      style: const TextStyle(
                        color: Color(0xFF1E0033),
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        decoration: TextDecoration.none,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class PlayHeroButton extends StatelessWidget {
  const PlayHeroButton({
    super.key,
    required this.label,
    required this.onTap,
    this.height = 64,
    this.width,
    this.enabled = true,
  });

  final String label;
  final VoidCallback onTap;
  final double height;
  final double? width;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: enabled
          ? () {
              AudioService.shared.click();
              onTap();
            }
          : null,
      child: Opacity(
        opacity: enabled ? 1.0 : 0.55,
        child: SizedBox(
          width: width,
          height: height,
          child: Stack(
            fit: StackFit.expand,
            alignment: Alignment.center,
            children: <Widget>[
              Image.asset(Lingo.unmask(Prop.artBtnPlay), fit: BoxFit.fill),
              Container(
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(height * 0.35),
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[
                      Color(0xCCF516C8),
                      Color(0xDD960684),
                    ],
                  ),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        Icons.play_arrow_rounded,
                        color: Colors.white,
                        size: height * 0.42,
                      ),
                      const SizedBox(width: 3),
                      StrokedText(
                        label,
                        size: height * 0.32,
                        color: Colors.white,
                        strokeColor: const Color(0xFF3E0038),
                        strokeWidth: 3.5,
                        letterSpacing: 1.0,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SoundSpriteButton extends StatelessWidget {
  const SoundSpriteButton({
    super.key,
    required this.soundOn,
    required this.onTap,
    this.size = 44,
  });

  final bool soundOn;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        AudioService.shared.click();
        onTap();
      },
      child: SizedBox(
        width: size,
        height: size,
        child: Image.asset(
          Lingo.unmask(soundOn ? Prop.artBtnSound : Prop.artBtnMute),
          fit: BoxFit.contain,
        ),
      ),
    );
  }
}

class StepSpriteButton extends StatelessWidget {
  const StepSpriteButton({
    super.key,
    required this.plus,
    required this.onTap,
    this.size = 42,
    this.enabled = true,
  });

  final bool plus;
  final VoidCallback onTap;
  final double size;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: enabled
          ? () {
              AudioService.shared.click();
              onTap();
            }
          : null,
      child: Opacity(
        opacity: enabled ? 1.0 : 0.4,
        child: SizedBox(
          width: size,
          height: size,
          child: Image.asset(
            Lingo.unmask(plus ? Prop.artBtnPlus : Prop.artBtnMinus),
            fit: BoxFit.contain,
          ),
        ),
      ),
    );
  }
}

class NeonIconSquareButton extends StatelessWidget {
  const NeonIconSquareButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.size = 42,
    this.badgeCount = 0,
    this.active = false,
  });

  final IconData icon;
  final VoidCallback onTap;
  final double size;
  final int badgeCount;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        AudioService.shared.click();
        onTap();
      },
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: <Widget>[
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: active
                      ? const <Color>[Color(0xFFFF2AE8), Color(0xFF7B0BC0)]
                      : const <Color>[Color(0xFF2D0A4E), Color(0xFF140326)],
                ),
                border: Border.all(
                  color: active ? AppPalette.gold : AppPalette.neonPink,
                  width: 1.8,
                ),
                boxShadow: const <BoxShadow>[
                  BoxShadow(
                    color: Color(0x66FF1EE6),
                    blurRadius: 8,
                    spreadRadius: 0.5,
                  ),
                ],
              ),
              child: Icon(icon, color: Colors.white, size: size * 0.54),
            ),
            if (badgeCount > 0)
              Positioned(
                top: -4,
                right: -4,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 1.5,
                  ),
                  decoration: BoxDecoration(
                    color: AppPalette.gold,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: Colors.black, width: 1.2),
                  ),
                  child: Text(
                    badgeCount.toString(),
                    style: const TextStyle(
                      color: Colors.black,
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      decoration: TextDecoration.none,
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

class LevelBadgeRing extends StatelessWidget {
  const LevelBadgeRing({
    super.key,
    required this.level,
    required this.xpProgress,
    this.size = 48,
  });

  final int level;
  final double xpProgress;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          Image.asset(Lingo.unmask(Prop.artBadgeRing), fit: BoxFit.contain),
          Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                StrokedText(
                  Lingo.put(Ph.fmtLv, <String>[level.toString()]),
                  size: size * 0.25,
                  color: AppPalette.gold,
                  strokeWidth: 2.5,
                ),
                const SizedBox(height: 2),
                SizedBox(
                  width: size * 0.48,
                  height: 4,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: xpProgress.clamp(0.0, 1.0),
                      backgroundColor: const Color(0xFF1B042E),
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        AppPalette.neonCyan,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class CoinBalancePill extends StatelessWidget {
  const CoinBalancePill({
    super.key,
    required this.coins,
    this.onPlusTap,
    this.compact = false,
  });

  final int coins;
  final VoidCallback? onPlusTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: compact ? 38 : 42,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          colors: <Color>[Color(0xE6280747), Color(0xE6130224)],
        ),
        border: Border.all(color: AppPalette.neonPink, width: 1.8),
        boxShadow: const <BoxShadow>[
          BoxShadow(color: Color(0x55FF1EE6), blurRadius: 8),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Image.asset(
            Lingo.unmask(Prop.artCoin),
            width: compact ? 22 : 26,
            height: compact ? 22 : 26,
          ),
          const SizedBox(width: 6),
          StrokedText(
            compact ? Lingo.compact(coins) : Lingo.money(coins),
            size: compact ? 15 : 16,
            color: AppPalette.gold,
            strokeWidth: 3,
          ),
          if (onPlusTap != null) ...<Widget>[
            const SizedBox(width: 6),
            GestureDetector(
              onTap: () {
                AudioService.shared.click();
                onPlusTap!();
              },
              child: Image.asset(
                Lingo.unmask(Prop.artBtnPlus),
                width: 24,
                height: 24,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class NeonProgressBar extends StatelessWidget {
  const NeonProgressBar({
    super.key,
    required this.progress,
    required this.phase,
    this.height = 22,
  });

  final double progress;
  final double phase;
  final double height;

  @override
  Widget build(BuildContext context) {
    final double clamped = progress.clamp(0.0, 1.0);
    return Container(
      height: height,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(height / 2),
        color: const Color(0xDD170329),
        border: Border.all(color: AppPalette.neonPink, width: 2),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x99FF1EE6),
            blurRadius: 14,
            spreadRadius: 1,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular((height - 6) / 2),
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            return Align(
              alignment: Alignment.centerLeft,
              child: SizedBox(
                width: constraints.maxWidth * clamped,
                height: double.infinity,
                child: CustomPaint(
                  painter: _NeonBarPainter(phase: phase),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _NeonBarPainter extends CustomPainter {
  _NeonBarPainter({required this.phase});
  final double phase;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final Rect rect = Offset.zero & size;
    final Paint base = Paint()
      ..shader = const LinearGradient(
        colors: <Color>[
          Color(0xFFFF1EE6),
          Color(0xFFB52BFF),
          Color(0xFFFFD43B),
        ],
      ).createShader(rect);
    canvas.drawRect(rect, base);

    final Paint stripe = Paint()
      ..color = const Color(0x38FFFFFF)
      ..style = PaintingStyle.fill;
    const double step = 22;
    for (double x = -size.height + (phase % step);
        x < size.width + size.height;
        x += step) {
      final Path p = Path()
        ..moveTo(x, size.height)
        ..lineTo(x + 9, size.height)
        ..lineTo(x + 9 + size.height * 0.6, 0)
        ..lineTo(x + size.height * 0.6, 0)
        ..close();
      canvas.drawPath(p, stripe);
    }
  }

  @override
  bool shouldRepaint(covariant _NeonBarPainter oldDelegate) =>
      oldDelegate.phase != phase;
}

class LoadingDotsHeader extends StatelessWidget {
  const LoadingDotsHeader({
    super.key,
    required this.word,
    required this.animValue,
    this.fontSize = 22,
  });

  final String word;
  final double animValue;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        StrokedText(
          word,
          size: fontSize,
          color: Colors.white,
          strokeColor: const Color(0xFF2B0047),
          strokeWidth: 4,
          letterSpacing: 1.4,
        ),
        const SizedBox(width: 6),
        for (int i = 0; i < 3; i++)
          _AnimatedDot(
            phase: (animValue + i * 0.22) % 1.0,
            size: fontSize * 0.38,
          ),
      ],
    );
  }
}

class _AnimatedDot extends StatelessWidget {
  const _AnimatedDot({required this.phase, required this.size});
  final double phase;
  final double size;

  @override
  Widget build(BuildContext context) {
    final double wave = math.sin(phase * math.pi * 2);
    final double dy = wave < 0 ? wave * 6.0 : 0.0;
    final double scale = 0.85 + 0.30 * ((wave + 1) * 0.5);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2.5),
      child: Transform.translate(
        offset: Offset(0, dy),
        child: Transform.scale(
          scale: scale,
          child: Container(
            width: size,
            height: size,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: AppPalette.gold,
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: Color(0xCCFF1EE6),
                  blurRadius: 6,
                  spreadRadius: 1,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
