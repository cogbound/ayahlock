import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../data/backgrounds.dart';
import '../data/settings.dart';
import '../wallpaper/renderer.dart';
import '../wallpaper/service.dart';
import '../l10n/l10n.dart';
import '../premium/premium.dart';
import 'premium_screen.dart';

/// Position presets: vertical centre of the verse block.
const _presets = <String, double>{'Top': 0.34, 'Middle': 0.61, 'Bottom': 0.80};
const _green = Color(0xFF0F6B55);

/// Choose a background (pattern, minimal or your own photo) and move the verse.
// Free: Emerald, Minimal, Night sky and your own photo, with the verse in the
// default spot. Premium: all themes and photos, and moving or styling the verse.
class EditorScreen extends StatefulWidget {
  final AppState state;
  EditorScreen({super.key, required this.state});

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  late final AppSettings draft = widget.state.settings.copy();
  ui.Image? photo; // small copy of the draft photo, for the preview
  ui.Image? preview;
  bool rendering = false, dirty = false, saving = false;
  List<String> bundled = []; // photos from assets/backgrounds/
  bool _paywallOpen = false;

  bool get _pro => widget.state.isPremium;

  /// Opens the Premium screen once (sliders fire many times while dragging).
  Future<void> _needPremium() async {
    if (_paywallOpen) return;
    _paywallOpen = true;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => PremiumScreen(state: widget.state)));
    _paywallOpen = false;
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    // Earlier versions kept the user's photo only in photoPath.
    final current = draft.photoPath;
    if (draft.myPhotoPath == null && current != null && !current.startsWith('asset:')) {
      draft.myPhotoPath = current;
    }
    bundledPhotos().then((list) {
      if (mounted) setState(() => bundled = list);
    });
    _loadDraftPhoto().then((_) => _render());
  }

  @override
  void dispose() {
    photo?.dispose();
    preview?.dispose();
    super.dispose();
  }

  Future<void> _loadDraftPhoto() async {
    final path = draft.photoPath;
    if (path == null || draft.style != WallStyle.photo) return;
    final img = await decodePhoto(await WallpaperService.readPhoto(path), targetWidth: 720);
    photo?.dispose();
    photo = img;
  }

  /// Redraws a small preview. While one is being drawn, further changes are
  /// collected and drawn once it finishes, so dragging stays smooth.
  Future<void> _render() async {
    if (rendering) {
      dirty = true;
      return;
    }
    rendering = true;
    do {
      dirty = false;
      final img = await renderWallpaperImage(widget.state.verse!, draft, 360, 780, photo: photo);
      if (!mounted) {
        img.dispose();
        return;
      }
      final old = preview;
      setState(() => preview = img);
      WidgetsBinding.instance.addPostFrameCallback((_) => old?.dispose());
    } while (dirty);
    rendering = false;
  }

  void _change(void Function(AppSettings d) f) {
    setState(() => f(draft));
    _render();
  }

  Future<void> _choosePhoto() async {
    final path = await widget.state.pickPhoto();
    if (path == null) return;
    draft.myPhotoPath = path;
    await _usePhoto(path);
  }

  Future<void> _usePhoto(String path) async {
    draft.photoPath = path;
    draft.style = WallStyle.photo;
    await _loadDraftPhoto();
    if (mounted) setState(() {});
    _render();
  }

  void _useTheme(String key) => _change((x) {
        x.style = key == 'minimal' ? WallStyle.minimal : WallStyle.pattern;
        x.themeKey = key;
      });

  Future<void> _useMyPhoto() async {
    final mine = draft.myPhotoPath;
    if (mine == null) return _choosePhoto();
    await _usePhoto(mine);
  }

  /// A scrolling row of backgrounds: your photo, the drawn themes, then bundled photos.
  Widget _backgroundPicker() {
    final photoInUse = draft.style == WallStyle.photo ? draft.photoPath : null;
    final themeInUse = photoInUse == null ? themeOf(draft).key : null;

    Widget tile(String label, bool selected, VoidCallback onTap, Widget child, {bool locked = false}) => Padding(
          padding: const EdgeInsetsDirectional.only(end: 10),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            child: Column(
              children: [
                Container(
                  width: 60,
                  height: 104,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: selected ? _green : const Color(0xFFDCE3DF),
                      width: selected ? 3 : 1,
                    ),
                  ),
                  child: locked
                      ? Stack(fit: StackFit.expand, children: [
                          child,
                          const Align(
                            alignment: AlignmentDirectional.topEnd,
                            child: Padding(
                              padding: EdgeInsets.all(4),
                              child: Icon(Icons.lock, size: 16, color: Colors.white),
                            ),
                          ),
                        ])
                      : child,
                ),
                const SizedBox(height: 4),
                SizedBox(
                  width: 64,
                  child: Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 11)),
                ),
              ],
            ),
          ),
        );

    return SizedBox(
      height: 132,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          tile(
            t('My photo'),
            photoInUse != null && photoInUse == draft.myPhotoPath,
            _useMyPhoto,
            const ColoredBox(
              color: Color(0xFFE5ECE9),
              child: Center(child: Icon(Icons.add_photo_alternate_outlined, color: _green)),
            ),
          ),
          for (final th in wallThemes)
            tile(
              t(th.name),
              themeInUse == th.key,
              !_pro && !freeThemes.contains(th.key) ? _needPremium : () => _useTheme(th.key),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: th.background,
                  ),
                ),
              ),
              locked: !_pro && !freeThemes.contains(th.key),
            ),
          for (final a in bundled)
            tile(
              t('Photo'),
              photoInUse == 'asset:$a',
              _pro ? () => _usePhoto('asset:$a') : _needPremium,
              Image.asset(a, fit: BoxFit.cover, cacheWidth: 120),
              locked: !_pro,
            ),
        ],
      ),
    );
  }

  Future<void> _save() async {
    setState(() => saving = true);
    await widget.state.saveDesign(draft);
    if (mounted) Navigator.of(context).pop();
  }

  String? get _presetKey {
    for (final e in _presets.entries) {
      if ((draft.textPos - e.value).abs() < 0.01) return e.key;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isPhoto = draft.style == WallStyle.photo;

    return Scaffold(
      appBar: AppBar(
        title: Text(t('Edit lock screen')),
        actions: [
          TextButton(onPressed: saving ? null : _save, child: Text(t('Save'))),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              flex: 5,
              child: Padding(
                padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Center(
                  child: AspectRatio(
                    aspectRatio: 360 / 780,
                    child: LayoutBuilder(
                      builder: (context, c) => GestureDetector(
                        onVerticalDragStart: (_) {
                          if (!_pro) _needPremium();
                        },
                        onVerticalDragUpdate: _pro
                            ? (d) => _change((x) =>
                                x.textPos = (x.textPos + d.delta.dy / c.maxHeight).clamp(0.12, 0.92).toDouble())
                            : null,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(20),
                          child: preview == null
                              ? ColoredBox(color: Color(0xFF0B2E26))
                              : RawImage(image: preview, fit: BoxFit.cover),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Text(t('Drag the verse up or down'),
                style: theme.textTheme.bodySmall?.copyWith(color: Color(0xFF52655E))),
            Expanded(
              flex: 4,
              child: ListView(
                padding: EdgeInsets.fromLTRB(16, 8, 16, 16),
                children: [
                  Text(t('Background'), style: TextStyle(fontWeight: FontWeight.w600)),
                  SizedBox(height: 8),
                  _backgroundPicker(),
                  if (isPhoto && draft.photoPath == draft.myPhotoPath)
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: TextButton.icon(
                        onPressed: _choosePhoto,
                        icon: Icon(Icons.photo_library_outlined),
                        label: Text(t('Choose another photo')),
                      ),
                    ),
                  _row(
                    t('Position'),
                    SegmentedButton<String>(
                      showSelectedIcon: false,
                      emptySelectionAllowed: true,
                      segments: [
                        for (final k in _presets.keys) ButtonSegment(value: k, label: Text(t(k))),
                      ],
                      selected: {if (_presetKey != null) _presetKey!},
                      onSelectionChanged: (v) {
                        if (!_pro) {
                          _needPremium();
                          return;
                        }
                        if (v.isNotEmpty) _change((x) => x.textPos = _presets[v.first]!);
                      },
                    ),
                  ),
                  _row(
                    t('Align'),
                    SegmentedButton<String>(
                      showSelectedIcon: false,
                      segments: [
                        ButtonSegment(value: 'left', icon: Icon(Icons.format_align_left), tooltip: t('Left')),
                        ButtonSegment(value: 'center', icon: Icon(Icons.format_align_center), tooltip: t('Center')),
                        ButtonSegment(value: 'right', icon: Icon(Icons.format_align_right), tooltip: t('Right')),
                      ],
                      selected: {draft.align},
                      onSelectionChanged: (v) => _pro ? _change((x) => x.align = v.first) : _needPremium(),
                    ),
                  ),
                  _row(
                    t('Text size'),
                    Slider(
                      value: draft.textScale,
                      min: 0.7,
                      max: 1.5,
                      divisions: 8,
                      onChanged: (v) => _pro ? _change((x) => x.textScale = v) : _needPremium(),
                    ),
                  ),
                  if (isPhoto)
                    _row(
                      t('Darken photo'),
                      Slider(
                        value: draft.overlay,
                        min: 0,
                        max: 0.8,
                        divisions: 16,
                        onChanged: (v) => _pro ? _change((x) => x.overlay = v) : _needPremium(),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(String label, Widget control) => Padding(
        padding: EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            SizedBox(
              width: 96,
              child: Row(children: [
                Flexible(child: Text(label, style: TextStyle(fontWeight: FontWeight.w600))),
                if (!_pro) const Padding(
                  padding: EdgeInsetsDirectional.only(start: 4),
                  child: Icon(Icons.lock, size: 14, color: Color(0xFF8A9791)),
                ),
              ]),
            ),
            Expanded(child: Align(alignment: Alignment.centerRight, child: control)),
          ],
        ),
      );
}
