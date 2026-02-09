import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shopple/widgets/common/liquid_glass.dart';

class DraggableAIButton extends StatefulWidget {
  final VoidCallback onTap;
  final bool isExpanded;
  final ValueChanged<bool>? onExpandedChanged;

  const DraggableAIButton({
    super.key,
    required this.onTap,
    this.isExpanded = true,
    this.onExpandedChanged,
  });

  @override
  State<DraggableAIButton> createState() => _DraggableAIButtonState();
}

class _DraggableAIButtonState extends State<DraggableAIButton> {
  Offset _position = Offset.zero;
  late bool _isExpanded;

  @override
  void initState() {
    super.initState();
    _isExpanded = widget.isExpanded;
    // Start position: bottom-right
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final size = MediaQuery.of(context).size;
        setState(() {
          _position = Offset(size.width - 140, size.height - 180);
        });
      }
    });
  }

  @override
  void didUpdateWidget(DraggableAIButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isExpanded != oldWidget.isExpanded) {
      setState(() {
        _isExpanded = widget.isExpanded;
      });
    }
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    setState(() {
      _position = Offset(
        _position.dx + details.delta.dx,
        _position.dy + details.delta.dy,
      );
    });
  }

  void _handleDragEnd(DragEndDetails details) {
    // Snap to edges with padding
    final size = MediaQuery.of(context).size;
    const edgePadding = 16.0;
    const buttonWidth = 130.0;
    const buttonHeight = 56.0;

    setState(() {
      // Constrain to screen bounds
      _position = Offset(
        _position.dx.clamp(edgePadding, size.width - buttonWidth - edgePadding),
        _position.dy.clamp(edgePadding, size.height - buttonHeight - edgePadding),
      );
    });
  }

  void _toggleExpanded() {
    setState(() {
      _isExpanded = !_isExpanded;
    });
    widget.onExpandedChanged?.call(_isExpanded);
  }

  @override
  Widget build(BuildContext context) {
    if (_position == Offset.zero) {
      return const SizedBox.shrink();
    }

    return Positioned(
      left: _position.dx,
      top: _position.dy,
      child: GestureDetector(
        onPanUpdate: _handleDragUpdate,
        onPanEnd: _handleDragEnd,
        onTap: _isExpanded ? widget.onTap : _toggleExpanded,
        onLongPress: _isExpanded ? _toggleExpanded : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
          child: LiquidGlass(
            borderRadius: _isExpanded ? 28 : 28,
            padding: _isExpanded
                ? const EdgeInsets.symmetric(horizontal: 18, vertical: 12)
                : const EdgeInsets.all(14),
            blurSigmaX: 18,
            blurSigmaY: 18,
            gradientColors: [
              Colors.greenAccent.withValues(alpha: .18),
              Colors.white.withValues(alpha: .06),
            ],
            borderColor: Colors.greenAccent.withValues(alpha: .35),
            child: _isExpanded
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.auto_awesome,
                        color: Colors.greenAccent,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'AI Assist',
                        style: GoogleFonts.inter(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  )
                : const Icon(
                    Icons.auto_awesome,
                    color: Colors.greenAccent,
                    size: 24,
                  ),
          ),
        ),
      ),
    );
  }
}
