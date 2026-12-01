// Single entry point for Material across the app.
//
// Flutter deprecated `package:flutter/material.dart` in favour of the
// `material_ui` package, but we can't switch yet: GetMaterialApp (package
// `get`) and google_fonts still build on the built-in Material, and the two
// libraries have separate, incompatible types (ThemeData, ScaffoldMessenger,
// Theme...). Mixing them breaks theming and snackbars at runtime.
//
// When `get` supports material_ui, migrate by changing the export below to
// `package:material_ui/material_ui.dart` (and adding the dependency).
// ignore_for_file: deprecated_member_use
library;

export 'package:flutter/material.dart';
