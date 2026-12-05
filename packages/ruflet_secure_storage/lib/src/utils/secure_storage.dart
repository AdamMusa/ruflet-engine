import 'package:ruflet/ruflet.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

IOSOptions? parseIosOptions(dynamic value, [IOSOptions? defaultValue]) {
  if (value == null) return defaultValue;
  return IOSOptions(
    accountName: value["account_name"],
    groupId: value["group_id"],
    accessibility: parseKeychainAccessibility(value["accessibility"], KeychainAccessibility.unlocked),
    synchronizable: parseBool(value["synchronizable"], false)!,
    label: value["label"],
    description: value["description"],
    comment: value["comment"],
    isInvisible: parseBool(value["is_invisible"]),
    isNegative: parseBool(value["is_negative"]),
    creationDate: parseKeychainDate(value["creation_date"]),
    lastModifiedDate: parseKeychainDate(value["last_modified_date"]),
    resultLimit: parseInt(value["result_limit"]),
    shouldReturnPersistentReference: parseBool(value["is_persistent"], false)!,
    authenticationUIBehavior: value["auth_ui_behavior"],
    accessControlFlags: parseAccessControlFlags(value["access_control_flags"], const [])!,
  );
}

/// Keychain options Ruby can set that have no effect on iOS or macOS
/// (ruflet-engine#121).
///
/// flutter_secure_storage 10.0.0 sends `isInvisible`, `isNegative` and
/// `shouldReturnPersistentReference`, but flutter_secure_storage_darwin
/// 0.2.x, which it resolves, reads `isHidden`, `isPlaceholder` and
/// `persistentReference`, and does not read `resultLimit`, `creationDate`
/// or `lastModifiedDate` at all. Sending darwin's names instead would
/// change the keychain queries of apps that set these today (an item
/// written without `kSecAttrIsInvisible` no longer matches a query that
/// has it, and `kSecReturnPersistentRef` cannot be combined with the data a
/// read returns), so they are reported as having no effect.
const appleKeychainOptionsWithoutEffect = <String>[
  'is_invisible',
  'is_negative',
  'is_persistent',
  'result_limit',
  'creation_date',
  'last_modified_date',
];

/// On macOS, also `uses_data_protection_keychain`: 10.0.0 sends
/// `usesDataProtectionKeychain` and darwin 0.2.x reads
/// `useDataProtectionKeyChain`, so the data protection keychain is always
/// used.
const macOsKeychainOptionsWithoutEffect = <String>[
  ...appleKeychainOptionsWithoutEffect,
  'uses_data_protection_keychain',
];

/// The options in a Ruby `ios_options`/`macos_options` (or per-call
/// `ios`/`macos`) map that ask for something the platform will not do, in
/// the order listed above: a flag set to true (false for
/// `uses_data_protection_keychain`, whose true is what happens anyway), or
/// a limit or date given at all.
List<String> keychainOptionsWithoutEffect(dynamic value,
    {required bool macOS}) {
  if (value is! Map) return const [];
  bool asks(String key) => switch (key) {
        'is_invisible' || 'is_negative' || 'is_persistent' =>
          parseBool(value[key], false)!,
        'uses_data_protection_keychain' => !parseBool(value[key], true)!,
        _ => value[key] != null,
      };
  return [
    for (final key in macOS
        ? macOsKeychainOptionsWithoutEffect
        : appleKeychainOptionsWithoutEffect)
      if (asks(key)) key
  ];
}

MacOsOptions? parseMacOptions(dynamic value, [MacOsOptions? defaultValue]) {
  if (value == null) return defaultValue;
  return MacOsOptions(
    accountName: value["account_name"],
    groupId: value["group_id"],
    accessibility: parseKeychainAccessibility(value["accessibility"], KeychainAccessibility.unlocked),
    synchronizable: parseBool(value["synchronizable"], false)!,
    label: value["label"],
    description: value["description"],
    comment: value["comment"],
    isInvisible: parseBool(value["is_invisible"]),
    isNegative: parseBool(value["is_negative"]),
    creationDate: parseKeychainDate(value["creation_date"]),
    lastModifiedDate: parseKeychainDate(value["last_modified_date"]),
    resultLimit: parseInt(value["result_limit"]),
    shouldReturnPersistentReference: parseBool(value["is_persistent"]),
    authenticationUIBehavior: value["auth_ui_behavior"],
    accessControlFlags: parseAccessControlFlags(value["access_control_flags"], const [])!,
    usesDataProtectionKeychain: parseBool(value["uses_data_protection_keychain"], true)!
  );
}

AndroidOptions? parseAndroidOptions(dynamic value, [AndroidOptions? defaultValue]) {
  if (value == null) return defaultValue;
  return AndroidOptions(
    resetOnError: parseBool(value['reset_on_error'], true)!,
    migrateOnAlgorithmChange: parseBool(value['migrate_on_algorithm_change'], true)!,
    enforceBiometrics: parseBool(value['enforce_biometrics'], false)!,
    keyCipherAlgorithm: parseKeyCipherAlgorithm(
      value['key_cipher_algorithm'],
      KeyCipherAlgorithm.RSA_ECB_OAEPwithSHA_256andMGF1Padding
    )!,
    storageCipherAlgorithm: parseStorageCipherAlgorithm(
      value['storage_cipher_algorithm'],
      StorageCipherAlgorithm.AES_GCM_NoPadding
    )!,
    sharedPreferencesName: value['shared_preferences_name'],
    preferencesKeyPrefix: value['preferences_key_prefix'],
    biometricPromptTitle: value['biometric_prompt_title'],
    biometricPromptSubtitle: value['biometric_prompt_subtitle'],
  );
}

WindowsOptions? parseWindowsOptions(dynamic value, [WindowsOptions? defaultValue]) {
  if (value == null) return defaultValue;
  return WindowsOptions(
    useBackwardCompatibility: parseBool(value["use_backward_compatibility"], false)!,
  );
}

WebOptions? parseWebOptions(dynamic value, [WebOptions? defaultValue]) {
  if (value == null) return defaultValue;
  return WebOptions(
    dbName: value["db_name"] ?? "FlutterEncryptedStorage",
    publicKey: value["public_key"] ?? "FlutterSecureStorage",
    wrapKey: value["wrap_key"] ?? "",
    wrapKeyIv: value["wrap_key_iv"] ?? "",
    useSessionStorage: parseBool(value["use_session_storage"], false)!,
  );
}

/// A keychain item date. Ruby sends a `Time` as its `to_s`
/// (`2024-05-01 10:00:00 -0500`, or `2024-05-01 10:00:00 UTC` for a UTC
/// Time) or an ISO-8601 string, and a `Ruflet::Protocol.date_time` value
/// arrives already decoded.
DateTime? parseKeychainDate(dynamic value) {
  if (value is DateTime) return value;
  if (value is! String) return null;
  // DateTime.tryParse reads a "Z" or an offset, not Ruby's " UTC".
  return DateTime.tryParse(value.endsWith(' UTC')
      ? '${value.substring(0, value.length - 4)}Z'
      : value);
}

KeychainAccessibility? parseKeychainAccessibility(String? value, [KeychainAccessibility? defaultValue]) {
  if (value == null) return defaultValue;
  return parseEnum(KeychainAccessibility.values, value, defaultValue);
}

KeyCipherAlgorithm? parseKeyCipherAlgorithm(String? value, [KeyCipherAlgorithm? defaultValue]) {
  if (value == null) return defaultValue;
  return parseEnum(KeyCipherAlgorithm.values, value, defaultValue);
}

StorageCipherAlgorithm? parseStorageCipherAlgorithm(String? value, [StorageCipherAlgorithm? defaultValue]) {
  if (value == null) return defaultValue;
  return parseEnum(StorageCipherAlgorithm.values, value, defaultValue);
}

AccessControlFlag? parseAccessControlFlag(String? value, [AccessControlFlag? defaultValue]) {
  if (value == null) return defaultValue;
  return parseEnum(AccessControlFlag.values, value, defaultValue);
}

List<AccessControlFlag>? parseAccessControlFlags(List<dynamic>? value, [List<AccessControlFlag>? defaultValue,]) {
  if (value == null) return defaultValue;

  return value
      .whereType<String>()
      .map((e) => parseAccessControlFlag(e)).nonNulls
      .whereType<AccessControlFlag>()
      .toList();
}
