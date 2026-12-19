import 'package:animego/core/AppLanguage.dart';
import 'package:animego/core/AppLocalizations.dart';
import 'package:animego/core/Global.dart';
import 'package:animego/core/http/CloudflareManager.dart';
import 'package:animego/core/source/SourceManager.dart';
import 'package:animego/ui/widget/AnimeFlatButton.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher_string.dart';

/// Settings class
class Settings extends StatefulWidget {
  const Settings({
    Key? key,
    this.showAppBar = true,
  }) : super(key: key);

  final bool showAppBar;

  @override
  _SettingsState createState() => _SettingsState();
}

class _SettingsState extends State<Settings> {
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
    return Scaffold(
      appBar: widget.showAppBar ? AppBar(title: Text(l10n.settings)) : null,
      body: ListView(
        children: <Widget>[
          // ListTile(
          //   isThreeLine: true,
          //   title: Text('Support me :)'),
          //   subtitle: Text(
          //       'If you really like this app, you can consider buying me a pizza but any amount is greatly appreciated'),
          //   onTap: () => launchUrlString('https://www.paypal.me/yihengquan'),
          // ),
          if (SourceManager().active.isConfigurable)
            ListTile(
              title: Text(l10n.websiteDomain),
              subtitle: Text(
                SourceManager().active.baseUrl,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              onTap: editDomain,
            ),
          if (SourceManager().active.requiresCloudflare &&
              CloudflareManager().isSupported)
            ListTile(
              title: Text(l10n.verifySiteAccess),
              subtitle: Text(l10n.verifySiteAccessSubtitle),
              onTap: verifyAccess,
            ),
          CheckboxListTile(
            title: Text(l10n.hideDub),
            subtitle: Text(l10n.hideDubSubtitle),
            onChanged: (bool? value) => updateHideDUB(value),
            value: hideDUB,
          ),
          SwitchListTile(
            title: Text(l10n.askPlayerChoice),
            subtitle: Text(l10n.askPlayerChoiceSubtitle),
            value: global.askPlayerChoice,
            onChanged: (value) {
              global.askPlayerChoice = value;
              setState(() {});
            },
          ),
          ListTile(
            title: Text(l10n.textSize),
            subtitle: _FontScaleSlider(),
          ),
          SwitchListTile(
            title: Text(l10n.forceDarkMode),
            subtitle: Text(l10n.forceDarkModeSubtitle),
            value: global.forceDark ?? false,
            onChanged: (value) {
              // Turning it off goes back to following the system.
              global.forceDark = value ? true : null;
              setState(() {});
            },
          ),
          ListTile(
            title: Text(l10n.language),
            subtitle: Text(l10n.languageName(global.language)),
            trailing: DropdownButton<AppLanguage>(
              value: global.language,
              underline: const SizedBox.shrink(),
              onChanged: (value) {
                if (value == null) return;
                global.language = value;
                setState(() {});
              },
              items: [
                for (final language in AppLanguage.values)
                  DropdownMenuItem(
                    value: language,
                    child: Text(l10n.languageName(language)),
                  ),
              ],
            ),
          ),
          const Divider(),
          ListTile(
            title: Text(l10n.feedback),
            subtitle: Text(l10n.feedbackSubtitle),
            onTap: () => launchUrlString(Global.email),
          ),
          ListTile(
            onTap: () {
              SharePlus.instance.share(
                ShareParams(text: Global.latestRelease),
              );
            },
            title: Text(l10n.shareAnimeGo),
            subtitle: Text(l10n.shareAnimeGoSubtitle),
          ),
          const Divider(),
          ListTile(
            title: Text(l10n.sourceCode),
            subtitle: Text(Global.github),
            onTap: () => launchUrlString(Global.github),
          ),
          ListTile(
            title: Text(l10n.licenses),
            subtitle: Text(l10n.licensesSubtitle),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (BuildContext context) => LicensePage(
                    applicationName: 'AnimeGo',
                    applicationVersion: Global.appVersion,
                    applicationLegalese:
                        AppLocalizations.of(context).appLegalese,
                  ),
                ),
              );
            },
          ),
          ListTile(
            title: Text(l10n.checkForUpdate),
            subtitle: Text(Global.appVersion),
            onTap: () => global.checkForUpdate(context, force: true),
          ),
        ],
      ),
    );
  }

  /// Hides dub
  Future<void> updateHideDUB(bool? value) async {
    if (value == hideDUB) return;
    global.hideDUB = value;
    setState(() {
      hideDUB = value;
    });
  }

  /// Edit the active source's base URL (mirrors rotate often).
  Future<void> editDomain() async {
    final source = SourceManager().active;
    final controller = TextEditingController(text: source.baseUrl);
    final value = await showDialog<String>(
      context: context,
      builder: (c) {
        final l10n = AppLocalizations.of(c);
        return AlertDialog(
          title: Text(l10n.domainDialogTitle(source.name)),
          content: TextField(
            controller: controller,
            autocorrect: false,
            decoration: InputDecoration(hintText: 'https://example.com/'),
          ),
          actions: [
            AnimeFlatButton(
              onPressed: () => Navigator.pop(c),
              child: Text(l10n.cancel),
            ),
            AnimeFlatButton(
              onPressed: () => Navigator.pop(c, controller.text),
              child: Text(l10n.save),
            ),
          ],
        );
      },
    );
    if (value == null || value.trim().isEmpty) return;
    await SourceManager().updateBaseUrl(source.id, value);
    if (!mounted) return;
    setState(() {});
  }

  /// Runs the Cloudflare browser check for the active source.
  Future<void> verifyAccess() async {
    final source = SourceManager().active;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ok = await CloudflareManager().verify(
      source.id,
      source.baseUrl,
      dark: dark,
    );
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(ok ? l10n.accessVerified : l10n.verificationFailed),
      ),
    );
  }
}

/// The text size slider.
///
/// It listens to [Global.fontScaleNotifier] rather than holding its own value,
/// because the app root reads the same notifier to rebuild every page behind it.
class _FontScaleSlider extends StatelessWidget {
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
