import '../../../core/models/domain_enums.dart';

/// Standard conversion factor from kilograms to pounds.
const double kKgToLbFactor = 2.2046226218;

const Set<String> _barbellAndCableEquipment = <String>{
  'barbell',
  'olympic barbell',
  'ez barbell',
  'trap bar',
  'cable',
  'rope',
};

/// Returns `true` for non-barbell, non-cable exercises where users may log
/// either per-side weight (doubled in volume/1RM/PR calculations) or total weight.
bool supportsPerSideWeight(String? equipment) {
  final normalized = equipment?.trim().toLowerCase() ?? '';
  if (normalized.isEmpty) return true;
  return !_barbellAndCableEquipment.contains(normalized);
}

/// Converts canonical kilogram [kg] into the user's display [unit].
double kgToDisplayWeight(double kg, WeightUnit unit) =>
    unit == WeightUnit.lb ? kg * kKgToLbFactor : kg;

/// Converts user-entered [entered] weight in [unit] into canonical kilograms.
double displayWeightToKg(double entered, WeightUnit unit) =>
    unit == WeightUnit.lb ? entered / kKgToLbFactor : entered;

/// Formats canonical [kg] as an editable numeric string in [unit].
///
/// Returns `''` when [kg] is non-positive so empty weight fields stay clean.
String formatEditableWeight(double kg, WeightUnit unit) {
  if (kg <= 0) return '';
  if (unit == WeightUnit.lb) {
    return (kg * kKgToLbFactor).toStringAsFixed(1);
  }
  final roundedTwo = (kg * 100).roundToDouble() / 100;
  if ((kg - roundedTwo).abs() < 1e-6) {
    return kg.toString();
  }
  return kg.toStringAsFixed(1);
}

/// Formats canonical [kg] with unit suffix for read-only hints and summaries.
String formatWeightLabel(double kg, WeightUnit unit) {
  final display = kgToDisplayWeight(kg, unit);
  return '${display.toStringAsFixed(1)} ${unit.name}';
}

/// Formats total volume from canonical [kg] into [unit] rounded to integer.
String formatVolumeLabel(double volumeKg, WeightUnit unit) {
  final display = kgToDisplayWeight(volumeKg, unit);
  return '${display.toStringAsFixed(0)} ${unit.name}';
}
