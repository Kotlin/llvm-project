//===-- KotlinNativeLibraryInfo.h - Kotlin Native Library information ---*- C++ -*-===//
//
// Part of the LLVM Project, under the Apache License v2.0 with LLVM Exceptions.
// See https://llvm.org/LICENSE.txt for license information.
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
//
//===----------------------------------------------------------------------===//
//
// This file provides a closed registry of variadic functions that the
// Kotlin/Native runtime calls from "kotlin-native" GC functions. A statepoint
// cannot wrap these calls: the verifier rejects a statepoint around a non-void
// variadic callee, and AArch64 statepoint lowering passes variadic arguments
// as fixed ones, so va_start in the callee reads garbage. Calls to the listed
// functions are therefore treated as GC leaf calls. The Kotlin/Native compiler
// and runtime guarantee that the GC does not need a statepoint at these
// calls. The registry is separate from TargetLibraryInfo, so it does not
// affect other optimizations.
//
//===----------------------------------------------------------------------===//

#ifndef LLVM_ANALYSIS_KOTLINNATIVELIBRARYINFO_H
#define LLVM_ANALYSIS_KOTLINNATIVELIBRARYINFO_H

#include "llvm/ADT/StringRef.h"
#include "llvm/IR/InstrTypes.h"

namespace llvm {

class CallBase;
class Function;
class FunctionType;

enum KotlinNativeLibFunc : unsigned {
#define KNLI_DEFINE_ENUM
#include "llvm/Analysis/KotlinNativeLibraryInfo.def"

  NumKotlinNativeLibFuncs,
  NotKotlinNativeLibFunc
};

/// Searches for a particular function name in the Kotlin/Native leaf-function
/// registry.
///
/// If it is one of the known functions, return true and set F to the
/// corresponding value.
bool getKotlinNativeLibFunc(StringRef FuncName, KotlinNativeLibFunc &F);

/// Searches for a particular function name, also checking that its type is
/// (approximately) valid for the matching registry entry.
///
/// If it is one of the known functions, return true and set F to the
/// corresponding value.
bool getKotlinNativeLibFunc(const Function &FDecl, KotlinNativeLibFunc &F);

/// If a call's callee is a known Kotlin/Native leaf function, return true and
/// set F to that function.
bool getKotlinNativeLibFunc(const CallBase &CB, KotlinNativeLibFunc &F);

} // end namespace llvm

#endif
