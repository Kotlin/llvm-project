; REQUIRES: aarch64-registered-target

; A function of the "kotlin-native" strategy that has a statepoint gets a label
; at its end. The stack map encoder uses it to find the size of the function.
; Other strategies and functions without a statepoint get no label.

; RUN: rm -rf %t && split-file %s %t
; RUN: llc -mtriple=aarch64-unknown-linux-gnu -O2 %t/kn.ll -o - | FileCheck %t/kn.ll
; RUN: llc -mtriple=aarch64-unknown-linux-gnu -O2 %t/no-statepoint.ll -o - | FileCheck %t/no-statepoint.ll
; RUN: llc -mtriple=aarch64-unknown-linux-gnu -O2 %t/other-strategy.ll -o - | FileCheck %t/other-strategy.ll

;--- kn.ll
declare void @foo()
declare token @llvm.experimental.gc.statepoint.p0(i64, i32, ptr, i32, i32, ...)

; CHECK-LABEL: f:
; CHECK:       bl foo
; CHECK:       ret
; CHECK:       {{\.Lkn_func_end[0-9]+}}:
define void @f() gc "kotlin-native" {
  %t = call token (i64, i32, ptr, i32, i32, ...) @llvm.experimental.gc.statepoint.p0(i64 0, i32 0, ptr elementtype(void ()) @foo, i32 0, i32 0, i32 0, i32 0)
  ret void
}

;--- no-statepoint.ll
declare void @foo()

; CHECK-LABEL: f:
; CHECK-NOT:   kn_func_end
define void @f() gc "kotlin-native" {
  call void @foo()
  ret void
}

;--- other-strategy.ll
declare void @foo()
declare token @llvm.experimental.gc.statepoint.p0(i64, i32, ptr, i32, i32, ...)

; CHECK-LABEL: f:
; CHECK-NOT:   kn_func_end
define void @f() gc "statepoint-example" {
  %t = call token (i64, i32, ptr, i32, i32, ...) @llvm.experimental.gc.statepoint.p0(i64 0, i32 0, ptr elementtype(void ()) @foo, i32 0, i32 0, i32 0, i32 0)
  ret void
}
