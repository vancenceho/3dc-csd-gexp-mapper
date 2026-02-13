// =============================================================================
// lib/data/mappings_loader.dart — Load pre-exported mapping data
// =============================================================================
//
// The mappings_generated.json file is bundled as a Flutter asset.
// This loader reads it once and returns a List<ModuleMapping>.

import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../models.dart';

/// Load all module mappings from the bundled JSON asset.
///
/// Call this once during app startup.
Future<List<ModuleMapping>> loadMappings() async {
  final jsonString =
      await rootBundle.loadString('lib/data/mappings_generated.json');
  final List<dynamic> jsonList = jsonDecode(jsonString) as List<dynamic>;
  return jsonList
      .map((e) => ModuleMapping.fromJson(e as Map<String, dynamic>))
      .toList();
}
