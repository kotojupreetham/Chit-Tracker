/// App-level configuration stored in app_config.json at root of storage.
class AppConfig {
  final String? currentGroupId;
  final bool autoBackupEnabled;
  final DateTime? lastBackupDate;
  final bool cloudSyncEnabled;

  AppConfig({
    this.currentGroupId,
    this.autoBackupEnabled = false,
    this.lastBackupDate,
    this.cloudSyncEnabled = false,
  });

  factory AppConfig.fromJson(Map<String, dynamic> json) {
    return AppConfig(
      currentGroupId: json['currentGroupId'] as String?,
      autoBackupEnabled: json['autoBackupEnabled'] as bool? ?? false,
      lastBackupDate: json['lastBackupDate'] != null
          ? DateTime.parse(json['lastBackupDate'] as String)
          : null,
      cloudSyncEnabled: (json['cloudSyncEnabled'] as bool?) ??
          (json['syncEnabled'] as bool?) ??
          false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'currentGroupId': currentGroupId,
      'autoBackupEnabled': autoBackupEnabled,
      'lastBackupDate': lastBackupDate?.toIso8601String(),
      'cloudSyncEnabled': cloudSyncEnabled,
      // Backward-compatible alias for older builds.
      'syncEnabled': cloudSyncEnabled,
    };
  }

  AppConfig copyWith({
    String? currentGroupId,
    bool? autoBackupEnabled,
    DateTime? lastBackupDate,
    bool? cloudSyncEnabled,
  }) {
    return AppConfig(
      currentGroupId: currentGroupId ?? this.currentGroupId,
      autoBackupEnabled: autoBackupEnabled ?? this.autoBackupEnabled,
      lastBackupDate: lastBackupDate ?? this.lastBackupDate,
      cloudSyncEnabled: cloudSyncEnabled ?? this.cloudSyncEnabled,
    );
  }
}
