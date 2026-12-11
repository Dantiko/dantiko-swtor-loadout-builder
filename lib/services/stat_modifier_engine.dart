import '../models/stat_modifier_context.dart';
import '../models/stat_bundle.dart';
import '../models/datacron.dart';

/// Calculation-stage inputs. Class buffs are resolved here; relics retain their existing path.
class ResolvedStatModifiers {
  final StatBundle ratings;
  final bool masteryClassBuff;
  final bool enduranceClassBuff;
  final double classCriticalChance;
  final double companionAccuracy;
  final double companionCriticalChance;
  final double companionCriticalMultiplier;
  final double companionHealthMultiplier;
  final double guildCriticalChance;
  final double guildAlacrity;
  const ResolvedStatModifiers({this.ratings = const StatBundle(),
    this.masteryClassBuff = true, this.enduranceClassBuff = true,
    this.classCriticalChance = 5.0,
    this.companionAccuracy = 1.0, this.companionCriticalChance = 1.0,
    this.companionCriticalMultiplier = 1.0, this.companionHealthMultiplier = 1.01,
    this.guildCriticalChance = 0.0, this.guildAlacrity = 0.0});
}

class StatModifierEngine {
  const StatModifierEngine();
  /// Catalog entries are independent, including faction-specific entries.
  StatBundle resolveDatacrons(List<Datacron>? catalog, StatModifierContext? context) {
    // Preserve the old baseline for callers constructing repositories without assets.
    if (catalog == null) return const StatBundle(mastery: 224, endurance: 80);
    var total = const StatBundle();
    for (final entry in catalog) {
      if (context == null || !context.hasDefinition(entry.id) || context.isEnabled(entry.id)) {
        total = total + entry.stats;
      }
    }
    return total;
  }

  ResolvedStatModifiers resolve(StatModifierContext? context) =>
      ResolvedStatModifiers(
        guildCriticalChance: (context?.isEnabled('guild.critical') ?? false) ? 5.0 : 0.0,
        guildAlacrity: (context?.isEnabled('guild.alacrity') ?? false) ? 5.0 : 0.0,
        masteryClassBuff: context?.isEnabled('class.mastery') ?? true,
        enduranceClassBuff: context?.isEnabled('class.endurance') ?? true,
        companionAccuracy: (context?.isEnabled('companion.accuracy') ?? true) ? 1.0 : 0.0,
        companionCriticalChance: (context?.isEnabled('companion.critical') ?? true) ? 1.0 : 0.0,
        companionCriticalMultiplier: (context?.isEnabled('companion.multiplier') ?? true) ? 1.0 : 0.0,
        companionHealthMultiplier: (context?.isEnabled('companion.health') ?? true) ? 1.01 : 1.0,
        classCriticalChance: (context?.isEnabled('class.critical') ?? true) ? 5.0 : 0.0,
      );
}
