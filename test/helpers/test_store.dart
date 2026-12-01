import 'dart:io';

import 'package:hive/hive.dart';
import 'package:studentflow/repositories/local_store.dart';
import 'package:studentflow/services/app_store.dart';
import 'package:studentflow/services/notification_service.dart';
import 'package:studentflow/services/reminder_planner.dart';

/// Hive in a temp folder instead of the app documents directory.
class TestLocalStore extends LocalStore {
  TestLocalStore(this.dir);
  final String dir;
  @override
  Future<void> open() async {
    Hive.init(dir);
    await openBoxesOnly();
  }
}

/// Records reminders instead of scheduling real notifications.
class FakeNotifications extends NotificationService {
  List<Reminder> scheduled = [];
  bool permission = true;
  @override
  Future<void> init() async {}
  @override
  Future<bool> requestPermission() async => permission;
  @override
  Future<void> replaceAll(List<Reminder> reminders) async => scheduled = reminders;
  @override
  Future<void> cancelAll() async => scheduled = [];
}

String newTempDir() => Directory.systemTemp.createTempSync('sf').path;

Future<AppStore> openStore(String dir, {FakeNotifications? notifications}) async {
  final store = AppStore(
    store: TestLocalStore(dir),
    notifications: notifications ?? FakeNotifications(),
  );
  await store.init();
  return store;
}

/// Fully in-memory store for widget tests (no file IO inside fake time).
class MemoryLocalStore extends LocalStore {
  final Map<String, Map<String, Map<String, dynamic>>> _boxes = {};
  final Map<String, String> _meta = {};

  @override
  Future<void> open() async {}
  @override
  List<Map<String, dynamic>> readAll(String box) =>
      (_boxes[box] ?? {}).values.map((m) => Map<String, dynamic>.from(m)).toList();
  @override
  Future<void> put(String box, String id, Map<String, dynamic> json) async =>
      (_boxes[box] ??= {})[id] = json;
  @override
  Future<void> delete(String box, String id) async => _boxes[box]?.remove(id);
  @override
  Future<void> clearAll() async {
    _boxes.clear();
    _meta.clear();
  }
  @override
  String? readMeta(String key) => _meta[key];
  @override
  Future<void> writeMeta(String key, String value) async => _meta[key] = value;
}
