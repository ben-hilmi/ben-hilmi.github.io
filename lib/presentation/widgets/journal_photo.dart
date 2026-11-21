import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/repositories/journal_repository.dart';

class JournalPhoto extends StatefulWidget {
  const JournalPhoto({
    super.key,
    required this.data,
    required this.placeholder,
    this.width,
    this.height,
    this.thumbnailWidth,
  });

  final String data;
  final WidgetBuilder placeholder;
  final double? width;
  final double? height;
  final int? thumbnailWidth;

  @override
  State<JournalPhoto> createState() => _JournalPhotoState();
}

class _JournalPhotoState extends State<JournalPhoto> {
  late Future<Uint8List> _bytes;

  @override
  void initState() {
    super.initState();
    _bytes = _read();
  }

  @override
  void didUpdateWidget(covariant JournalPhoto oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.data != oldWidget.data) _bytes = _read();
  }

  Future<Uint8List> _read() async {
    final String raw = widget.data;
    final JournalRepository? repository = context.read<JournalRepository?>();
    final String data = repository is PhotoJournalRepository
        ? await repository.resolvePhoto(raw)
        : raw;
    final int comma = data.indexOf(',');
    return base64Decode(
      data.startsWith('data:') && comma >= 0 ? data.substring(comma + 1) : data,
    );
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List>(
    key: ValueKey<String>(widget.data),
    future: _bytes,
    builder: (BuildContext context, AsyncSnapshot<Uint8List> snapshot) {
      final Uint8List? bytes = snapshot.data;
      if (bytes == null) return widget.placeholder(context);
      return Image.memory(
        bytes,
        width: widget.width,
        height: widget.height,
        cacheWidth: widget.thumbnailWidth,
        fit: BoxFit.cover,
        errorBuilder: (context, _, _) => widget.placeholder(context),
      );
    },
  );
}
