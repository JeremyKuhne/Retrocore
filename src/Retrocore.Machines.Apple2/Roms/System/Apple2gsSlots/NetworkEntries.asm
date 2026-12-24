; retrocore: style=strict
;; The entries that AppleTalk's code calls in a slot's ROM page ($Cn96-$CnDF).
;;
;; Slot 7's page has them. In ROM 03, where the network can have either serial port, slot 1's and slot 2's have them
;; too. Each includes this file in a scope.

;; Says that a routine is not to be interrupted by the network's work, through <NetworkEnterVector>.
;;
;; At $Cn96.
.proc HoldNetwork
    .assert <* = $96, "HoldNetwork must stay at $Cn96."
    jsl NetworkEnterVector
    rts
.endproc

;; Says that such a routine has ended, through <NetworkLeaveVector>.
;;
;; At $Cn9B.
.proc ReleaseNetwork
    .assert <* = $9B, "ReleaseNetwork must stay at $Cn9B."
    jsl NetworkLeaveVector
    rts
.endproc

;; Goes to <NetworkRoutine>, with its bank as the data bank. AppleTalk's code calls it far for the routine that a
;; program wants to run when a call has ended.
;;
;; At $CnA0.
;; In: carry = set for emulation mode
;; In: NetworkRoutine = the routine's address and bank
;; In: D = 0
;; Entry:
;;   Native = stays in native mode
.proc CallNetworkRoutine
    .assert <* = $A0, "CallNetworkRoutine must stay at $CnA0."
    xce

    ;; The processor is in the mode that the routine gets.
    Native:
    ; Pushes the address's high byte and its bank, and pulls both.
    pei (NetworkRoutine + 1)
    plb
    plb
    jml [NetworkRoutine]
.endproc

;; A routine for the end of a call that does nothing but go back to native mode.
;;
;; At $CnA8.
.proc EmptyNetworkRoutine
    .assert <* = $A8, "EmptyNetworkRoutine must stay at $CnA8."
    clc
    xce
    rtl
.endproc

;; What <NetworkPascalVector> goes to in ROM 00 and ROM 01 without the network's code. ROM 03's start sets that too, and
;; then copies its table of jumps over it.
;;
;; At $CnAB.
;; Out: X = $FF
.proc NoNetworkPascal
    .assert <* = $AB, "NoNetworkPascal must stay at $CnAB."
    ldx #$FF
    rtl
.endproc

;; Calls <NetworkRunVector> from emulation mode, and goes on at <NetworkContinuation> when it returns with V set.
;;
;; At $CnAE.
.proc RunNetwork
    .assert <* = $AE, "RunNetwork must stay at $CnAE."
    clc
    xce
    jsl NetworkRunVector
    php
    sec
    xce
    plp
    bvc Return
    lda NetworkContinuation + 1
    pha
    lda NetworkContinuation
    pha

    ;; Returns to the caller, or to the address that was pushed.
    Return:
    rts

    ; Unused.
.if ROM_VERSION = 0
    .res $E0 - <*, 0
.else
    .res $D8 - <*, 0
.endif
.endproc

.if ROM_VERSION != 0
;; Goes to the serial firmware for BASIC. Nothing in the ROM calls it.
;;
;; At $CnD8.
.proc ToSerialBasic
    .assert <* = $D8, "ToSerialBasic must stay at $CnD8."
    jml SerialBasic
.endproc

;; Goes to the serial firmware for Pascal. Nothing in the ROM calls it.
;;
;; At $CnDC.
.proc ToSerialPascal
    .assert <* = $DC, "ToSerialPascal must stay at $CnDC."
    jml SerialPascal
.endproc
.endif
