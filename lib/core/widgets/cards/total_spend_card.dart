import 'package:flutter/material.dart';
import '../../../config/themes/app_colors.dart';
import '../controls/month_stepper.dart';
import '../controls/range_toggle.dart';
import '../controls/trend_chip.dart';
import '../../utils/dashboard_aggregations.dart';
import '../../../domain/entities/transaction.dart';
import 'package:penny/core/money/money.dart';

class TotalSpendCard extends StatefulWidget {
  const TotalSpendCard({
    super.key,
    required this.transactions,
    required this.symbol,
  });

  final List<TransactionEntity> transactions;
  final String symbol;

  @override
  State<TotalSpendCard> createState() => _TotalSpendCardState();
}

class _TotalSpendCardState extends State<TotalSpendCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _offsetAnimation;
  bool _isAllTime = false;
  DateTime _selectedMonth = DateTime.now();

  // +1 while moving to a later month, -1 while moving to an earlier one —
  // drives which way the amount slides in the transition below.
  int _slideDirection = 1;

  void _previousMonth() {
    setState(() {
      _slideDirection = -1;
      _selectedMonth = DateTime(
        _selectedMonth.year,
        _selectedMonth.month - 1,
        1,
      );
    });
  }

  void _nextMonth() {
    setState(() {
      _slideDirection = 1;
      _selectedMonth = DateTime(
        _selectedMonth.year,
        _selectedMonth.month + 1,
        1,
      );
    });
  }

  // Swiping anywhere on the card is now the primary way to change months —
  // the small chevrons are just a secondary, discoverable fallback.
  void _handleSwipe(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    if (velocity < -250) {
      _nextMonth();
    } else if (velocity > 250) {
      _previousMonth();
    }
  }

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(seconds: 4),
      vsync: this,
    )..repeat(reverse: true);

    _offsetAnimation = Tween<double>(begin: 0, end: 12).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOutSine),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    int totalSpendMinor = 0;
    double pct = 0;

    if (_isAllTime) {
      totalSpendMinor = allTimeTotalSpendMinor(
        transactions: widget.transactions,
      );
      pct = 0;
    } else {
      totalSpendMinor = monthTotalSpendMinor(
        month: _selectedMonth,
        transactions: widget.transactions,
      );
      pct = percentChangeMonthToMonthSpend(
        currentMonth: _selectedMonth,
        transactions: widget.transactions,
      );
    }

    return GestureDetector(
      onHorizontalDragEnd: _handleSwipe,
      child: AnimatedBuilder(
        animation: _offsetAnimation,
        builder: (context, child) {
          return Transform.translate(
            offset: Offset(0, _offsetAnimation.value),
            child: Container(
              width: double.infinity,
              // A minimum, not a fixed height: at a large system font the
              // label, the month stepper and a 48pt figure are taller than
              // 180 and the card could only overflow (audit M13).
              constraints: const BoxConstraints(minHeight: 180),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(32),
                boxShadow: [
                  ...AppColors.neonGlow(
                    blur: 40,
                    spread: 0,
                    opacity: 0.4,
                    offset: Offset(0, 15 + (_offsetAnimation.value * 0.5)),
                  ),
                  ...AppColors.neonGlow(
                    blur: 10,
                    spread: 0,
                    opacity: 0.2,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: Stack(
                children: [
                  // The three decorative layers fill whatever the content
                  // below sizes the stack to. Unpositioned, they have no
                  // size of their own and the stack would collapse.
                  Positioned.fill(
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(32),
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            AppColors.neonSoft, // Lighter, more neon top-left
                            AppColors.neon,
                            AppColors.neonDark,
                          ],
                        ),
                      ),
                    ),
                  ),

                  Positioned.fill(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(32),
                      child: CustomPaint(
                        size: Size.infinite,
                        painter: _CardPatternPainter(),
                      ),
                    ),
                  ),

                  Positioned.fill(
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(32),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.white.withValues(alpha: 0.1),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),

                  // Content, which is what gives the stack its height.
                  Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // A Wrap, not a Row: at a large system font the
                        // label block and the range toggle together are
                        // wider than any phone (audit M12).
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.start,
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'TOTAL SPEND',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 2.0,
                                  ),
                                ),
                                if (!_isAllTime)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 8),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 2,
                                        horizontal: 8,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(
                                          alpha: 0.15,
                                        ),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: MonthStepper(
                                        month: _selectedMonth,
                                        onPrevious: _previousMonth,
                                        onNext: _nextMonth,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                RangeToggle(
                                  isAllTime: _isAllTime,
                                  onTap: () =>
                                      setState(() => _isAllTime = !_isAllTime),
                                ),
                                const SizedBox(height: 8),
                                if (!_isAllTime) TrendChip(percentChange: pct),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        ClipRect(
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 350),
                            switchInCurve: Curves.easeOutCubic,
                            switchOutCurve: Curves.easeInCubic,
                            transitionBuilder: (child, animation) {
                              final slide = Tween<Offset>(
                                begin: Offset(0.15 * _slideDirection, 0),
                                end: Offset.zero,
                              ).animate(animation);
                              return ClipRect(
                                child: SlideTransition(
                                  position: slide,
                                  child: FadeTransition(
                                    opacity: animation,
                                    child: child,
                                  ),
                                ),
                              );
                            },
                            child: Row(
                              key: ValueKey(
                                '${_selectedMonth.year}-${_selectedMonth.month}-$_isAllTime',
                              ),
                              crossAxisAlignment: CrossAxisAlignment.baseline,
                              textBaseline: TextBaseline.alphabetic,
                              children: [
                                Text(
                                  widget.symbol,
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.8),
                                    fontSize: 22,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    Money.format(
                                      totalSpendMinor,
                                      showDecimals: false,
                                    ),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 48,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: -1.5,
                                      height: 1,
                                      shadows: [
                                        Shadow(
                                          color: Colors.black12,
                                          offset: Offset(0, 4),
                                          blurRadius: 8,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _CardPatternPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.05)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    // Draw some stylized lines/curves

    // Bottom right circles
    canvas.drawCircle(Offset(size.width * 0.9, size.height * 0.8), 60, paint);
    canvas.drawCircle(
      Offset(size.width * 0.9, size.height * 0.8),
      100,
      paint..color = Colors.white.withValues(alpha: 0.03),
    );

    // Top left waves
    final wavePath = Path();
    wavePath.moveTo(0, size.height * 0.3);
    wavePath.quadraticBezierTo(
      size.width * 0.25,
      size.height * 0.1,
      size.width * 0.5,
      size.height * 0.3,
    );
    wavePath.quadraticBezierTo(
      size.width * 0.75,
      size.height * 0.5,
      size.width,
      size.height * 0.3,
    );

    canvas.drawPath(
      wavePath,
      paint..color = Colors.white.withValues(alpha: 0.05),
    );

    // Abstract grid dots
    final dotPaint = Paint()..color = Colors.white.withValues(alpha: 0.1);
    for (double i = 40; i < size.width; i += 40) {
      for (double j = 40; j < size.height; j += 40) {
        canvas.drawCircle(Offset(i, j), 1, dotPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
