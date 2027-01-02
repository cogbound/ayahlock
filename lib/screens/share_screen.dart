import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart' show ImagePicker, ImageSource, XFile;
import 'package:lock_wallpaper/lock_wallpaper.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart' show SharePlus, ShareParams;

import '../app_state.dart';
import '../data/verses.dart';
import '../l10n/l10n.dart';
import '../wallpaper/renderer.dart' show decodePhoto;
import '../wallpaper/service.dart' show WallpaperService, isAndroidDevice;
import '../wallpaper/share_card.dart';
import 'premium_screen.dart';

/// Shown at the bottom of every shared image.
const appName = 'Ayahlock';

/// Play Store link, added to the shared text once the app is published.
const appLink = '';

Future<void> openShare(BuildContext context, AppState state, Verse verse) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => ShareScreen(state: state, verse: verse)));

/// Share a verse as an image: pick a size for the social network and a background.
/// The lock screen design is not changed here.
class ShareScreen extends StatefulWidget {
  final AppState state;
  final Verse verse;
  const ShareScreen({super.key, required this.state, required this.verse});

  @override
  State<ShareScreen> createState() => _ShareScreenState();
}

class _ShareScreenState extends State<ShareScreen> {
  // Remembered while the app is open, so the next share starts the same way.
  static String _lastFormat = 'story';
  static String _lastStyle = 'emerald';

  String format = _lastFormat;
  String styleKey = _lastStyle;
  ui.Image? preview;
  ui.Image? userPhoto;
  bool busy = false;
  int _renderId = 0;

  AppState get state => widget.state;
  ShareStyle get style => shareStyleFor(styleKey);
  bool get locked => !state.isPremium && !style.free;
  ({int w, int h}) get size => shareFormats[format]!;

  @override
  void initState() {
    super.initState();
    _loadSavedPhoto();
    _render();
  }

  @override
  void dispose() {
    preview?.dispose();
    userPhoto?.dispose();
    super.dispose();
  }

  /// Starts with the photo the user already chose for the lock screen, if any.
  Future<void> _loadSavedPhoto() async {
    final path = state.settings.myPhotoPath;
    if (path == null) return;
    try {
      final img = await decodePhoto(await WallpaperService.readPhoto(path), targetWidth: 1080);
      if (!mounted) {
        img?.dispose();
        return;
      }
      setState(() => userPhoto = img);
      if (styleKey == 'yours') _render();
    } catch (_) {}
  }

  Future<void> _pickPhoto() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1600, imageQuality: 92);
    if (x == null) return;
    final img = await decodePhoto(await x.readAsBytes(), targetWidth: 1080);
    if (img == null || !mounted) return;
    final old = userPhoto;
    setState(() {
      userPhoto = img;
      styleKey = _lastStyle = 'yours';
    });
    old?.dispose();
    _render();
  }

  Future<ui.Image> _draw(int w, int h) => renderShareCard(
        verse: widget.verse,
        lang: state.settings.lang,
        style: style,
        width: w,
        height: h,
        appName: appName,
        tagline: t('A verse on your lock screen, every day'),
        photo: userPhoto,
      );

  Future<void> _render() async {
    final id = ++_renderId;
    final img = await _draw(size.w ~/ 3, size.h ~/ 3);
    if (!mounted || id != _renderId) {
      img.dispose();
      return;
    }
    final old = preview;
    setState(() => preview = img);
    WidgetsBinding.instance.addPostFrameCallback((_) => old?.dispose());
  }

  String get _text {
    final lang = state.settings.lang;
    final link = appLink.isEmpty ? '' : '\n\n$appName: $appLink';
    return '${widget.verse.translation(lang)}\n— ${widget.verse.label}$link';
  }

  Future<File> _fullImageFile() async {
    final img = await _draw(size.w, size.h);
    final png = await shareCardPng(img);
    img.dispose();
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/verse_${widget.verse.ref.replaceAll(':', '_')}_$format.png');
    await file.writeAsBytes(png, flush: true);
    return file;
  }

  Future<void> _share() async {
    setState(() => busy = true);
    try {
      if (!isAndroidDevice) {
        await SharePlus.instance.share(ShareParams(text: _text)); // Chrome preview: text only
      } else {
        final file = await _fullImageFile();
        // Image only: the verse is already in the picture, so no caption text is added
        // (Facebook and WhatsApp would otherwise repeat it). Once the app is on the
        // Play Store, only a short link is added.
        await SharePlus.instance.share(ShareParams(
          files: [XFile(file.path)],
          text: appLink.isEmpty ? null : '$appName: $appLink',
        ));
      }
    } catch (e) {
      _toast('$e');
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> _save() async {
    setState(() => busy = true);
    try {
      final file = await _fullImageFile();
      final name = 'verse_${widget.verse.ref.replaceAll(':', '_')}_${DateTime.now().millisecondsSinceEpoch}.png';
      final ok = await LockWallpaper.saveImage(file.path, name);
      _toast(ok ? t('Saved to your gallery') : t('Saving needs Android 10 or newer. Use Share instead.'));
    } catch (e) {
      _toast('$e');
    }
    if (mounted) setState(() => busy = false);
  }

  void _toast(String msg) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  void _pickStyle(ShareStyle st) {
    if (st.photo && (userPhoto == null || styleKey == 'yours')) {
      _pickPhoto();
      return;
    }
    setState(() => styleKey = _lastStyle = st.key);
    _render();
  }

  @override
  Widget build(BuildContext context) {
    final sz = size;
    final pro = state.isPremium;
    return Scaffold(
      backgroundColor: const Color(0xFFF4F8F6),
      appBar: AppBar(title: Text(t('Share verse')), backgroundColor: Colors.white, surfaceTintColor: Colors.white),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
                child: Center(
                  child: AspectRatio(
                    aspectRatio: sz.w / sz.h,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            boxShadow: const [
                              BoxShadow(color: Color(0x3812201B), blurRadius: 30, offset: Offset(0, 10)),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: preview == null
                                ? const ColoredBox(color: Color(0xFF0B2E26))
                                : RawImage(image: preview, fit: BoxFit.cover),
                          ),
                        ),
                        if (locked)
                          Positioned(
                            top: 8,
                            right: 8,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: const Color(0xBF12201B),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text('★ ${t('Premium')}',
                                  style: const TextStyle(
                                      fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFFF4E3B8))),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: SegmentedButton<String>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(value: 'story', label: _formatLabel(t('Story'), '9:16')),
                  ButtonSegment(value: 'square', label: _formatLabel(t('Square'), '1:1')),
                  ButtonSegment(value: 'portrait', label: _formatLabel(t('Portrait'), '4:5')),
                ],
                selected: {format},
                onSelectionChanged: (v) {
                  setState(() => format = _lastFormat = v.first);
                  _render();
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
              child: Row(
                children: [
                  Text(t('Background'), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                  const Spacer(),
                  Flexible(
                    child: Text(t('Your lock screen stays the same'),
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, color: Color(0xFF52655E))),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 98,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                itemCount: shareStyles.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (context, i) {
                  final st = shareStyles[i];
                  return _StyleTile(
                    style: st,
                    selected: st.key == styleKey,
                    locked: !pro && !st.free,
                    photo: st.photo ? userPhoto : null,
                    onTap: () => _pickStyle(st),
                  );
                },
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: Color(0xFFE5ECE9))),
              ),
              child: Row(
                children: [
                  if (isAndroidDevice && !locked) ...[
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(minimumSize: const Size(0, 52)),
                      onPressed: busy || preview == null ? null : _save,
                      icon: const Icon(Icons.download_rounded),
                      label: Text(t('Save')),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: locked
                        ? FilledButton.icon(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size.fromHeight(52),
                              backgroundColor: const Color(0xFFC99A3A),
                            ),
                            onPressed: () async {
                              await Navigator.of(context)
                                  .push(MaterialPageRoute(builder: (_) => PremiumScreen(state: state)));
                              if (mounted) setState(() {});
                            },
                            icon: const Icon(Icons.star_rounded),
                            label: Text(t('Unlock with Premium')),
                          )
                        : FilledButton.icon(
                            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                            onPressed: busy || preview == null ? null : _share,
                            icon: busy
                                ? const SizedBox(
                                    width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                                : const Icon(Icons.share),
                            label: Text(t('Share')),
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

  Widget _formatLabel(String name, String ratio) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
          Text(ratio, style: const TextStyle(fontSize: 10, color: Color(0xFF52655E))),
        ],
      );
}

class _StyleTile extends StatelessWidget {
  final ShareStyle style;
  final bool selected, locked;
  final ui.Image? photo;
  final VoidCallback onTap;
  const _StyleTile(
      {required this.style, required this.selected, required this.locked, required this.photo, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = style.colors;
    final Widget fill;
    if (style.photo && photo != null) {
      fill = RawImage(image: photo, fit: BoxFit.cover);
    } else if (style.photo) {
      fill = const ColoredBox(
        color: Colors.white,
        child: Center(child: Icon(Icons.add_photo_alternate_outlined, color: Color(0xFF0F6B55))),
      );
    } else {
      fill = DecoratedBox(
        decoration: BoxDecoration(
          gradient: style.radial
              ? RadialGradient(center: Alignment.topCenter, radius: 1.3, colors: colors)
              : LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors),
        ),
        child: style.hills
            ? const Align(
                alignment: Alignment.bottomCenter,
                child: Icon(Icons.terrain, size: 34, color: Color(0xFF2A3834)),
              )
            : null,
      );
    }
    return Semantics(
      button: true,
      selected: selected,
      label: t(style.name),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          width: 62,
          child: Column(
            children: [
              Container(
                width: 58,
                height: 74,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: selected ? const Color(0xFF0F6B55) : const Color(0x1F12201B),
                    width: selected ? 3 : 1,
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(selected ? 9 : 11),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      fill,
                      if (locked)
                        const Positioned(
                          top: 4,
                          right: 4,
                          child: CircleAvatar(
                            radius: 9,
                            backgroundColor: Color(0xB312201B),
                            child: Icon(Icons.lock, size: 10, color: Color(0xFFF4E3B8)),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 5),
              Text(
                t(style.name),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? const Color(0xFF0F6B55) : const Color(0xFF52655E),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
