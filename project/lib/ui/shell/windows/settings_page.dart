import 'package:animego/core/AppLanguage.dart';
import 'package:animego/core/AppLocalizations.dart';
import 'package:animego/core/Global.dart';
import 'package:animego/core/http/CloudflareManager.dart';
import 'package:animego/core/source/SourceManager.dart';
import 'package:animego/ui/shell/ShellComponents.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart' show LicensePage;
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher_string.dart';

/// Settings page for the Windows shell.
///
/// Same options as the Material settings, rendered with Fluent controls.
class WindowsSettingsPage extends StatefulWidget {
  const WindowsSettingsPage({super.key});

  @override
  State<WindowsSettingsPage> createState() => _WindowsSettingsPageState();
}

class _WindowsSettingsPageState extends State<WindowsSettingsPage> {
  final global = Global();
  bool? hideDUB;

  @override
  void initState() {
    super.initState();
    hideDUB = global.hideDUB;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final source = SourceManager().active;
    return ScaffoldPage(
      header: PageHeader(
        // A pushed route hides the pane, so the way back has to live here.
        // It stays put in every pane display mode, widescreen included.
        // Fluent's icon buttons draw a 14px glyph by default, which reads as
        // tiny in a page header, so size the back arrow up to match the title.
        leading: IconButton(
          icon: Icon(WindowsIcons.back, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(l10n.settings),
      ),
      content: ListView(
        children: [
          if (source.isConfigurable)
            _SettingsTile(
              title: l10n.websiteDomain,
              subtitle: source.baseUrl,
              onTap: editDomain,
            ),
          if (source.requiresCloudflare && CloudflareManager().isSupported)
            _SettingsTile(
              title: l10n.verifySiteAccess,
              subtitle: l10n.verifySiteAccessSubtitle,
              onTap: verifyAccess,
            ),
          ListTile(
            title: Text(l10n.hideDub),
            subtitle: Text(l10n.hideDubSubtitle),
            trailing: Checkbox(
              checked: hideDUB,
              onChanged: updateHideDUB,
            ),
          ),
          ListTile(
            title: Text(l10n.askPlayerChoice),
            subtitle: Text(l10n.askPlayerChoiceSubtitle),
            trailing: ToggleSwitch(
              checked: global.askPlayerChoice,
              onChanged: (value) {
                global.askPlayerChoice = value;
                setState(() {});
              },
            ),
          ),
          ListTile(
            title: Text(l10n.textSize),
            subtitle: const _FontScaleSlider(),
          ),
          ListTile(
            title: Text(l10n.forceDarkMode),
            subtitle: Text(l10n.forceDarkModeSubtitle),
            trailing: ToggleSwitch(
              checked: global.forceDark ?? false,
              onChanged: (value) {
                // Turning it off goes back to following the system.
                global.forceDark = value ? true : null;
                setState(() {});
              },
            ),
          ),
          ListTile(
            title: Text(l10n.language),
            subtitle: Text(l10n.languageName(global.language)),
            trailing: DropDownButton(
              title: Text(l10n.languageName(global.language)),
              items: [
                for (final language in AppLanguage.values)
                  MenuFlyoutItem(
                    text: Text(l10n.languageName(language)),
                    selected: language == global.language,
                    onPressed: () {
                      global.language = language;
                      setState(() {});
                    },
                  ),
              ],
            ),
          ),
          const Divider(),
          _SettingsTile(
            title: l10n.feedback,
            subtitle: l10n.feedbackSubtitle,
            onTap: () => launchUrlString(Global.email),
          ),
          _SettingsTile(
            title: l10n.shareAnimeGo,
            subtitle: l10n.shareAnimeGoSubtitle,
            onTap: () => SharePlus.instance.share(
              ShareParams(text: Global.latestRelease),
            ),
          ),
          const Divider(),
          _SettingsTile(
            title: l10n.sourceCode,
            subtitle: Global.github,
            onTap: () => launchUrlString(Global.github),
          ),
          _SettingsTile(
            title: l10n.licenses,
            subtitle: l10n.licensesSubtitle,
            onTap: () => showLicenses(context),
          ),
          _SettingsTile(
            title: l10n.checkForUpdate,
            subtitle: Global.appVersion,
            onTap: () => global.checkForUpdate(context, force: true),
          ),
        ],
      ),
    );
  }

  /// Edits the active source's base URL, mirrors rotating the domain often.
  Future<void> editDomain() async {
    final source = SourceManager().active;
    final controller = TextEditingController(text: source.baseUrl);
    final l10n = AppLocalizations.of(context);
    final value = await showDialog<String>(
      context: context,
      builder: (c) => ContentDialog(
        title: Text(l10n.domainDialogTitle(source.name)),
        content: TextBox(
          controller: controller,
          placeholder: 'https://example.com/',
        ),
        actions: [
          Button(
            onPressed: () => Navigator.pop(c),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, controller.text),
            child: Text(l10n.save),
          ),
        ],
      ),
    );
    if (value == null || value.trim().isEmpty) return;
    await SourceManager().updateBaseUrl(source.id, value);
    if (!mounted) return;
    setState(() {});
  }

  /// Runs the Cloudflare browser check for the active source.
  Future<void> verifyAccess() async {
    final source = SourceManager().active;
    final dark = FluentTheme.of(context).brightness == Brightness.dark;
    final ok = await CloudflareManager().verify(
      source.id,
      source.baseUrl,
      dark: dark,
    );
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    // No message surface on the Fluent shell yet, so this stays silent.
    shellComponentsOf(context).showMessage(
      context,
      ok ? l10n.accessVerified : l10n.verificationFailed,
    );
  }

  /// Hides dub. The value may be null, so the checkbox keeps its third state.
  Future<void> updateHideDUB(bool? value) async {
    if (value == hideDUB) return;
    global.hideDUB = value;
    setState(() {
      hideDUB = value;
    });
  }

  void showLicenses(BuildContext context) {
    Navigator.of(context).push(
      FluentPageRoute<void>(
        builder: (context) => LicensePage(
          applicationName: 'AnimeGo',
          applicationVersion: Global.appVersion,
          applicationLegalese: AppLocalizations.of(context).appLegalese,
        ),
      ),
    );
  }
}

/// The text size slider.
///
/// It listens to [Global.fontScaleNotifier] rather than holding its own value,
/// because the app root reads the same notifier to rebuild every page behind it.
class _FontScaleSlider extends StatelessWidget {
  const _FontScaleSlider();

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<double>(
      valueListenable: Global.fontScaleNotifier,
      builder: (context, scale, _) => Row(
        children: [
          const Text('A', style: TextStyle(fontSize: 12)),
          Expanded(
            // Directional mode leaves arrow up/down unhandled by the slider so
            // focus can move on to the switches above and below it. Left and
            // right still change the text size.
            child: MediaQuery(
              data: MediaQuery.of(context).copyWith(
                navigationMode: NavigationMode.directional,
              ),
              child: Focus(
                canRequestFocus: false,
                skipTraversal: true,
                onKeyEvent: _onKeyEvent,
                child: Slider(
                  value: scale.clamp(
                    Global.minFontScale,
                    Global.maxFontScale,
                  ),
                  min: Global.minFontScale,
                  max: Global.maxFontScale,
                  divisions: 17,
                  label: '${(scale * 100).round()}%',
                  onChanged: (value) => Global().fontScale = value,
                ),
              ),
            ),
          ),
          const Text('A', style: TextStyle(fontSize: 20)),
        ],
      ),
    );
  }

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key != LogicalKeyboardKey.keyA && key != LogicalKeyboardKey.keyD) {
      return KeyEventResult.ignored;
    }
    final delta = key == LogicalKeyboardKey.keyD ? 0.1 : -0.1;
    final next = ((Global().fontScale + delta) * 10).round() / 10;
    Global().fontScale = next;
    return KeyEventResult.handled;
  }
}

/// A row in the settings list: title, subtitle, tap target.
class _SettingsTile extends StatelessWidget {
  const _SettingsTile({
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Text(title),
      subtitle: Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
      onPressed: onTap,
    );
  }
}