import 'package:package_info_plus/package_info_plus.dart';

/// A parsed semantic version (major.minor.patch).
///
/// Used to compare the installed app version against a remote release tag.
class AppVersion implements Comparable<AppVersion> {
  const AppVersion(this.major, this.minor, this.patch);

  factory AppVersion.parse(String input) {
    // Strip a leading "v" (e.g. "v1.2.3").
    String s = input.trim();
    if (s.startsWith('v') || s.startsWith('V')) {
      s = s.substring(1);
    }
    // Ignore any build metadata after '+'.
    final int plus = s.indexOf('+');
    if (plus != -1) s = s.substring(0, plus);

    final List<String> parts = s.split('.');
    int part(int i) => i < parts.length ? (int.tryParse(parts[i]) ?? 0) : 0;
    return AppVersion(part(0), part(1), part(2));
  }

  final int major;
  final int minor;
  final int patch;

  bool get isValid => major > 0 || minor > 0 || patch > 0;

  @override
  int compareTo(AppVersion other) {
    if (major != other.major) return major.compareTo(other.major);
    if (minor != other.minor) return minor.compareTo(other.minor);
    return patch.compareTo(other.patch);
  }

  bool operator >(AppVersion other) => compareTo(other) > 0;
  bool operator <(AppVersion other) => compareTo(other) < 0;
  bool operator >=(AppVersion other) => compareTo(other) >= 0;
  bool operator <=(AppVersion other) => compareTo(other) <= 0;

  @override
  bool operator ==(Object other) =>
      other is AppVersion &&
      other.major == major &&
      other.minor == minor &&
      other.patch == patch;

  @override
  int get hashCode => Object.hash(major, minor, patch);

  @override
  String toString() => '$major.$minor.$patch';
}

/// Reads installed-app metadata (version + build number) via package_info_plus.
class InstalledInfo {
  const InstalledInfo({required this.version, required this.buildNumber});

  final String version;
  final String buildNumber;

  static Future<InstalledInfo> load() async {
    final PackageInfo info = await PackageInfo.fromPlatform();
    return InstalledInfo(version: info.version, buildNumber: info.buildNumber);
  }

  AppVersion get parsedVersion => AppVersion.parse(version);

  /// The installed versionCode (build number) as an int.
  ///
  /// Returns `null` when the build number is missing or not a valid integer —
  /// callers must NOT silently treat an invalid value as zero.
  int? get parsedBuildNumberOrNull {
    final int? parsed = int.tryParse(buildNumber.trim());
    return parsed;
  }

  /// Convenience accessor defaulting an invalid/unparseable build number to `0`.
  /// Prefer [parsedBuildNumberOrNull] when an invalid value must be detected.
  int get parsedBuildNumber => parsedBuildNumberOrNull ?? 0;

  /// True when the build number is a valid positive integer.
  bool get hasValidBuildNumber {
    final int? v = parsedBuildNumberOrNull;
    return v != null && v > 0;
  }
}
