import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../../components/api_image.dart';
import '../../../components/auth_widgets.dart';
import '../../../models/worker_details.dart';
import '../../../services/profile_service.dart';
import '../../../theme/background_linear_gradient.dart';
import '../../home/home_ui.dart' show HomeColors;
import '../profile_ui.dart';
import 'experience_dialog.dart';

const _maxPhotos = 12;
const _maxExperience = 20;

class WorkerDetailsScreen extends StatefulWidget {
  const WorkerDetailsScreen({super.key, this.onboarding = false});

  final bool onboarding;

  @override
  State<WorkerDetailsScreen> createState() => _WorkerDetailsScreenState();
}

class _WorkerDetailsScreenState extends State<WorkerDetailsScreen> {
  final _about = TextEditingController();
  final _price = TextEditingController();
  final _languages = TextEditingController();
  List<Experience> _experience = [];
  List<WorkPhoto> _photos = [];
  bool _loaded = false;
  bool _failed = false;
  bool _dirty = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in [_about, _price, _languages]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final d = await ProfileService.details();
      if (!mounted) return;
      setState(() {
        _about.text = d.about;
        _price.text = d.price?.toString() ?? '';
        _languages.text = d.languages.join(', ');
        _experience = [...d.experience];
        _photos = d.photos;
        _loaded = true;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  void _changed() {
    if (!_dirty) setState(() => _dirty = true);
  }

  Future<void> _editExperience([int? index]) async {
    final result = await askExperience(
        context, index == null ? null : _experience[index]);
    if (result == null || !mounted) return;
    setState(() {
      if (index == null) {
        _experience.add(result);
      } else {
        _experience[index] = result;
      }
      _dirty = true;
    });
  }

  Future<String?> _askDescription([String initial = '']) => showDialog<String>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _DescriptionDialog(initial),
      );

  Future<void> _photoAction(Future<WorkerDetails> Function() action) async {
    setState(() => _busy = true);
    await guarded(context, () async {
      final d = await action();
      if (mounted) setState(() => _photos = d.photos);
    });
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _addPhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_rounded),
              title: const Text('Take a photo'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_rounded),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;

    XFile? picked;
    try {
      picked = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 80,
      );
    } catch (_) {
      if (mounted) toast(context, 'Could not open the camera or gallery');
      return;
    }
    if (picked == null || !mounted) return;
    final path = picked.path;

    final description = await _askDescription();
    if (description == null || !mounted) return;
    await _photoAction(
        () => ProfileService.addWorkPhoto(path, description));
  }

  Future<void> _editPhoto(WorkPhoto p) async {
    final description = await _askDescription(p.description);
    if (description == null || !mounted) return;
    await _photoAction(
        () => ProfileService.editWorkPhoto(p.id, description));
  }

  Future<void> _removePhoto(WorkPhoto p) async {
    if (!await confirmDialog(context, 'Remove this photo?') || !mounted) return;
    await _photoAction(() => ProfileService.deleteWorkPhoto(p.id));
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    final price = int.tryParse(_price.text);
    if (price == 0) {
      toast(context, 'Enter a price above 0, or leave it empty.');
      return;
    }
    final languages = [
      for (final l in _languages.text.split(','))
        if (l.trim().isNotEmpty) l.trim()
    ];
    setState(() => _busy = true);
    final ok = await guarded(
        context,
        () => ProfileService.saveDetails(
              about: _about.text.trim(),
              price: price,
              languages: languages,
              experience: _experience,
            ));
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok) return;
    toast(context, 'Details saved');
    Navigator.of(context).pop();
  }

  Future<void> _leave() async {
    if (_busy) return;
    if (_dirty &&
        !await confirmDialog(context, 'Leave without saving your changes?')) {
      return;
    }
    if (mounted) Navigator.of(context).pop();
  }

  Widget _heading(String text) => Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 10),
        child: Text(text,
            style: const TextStyle(
                color: HomeColors.navy,
                fontSize: 17,
                fontWeight: FontWeight.w800)),
      );

  List<Widget> _form() => [
        if (widget.onboarding)
          const Text(
            'Your account is ready. Add your experience and photos of your '
            'work so customers can choose you.',
            style: TextStyle(color: HomeColors.muted, height: 1.4),
          ),
        _heading('Experience'),
        for (var i = 0; i < _experience.length; i++)
          ProfileCard(
            onTap: _busy ? null : () => _editExperience(i),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_experience[i].title,
                          style: const TextStyle(
                              color: HomeColors.navy,
                              fontWeight: FontWeight.w700)),
                      Text(
                        [
                          if (_experience[i].place.isNotEmpty)
                            _experience[i].place,
                          _experience[i].period,
                        ].join(' · '),
                        style: const TextStyle(color: HomeColors.muted),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Remove experience',
                  onPressed: _busy
                      ? null
                      : () => setState(() {
                            _experience.removeAt(i);
                            _dirty = true;
                          }),
                  icon: const Icon(Icons.delete_outline_rounded),
                ),
              ],
            ),
          ),
        if (_experience.length < _maxExperience)
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _editExperience(),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Add experience'),
          ),
        _heading('Work photos (${_photos.length}/$_maxPhotos)'),
        for (final p in _photos)
          ProfileCard(
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: ApiImage(p.url,
                      key: ValueKey(p.id), width: 72, height: 72),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(p.description,
                      maxLines: 3, overflow: TextOverflow.ellipsis),
                ),
                IconButton(
                  tooltip: 'Edit description',
                  onPressed: _busy ? null : () => _editPhoto(p),
                  icon: const Icon(Icons.edit_outlined),
                ),
                IconButton(
                  tooltip: 'Remove photo',
                  onPressed: _busy ? null : () => _removePhoto(p),
                  icon: const Icon(Icons.delete_outline_rounded),
                ),
              ],
            ),
          ),
        if (_photos.length < _maxPhotos)
          OutlinedButton.icon(
            onPressed: _busy ? null : _addPhoto,
            icon: const Icon(Icons.add_a_photo_outlined),
            label: const Text('Add work photo'),
          ),
        _heading('Other details'),
        TextField(
          controller: _about,
          onChanged: (_) => _changed(),
          maxLength: 1000,
          minLines: 3,
          maxLines: 6,
          decoration: const InputDecoration(
              labelText: 'About me', border: OutlineInputBorder()),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _price,
          onChanged: (_) => _changed(),
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(5),
          ],
          decoration: const InputDecoration(
              labelText: 'Price per visit',
              prefixText: '₹ ',
              border: OutlineInputBorder()),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _languages,
          onChanged: (_) => _changed(),
          decoration: const InputDecoration(
              labelText: 'Languages (separate with commas)',
              border: OutlineInputBorder()),
        ),
      ];

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_dirty && !_busy,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Your work details'),
          actions: [
            if (widget.onboarding)
              TextButton(onPressed: _leave, child: const Text('Skip')),
          ],
        ),
        body: PastelBackground(
          child: _loaded
              ? ListView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                  children: _form(),
                )
              : Center(
                  child: _failed
                      ? TextButton.icon(
                          onPressed: _load,
                          icon: const Icon(Icons.refresh_rounded,
                              color: AuthColors.blue),
                          label: const Text("Couldn't load. Tap to retry."),
                        )
                      : const CircularProgressIndicator(),
                ),
        ),
        bottomNavigationBar: _loaded
            ? SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                        backgroundColor: HomeColors.blue,
                        minimumSize: const Size.fromHeight(50)),
                    onPressed: _busy ? null : _save,
                    child: Text(_busy ? 'Please wait…' : 'Save details'),
                  ),
                ),
              )
            : null,
      ),
    );
  }
}

class _DescriptionDialog extends StatefulWidget {
  const _DescriptionDialog(this.initial);

  final String initial;

  @override
  State<_DescriptionDialog> createState() => _DescriptionDialogState();
}

class _DescriptionDialogState extends State<_DescriptionDialog> {
  late final _text = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Describe this work'),
        content: TextField(
          controller: _text,
          autofocus: true,
          maxLength: 200,
          maxLines: 3,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
              hintText: 'For example: Kitchen rewiring in Kakkanad'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: _text.text.trim().isEmpty
                  ? null
                  : () => Navigator.of(context).pop(_text.text.trim()),
              child: const Text('OK')),
        ],
      );
}
