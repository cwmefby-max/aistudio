import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
    ),
  );
  runApp(const VehicleControlApp());
}

class VehicleControlApp extends StatelessWidget {
  const VehicleControlApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'iX xDrive50',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF161719),
        fontFamily: 'SF Pro Display',
        colorScheme: const ColorScheme.dark(
          surface: Color(0xFF252729),
          primary: Colors.white,
          onPrimary: Color(0xFF161719),
        ),
      ),
      home: const VehicleDashboardScreen(),
    );
  }
}

class VehicleDashboardScreen extends StatefulWidget {
  const VehicleDashboardScreen({super.key});

  @override
  State<VehicleDashboardScreen> createState() => _VehicleDashboardScreenState();
}

class _VehicleDashboardScreenState extends State<VehicleDashboardScreen> {
  // Interactive vehicle control states
  bool _isLocked = true;
  bool _isSeatHeated = false;
  bool _isStarterActive = false;
  bool _isFuelViewActive = false;
  bool _isPowerOn = false;

  int _selectedNavIndex = 0;
  String _statusMessage = 'Updated from vehicle on 9/20/2021 01:59 PM';

  void _showActionFeedback(String message) {
    setState(() {
      _statusMessage = message;
    });
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(color: Colors.white, fontSize: 13),
        ),
        backgroundColor: const Color(0xFF2D3033),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF161719),
      body: Column(
        children: [
          // Top App Bar matching the dark charcoal header
          _buildTopHeader(context),

          // Scrollable main content
          Expanded(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Hero Section: Check Status, ALL GOOD, Vehicle Render
                  _buildHeroSection(),

                  // Lower Dashboard Content
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Updated timestamp
                        Text(
                          _statusMessage,
                          style: const TextStyle(
                            color: Color(0xFFD4D6D9),
                            fontSize: 12.5,
                            fontWeight: FontWeight.w400,
                            letterSpacing: 0.1,
                          ),
                        ),
                        const SizedBox(height: 12),

                        // State of Charge Card
                        _buildStateOfChargeCard(),
                        const SizedBox(height: 12),

                        // Replaced 5-Button Unit Control Bar:
                        // Lock/Unlock | Seat | Starter | Fuel | On/Off
                        _buildUnitControlBar(),
                        const SizedBox(height: 12),

                        // Two Feature Cards: Vehicle Finder & Remote Cameras
                        _buildFeatureCardsRow(),
                        const SizedBox(height: 20),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: _buildBottomNavBar(),
    );
  }

  Widget _buildTopHeader(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;
    return Container(
      padding: EdgeInsets.only(
        top: topPadding + 6,
        left: 16,
        right: 16,
        bottom: 12,
      ),
      decoration: const BoxDecoration(
        color: Color(0xFF3A3C3E),
        border: Border(
          bottom: BorderSide(color: Color(0xFF2B2D2F), width: 0.5),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            onPressed: () => _showActionFeedback('No new vehicle notifications'),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            icon: const Icon(
              Icons.notifications_none_outlined,
              color: Colors.white,
              size: 24,
            ),
          ),
          const Text(
            'iX xDrive50',
            style: TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
            ),
          ),
          IconButton(
            onPressed: () => _showActionFeedback('Garage: BMW iX xDrive50'),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            icon: CustomPaint(
              size: const Size(26, 20),
              painter: _CarOutlineIconPainter(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroSection() {
    return Container(
      height: 318,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF4D4F51),
            Color(0xFF3A3C3E),
            Color(0xFF232527),
            Color(0xFF161719),
          ],
          stops: [0.0, 0.35, 0.78, 1.0],
        ),
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // "Check Status" badge top-left
          Positioned(
            top: 14,
            left: 16,
            child: GestureDetector(
              onTap: () => _showActionFeedback('All vehicle systems normal'),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFF2B2D2F).withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: const Text(
                  'Check Status',
                  style: TextStyle(
                    color: Color(0xFFE5E7EB),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
          ),

          // Giant stacked "ALL GOOD" headline behind the vehicle
          Positioned(
            top: 52,
            left: 14,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _isPowerOn ? 'READY' : 'ALL',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 58,
                    fontWeight: FontWeight.w800,
                    height: 0.94,
                    letterSpacing: -1.5,
                  ),
                ),
                Text(
                  _isPowerOn ? 'TO GO' : 'GOOD',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 58,
                    fontWeight: FontWeight.w800,
                    height: 0.94,
                    letterSpacing: -1.5,
                  ),
                ),
              ],
            ),
          ),

          // Vehicle studio render overlapping bottom-right of "ALL GOOD"
          Positioned(
            right: -12,
            bottom: 8,
            width: 325,
            height: 205,
            child: Image.asset(
              'assets/images/ix_xdrive50.png',
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) {
                return CustomPaint(
                  size: const Size(325, 205),
                  painter: _ElectricSuvVectorPainter(
                    headlightsOn: _isPowerOn || _isStarterActive,
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStateOfChargeCard() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: BoxDecoration(
        color: const Color(0xFF252729),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Column(
        children: [
          // 100% Charge Bar
          ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: const LinearProgressIndicator(
              value: 1.0,
              minHeight: 3.5,
              backgroundColor: Color(0xFF3E4042),
              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Row(
                children: [
                  CustomPaint(
                    size: const Size(22, 16),
                    painter: _BatteryPackIconPainter(color: Colors.white70),
                  ),
                  const SizedBox(width: 10),
                  const Text(
                    'State of Charge',
                    style: TextStyle(
                      color: Color(0xFFE5E7EB),
                      fontSize: 13.5,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ],
              ),
              RichText(
                text: const TextSpan(
                  style: TextStyle(
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                  children: [
                    TextSpan(
                      text: '100',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    TextSpan(
                      text: ' %  ',
                      style: TextStyle(
                        color: Color(0xFFD1D3D6),
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    TextSpan(
                      text: '/  ',
                      style: TextStyle(
                        color: Color(0xFF8C8F94),
                        fontSize: 14,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                    TextSpan(
                      text: '556',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    TextSpan(
                      text: ' km',
                      style: TextStyle(
                        color: Color(0xFFD1D3D6),
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Five-button unit control bar directly below State of Charge.
  /// Order from left to right:
  /// 1. Lock / Unlock
  /// 2. Seat
  /// 3. Starter
  /// 4. Fuel
  /// 5. On / Off
  Widget _buildUnitControlBar() {
    return Container(
      height: 62,
      decoration: BoxDecoration(
        color: const Color(0xFF252729),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        children: [
          // 1. Lock / Unlock
          Expanded(
            child: _UnitControlButton(
              tooltip: _isLocked ? 'Unlock Vehicle' : 'Lock Vehicle',
              isActive: !_isLocked,
              onTap: () {
                setState(() => _isLocked = !_isLocked);
                _showActionFeedback(
                  _isLocked ? 'Vehicle locked' : 'Vehicle unlocked',
                );
              },
              child: CustomPaint(
                size: const Size(24, 24),
                painter: _LockToggleIconPainter(
                  isLocked: _isLocked,
                  color: _isLocked ? Colors.white : const Color(0xFF60A5FA),
                ),
              ),
            ),
          ),

          // 2. Seat
          Expanded(
            child: _UnitControlButton(
              tooltip: 'Seat Control',
              isActive: _isSeatHeated,
              onTap: () {
                setState(() => _isSeatHeated = !_isSeatHeated);
                _showActionFeedback(
                  _isSeatHeated
                      ? 'Seat climate & position activated'
                      : 'Seat control turned off',
                );
              },
              child: CustomPaint(
                size: const Size(24, 24),
                painter: _SeatIconPainter(
                  color: _isSeatHeated ? const Color(0xFF60A5FA) : Colors.white,
                ),
              ),
            ),
          ),

          // 3. Starter
          Expanded(
            child: _UnitControlButton(
              tooltip: 'Remote Starter',
              isActive: _isStarterActive,
              onTap: () {
                setState(() => _isStarterActive = !_isStarterActive);
                _showActionFeedback(
                  _isStarterActive
                      ? 'Remote starter engaged'
                      : 'Remote starter stopped',
                );
              },
              child: CustomPaint(
                size: const Size(24, 24),
                painter: _StarterIconPainter(
                  color:
                      _isStarterActive ? const Color(0xFF60A5FA) : Colors.white,
                ),
              ),
            ),
          ),

          // 4. Fuel
          Expanded(
            child: _UnitControlButton(
              tooltip: 'Fuel / Energy',
              isActive: _isFuelViewActive,
              onTap: () {
                setState(() => _isFuelViewActive = !_isFuelViewActive);
                _showActionFeedback('Energy & fuel reserve: 100% (556 km)');
              },
              child: CustomPaint(
                size: const Size(24, 24),
                painter: _FuelIconPainter(
                  color:
                      _isFuelViewActive ? const Color(0xFF60A5FA) : Colors.white,
                ),
              ),
            ),
          ),

          // 5. On / Off
          Expanded(
            child: _UnitControlButton(
              tooltip: 'Power On / Off',
              isActive: _isPowerOn,
              onTap: () {
                setState(() => _isPowerOn = !_isPowerOn);
                _showActionFeedback(
                  _isPowerOn ? 'Vehicle unit powered ON' : 'Vehicle unit powered OFF',
                );
              },
              child: CustomPaint(
                size: const Size(24, 24),
                painter: _PowerOnOffIconPainter(
                  color: _isPowerOn ? const Color(0xFF60A5FA) : Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeatureCardsRow() {
    return Row(
      children: [
        Expanded(
          child: _FeatureTileCard(
            onTap: () => _showActionFeedback(
              'Located at Karl-Dompert-Straße 7, 84130 Dingolfing',
            ),
            icon: CustomPaint(
              size: const Size(26, 22),
              painter: _VehicleFinderIconPainter(color: Colors.white),
            ),
            title: 'Vehicle Finder',
            subtitle: 'Karl-Dompert-Straße 7,\n84130 Dingolfing',
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _FeatureTileCard(
            onTap: () => _showActionFeedback('Opening Remote 3D View...'),
            icon: CustomPaint(
              size: const Size(26, 22),
              painter: _RemoteCamerasIconPainter(color: Colors.white),
            ),
            title: 'Remote Cameras',
            subtitle: 'Remote 3D and Remote\nInside View',
          ),
        ),
      ],
    );
  }

  Widget _buildBottomNavBar() {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF161719),
        border: Border(
          top: BorderSide(color: Color(0xFF232527), width: 0.5),
        ),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 58,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _BottomNavItem(
                isSelected: _selectedNavIndex == 0,
                onTap: () => setState(() => _selectedNavIndex = 0),
                painter: _NavCarIconPainter(
                  color: _selectedNavIndex == 0
                      ? Colors.white
                      : const Color(0xFF8C8F94),
                ),
              ),
              _BottomNavItem(
                isSelected: _selectedNavIndex == 1,
                onTap: () => setState(() => _selectedNavIndex = 1),
                painter: _NavMapIconPainter(
                  color: _selectedNavIndex == 1
                      ? Colors.white
                      : const Color(0xFF8C8F94),
                ),
              ),
              _BottomNavItem(
                isSelected: _selectedNavIndex == 2,
                onTap: () => setState(() => _selectedNavIndex = 2),
                painter: _NavGlobeIconPainter(
                  color: _selectedNavIndex == 2
                      ? Colors.white
                      : const Color(0xFF8C8F94),
                ),
              ),
              _BottomNavItem(
                isSelected: _selectedNavIndex == 3,
                onTap: () => setState(() => _selectedNavIndex = 3),
                painter: _NavProfileIconPainter(
                  color: _selectedNavIndex == 3
                      ? Colors.white
                      : const Color(0xFF8C8F94),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _UnitControlButton extends StatelessWidget {
  const _UnitControlButton({
    required this.child,
    required this.onTap,
    required this.tooltip,
    this.isActive = false,
  });

  final Widget child;
  final VoidCallback onTap;
  final String tooltip;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(4),
          splashColor: Colors.white.withValues(alpha: 0.12),
          highlightColor: Colors.white.withValues(alpha: 0.06),
          child: SizedBox(
            height: 62,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                child,
                if (isActive) ...[
                  const SizedBox(height: 5),
                  Container(
                    width: 14,
                    height: 2,
                    decoration: BoxDecoration(
                      color: const Color(0xFF60A5FA),
                      borderRadius: BorderRadius.circular(1),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FeatureTileCard extends StatelessWidget {
  const _FeatureTileCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final Widget icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFF252729),
      borderRadius: BorderRadius.circular(4),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(4),
        child: Container(
          height: 124,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              icon,
              const Spacer(),
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: const TextStyle(
                  color: Color(0xFFD1D3D6),
                  fontSize: 12,
                  height: 1.32,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BottomNavItem extends StatelessWidget {
  const _BottomNavItem({
    required this.isSelected,
    required this.onTap,
    required this.painter,
  });

  final bool isSelected;
  final VoidCallback onTap;
  final CustomPainter painter;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 58,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CustomPaint(
                size: const Size(24, 22),
                painter: painter,
              ),
              const SizedBox(height: 6),
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: isSelected ? 18 : 0,
                height: 2.5,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(1.5),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Custom thin-stroke automotive icons matching the screenshot's exact line art
// ---------------------------------------------------------------------------

Paint _strokePaint(Color color, [double strokeWidth = 1.6]) {
  return Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = strokeWidth
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
}

/// 1. Lock / Unlock icon painter
class _LockToggleIconPainter extends CustomPainter {
  _LockToggleIconPainter({required this.isLocked, required this.color});
  final bool isLocked;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = _strokePaint(color, 1.65);
    final bodyRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(4, 10, 16, 11.5),
      const Radius.circular(2.5),
    );
    canvas.drawRRect(bodyRect, p);

    // Keyhole vertical slot
    canvas.drawLine(const Offset(12, 14), const Offset(12, 17.5), p);

    // Shackle (closed when locked, lifted/open when unlocked)
    final shackle = Path();
    if (isLocked) {
      shackle.moveTo(8, 10);
      shackle.lineTo(8, 7);
      shackle.arcToPoint(
        const Offset(16, 7),
        radius: const Radius.circular(4),
      );
      shackle.lineTo(16, 10);
    } else {
      shackle.moveTo(8, 10);
      shackle.lineTo(8, 6.5);
      shackle.arcToPoint(
        const Offset(16, 5.2),
        radius: const Radius.circular(4.2),
      );
      shackle.lineTo(18.5, 6.5);
    }
    canvas.drawPath(shackle, p);
  }

  @override
  bool shouldRepaint(covariant _LockToggleIconPainter old) =>
      old.isLocked != isLocked || old.color != color;
}

/// 2. Automotive Seat icon painter
class _SeatIconPainter extends CustomPainter {
  _SeatIconPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = _strokePaint(color, 1.65);

    // Headrest
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(7.2, 2.2, 4.6, 3.6),
        const Radius.circular(1.6),
      ),
      p,
    );

    // Backrest + seat cushion silhouette
    final seatPath = Path()
      ..moveTo(6.5, 7.2)
      ..lineTo(5.2, 17.0)
      ..quadraticBezierTo(5.0, 19.5, 7.6, 19.5)
      ..lineTo(18.5, 19.5)
      ..quadraticBezierTo(20.2, 19.5, 20.0, 17.8)
      ..quadraticBezierTo(19.8, 16.5, 17.8, 16.5)
      ..lineTo(10.5, 16.5)
      ..lineTo(11.4, 8.2)
      ..quadraticBezierTo(11.6, 7.0, 9.8, 7.0)
      ..lineTo(7.4, 7.0)
      ..close();
    canvas.drawPath(seatPath, p);

    // Base rail
    canvas.drawLine(const Offset(8, 21.8), const Offset(17.5, 21.8), p);
  }

  @override
  bool shouldRepaint(covariant _SeatIconPainter old) => old.color != color;
}

/// 3. Starter (Engine / Ignition Start) icon painter
class _StarterIconPainter extends CustomPainter {
  _StarterIconPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = _strokePaint(color, 1.65);
    final center = Offset(size.width / 2, size.height / 2);

    // Outer ignition ring with subtle top gap
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: 9.5),
      -math.pi * 0.35,
      math.pi * 1.7,
      false,
      p,
    );

    // Inner starter lightning bolt
    final bolt = Path()
      ..moveTo(13.2, 6.2)
      ..lineTo(8.8, 12.6)
      ..lineTo(12.2, 12.6)
      ..lineTo(10.8, 18.0)
      ..lineTo(15.4, 11.4)
      ..lineTo(12.0, 11.4)
      ..close();
    canvas.drawPath(bolt, p);
  }

  @override
  bool shouldRepaint(covariant _StarterIconPainter old) => old.color != color;
}

/// 4. Fuel pump icon painter
class _FuelIconPainter extends CustomPainter {
  _FuelIconPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = _strokePaint(color, 1.65);

    // Pump body
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(4.5, 3.5, 10.5, 17.5),
        const Radius.circular(1.8),
      ),
      p,
    );
    // Display screen inside pump
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(6.7, 5.8, 6.1, 4.4),
        const Radius.circular(0.8),
      ),
      p,
    );
    // Base foot
    canvas.drawLine(const Offset(3.5, 21), const Offset(16, 21), p);

    // Hose & nozzle on right side
    final hose = Path()
      ..moveTo(15, 9)
      ..lineTo(17.5, 9)
      ..quadraticBezierTo(19.2, 9, 19.2, 11)
      ..lineTo(19.2, 17.5)
      ..quadraticBezierTo(19.2, 19.5, 17.3, 19.5)
      ..quadraticBezierTo(15.5, 19.5, 15.5, 17.5)
      ..lineTo(15.5, 15.5);
    canvas.drawPath(hose, p);
    canvas.drawLine(const Offset(17.2, 5.0), const Offset(19.6, 7.6), p);
  }

  @override
  bool shouldRepaint(covariant _FuelIconPainter old) => old.color != color;
}

/// 5. Power On / Off icon painter
class _PowerOnOffIconPainter extends CustomPainter {
  _PowerOnOffIconPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = _strokePaint(color, 1.65);
    final center = Offset(size.width / 2, size.height / 2 + 1);

    // Open power circle
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: 8.5),
      -math.pi * 0.28,
      math.pi * 1.56,
      false,
      p,
    );
    // Vertical power stem
    canvas.drawLine(
      Offset(size.width / 2, 3.2),
      Offset(size.width / 2, 11.8),
      p,
    );
  }

  @override
  bool shouldRepaint(covariant _PowerOnOffIconPainter old) => old.color != color;
}

class _CarOutlineIconPainter extends CustomPainter {
  _CarOutlineIconPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = _strokePaint(color, 1.3);
    final body = Path()
      ..moveTo(2, 13.5)
      ..lineTo(3.5, 9.2)
      ..lineTo(8.2, 5.2)
      ..lineTo(17.8, 5.2)
      ..lineTo(22.5, 9.5)
      ..lineTo(24.5, 10.5)
      ..lineTo(24.5, 14)
      ..lineTo(2, 14)
      ..close();
    canvas.drawPath(body, p);
    canvas.drawCircle(const Offset(6.8, 14.5), 2.1, p);
    canvas.drawCircle(const Offset(19.8, 14.5), 2.1, p);
  }

  @override
  bool shouldRepaint(covariant _CarOutlineIconPainter old) => false;
}

class _BatteryPackIconPainter extends CustomPainter {
  _BatteryPackIconPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = _strokePaint(color, 1.3);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(2, 3, 17, 10),
        const Radius.circular(1.5),
      ),
      p,
    );
    canvas.drawLine(const Offset(5, 1.5), const Offset(8, 1.5), p);
    canvas.drawLine(const Offset(13, 1.5), const Offset(16, 1.5), p);
    canvas.drawLine(const Offset(6, 8), const Offset(10, 8), p);
    canvas.drawLine(const Offset(12, 8), const Offset(15, 8), p);
  }

  @override
  bool shouldRepaint(covariant _BatteryPackIconPainter old) => false;
}

class _VehicleFinderIconPainter extends CustomPainter {
  _VehicleFinderIconPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = _strokePaint(color, 1.4);
    final car = Path()
      ..moveTo(2, 16)
      ..lineTo(3.5, 11.5)
      ..lineTo(13.5, 11.5)
      ..lineTo(15.5, 16)
      ..close();
    canvas.drawPath(car, p);
    canvas.drawCircle(const Offset(17.5, 6.5), 3.5, p);
    canvas.drawCircle(const Offset(17.5, 6.5), 1.0, p);
  }

  @override
  bool shouldRepaint(covariant _VehicleFinderIconPainter old) => false;
}

class _RemoteCamerasIconPainter extends CustomPainter {
  _RemoteCamerasIconPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = _strokePaint(color, 1.4);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(6, 5, 13, 9.5),
        const Radius.circular(2),
      ),
      p,
    );
    canvas.drawCircle(const Offset(12.5, 9.8), 2.3, p);
    canvas.save();
    canvas.translate(12.5, 11);
    canvas.rotate(-0.45);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 23, height: 8),
      p,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _RemoteCamerasIconPainter old) => false;
}

class _NavCarIconPainter extends CustomPainter {
  _NavCarIconPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = _strokePaint(color, 1.5);
    final body = Path()
      ..moveTo(4, 15)
      ..lineTo(5.5, 9)
      ..lineTo(8, 5)
      ..lineTo(16, 5)
      ..lineTo(18.5, 9)
      ..lineTo(20, 15)
      ..close();
    canvas.drawPath(body, p);
    canvas.drawLine(const Offset(5.5, 10), const Offset(18.5, 10), p);
    canvas.drawLine(const Offset(6, 15), const Offset(6, 17.5), p);
    canvas.drawLine(const Offset(18, 15), const Offset(18, 17.5), p);
  }

  @override
  bool shouldRepaint(covariant _NavCarIconPainter old) => old.color != color;
}

class _NavMapIconPainter extends CustomPainter {
  _NavMapIconPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = _strokePaint(color, 1.4);
    final map = Path()
      ..moveTo(3, 6)
      ..lineTo(9, 4)
      ..lineTo(15, 6.5)
      ..lineTo(21, 4.5)
      ..lineTo(21, 17)
      ..lineTo(15, 19)
      ..lineTo(9, 16.5)
      ..lineTo(3, 18.5)
      ..close();
    canvas.drawPath(map, p);
    canvas.drawLine(const Offset(9, 4), const Offset(9, 16.5), p);
    canvas.drawLine(const Offset(15, 6.5), const Offset(15, 19), p);
  }

  @override
  bool shouldRepaint(covariant _NavMapIconPainter old) => old.color != color;
}

class _NavGlobeIconPainter extends CustomPainter {
  _NavGlobeIconPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = _strokePaint(color, 1.4);
    const center = Offset(12, 11);
    canvas.drawCircle(center, 8.5, p);
    canvas.drawOval(Rect.fromCenter(center: center, width: 8, height: 17), p);
    canvas.drawLine(const Offset(3.5, 11), const Offset(20.5, 11), p);
  }

  @override
  bool shouldRepaint(covariant _NavGlobeIconPainter old) => old.color != color;
}

class _NavProfileIconPainter extends CustomPainter {
  _NavProfileIconPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = _strokePaint(color, 1.4);
    canvas.drawCircle(const Offset(12, 7.2), 3.6, p);
    final shoulders = Path()
      ..moveTo(5, 18.5)
      ..quadraticBezierTo(5, 13.2, 12, 13.2)
      ..quadraticBezierTo(19, 13.2, 19, 18.5)
      ..close();
    canvas.drawPath(shoulders, p);
  }

  @override
  bool shouldRepaint(covariant _NavProfileIconPainter old) => old.color != color;
}

/// Vector fallback when no local PNG vehicle render is bundled yet
class _ElectricSuvVectorPainter extends CustomPainter {
  _ElectricSuvVectorPainter({required this.headlightsOn});
  final bool headlightsOn;

  @override
  void paint(Canvas canvas, Size size) {
    final bodyPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFF5F6F7), Color(0xFFD0D4D8)],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));

    final carBody = Path()
      ..moveTo(size.width * 0.12, size.height * 0.66)
      ..quadraticBezierTo(
          size.width * 0.14, size.height * 0.44, size.width * 0.34, size.height * 0.38)
      ..lineTo(size.width * 0.52, size.height * 0.18)
      ..lineTo(size.width * 0.90, size.height * 0.18)
      ..lineTo(size.width * 0.96, size.height * 0.56)
      ..lineTo(size.width * 0.94, size.height * 0.78)
      ..lineTo(size.width * 0.16, size.height * 0.78)
      ..close();
    canvas.drawPath(carBody, bodyPaint);

    // Dark grille
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(size.width * 0.18, size.height * 0.46, 26, 44),
        const Radius.circular(8),
      ),
      Paint()..color = const Color(0xFF1F2124),
    );

    // Headlight glow if active
    final lightColor =
        headlightsOn ? const Color(0xFF93C5FD) : const Color(0xFFE5E7EB);
    canvas.drawLine(
      Offset(size.width * 0.25, size.height * 0.45),
      Offset(size.width * 0.37, size.height * 0.43),
      _strokePaint(lightColor, 3.2),
    );

    // Wheels
    final wheelPaint = Paint()..color = const Color(0xFF15171A);
    canvas.drawCircle(
      Offset(size.width * 0.48, size.height * 0.74),
      29,
      wheelPaint,
    );
    canvas.drawCircle(
      Offset(size.width * 0.87, size.height * 0.69),
      24,
      wheelPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _ElectricSuvVectorPainter old) =>
      old.headlightsOn != headlightsOn;
}
