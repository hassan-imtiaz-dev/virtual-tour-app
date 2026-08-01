import 'dart:ui';
import 'package:flutter/material.dart';

class AppBackground extends StatelessWidget {
  final Widget child;
  const AppBackground({required this.child, super.key});
  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // Background Image
        Container(
          color: const Color(0xFF0A121D),
          decoration: BoxDecoration(
            image: DecorationImage(
              image: const NetworkImage("https://images.unsplash.com/photo-1582268611958-ebfd161ef9cf?q=80&w=2070"),
              fit: BoxFit.cover,
              onError: (e, s) => debugPrint("Background load failed"),
            ),
          ),
        ),
        // Dark Gradient Overlay
        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.black.withValues(alpha: 0.4), const Color(0xFF0D1B2E).withValues(alpha: 0.96)],
            ),
          ),
        ),
        // Content
        SafeArea(child: child),
      ],
    );
  }
}

class GlassBox extends StatelessWidget {
  final Widget child;
  final double padding;
  const GlassBox({required this.child, this.padding = 20, super.key});
  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(25),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding: EdgeInsets.all(padding),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(25),
            border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
          ),
          child: child,
        ),
      ),
    );
  }
}
