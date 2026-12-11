import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../models/stat_modifier_context.dart';
import '../../models/datacron.dart';
import '../../models/combat_effect.dart';
import '../../services/stat_modifier_engine.dart';

class StatModifierPanel extends StatelessWidget {
  final Widget? relicControls;
  final StatModifierContext modifiers;
  final void Function(String, bool) onModifierChanged;
  final List<Datacron> datacrons;
  final void Function(Iterable<String>, bool)? onDatacronsChanged;
  final CombatEffectContext? combatEffects;
  final void Function(String, int)? onCombatStacksChanged;
  final ValueChanged<ShieldTechChoice>? onShieldTechChoiceChanged;
  const StatModifierPanel({super.key, this.relicControls,
    required this.modifiers, required this.onModifierChanged,
    this.datacrons = const [], this.onDatacronsChanged,
    this.combatEffects, this.onCombatStacksChanged, this.onShieldTechChoiceChanged});

  Widget _section(String title, Widget child, {bool expanded = false}) {
    return _ModifierSection(
      key: ValueKey<String>('modifier.$title'),
      title: title,
      initiallyExpanded: expanded,
      child: child,
    );
  }

  void _setDatacrons(Iterable<Datacron> entries, bool enabled) {
    final ids = entries.map((entry) => entry.id).toList();
    if (onDatacronsChanged != null) {
      onDatacronsChanged!(ids, enabled);
    } else {
      for (final id in ids) {
        onModifierChanged(id, enabled);
      }
    }
  }

  String _datacronLabel(Datacron entry) {
    if (entry.mastery > 0 && entry.endurance > 0) {
      return '${entry.name} +${entry.mastery} Mastery / +${entry.endurance} Endurance';
    }
    return '${entry.name} +${entry.mastery > 0 ? entry.mastery : entry.endurance}';
  }

  Widget _datacronControls() {
    if (datacrons.isEmpty) {
      return const Text('No Datacron catalog available.',
          style: TextStyle(color: Colors.white70, fontSize: 11));
    }
    final groups = <String, List<Datacron>>{};
    for (final entry in datacrons) {
      groups.putIfAbsent(entry.location, () => <Datacron>[]).add(entry);
    }
    final total = const StatModifierEngine().resolveDatacrons(datacrons, modifiers);
    final enabled = datacrons.where((entry) => modifiers.isEnabled(entry.id)).length;
    const style = TextStyle(color: Colors.white, fontSize: 12);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      DecoratedBox(
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(6)),
        child: Padding(padding: const EdgeInsets.all(8), child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Datacron Mastery: +${total.mastery}', style: style),
            Text('Datacron Endurance: +${total.endurance}', style: style),
            const SizedBox(height: 4),
            Text('$enabled / ${datacrons.length} Datacrons enabled',
                style: const TextStyle(color: Colors.white70, fontSize: 11)),
          ],
        )),
      ),
      const SizedBox(height: 6),
      Wrap(spacing: 6, runSpacing: 4, children: [
        OutlinedButton(
          onPressed: () => _setDatacrons(datacrons, true),
          child: const Text('Enable All', style: TextStyle(color: Colors.white, fontSize: 11)),
        ),
        OutlinedButton(
          onPressed: () => _setDatacrons(datacrons, false),
          child: const Text('Disable All', style: TextStyle(color: Colors.white, fontSize: 11)),
        ),
      ]),
      for (final group in groups.entries)
        _DatacronLocation(
          key: ValueKey<String>('datacron.location.${group.key}'),
          location: group.key,
          entries: group.value,
          modifiers: modifiers,
          onGroupChanged: (value) => _setDatacrons(group.value, value),
          onModifierChanged: onModifierChanged,
          label: _datacronLabel,
        ),
    ]);
  }

  Widget _combatControls() {
    final state = combatEffects;
    if (state == null || state.catalog.isEmpty) {
      return const Text('No combat effect catalog available.',
          style: TextStyle(color: Colors.white70, fontSize: 11));
    }
    final matching = state.catalog.where(state.isEligible).toList();
    Widget group(String title, Iterable<CombatEffect> effects, String empty,
        {bool skillTree = false}) => _section(title, Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (skillTree) _shieldChoice(state),
        if (effects.isEmpty) Text(empty,
            style: const TextStyle(color: Colors.white70, fontSize: 11)),
        for (final effect in effects) _combatRow(state, effect),
      ],
    ));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      group('Raid Buffs', matching.where((e) => e.isRaidBuff), 'No Raid Buffs.'),
      group('Class Effects', matching.where((e) => e.isClassEffect),
          state.combatStyle == null ? 'Select a combat style.' : 'No class effects.'),
      group('Discipline Effects', matching.where((e) => !e.isRaidBuff && !e.isClassEffect),
          state.discipline == null ? 'Select a discipline.' : 'No discipline effects.',
          skillTree: state.isShieldTech),
    ]);
  }

  Widget _shieldChoice(CombatEffectContext state) {
    const labels = {
      ShieldTechChoice.none: 'None',
      ShieldTechChoice.payday: 'Payday',
      ShieldTechChoice.contractedDefense: 'Heat Blast + Contracted Defense',
      ShieldTechChoice.heatRelease: 'Heat Blast + Heat Release',
    };
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Skill Tree Selection', style: TextStyle(color: Colors.white, fontSize: 12)),
      DropdownButton<ShieldTechChoice>(
        key: const ValueKey('combat.shieldChoice'),
        value: state.shieldTechChoice,
        isExpanded: true,
        icon: const Icon(LucideIcons.chevronDown, size: 20, color: Colors.white70),
        itemHeight: null,
        dropdownColor: Colors.black87,
        style: const TextStyle(color: Colors.white, fontSize: 12),
        items: [for (final entry in labels.entries)
          DropdownMenuItem(value: entry.key, child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8), child: Text(entry.value)))],
        onChanged: onShieldTechChoiceChanged == null ? null : (value) {
          if (value != null) onShieldTechChoiceChanged!(value);
        },
      ),
    ]);
  }

  Widget _combatRow(CombatEffectContext state, CombatEffect effect) {
    final count = state.stacksFor(effect.id);
    final enabled = state.isEligible(effect) && onCombatStacksChanged != null;
    final label = effect.effectName.replaceFirst(
        RegExp(r'^\((Skill Tree Choice|Implant Choice)\) '), '');
    void change(int n) => onCombatStacksChanged?.call(effect.id, n);
    Widget step(bool up) => IconButton(
      key: ValueKey('${effect.id}.${up ? 'plus' : 'minus'}'),
      tooltip: up ? 'Add stack' : 'Remove stack',
      color: Colors.white,
      disabledColor: Colors.white30,
      iconSize: 16,
      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
      padding: EdgeInsets.zero,
      onPressed: enabled && (up ? count < effect.maxStacks : count > 0)
          ? () => change(count + (up ? 1 : -1)) : null,
      icon: Icon(up ? LucideIcons.plus : LucideIcons.minus),
    );
    return Row(key: ValueKey(effect.id), crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(child: Tooltip(message: effect.tooltip, waitDuration: const Duration(milliseconds: 400),
          child: CheckboxListTile(
            key: ValueKey('${effect.id}.toggle'),
            dense: true, contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: count > 0,
            onChanged: enabled ? (value) => change(value == true ? effect.maxStacks : 0) : null,
            title: Text(label, style: TextStyle(color: enabled ? Colors.white : Colors.white38,
                fontSize: 12), softWrap: true),
          ))),
        if (effect.maxStacks > 1 && enabled)
          Row(mainAxisSize: MainAxisSize.min, children: [
            step(false),
            Text('$count/${effect.maxStacks}', style: const TextStyle(color: Colors.white, fontSize: 12)),
            step(true),
          ]),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Text('Stat Modifiers', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
      _section('Class Buffs', Column(
        children: [
          for (final buff in const [
            ['class.mastery', 'Mark of Power / Force Valor', 'Mastery +5% & Internal/Elemental Damage Reduction +10%'],
            ['class.damage', 'Unnatural Might / Force Might', 'Bonus Damage & Healing +5%'],
            ['class.critical', 'Coordination / Lucky Shots', 'Critical Hit Chance +5%'],
            ['class.endurance', "Hunter's Boon / Fortification", 'Endurance +5%'],
          ])
            Tooltip(
              message: buff[2],
              waitDuration: const Duration(milliseconds: 400),
              child: CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: modifiers.isEnabled(buff[0]),
                onChanged: (value) => onModifierChanged(buff[0], value ?? false),
                title: Text(buff[1], style: const TextStyle(color: Colors.white, fontSize: 12)),
              ),
            ),
        ],
      )),
      _section('Companion Bonuses', Column(
        children: [
          for (final buff in const [
            ['companion.multiplier', 'Critical Damage +1%', 'Melee Damage Companion'],
            ['companion.critical', 'Critical Hit Chance +1%', 'Ranged Damage Companion'],
            ['companion.healing', 'Healing Received +1%', 'Healer Companion'],
            ['companion.accuracy', 'Accuracy +1%', 'Melee Tank Companion'],
            ['companion.health', 'Max Health +1%', 'Ranged Tank Companion'],
          ])
            Tooltip(
              message: buff[2],
              waitDuration: const Duration(milliseconds: 400),
              child: CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: modifiers.isEnabled(buff[0]),
                onChanged: (value) => onModifierChanged(buff[0], value ?? false),
                title: Text(buff[1], style: const TextStyle(color: Colors.white, fontSize: 12)),
              ),
            ),
        ],
      )),
      _section('Datacrons', _datacronControls()),
      _section('Guild Buffs', Column(
        children: [
          for (final buff in const [
            ['guild.critical', 'Fortune', '+5% Critical Chance Set Bonus'],
            ['guild.alacrity', 'Zeal', '+5% Alacrity Set Bonus'],
          ])
            Tooltip(
              message: buff[2],
              waitDuration: const Duration(milliseconds: 400),
              child: CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: modifiers.isEnabled(buff[0]),
                onChanged: (value) => onModifierChanged(buff[0], value ?? false),
                title: Text(buff[1], style: const TextStyle(color: Colors.white, fontSize: 12)),
              ),
            ),
        ],
      )),
      _section('Class/Spec Combat Effects', _combatControls()),
      if (relicControls != null) _section('Relic Effects', relicControls!, expanded: true),
    ],
  );
}

class _DatacronLocation extends StatefulWidget {
  final String location;
  final List<Datacron> entries;
  final StatModifierContext modifiers;
  final ValueChanged<bool> onGroupChanged;
  final void Function(String, bool) onModifierChanged;
  final String Function(Datacron) label;
  const _DatacronLocation({super.key, required this.location, required this.entries,
    required this.modifiers, required this.onGroupChanged,
    required this.onModifierChanged, required this.label});

  @override
  State<_DatacronLocation> createState() => _DatacronLocationState();
}

class _DatacronLocationState extends State<_DatacronLocation> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final count = widget.entries.where((entry) => widget.modifiers.isEnabled(entry.id)).length;
    final bool? checked = count == 0 ? false : count == widget.entries.length ? true : null;
    return ExpansionTile(
      initiallyExpanded: _expanded,
      onExpansionChanged: (value) => setState(() => _expanded = value),
      tilePadding: EdgeInsets.zero,
      childrenPadding: const EdgeInsets.only(left: 12),
      leading: Tooltip(
        message: 'Toggle all Datacrons in ${widget.location}',
        waitDuration: const Duration(milliseconds: 400),
        child: Checkbox(
          tristate: true,
          value: checked,
          onChanged: (_) => widget.onGroupChanged(checked != true),
        ),
      ),
      title: Text(widget.location, style: const TextStyle(color: Colors.white, fontSize: 12)),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        Text('$count/${widget.entries.length}',
            style: const TextStyle(color: Colors.white70, fontSize: 11)),
        const SizedBox(width: 4),
        Icon(_expanded ? LucideIcons.chevronUp : LucideIcons.chevronDown,
            size: 16, color: Colors.white70),
      ]),
      children: [
        for (final entry in widget.entries)
          CheckboxListTile(
            key: ValueKey<String>(entry.id),
            dense: true,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: widget.modifiers.isEnabled(entry.id),
            onChanged: (value) => widget.onModifierChanged(entry.id, value ?? false),
            title: Text(widget.label(entry),
                style: const TextStyle(color: Colors.white, fontSize: 12)),
          ),
      ],
    );
  }
}

class _ModifierSection extends StatefulWidget {
  final String title;
  final bool initiallyExpanded;
  final Widget child;

  const _ModifierSection({super.key, required this.title,
    required this.initiallyExpanded, required this.child});

  @override
  State<_ModifierSection> createState() => _ModifierSectionState();
}

class _ModifierSectionState extends State<_ModifierSection> {
  late bool _expanded = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) => ExpansionTile(
    initiallyExpanded: _expanded,
    onExpansionChanged: (value) => setState(() => _expanded = value),
    tilePadding: const EdgeInsets.symmetric(horizontal: 8),
    childrenPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    textColor: Colors.white,
    collapsedTextColor: Colors.white,
    iconColor: Colors.white70,
    collapsedIconColor: Colors.white70,
    trailing: Icon(_expanded ? LucideIcons.chevronUp : LucideIcons.chevronDown,
        size: 20, color: Colors.white70),
    title: Text(widget.title, style: const TextStyle(fontSize: 12,
        fontWeight: FontWeight.w500)),
    children: [widget.child],
  );
}

/// Scroll indicators for the existing class/spec and modifier viewport.
class ModifierScrollViewport extends StatefulWidget {
  final Widget child;
  const ModifierScrollViewport({super.key, required this.child});

  @override
  State<ModifierScrollViewport> createState() => _ModifierScrollViewportState();
}

class _ModifierScrollViewportState extends State<ModifierScrollViewport> {
  final ScrollController _controller = ScrollController();
  bool _canUp = false;
  bool _canDown = false;
  bool _syncQueued = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_queueSync);
    _queueSync();
  }

  void _queueSync() {
    if (_syncQueued) return;
    _syncQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncQueued = false;
      if (!mounted || !_controller.hasClients) return;
      final p = _controller.position;
      if (!p.hasContentDimensions) return;
      final up = p.extentBefore > 0.5;
      final down = p.extentAfter > 0.5;
      if (up != _canUp || down != _canDown) {
        setState(() { _canUp = up; _canDown = down; });
      }
    });
  }

  void _scroll(bool up) {
    if (!_controller.hasClients) return;
    final p = _controller.position;
    final target = (p.pixels + (up ? -1 : 1) * p.viewportDimension * 0.65)
        .clamp(p.minScrollExtent, p.maxScrollExtent).toDouble();
    _controller.animateTo(target, duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut);
  }

  Widget _indicator(bool up, bool visible) => SizedBox(
    height: 24,
    width: double.infinity,
    child: visible ? Tooltip(
      message: up ? 'Scroll Up' : 'Scroll Down',
      waitDuration: const Duration(milliseconds: 400),
      child: InkWell(
        onTap: () => _scroll(up),
        child: Center(child: Icon(up ? LucideIcons.chevronUp : LucideIcons.chevronDown,
            size: 20, color: const Color(0xFFD8E7F5))),
      ),
    ) : null,
  );

  @override
  Widget build(BuildContext context) {
    _queueSync();
    return Column(children: [
      _indicator(true, _canUp),
      Expanded(child: NotificationListener<ScrollMetricsNotification>(
        onNotification: (notification) {
          if (notification.depth == 0) _queueSync();
          return false;
        },
        child: SingleChildScrollView(controller: _controller, child: widget.child),
      )),
      _indicator(false, _canDown),
    ]);
  }

  @override
  void dispose() {
    _controller.removeListener(_queueSync);
    _controller.dispose();
    super.dispose();
  }
}
