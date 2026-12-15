import 'package:animego/core/Global.dart';
import 'package:animego/core/http/CloudflareManager.dart';
import 'package:animego/core/source/SourceManager.dart';
import 'package:animego/ui/widget/AnimeFlatButton.dart';
import 'package:flutter/material.dart';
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
    return Scaffold(
      appBar: widget.showAppBar ? AppBar(title: Text('Settings')) : null,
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
              title: Text('Website domain'),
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
              title: Text('Verify site access'),
              subtitle:
                  Text('Open the browser check if this source fails to load'),
              onTap: verifyAccess,
            ),
          CheckboxListTile(
            title: Text('Hide Dub'),
            subtitle: Text('Hide all dub anime if you prefer sub'),
            onChanged: (bool? value) => updateHideDUB(value),
            value: hideDUB,
          ),
          SwitchListTile(
            title: Text('Ask which player to use'),
            subtitle: Text('Show built-in vs other apps prompt on Android'),
            value: global.askPlayerChoice,
            onChanged: (value) {
              global.askPlayerChoice = value;
              setState(() {});
            },
          ),
          ListTile(
            title: Text('Text size'),
            subtitle: _FontScaleSlider(),
          ),
          SwitchListTile(
            title: Text('Force dark mode'),
            subtitle: Text('Stay dark even when the system is light'),
            value: global.forceDark ?? false,
            onChanged: (value) {
              // Turning it off goes back to following the system.
              global.forceDark = value ? true : null;
              setState(() {});
            },
          ),
          Divider(),
          ListTile(
            title: Text('Feedback'),
            subtitle: Text('Send an email to the developer'),
            onTap: () => launchUrlString(Global.email),
          ),
          ListTile(
            onTap: () {
              SharePlus.instance.share(
                ShareParams(text: Global.latestRelease),
              );
            },
            title: Text('Share AnimeGo'),
            subtitle: Text('Share to your friends if you like AnimeGo'),
          ),
          Divider(),
          ListTile(
            title: Text('Source code'),
            subtitle: Text(Global.github),
            onTap: () => launchUrlString(Global.github),
          ),
          ListTile(
            title: Text('Licenses'),
            subtitle: Text('Check all open source licenses'),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (BuildContext context) => LicensePage(
                    applicationName: 'AnimeGo',
                    applicationVersion: Global.appVersion,
                    applicationLegalese: 'An unofficial anime streaming app',
                  ),
                ),
              );
            },
          ),
          ListTile(
            title: Text('Check for update'),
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
      builder: (c) => AlertDialog(
        title: Text('${source.name} domain'),
        content: TextField(
          controller: controller,
          autocorrect: false,
          decoration: InputDecoration(hintText: 'https://example.com/'),
        ),
        actions: [
          AnimeFlatButton(
            onPressed: () => Navigator.pop(c),
            child: Text('Cancel'),
          ),
          AnimeFlatButton(
            onPressed: () => Navigator.pop(c, controller.text),
            child: Text('Save'),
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
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ok = await CloudflareManager().verify(
      source.id,
      source.baseUrl,
      dark: dark,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(ok ? 'Access verified' : 'Verification failed'),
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
