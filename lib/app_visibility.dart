import 'sensitive_apps.dart';

/// Why the foreground app must not stream right now
/// (v0.6.206): nothing, the built-in payment/banking
/// protection, or the owner's own invisible-apps list.
/// The two hidden reasons stay distinct on the host
/// because they wear different faces on both phones —
/// but the controller never learns which list or mode
/// produced a `listed` hit, only that the current app is
/// hidden by the owner's setting.
enum HiddenReason { none, builtin, listed }

/// This app's own package: exempt in both modes (the
/// owner switching back to TuxunAssist must restore the
/// stream, and the picker never offers it).
const String ownPackage = 'com.tuxunassist.android';

/// The pure visibility decision (v0.6.206), unit tested
/// over the full mode × package matrix:
///
/// - no foreground package read → none (never guess);
/// - a built-in sensitive package → builtin, in BOTH
///   modes, whether or not the owner listed it (the
///   baseline can never be unlisted or whitelist-skipped);
/// - this app itself → none, in both modes;
/// - blacklist mode: listed → listed, everything else
///   streams;
/// - whitelist mode: listed → streams, everything else
///   (including the launcher and system UI) → listed.
HiddenReason hiddenReasonFor({
  required String? packageName,
  required bool whitelistMode,
  required Set<String> listedPackages,
}) {
  if (packageName == null || packageName.isEmpty) {
    return HiddenReason.none;
  }
  if (SensitiveApps.isSensitive(packageName)) {
    return HiddenReason.builtin;
  }
  if (packageName == ownPackage) return HiddenReason.none;
  final listed = listedPackages.contains(packageName);
  if (whitelistMode) {
    return listed ? HiddenReason.none : HiddenReason.listed;
  }
  return listed ? HiddenReason.listed : HiddenReason.none;
}
