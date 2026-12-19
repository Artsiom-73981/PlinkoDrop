import 'package:flutter/material.dart';

import '../engine/croupier.dart';
import '../engine/lingo.dart';
import '../engine/models.dart';
import '../kit/audio_service.dart';
import '../kit/ui_kit.dart';
import '../minted/ph.dart';
import 'web_page_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late HubModel _hub = Bank.hub();

  Future<void> _togglePref(int bit) async {
    final bool next = !_hub.hasPref(bit);
    final Chit args = Chit()
      ..u32(bit)
      ..bit(next);
    final HubModel updated = HubModel.read(
      Croupier.shared.send(Call.toggle, args),
    );
    AudioService.shared.follow(updated.switches);
    await Croupier.shared.persist();
    if (mounted) {
      setState(() => _hub = updated);
    }
  }

  Future<void> _confirmReset() async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) {
        return Dialog(
          backgroundColor: AppPalette.darkPanel,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: AppPalette.neonPink, width: 2),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                StrokedText(
                  Lingo.line(Ph.settingsReset),
                  size: 20,
                  color: AppPalette.gold,
                ),
                const SizedBox(height: 12),
                Text(
                  Lingo.line(Ph.settingsResetAsk),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: PlaqueButton(
                        label: Lingo.line(Ph.btnCancel),
                        pink: false,
                        height: 46,
                        onTap: () => Navigator.of(ctx).pop(false),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: PlaqueButton(
                        label: Lingo.line(Ph.btnConfirm),
                        pink: true,
                        height: 46,
                        onTap: () => Navigator.of(ctx).pop(true),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
    if (confirmed == true && mounted) {
      final HubModel wiped = HubModel.read(Croupier.shared.send(Call.wipe));
      await Croupier.shared.persist(force: true);
      if (!mounted) return;
      setState(() => _hub = wiped);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppPalette.darkPanel,
          content: Text(
            Lingo.line(Ph.settingsResetDone),
            style: const TextStyle(color: Colors.white),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final EdgeInsets inset = MediaQuery.viewPaddingOf(context);
    return Scaffold(
      backgroundColor: AppPalette.deepBg,
      body: NeonBackground(
        child: Padding(
          padding: EdgeInsets.only(
            top: inset.top + 10,
            bottom: inset.bottom + 12,
            left: 16,
            right: 16,
          ),
          child: Column(
            children: <Widget>[
              Row(
                children: <Widget>[
                  NeonIconSquareButton(
                    icon: Icons.arrow_back_rounded,
                    onTap: () => Navigator.of(context).pop(),
                  ),
                  Expanded(
                    child: Center(
                      child: StrokedText(
                        Lingo.line(Ph.settingsTitle),
                        size: 22,
                        color: Colors.white,
                        strokeWidth: 4,
                      ),
                    ),
                  ),
                  CoinBalancePill(coins: _hub.purse.coins, compact: true),
                ],
              ),
              const SizedBox(height: 16),
              Expanded(
                child: ListView(
                  padding: EdgeInsets.zero,
                  children: <Widget>[
                    _SwitchRow(
                      icon: Icons.volume_up_rounded,
                      label: Lingo.line(Ph.settingsSound),
                      value: _hub.hasPref(Pref.sound),
                      onTap: () => _togglePref(Pref.sound),
                    ),
                    _SwitchRow(
                      icon: Icons.music_note_rounded,
                      label: Lingo.line(Ph.settingsMusic),
                      value: _hub.hasPref(Pref.music),
                      onTap: () => _togglePref(Pref.music),
                    ),
                    _SwitchRow(
                      icon: Icons.vibration_rounded,
                      label: Lingo.line(Ph.settingsHaptics),
                      value: _hub.hasPref(Pref.haptics),
                      onTap: () => _togglePref(Pref.haptics),
                    ),
                    _SwitchRow(
                      icon: Icons.bolt_rounded,
                      label: Lingo.line(Ph.settingsTurbo),
                      value: _hub.hasPref(Pref.turbo),
                      onTap: () => _togglePref(Pref.turbo),
                    ),
                    _SwitchRow(
                      icon: Icons.notifications_active_rounded,
                      label: Lingo.line(Ph.settingsNotify),
                      value: _hub.hasPref(Pref.noticeOn),
                      onTap: () => _togglePref(Pref.noticeOn),
                    ),
                    const SizedBox(height: 14),
                    PlaqueButton(
                      label: Lingo.line(Ph.settingsPrivacy),
                      icon: Icons.privacy_tip_rounded,
                      pink: true,
                      height: 54,
                      onTap: () => openPrivacyWebView(context),
                    ),
                    const SizedBox(height: 10),
                    PlaqueButton(
                      label: Lingo.line(Ph.settingsSupport),
                      icon: Icons.support_agent_rounded,
                      pink: false,
                      height: 54,
                      onTap: () => openSupportWebView(context),
                    ),
                    const SizedBox(height: 10),
                    PlaqueButton(
                      label: Lingo.line(Ph.settingsReset),
                      icon: Icons.restart_alt_rounded,
                      pink: false,
                      height: 50,
                      onTap: _confirmReset,
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppPalette.cardBg,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: AppPalette.cardBorder,
                          width: 1.5,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: <Widget>[
                              StrokedText(
                                Lingo.line(Ph.settingsAbout),
                                size: 16,
                                color: AppPalette.gold,
                              ),
                              Text(
                                Lingo.line(Ph.metaVersion),
                                style: const TextStyle(
                                  color: AppPalette.textSoft,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            Lingo.line(Ph.settingsAboutBody),
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 13,
                              height: 1.45,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GestureDetector(
        onTap: () {
          AudioService.shared.click();
          onTap();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: AppPalette.cardBg,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(
              color: value ? AppPalette.neonPink : AppPalette.cardBorder,
              width: 1.6,
            ),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: value
                      ? const Color(0x44FF1EE6)
                      : const Color(0x33000000),
                ),
                child: Icon(
                  icon,
                  color: value ? AppPalette.gold : Colors.white70,
                  size: 21,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: StrokedText(
                  label,
                  size: 16,
                  align: TextAlign.left,
                  color: Colors.white,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  gradient: LinearGradient(
                    colors: value
                        ? const <Color>[Color(0xFFFF1EE6), Color(0xFF9C12FF)]
                        : const <Color>[Color(0xFF3A2449), Color(0xFF22132D)],
                  ),
                  border: Border.all(
                    color: value ? AppPalette.gold : Colors.white24,
                    width: 1.4,
                  ),
                ),
                child: StrokedText(
                  Lingo.line(value ? Ph.settingsOn : Ph.settingsOff),
                  size: 13,
                  color: value ? AppPalette.gold : Colors.white70,
                  strokeWidth: 2.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
