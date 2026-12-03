enum AppMode { buying, courier }

abstract interface class ModePreference {
  Future<AppMode?> read(String userId);
  Future<void> save(String userId, AppMode mode);
}
