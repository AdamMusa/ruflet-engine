import 'dart:async';

import 'package:ruflet/ruflet.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'utils/secure_storage.dart';

class SecureStorageService extends RufletService {
  SecureStorageService({required super.control});

  FlutterSecureStorage? _storage;
  StreamSubscription? _onSecureDataChanged;
  AndroidOptions androidOptions = AndroidOptions.defaultOptions;
  WindowsOptions windowsOptions = WindowsOptions.defaultOptions;
  LinuxOptions linuxOptions = LinuxOptions.defaultOptions;
  MacOsOptions macOsOptions = MacOsOptions.defaultOptions;
  IOSOptions iosOptions = IOSOptions.defaultOptions;
  WebOptions webOptions = WebOptions.defaultOptions;

  /// The no-effect warnings already logged, so each is logged once.
  final Set<String> _warned = {};

  FlutterSecureStorage get storage {
    return _storage ??= FlutterSecureStorage(
      lOptions: linuxOptions,
      aOptions: parseAndroidOptions(control.get<Map>("android_options"), androidOptions)!,
      wOptions: parseWindowsOptions(control.get<Map>("windows_options"), windowsOptions)!,
      mOptions: parseMacOptions(control.get<Map>("macos_options"), macOsOptions)!,
      iOptions: parseIosOptions(control.get<Map>("ios_options"), iosOptions)!,
      webOptions: parseWebOptions(control.get<Map>("web_options"), webOptions)!,
    );
  }

  @override
  void init() {
    super.init();
    debugPrint("SecureStorageService(${control.id}).init: ${control.properties}");
    control.addInvokeMethodListener(_invokeMethod);
    _updateListeners();
  }

  @override
  void update() {
    debugPrint("SecureStorageService(${control.id}).update: ${control.properties}");
    // Rebuilt from the control's current options when next used.
    _storage = null;
    _updateListeners();
  }

  void _updateListeners() {
    final listenChange = control.getBool("on_change") == true;
    if (listenChange && _onSecureDataChanged == null) {
      _onSecureDataChanged = storage.onCupertinoProtectedDataAvailabilityChanged?.listen(
        (bool result) {
          control.triggerEvent("change", {"available": result});
        }, onError: (error) {
            debugPrint("SecureStorageService: error listening to connectivity: $error");
        }
      );
    } else if (!listenChange && _onSecureDataChanged != null) {
      _onSecureDataChanged?.cancel();
      _onSecureDataChanged = null;
    }
  }

  /// Logs, once each, the keychain options Ruby set that have no effect on
  /// the running Apple platform (see [appleKeychainOptionsWithoutEffect]).
  void _warnAboutKeychainOptions(dynamic args) {
    if (kIsWeb) return;
    final macOS = switch (defaultTargetPlatform) {
      TargetPlatform.iOS => false,
      TargetPlatform.macOS => true,
      _ => null,
    };
    if (macOS == null) return;
    final sources = macOS
        ? {"macos_options": control.get("macos_options"), "macos": args?["macos"]}
        : {"ios_options": control.get("ios_options"), "ios": args?["ios"]};
    for (final MapEntry(key: source, value: options) in sources.entries) {
      final ignored = keychainOptionsWithoutEffect(options, macOS: macOS);
      if (ignored.isEmpty) continue;
      final message = "SecureStorage: $source ${ignored.join(", ")} "
          "${ignored.length == 1 ? "has" : "have"} no effect on "
          "${macOS ? "macOS" : "iOS"} (flutter_secure_storage_darwin does not "
          "read ${ignored.length == 1 ? "it" : "them"}).";
      if (_warned.add(message)) debugPrint(message);
    }
  }

  Future<dynamic> _invokeMethod(String name, dynamic args) async {
    _warnAboutKeychainOptions(args);
    AndroidOptions aOptions = parseAndroidOptions(args?["android"], storage.aOptions)!;
    IOSOptions iOptions = parseIosOptions(args?["ios"], storage.iOptions)!;
    LinuxOptions lOptions = storage.lOptions;
    WindowsOptions wOptions = parseWindowsOptions(args?["windows"], storage.wOptions)!;
    WebOptions webOptions = parseWebOptions(args?["web"], storage.webOptions)!;
    MacOsOptions mOptions = parseMacOptions(args?["macos"], storage.mOptions as MacOsOptions)!;
    final key = const {"set", "get", "contains_key", "remove"}.contains(name)
        ? requireInvokeArg(args, "key", "SecureStorage.$name").toString()
        : null;
    // A null value would make flutter_secure_storage delete the key.
    if (name == "set") requireInvokeArg(args, "value", "SecureStorage.set");
    switch (name) {
      case "set":
        return await storage.write(
          key: key!,
          value: args["value"].toString(),
          aOptions: aOptions,
          iOptions: iOptions,
          lOptions: lOptions,
          wOptions: wOptions,
          webOptions: webOptions,
          mOptions: mOptions,
        );
      case "get":
        return await storage.read(
          key: key!,
          aOptions: aOptions,
          iOptions: iOptions,
          lOptions: lOptions,
          wOptions: wOptions,
          webOptions: webOptions,
          mOptions: mOptions,
        );
      case "get_all":
        return await storage.readAll(
          aOptions: aOptions,
          iOptions: iOptions,
          lOptions: lOptions,
          wOptions: wOptions,
          webOptions: webOptions,
          mOptions: mOptions,
        );
      case "contains_key":
        return await storage.containsKey(
          key: key!,
          aOptions: aOptions,
          iOptions: iOptions,
          lOptions: lOptions,
          wOptions: wOptions,
          webOptions: webOptions,
          mOptions: mOptions,
        );
      case "remove":
        return await storage.delete(
          key: key!,
          aOptions: aOptions,
          iOptions: iOptions,
          lOptions: lOptions,
          wOptions: wOptions,
          webOptions: webOptions,
          mOptions: mOptions,
        );
      case "clear":
        return await storage.deleteAll(
          aOptions: aOptions,
          iOptions: iOptions,
          lOptions: lOptions,
          wOptions: wOptions,
          webOptions: webOptions,
          mOptions: mOptions,
        );
      case "get_availability":
        return await storage.isCupertinoProtectedDataAvailable();
      default:
        throw Exception("Unknown SecureStorage method: $name");
    }
  }

  @override
  void dispose() {
    debugPrint("SecureStorageService(${control.id}).dispose()");
    control.removeInvokeMethodListener(_invokeMethod);
    _onSecureDataChanged?.cancel();
    super.dispose();
  }
}
