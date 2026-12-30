import 'dart:convert';

import 'package:flutter/material.dart';

import 'catalog.dart';
import 'engine.dart';

Data clone(Data v) => jsonDecode(jsonEncode(v)) as Data;

class RevisionConflict implements Exception {}

abstract class Store {
  Future<Data?> load();
  Future<void> save(Data next, int previous, {bool archive = false});
}

class MemoryStore implements Store {
  Data? snapshot;
  MemoryStore([this.snapshot]);
  @override
  Future<Data?> load() async => snapshot == null ? null : clone(snapshot!);
  @override
  Future<void> save(Data next, int previous, {bool archive = false}) async {
    if ((snapshot?['rev'] ?? 0) != previous) throw RevisionConflict();
    snapshot = clone(next);
  }
}

abstract class Alerts {
  Future<String?> sync(Journal? journal, DateTime now, {bool ask = false});
}

class NoAlerts implements Alerts {
  @override
  Future<String?> sync(
    Journal? journal,
    DateTime now, {
    bool ask = false,
  }) async => null;
}

typedef Guide = Widget Function(
  BuildContext context,
  String code,
  Move move,
  VoidCallback pause,
  Block block,
);
typedef Clock = DateTime Function();

class RunResult {
  final int seconds, rating, finished;
  const RunResult(this.seconds, this.rating, this.finished);
}

class Counter {
  final Stopwatch work = Stopwatch();
  final Stopwatch pause = Stopwatch();
  int index = 0, set = 1, base = 0;
  int rest = 0;
  bool frozen = false, finished = false;
  int get total => work.elapsed.inSeconds;
  int get spent => total - base;
  int get remaining => (rest - pause.elapsed.inSeconds).clamp(0, rest);
  void start() {
    if (finished) return;
    frozen = false;
    if (rest > 0) {
      pause.start();
    } else {
      work.start();
    }
  }

  void hold() {
    work.stop();
    pause.stop();
    frozen = true;
  }

  void beginRest(int secs) {
    work.stop();
    pause
      ..reset()
      ..start();
    rest = secs;
  }

  void skip() {
    pause
      ..stop()
      ..reset();
    rest = 0;
    base = total;
    if (!frozen && !finished) work.start();
  }
}
