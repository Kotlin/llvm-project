; REQUIRES: aarch64-registered-target

; A function refers to its own stack map record, so the linker may remove the
; record together with the function. The section is not marked no_dead_strip.

; RUN: llc -mtriple=arm64-apple-macosx -O2 %s -o - | FileCheck %s

declare void @foo()
declare token @llvm.experimental.gc.statepoint.p0(i64, i32, ptr, i32, i32, ...)

; CHECK: .section __LLVM_STACKMAPS,__llvm_stackmaps{{$}}
define void @f() gc "kotlin-native" {
  %t = call token (i64, i32, ptr, i32, i32, ...) @llvm.experimental.gc.statepoint.p0(i64 0, i32 0, ptr elementtype(void ()) @foo, i32 0, i32 0, i32 0, i32 0)
  ret void
}
