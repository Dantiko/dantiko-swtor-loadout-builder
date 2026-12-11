import 'stat_modifier.dart';
import 'stat_bundle.dart';

class Datacron {
  final String id, location, name;
  final int mastery, endurance;
  const Datacron({required this.id, required this.location, required this.name,
    required this.mastery, required this.endurance});

  factory Datacron.fromJson(Map<String, dynamic> json) => Datacron(
    id: json['id'] as String, location: json['location'] as String,
    name: json['name'] as String, mastery: json['mastery'] as int,
    endurance: json['endurance'] as int);

  StatModifier get definition => StatModifier(id: id,
    category: ModifierCategory.datacrons, label: name, defaultEnabled: true);
  StatBundle get stats => StatBundle(mastery: mastery, endurance: endurance);

  static List<Datacron> parse(List<dynamic> json) {
    final entries = json.map((e) => Datacron.fromJson(e as Map<String, dynamic>)).toList();
    final ids = <String>{};
    for (final entry in entries) {
      if (!entry.id.startsWith('datacron.') || !ids.add(entry.id) ||
          entry.location.isEmpty || entry.name.isEmpty || entry.mastery < 0 ||
          entry.endurance < 0 || entry.mastery + entry.endurance == 0) {
        throw FormatException('Invalid Datacron: ${entry.id}');
      }
    }
    return List.unmodifiable(entries);
  }
}
