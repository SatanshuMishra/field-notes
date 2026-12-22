import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:flutter/foundation.dart';

const int arm64NativeMachine = 0xAA64;

typedef NativeMachineReading = int? Function();

bool processorIsArm(NativeMachineReading readNativeMachine) =>
    readNativeMachine() == arm64NativeMachine;

typedef _CurrentProcessNative = IntPtr Function();
typedef _CurrentProcess = int Function();
typedef _IsWow64Process2Native = Int32 Function(
  IntPtr process,
  Pointer<Uint16> processMachine,
  Pointer<Uint16> nativeMachine,
);
typedef _IsWow64Process2 = int Function(
  int process,
  Pointer<Uint16> processMachine,
  Pointer<Uint16> nativeMachine,
);

int? readWindowsNativeMachine() {
  if (!Platform.isWindows) {
    return null;
  }
  final _CurrentProcess currentProcess;
  final _IsWow64Process2 isWow64Process2;
  try {
    final DynamicLibrary kernel32 = DynamicLibrary.open('kernel32.dll');
    currentProcess = kernel32
        .lookupFunction<_CurrentProcessNative, _CurrentProcess>(
          'GetCurrentProcess',
        );
    isWow64Process2 = kernel32
        .lookupFunction<_IsWow64Process2Native, _IsWow64Process2>(
          'IsWow64Process2',
        );
  } on ArgumentError catch (error) {
    debugPrint('The processor could not be read: $error');
    return null;
  }
  final Pointer<Uint16> processMachine = calloc<Uint16>();
  final Pointer<Uint16> nativeMachine = calloc<Uint16>();
  try {
    final bool answered =
        isWow64Process2(currentProcess(), processMachine, nativeMachine) != 0;
    return answered ? nativeMachine.value : null;
  } finally {
    calloc.free(processMachine);
    calloc.free(nativeMachine);
  }
}
