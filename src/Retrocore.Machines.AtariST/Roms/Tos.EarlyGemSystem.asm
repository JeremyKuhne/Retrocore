; retrocore: style=strict
;; TOS 1.00 AND 1.02: GEM'S CALLS OF THE BIOS
;;
;; How the AES and the Desktop call the BIOS, and what keeps the mouse pointer's shape. Tos.GemSystem.asm has the later
;; versions'. Tos.asm describes the system as a whole.

;; Calls the BIOS. The return address is kept in memory for that time, so the BIOS sees its own arguments on the stack.
;; In: a7 = the stack, with the return address, the call's number, a word, and its arguments
;; Out: d0 = what the call answers
;; Uses: d1-d2, a0-a2
.proc AskBios
    move.l [a7]+,[AskBiosReturn]
    trap #13
    move.l [AskBiosReturn],-[a7]
    rts
.endproc

;; Calls the XBIOS, in the same way.
;; In: a7 = the stack, with the return address, the call's number, a word, and its arguments
;; Out: d0 = what the call answers
;; Uses: d1-d2, a0-a2
.proc AskXbios
    move.l [a7]+,[AskXbiosReturn]
    trap #14
    move.l [AskXbiosReturn],-[a7]
    rts
.endproc

.if TOS_VERSION >= $102

;; Keeps the mouse pointer's shape for <RestoreMouseShape>.
;; Uses: d0-d2, a0-a2
.proc KeepMouseShape
    .dbyt $A000 ; the VDI's call that tells the address of its variables
    suba.l #$358,a0
    move.l a0,[KeptMouseShape]
    move.w #74,-[a7]
    move.l a0,-[a7]
    move.l #KeptShape,-[a7]
    jsr [CopyBytesDown]
    adda.l #10,a7
    rts
.endproc

;; Gives the mouse pointer its shape from before <KeepMouseShape> back.
;; Uses: d0, a0-a1
.proc RestoreMouseShape
    move.w #74,-[a7]
    move.l #KeptShape,-[a7]
    move.l [KeptMouseShape],-[a7]
    jsr [CopyBytesDown]
    adda.l #10,a7
    rts
.endproc

.endif
