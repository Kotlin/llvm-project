; REQUIRES: aarch64-registered-target
; RUN: llc -O0 %s -o - | FileCheck %s

target triple = "arm64-apple-macosx"

declare void @foo()
declare i32 @personality()
declare void @use(ptr addrspace(1))
declare token @llvm.experimental.gc.statepoint.p0(i64, i32, ptr, i32, i32, ...)
declare ptr addrspace(1) @llvm.experimental.gc.relocate.p1(token, i32, i32)
declare ptr addrspace(1) @llvm.experimental.kn.gc.relocate.p1(i32, i32, i32)

; A call that can throw: the exceptional edge uses kn.gc.relocate. The function
; has one stack map record that covers the call.
define void @thrower(ptr addrspace(1) %a) gc "kotlin-native" personality ptr @personality {
entry:
  %t = invoke token (i64, i32, ptr, i32, i32, ...) @llvm.experimental.gc.statepoint.p0(i64 0, i32 0, ptr elementtype(void ()) @foo, i32 0, i32 0, i32 0, i32 0) [ "gc-live"(ptr addrspace(1) %a) ]
          to label %normal unwind label %lpad

normal:
  %a.n = call ptr addrspace(1) @llvm.experimental.gc.relocate.p1(token %t, i32 0, i32 0)
  call void @use(ptr addrspace(1) %a.n)
  ret void

lpad:
  %lp = landingpad { ptr, i32 } cleanup
  %sel = extractvalue { ptr, i32 } %lp, 1
  %a.l = call ptr addrspace(1) @llvm.experimental.kn.gc.relocate.p1(i32 %sel, i32 0, i32 0)
  call void @use(ptr addrspace(1) %a.l)
  resume { ptr, i32 } %lp
}

; The live pointer is spilled to one frame slot before the call, and both
; relocations read that same slot back:
;
;   normal path      llvm.experimental.gc.relocate -> reload, then @use
;   exceptional path llvm.experimental.kn.gc.relocate, driven by the selector
;                    extracted from the landingpad -> reload, then @use
;
; Capturing the slot index keeps the check independent of the frame layout;
; requiring both reloads to use it proves that each relocate resolves to the
; object the statepoint kept alive, not to unrelated memory.
; CHECK-LABEL: _thrower:
; CHECK:       str [[ARG:x[0-9]+]], [sp, #[[SLOT:[0-9]+]]]
; CHECK:       bl _foo
; The return address of the call, used as the call-site offset below.
; CHECK-NEXT:  [[RA:Ltmp[0-9]+]]:

; CHECK:       {{LBB[0-9_]+}}: {{.*}}%normal
; CHECK-NEXT:  ldr x{{[0-9]+}}, [sp, #[[SLOT]]]
; CHECK-NEXT:  bl _use

; CHECK:       {{LBB[0-9_]+}}: {{.*}}%lpad
; CHECK:       ldr x{{[0-9]+}}, [sp, #[[SLOT]]]
; CHECK-NEXT:  bl _use
; The landingpad value itself survived the relocate and still reaches the
; unwinder.
; CHECK:       ldr x{{[0-9]+}}, [sp]
; CHECK-NEXT:  bl __Unwind_Resume

; One function record whose first field is the function address minus the record
; address.
; CHECK-COUNT-1: .Lstackmap_delta_main_start._thrower:
; CHECK-NEXT:    .long _thrower-.Lstackmap_delta_main_start._thrower
; CHECK-NEXT:    .long Lkn_func_end{{[0-9]+}}-_thrower
; The first recorded slot sits below the frame pointer, so the SLEB128 base is
; negative: its single byte has the sign bit (bit 6) set. Frame size stays
; flexible because it is a codegen detail, not the contract under test.
; CHECK-NEXT:    .byte {{6[4-9]|[7-9][0-9]|1[0-2][0-9]}}
; CHECK-NEXT:    .byte {{[0-9]+}}
; The base live set has exactly one slot: the one the relocates read.
; CHECK-NEXT:    .byte 1
; Exactly one call site, addressed relative to _thrower.
; CHECK-NEXT:    .byte 1
; CHECK-NEXT:    .uleb128 [[RA]]-_thrower
; Delta index zero.
; CHECK-NEXT:    .byte 0
; Empty delta: the call's live set equals the base live set.
; CHECK-NEXT:    .byte 0
