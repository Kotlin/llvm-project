; REQUIRES: aarch64-registered-target

; A module may mix the "kotlin-native" GC strategy with other statepoint
; strategies. Their functions and call sites are recorded in the same global
; stack-map lists, in function order. The delta-main printer must encode only
; the "kotlin-native" records and keep the call sites of every skipped function
; out of the following records, while the other strategies keep the standard
; LLVM stack-map format.

; RUN: rm -rf %t && split-file %s %t
; RUN: llc -O0 %t/other-first.ll -o - | FileCheck %t/other-first.ll
; RUN: llc -O0 %t/kn-first.ll -o - | FileCheck %t/kn-first.ll

;--- other-first.ll
target triple = "arm64-apple-macosx"

declare void @foo()
declare void @use(ptr addrspace(1))
declare token @llvm.experimental.gc.statepoint.p0(i64, i32, ptr, i32, i32, ...)
declare ptr addrspace(1) @llvm.experimental.gc.relocate.p1(token, i32, i32)

; The foreign strategy comes first, so its call site is the first entry of the
; shared list. The delta-main record of "kn" below must start after it.
define void @other(ptr addrspace(1) %a) gc "statepoint-example" {
  %t = call token (i64, i32, ptr, i32, i32, ...) @llvm.experimental.gc.statepoint.p0(i64 0, i32 0, ptr elementtype(void ()) @foo, i32 0, i32 0, i32 0, i32 0) [ "gc-live"(ptr addrspace(1) %a) ]
  %a1 = call ptr addrspace(1) @llvm.experimental.gc.relocate.p1(token %t, i32 0, i32 0)
  call void @use(ptr addrspace(1) %a1)
  ret void
}

; Two calls, two live values at the first and one at the second.
define void @kn(ptr addrspace(1) %a, ptr addrspace(1) %b) gc "kotlin-native" {
  %t1 = call token (i64, i32, ptr, i32, i32, ...) @llvm.experimental.gc.statepoint.p0(i64 0, i32 0, ptr elementtype(void ()) @foo, i32 0, i32 0, i32 0, i32 0) [ "gc-live"(ptr addrspace(1) %a, ptr addrspace(1) %b) ]
  %a1 = call ptr addrspace(1) @llvm.experimental.gc.relocate.p1(token %t1, i32 0, i32 0)
  %b1 = call ptr addrspace(1) @llvm.experimental.gc.relocate.p1(token %t1, i32 1, i32 1)
  call void @use(ptr addrspace(1) %b1)
  %t2 = call token (i64, i32, ptr, i32, i32, ...) @llvm.experimental.gc.statepoint.p0(i64 0, i32 0, ptr elementtype(void ()) @foo, i32 0, i32 0, i32 0, i32 0) [ "gc-live"(ptr addrspace(1) %a1) ]
  %a2 = call ptr addrspace(1) @llvm.experimental.gc.relocate.p1(token %t2, i32 0, i32 0)
  call void @use(ptr addrspace(1) %a2)
  ret void
}

; Only "kn" gets a delta-main record.
; CHECK-NOT:  .Lstackmap_delta_main_start._other
; CHECK:      .Lstackmap_delta_main_start._kn:
; CHECK-NEXT: .long _kn-.Lstackmap_delta_main_start._kn
; CHECK-NEXT: .long Lkn_func_end{{[0-9]+}}-_kn
; CHECK-NEXT: .byte {{[0-9]+}}
; CHECK-NEXT: .byte {{[0-9]+}}
; the base set is the live set of the first call: two slots
; CHECK-NEXT: .byte 3
; two calls, and both offsets are relative to "kn": the call site of "other"
; is not reused
; CHECK-NEXT: .byte 2
; CHECK-NEXT: .uleb128 Ltmp{{[0-9]+}}-_kn
; CHECK-NEXT: .byte 0
; CHECK-NEXT: .uleb128 Ltmp{{[0-9]+}}-_kn
; CHECK-NEXT: .byte 1
; two deltas: empty for the first call; for the second call one slot is dropped
; (which one depends on the slot assignment: bit 0 or bit 1)
; CHECK-NEXT: .byte 0
; CHECK-NEXT: .byte {{1|2}}
; CHECK-NOT:  .Lstackmap_delta_main_start._other
; The standard stack map still describes the module, with both functions and
; all three call sites.
; CHECK:      __LLVM_StackMaps:
; CHECK-NEXT: .byte 3
; CHECK-NEXT: .byte 0
; CHECK-NEXT: .short 0
; CHECK-NEXT: .long 2
; CHECK-NEXT: .long 0
; CHECK-NEXT: .long 3

;--- kn-first.ll
target triple = "arm64-apple-macosx"

declare void @foo()
declare void @use(ptr addrspace(1))
declare token @llvm.experimental.gc.statepoint.p0(i64, i32, ptr, i32, i32, ...)
declare ptr addrspace(1) @llvm.experimental.gc.relocate.p1(token, i32, i32)

; The same module with the functions in the opposite order.
define void @kn(ptr addrspace(1) %a) gc "kotlin-native" {
  %t = call token (i64, i32, ptr, i32, i32, ...) @llvm.experimental.gc.statepoint.p0(i64 0, i32 0, ptr elementtype(void ()) @foo, i32 0, i32 0, i32 0, i32 0) [ "gc-live"(ptr addrspace(1) %a) ]
  %a1 = call ptr addrspace(1) @llvm.experimental.gc.relocate.p1(token %t, i32 0, i32 0)
  call void @use(ptr addrspace(1) %a1)
  ret void
}

define void @other(ptr addrspace(1) %a) gc "statepoint-example" {
  %t = call token (i64, i32, ptr, i32, i32, ...) @llvm.experimental.gc.statepoint.p0(i64 0, i32 0, ptr elementtype(void ()) @foo, i32 0, i32 0, i32 0, i32 0) [ "gc-live"(ptr addrspace(1) %a) ]
  %a1 = call ptr addrspace(1) @llvm.experimental.gc.relocate.p1(token %t, i32 0, i32 0)
  call void @use(ptr addrspace(1) %a1)
  ret void
}

; CHECK-NOT:  .Lstackmap_delta_main_start._other
; CHECK:      .Lstackmap_delta_main_start._kn:
; CHECK-NEXT: .long _kn-.Lstackmap_delta_main_start._kn
; CHECK-NEXT: .long Lkn_func_end{{[0-9]+}}-_kn
; CHECK-NEXT: .byte {{[0-9]+}}
; CHECK-NEXT: .byte {{[0-9]+}}
; CHECK-NEXT: .byte 1
; CHECK-NEXT: .byte 1
; CHECK-NEXT: .uleb128 Ltmp{{[0-9]+}}-_kn
; CHECK-NEXT: .byte 0
; CHECK-NEXT: .byte 0
; CHECK-NOT:  .Lstackmap_delta_main_start._other
; CHECK:      __LLVM_StackMaps:
; CHECK-NEXT: .byte 3
; CHECK-NEXT: .byte 0
; CHECK-NEXT: .short 0
; CHECK-NEXT: .long 2
; CHECK-NEXT: .long 0
; CHECK-NEXT: .long 2
