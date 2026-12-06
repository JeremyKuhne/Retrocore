; retrocore: style=strict
; Derived from Microsoft's BASIC for 6502 (m6502.asm, MIT license; see LICENSE in this folder).

.include "MsBasic.Families.asm"

; MICROSOFT 6502 BASIC: NEW, CLEAR AND EXECUTION RESET
;
; These entries discard program or variable storage, reset the stack and position the text pointer. Callers
; choose the platform's side effects and the original or revised stack-reset sequence independently.

;; Emits the NEW and RUN reset entries.
;; Parameters: resetLock = 1 to clear AppleSoft's run-only flag;
;;   mirrorEnd = 1 to copy the new variable start to AppleSoft's copy of the program's end;
;;   clearCarry = 1 to clear carry before adding two;
;;   runSetsZero = 1 to set zero before falling into the CLEAR entry
.macro ProgramReset resetLock, mirrorEnd, clearCarry, runSetsZero
    .assert resetLock = 0 || resetLock = 1, "resetLock is 0 or 1."
    .assert mirrorEnd = 0 || mirrorEnd = 1, "mirrorEnd is 0 or 1."
    .assert clearCarry = 0 || clearCarry = 1, "clearCarry is 0 or 1."
    .assert runSetsZero = 0 || runSetsZero = 1, "runSetsZero is 0 or 1."

    .scope Statements continued

    ;; Discards the program and falls into the variable and stack reset; with text after the statement, returns.
    ;; In: zero = set at the end of the statement, carry = as <EraseProgram> takes it
    ;; See: <ClearVariables>, <EraseProgram>
    ;; Also: SCRATH (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
    .proc New
        bne FindLine::Done
    .endproc
    .endscope

    ;; Stores a zero link at <ProgramStart> and sets <VariablesStart> just past it, then falls into
    ;; <ResetProgramState>.
    ;;
    ;; Where the build passes `clearCarry` = 1 (PET BASIC 2 and 4), <VariablesStart> is <ProgramStart> + 2. Elsewhere
    ;; the incoming carry is added too: `NEW` arrives from the dispatcher with carry set, as the character reader
    ;; leaves it at the end of a statement, so AppleSoft's and, by default, BASIC 1's `NEW` leave <VariablesStart> at
    ;; <ProgramStart> + 3. The startup code calls it too, with the carry its own code leaves.
    ;; In: carry = added to the address where `clearCarry` is 0
    ;; Also: SCRTCH (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
    .proc EraseProgram
        lda #$00
        .if resetLock
            sta LOCK
        .endif
        tay
        sta (ProgramStart),y
        iny
        sta (ProgramStart),y
        lda ProgramStart
        .if clearCarry
            clc
        .endif
        adc #$02
        sta VariablesStart
        .if mirrorEnd
            sta PRGEND
        .endif
        lda ProgramStart+1
        adc #$00
        sta VariablesStart+1
        .if mirrorEnd
            sta PRGEND+1
        .endif
    .endproc

    ;; Positions the text pointer before the program and clears variables and execution state.
    ;;
    ;; It clears them by falling into the next entry the build emits: in BASIC 1 <ClearVariables>, elsewhere
    ;; <Statements::Clear>, which returns unless zero is set, so those builds pass `runSetsZero` = 1 to load zero
    ;; first.
    ;; See: <RewindTextPointer>, <ClearVariables>
    ;; Also: RUNC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
    .proc ResetProgramState
        jsr RewindTextPointer
        .if runSetsZero
            lda #$00
        .endif
    .endproc
.endmacro

;; Emits the CLEAR statement entry.
;; Parameters: returnEntry = return instruction used when the statement has trailing text
.macro ClearStatement returnEntry
    .scope Statements continued

    ;; Discards variables and execution state, retaining the program text; with text after the statement, returns.
    ;; In: zero = set at the end of the statement
    ;; See: <ClearVariables>
    ;; Also: CLEAR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
    .proc Clear
        bne returnEntry
    .endproc
    .endscope

.endmacro

;; Emits the NULL statement entry and its error jump.
;; Parameters: incrementedLimit = first rejected incremented value
.macro NullStatement incrementedLimit
    .assert incrementedLimit >= 2 && incrementedLimit <= 255, "incrementedLimit is 2 through 255."

    .scope Statements continued

    ;; Sets the number of null characters printed after a line ending.
    ;;
    ;; The comparison is made after incrementing X: values from zero through incrementedLimit - 2 pass, as does
    ;; 255 because the increment wraps. With text after the byte, it returns for the dispatcher's syntax error. Some
    ;; builds retain this entry without exposing a NULL token.
    ;; Errors: ILLEGAL QUANTITY for other byte values
    ;; See: <EvaluateByte>
    ;; Also: NULL (M6502, HV1, HV1R)
    .proc Null
        jsr EvaluateByte
        bne Cont::Done
        inx
        cpx #incrementedLimit
        bcs ToIllegalQuantity
        dex
        stx NULCNT
        rts
        ;; Jumps to <IllegalQuantityError>.
        ;; Also: FCERR1 (M6502, HV1, HV1R)
        ToIllegalQuantity:
        jmp IllegalQuantityError
    .endproc
    .endscope

.endmacro

;; Emits the common variable, DATA and string reset.
;; Parameters: closeFiles = 1 to close the operating system's open files after resetting the strings, 2 to close them
;;   first, with an entry after the call;
;;   clearDiskStatus = 1 to clear the disk-status descriptor
.macro ClearStorage closeFiles, clearDiskStatus
    .assert closeFiles >= 0 && closeFiles <= 2, "closeFiles is 0, 1 or 2."
    .assert clearDiskStatus = 0 || clearDiskStatus = 1, "clearDiskStatus is 0 or 1."

    ;; Resets string, variable and array storage, then falls into the DATA and stack reset.
    ;;
    ;; Where `closeFiles` is 2 (the VIC-20 and the 64), it closes the files first, and `AfterClose` resets the storage
    ;; without closing them.
    ;; See: <ResetStack>, <Statements::Restore>
    ;; Also: CLEARC (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
    .proc ClearVariables
        .if closeFiles = 2
            jsr KernalCloseAll

            ;; Resets the storage without closing the files, as BASIC does when RS-232 has moved the top of memory.
            AfterClose:
        .endif
        lda MemoryTop
        ldy MemoryTop+1
        sta StringsBottom
        sty StringsBottom+1
        .if clearDiskStatus
            lda #$00
            sta DSDESC
        .endif
        .if closeFiles = 1
            jsr KernalCloseAll
        .endif
        lda VariablesStart
        ldy VariablesStart+1
        sta ArraysStart
        sty ArraysStart+1
        sta ArraysEnd
        sty ArraysEnd+1
        ;; Calls <Statements::Restore>, then falls into <ResetStack>.
        ;; Also: FLOAD (M6502, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
        RestoreData:
        jsr Statements::Restore
    .endproc
.endmacro

;; Emits the stack reset and text-pointer positioning entries.
;; Parameters: earlyStack = 1 to store the return address before moving the stack pointer;
;;   paddedReturn = 1 to retain the extra RTS and unused byte before <ResetStack::Done>;
;;   stackTop = the new stack-pointer byte
.macro ExecutionReset earlyStack, paddedReturn, stackTop
    .assert earlyStack = 0 || earlyStack = 1, "earlyStack is 0 or 1."
    .assert paddedReturn = 0 || paddedReturn = 1, "paddedReturn is 0 or 1."
    .assert stackTop >= 0 && stackTop <= 255, "stackTop must fit in a byte."

    ;; Discards FOR and GOSUB frames while preserving the return address and freeing string temporaries.
    ;;
    ;; <SubscriptMode> is cleared and CONT is disabled. The early stack sequence stores the return address before
    ;; moving the stack pointer; an interrupt in between can overwrite it.
    ;; Entry:
    ;;   Done = returns; LIST, and CLEAR except in BASIC 1, return through it for a syntax error
    ;; See: <FindForFrame>, <Statements::Cont>
    ;; Also: STKINI (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
    .proc ResetStack
        ldx #TemporaryDescriptors
        stx NextTemporary
        pla
        .if earlyStack
            sta STACK_END-2
            pla
            sta STACK_END-1
            ldx #stackTop
            txs
        .else
            tay
            pla
            ldx #stackTop
            txs
            pha
            tya
            pha
        .endif
        lda #$00
        sta StoppedText+1
        sta SubscriptMode
        .if paddedReturn
            rts
            .byte $51
        .endif
        ;; Returns; LIST, and CLEAR except in BASIC 1, return through it for a syntax error.
        ;; Also: STKRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
        Done:
        rts
    .endproc

    ;; Sets <TextPointer> to one byte before <ProgramStart>.
    ;; Also: STXTPT (M6502, ASTIL, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
    .proc RewindTextPointer
        clc
        lda ProgramStart
        adc #$FF
        sta TextPointer
        lda ProgramStart+1
        adc #$FF
        sta TextPointer+1
        rts
    .endproc
.endmacro
