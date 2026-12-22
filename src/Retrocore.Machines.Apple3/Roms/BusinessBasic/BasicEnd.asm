; retrocore: style=strict
; BasicEnd.asm: the routines through which BASIC and the invokable modules call each other, and the end of BASIC.
;
; These routines switch banks under themselves, so they must not be in memory that switches: they come last so that
; they land above $A000, out of the banks at $2000-$9FFF. A module may live in another bank than BASIC.
;
; Apple's listing calls this file BASICEND; its names are kept in each definition's Also: section.

; Modules: the calls between BASIC and the modules.
.scope Modules continued

;; The Apple III's bank register: which bank of memory shows at $2000-$9FFF.
BankRegister = $FFEF

;; Calls one of BASIC's routines for an invokable module, by its number in <ModuleRoutineNumber>, with BASIC's bank
;; switched in, then switches the modules' bank back.
;;
;; A module reaches it with a JSR to <ModuleCallJump>. The routine's address is the number's entry in <ModuleRoutines>,
;; which ends just before this routine. A number past the table's end ends the statement with an ILLEGAL QUANTITY error,
;; with BASIC's bank already switched in. The number is doubled in a byte, so its bit 7 is lost: a number from 128 up
;; calls the routine 128 below it.
;; In: ModuleRoutineNumber = the routine's number, A, X, Y = passed on to the routine
;; Out: A, X, Y = as the routine left them
;; Uses: FunctionJump
;; Errors: <ERROR_ILLEGAL_QUANTITY> = a number past the table's end
;; Entry:
;;   ToIllegalQuantityError = ends the statement with ILLEGAL QUANTITY
;; See: <ModuleRoutines>, <Modules::CallModule>
;; Also: SWCHGO (BB13)
.proc CallBasic
    pha
    txa
    pha
    lda ModuleRoutineNumber
    asl
    tax
    lda ModuleRoutines,X
    sta FunctionJump+1
    lda ModuleRoutines+1,X
    sta FunctionJump+2
    lda BasicBank
    sta BankRegister                        ; BASIC's bank
    cpx #<(Modules::CallBasic-ModuleRoutines)
    bcs ToIllegalQuantityError              ; past the table's end
    pla
    tax
    pla
    jsr FunctionJump
    pha
    lda ModulesXByte
    sta BankRegister                        ; the modules' bank again
    pla
    rts

    ;; Ends the statement with ILLEGAL QUANTITY.
    ;; Also: BCALERR (BB13)
    ToIllegalQuantityError:
    jmp IllegalQuantityError
.endproc

;; Calls the module routine whose address `PERFORM` or `EXFN.` put in <FunctionJump>, with the modules' bank switched
;; in, then returns to `PERFORM`'s statement, or into `EXFN.`'s function, which takes the result.
;;
;; The address is a pointer through the modules' bank pair; clearing bit 7 of its high byte and adding $20 makes it
;; the address in the switched bank. The return address was kept in <PerformSavedReturn> before the call, and the bank
;; that was switched in is kept in <PerformSavedReturn>+2 and switched back after.
;; Out: A = what the routine left in A
;; Uses: Temporary, SavedY, FunctionJump
;; See: <Modules::CallByName>, <Modules::CallBasic>
;; Also: JUMPDO (BB13)
.proc CallModule
    lda ModulesXByte
    sta Temporary
    lda BankRegister                        ; the bank switched in now
    sta PerformSavedReturn+2
    lda Temporary
    sta BankRegister                        ; the modules' bank
    lda FunctionJump+2
    and #Segments::PAGES_PER_BANK-1
    clc
    adc #Segments::WINDOW_PAGE              ; from the bank pair's address to the bank's
    sta FunctionJump+2
    jsr FunctionJump
    sta SavedY
    lda PerformSavedReturn+2                ; back to the bank that was in
    sta BankRegister
    lda PerformSavedReturn+1                ; return to PERFORM's statement or EXFN.'s function
    pha
    lda PerformSavedReturn
    pha
    lda SavedY
    rts
.endproc

    ; Apple's sign-off, at the end of the code.
.if VERSION = 110
    .byte "DONN DENMAN STRIKES!"
.elseif VERSION = 120
    .byte "TH..TH..TH..THAT'S ALL, FOLKS!"
.else
    .byte "TH..TH..TH..THATS ALL, FOLKS!"
.endif

.endscope

;; The end of BASIC's code.
;; Also: ZZZZZ (BB13)
CodeEnd:
.if DEBUG

;; The end of BASIC, with the memory up to $A200+$1559 kept for the debugger.
;; Also: BASICEND (BB13)
BasicEnd = $A200+$1559
    .res BasicEnd-*
.elseif VERSION = 110

;; The end of BASIC that 1.1's header gives, a page boundary inside Apple's sign-off.
BasicEnd = $B800
.else

;; The end of BASIC, which the header's length runs up to.
;; Also: BASICEND (BB13)
BasicEnd:
.endif
.if VERSION = 110
    ; 1.1's file runs on to a whole number of blocks with whatever was in memory when Apple built SOS.INTERP, here parts
    ; of an older build's file commands.
    .byte $09, $48, $AA, $20, $6F, $93, $F0, $03, $20, $1D, $93, $68, $38, $E9, $01, $10
    .byte $F0, $4C, $F8, $92, $E4, $0F, $D0, $06, $A9, $FF, $85, $0F, $85, $0E, $84, $0B
    .byte $20, $C0, $9B, $F0, $02, $85, $0A, $A4, $0B, $B9, $6B, $1E, $D0, $03, $4C, $B2
    .byte $92, $B9, $76, $1E, $F0, $13, $C9, $FF, $F0, $0F, $8D, $55, $51, $A0, $0C, $20
    .byte $32, $9C, $A4, $0B, $A9, $00, $99, $76, $1E, $B9, $6B, $1E, $8D, $55, $51, $A2
    .byte $0E, $A9, $00, $99, $6B, $1E, $C8, $CA, $D0, $F9, $A0, $09, $4C, $32, $9C, $20
    .byte $7C, $5F, $20, $25, $65, $CA, $8A, $30, $19, $E0, $0A, $B0, $15, $86, $11, $A0
    .byte $0D, $85, $8A, $65, $8A, $88, $D0, $FB, $A8, $84, $1F, $B9, $6B, $1E, $8D, $55
    .byte $51, $60, $4C, $98, $7B, $20, $28, $65, $E0, $04, $B0, $F6, $8A, $48, $49, $01
    .byte $4A, $68, $2A, $8D, $55, $51, $8A, $29, $01, $09, $02, $48, $A0, $0F, $20, $32
    .byte $9C, $68, $AA, $BD, $56, $51, $A8, $4C, $B2, $7D, $20, $28, $65, $E0, $04, $B0
    .byte $D1, $8A, $29, $FE, $0A, $8D, $55, $51, $8A, $29, $01, $4C, $A4, $93, $A2, $00
    .byte $A4, $4C, $86, $57, $C8, $D0, $3D, $20, $BB, $00, $C9, $80, $B0, $36, $C9, $22
    .byte $F0, $32, $88, $C8, $E8, $B1, $BC, $9D, $03, $3F, $F0, $0C, $C9, $3A, $F0, $08
    .byte $C9, $20, $F0
.elseif VERSION = 120
    ; 1.2's file runs 13 bytes past the length its header gives, to the end of its last block, with whatever was in
    ; memory, here part of the code of <Files::TakeFileNumber> and a zero.
    .byte $0D, $85, $8A, $65, $8A, $88, $D0, $FB, $A8, $84, $1F, $B9, $00
.elseif VERSION = 123
    ; 1.23's file runs 21 bytes past the length its header gives: whatever was in memory when Apple built SOS.INTERP.
    .byte $52, $D3, $60, $00, $CF, $52, $54, $C9, $20, $00, $89, $52, $54, $CE, $60, $00
    .byte $23, $52, $54, $D3, $20
.endif
