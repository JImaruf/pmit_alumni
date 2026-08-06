import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';

/// Central toast notification helper.
///
/// Use [AppToast.success], [AppToast.error], [AppToast.info], or
/// [AppToast.logout] throughout the app for consistent toast styling.
class AppToast {
  AppToast._();

  // ── Success ──────────────────────────────────────────────────────
  static void success(String message) => _show(
        message,
        backgroundColor: const Color(0xFF16A34A),
        textColor: Colors.white,
      );

  // ── Error ────────────────────────────────────────────────────────
  static void error(String message) => _show(
        message,
        backgroundColor: const Color(0xFFDC2626),
        textColor: Colors.white,
      );

  // ── Info / neutral ───────────────────────────────────────────────
  static void info(String message) => _show(
        message,
        backgroundColor: const Color(0xFF2563EB),
        textColor: Colors.white,
      );

  // ── Warning ──────────────────────────────────────────────────────
  static void warning(String message) => _show(
        message,
        backgroundColor: const Color(0xFFF59E0B),
        textColor: Colors.white,
      );

  // ── Logout shorthand ─────────────────────────────────────────────
  static void logout() => success('Signed out successfully.');

  // ── Internal ─────────────────────────────────────────────────────
  static void _show(
    String message, {
    required Color backgroundColor,
    required Color textColor,
    Toast toastLength = Toast.LENGTH_SHORT,
    ToastGravity gravity = ToastGravity.BOTTOM,
  }) {
    Fluttertoast.showToast(
      msg: message,
      toastLength: toastLength,
      gravity: gravity,
      backgroundColor: backgroundColor,
      textColor: textColor,
      fontSize: 14.0,
    );
  }
}
