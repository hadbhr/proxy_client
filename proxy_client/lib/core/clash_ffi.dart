import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

typedef _StartNative = Pointer<Utf8> Function(Pointer<Utf8>);
typedef _StopNative = Void Function();
typedef _StopDart = void Function();
typedef _GetStringNative = Pointer<Utf8> Function();
typedef _SetTunFdNative = Pointer<Utf8> Function(Int32);
typedef _SetTunFdDart = Pointer<Utf8> Function(int);
typedef _FreeStringNative = Void Function(Pointer<Utf8>);
typedef _FreeStringDart = void Function(Pointer<Utf8>);
typedef _SelectProxyNative = Pointer<Utf8> Function(Pointer<Utf8>, Pointer<Utf8>);

/// Thin, synchronous wrapper around the mihomo c-shared library.
/// Create exactly one instance per app process via [ClashEngine.instance].
class ClashEngine {
  ClashEngine._(this._lib)
      : _start = _lib.lookupFunction<_StartNative, _StartNative>('ClashStart'),
        _stop = _lib.lookupFunction<_StopNative, _StopDart>('ClashStop'),
        _updateConfig =
            _lib.lookupFunction<_StartNative, _StartNative>('ClashUpdateConfig'),
        _getTraffic =
            _lib.lookupFunction<_GetStringNative, _GetStringNative>('ClashGetTraffic'),
        _getProxies =
            _lib.lookupFunction<_GetStringNative, _GetStringNative>('ClashGetProxies'),
        _selectProxy = _lib
            .lookupFunction<_SelectProxyNative, _SelectProxyNative>('ClashSelectProxy'),
        _setTunFd =
            _lib.lookupFunction<_SetTunFdNative, _SetTunFdDart>('ClashSetTunFD'),
        _freeString =
            _lib.lookupFunction<_FreeStringNative, _FreeStringDart>('ClashFreeString');

  static final ClashEngine instance = ClashEngine._(_open());

  final DynamicLibrary _lib;
  final _StartNative _start;
  final _StopDart _stop;
  final _StartNative _updateConfig;
  final _GetStringNative _getTraffic;
  final _GetStringNative _getProxies;
  final _SelectProxyNative _selectProxy;
  final _SetTunFdDart _setTunFd;
  final _FreeStringDart _freeString;

  static DynamicLibrary _open() {
    if (Platform.isAndroid) {
      // Already loaded into the app process from jniLibs/<abi>/ — no
      // absolute path needed.
      return DynamicLibrary.open('libclash.so');
    }
    if (Platform.isWindows) {
      // Copied next to the .exe by the CMake build step.
      return DynamicLibrary.open('clash.dll');
    }
    throw UnsupportedError('ClashEngine: unsupported platform');
  }

  /// Starts/restarts the engine with the given Clash/mihomo YAML.
  /// Throws [ClashEngineException] on failure.
  void start(String configYaml) => _stringCall(_start, configYaml);

  void stop() => _stop();

  /// Hot-reloads the running engine — used when the user edits a rule
  /// or switches the active profile while connected.
  void updateConfig(String configYaml) => _stringCall(_updateConfig, configYaml);

  /// Raw `{"up":N,"down":N}` JSON — decode on the caller's side. Call
  /// this on demand only; see TrafficController for the polling policy.
  String trafficJson() => _readString(_getTraffic());

  String proxiesJson() => _readString(_getProxies());

  void selectProxy(String group, String member) {
    final groupPtr = group.toNativeUtf8();
    final memberPtr = member.toNativeUtf8();
    try {
      final resultPtr = _selectProxy(groupPtr, memberPtr);
      final result = resultPtr.toDartString();
      _freeString(resultPtr);
      if (result.isNotEmpty && result != 'not_implemented') {
        throw ClashEngineException(result);
      }
    } finally {
      malloc.free(groupPtr);
      malloc.free(memberPtr);
    }
  }

  /// Android only: hands the VpnService TUN file descriptor to the
  /// engine. See PlatformVpnBridge for where [fd] comes from.
  void setTunFd(int fd) {
    final resultPtr = _setTunFd(fd);
    final result = resultPtr.toDartString();
    _freeString(resultPtr);
    if (result.isNotEmpty && result != 'not_wired_yet') {
      throw ClashEngineException(result);
    }
  }

  void _stringCall(Pointer<Utf8> Function(Pointer<Utf8>) fn, String input) {
    final inputPtr = input.toNativeUtf8();
    try {
      final resultPtr = fn(inputPtr);
      final result = resultPtr.toDartString();
      _freeString(resultPtr);
      if (result.isNotEmpty) {
        throw ClashEngineException(result);
      }
    } finally {
      malloc.free(inputPtr);
    }
  }

  String _readString(Pointer<Utf8> resultPtr) {
    final result = resultPtr.toDartString();
    _freeString(resultPtr);
    return result;
  }
}

class ClashEngineException implements Exception {
  ClashEngineException(this.message);
  final String message;
  @override
  String toString() => 'ClashEngineException: $message';
}
