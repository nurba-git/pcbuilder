import 'package:flutter/foundation.dart';

import '../models/pc_build.dart';
import '../models/product.dart';
import 'build_provider.dart' show refreshBuild;
import '../services/storage_service.dart';
import '../l10n/tr.dart';

/// Saved PC configurations, persisted with shared_preferences.
class SavedBuildsProvider extends ChangeNotifier {
  SavedBuildsProvider({required StorageService storage}) : _storage = storage, _builds = storage.loadSavedBuilds();

  final StorageService _storage;
  final List<PcBuild> _builds;

  /// Newest first.
  List<PcBuild> get builds => List.unmodifiable([..._builds]..sort((a, b) => b.updatedAt.compareTo(a.updatedAt)));
  int get count => _builds.length;

  PcBuild? findById(String id) {
    for (final b in _builds) {
      if (b.id == id) return b;
    }
    return null;
  }

  bool isSaved(String id) => findById(id) != null;

  /// Inserts a new build or updates the saved build with the same id.
  void save(PcBuild build) {
    final index = _builds.indexWhere((b) => b.id == build.id);
    final toSave = build.copyWith();
    if (index >= 0) {
      _builds[index] = toSave;
    } else {
      _builds.add(toSave);
    }
    _persist();
  }

  void rename(String id, String name) {
    final index = _builds.indexWhere((b) => b.id == id);
    if (index < 0) return;
    _builds[index] = _builds[index].copyWith(name: name);
    _persist();
  }

  PcBuild? duplicate(String id) {
    final original = findById(id);
    if (original == null) return null;
    final copy = original.copyWith(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: tr('{0} (copy)', [original.name]),
      createdAt: DateTime.now(),
    );
    _builds.add(copy);
    _persist();
    return copy;
  }

  void delete(String id) {
    _builds.removeWhere((b) => b.id == id);
    _persist();
  }

  /// Restores a deleted build (Undo in the SnackBar).
  void restore(PcBuild build) {
    if (!isSaved(build.id)) _builds.add(build);
    _persist();
  }

  /// Updates components of saved builds with their latest catalog data.
  void syncWithCatalog(Map<String, Product> latest) {
    var changed = false;
    for (var i = 0; i < _builds.length; i++) {
      final fresh = refreshBuild(_builds[i], latest);
      if (!identical(fresh, _builds[i])) {
        _builds[i] = fresh;
        changed = true;
      }
    }
    if (changed) _persist();
  }

  void _persist() {
    _storage.saveSavedBuilds(_builds);
    notifyListeners();
  }
}
