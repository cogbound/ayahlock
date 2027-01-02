import 'package:flutter/foundation.dart';

/// A prayer alarm that is ringing right now.
@immutable
class RingingAlarm {
  final int id; // of its notification
  final String title; // the prayer's name
  final String body;
  const RingingAlarm(this.id, this.title, this.body);

  @override
  bool operator ==(Object other) => other is RingingAlarm && other.id == id && other.title == title && other.body == body;

  @override
  int get hashCode => Object.hash(id, title, body);
}

/// Null when nothing rings. The alarm page covers the app while it is set.
final ringing = ValueNotifier<RingingAlarm?>(null);
