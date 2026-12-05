; retrocore: style=strict
;; COMMODORE BASIC: START-UP WITH THE STANDARD KERNAL
;;
;; With the VIC-20's and the 64's kernal, BASIC's cold start points its RAM vectors at the ROM's routines, sets up its
;; page-zero workspace, asks the kernal for the bottom and top of the RAM it found, and prints the sign-on; its warm
;; start, which STOP-RESTORE and BRK reach through the second word of the ROM, resets the channels and the stack and
;; prints READY. The VIC-20's root emits <CommodoreKernalColdStart>, then the character reader's template
;; (<CharacterReader>), then <CommodoreKernalInitialization>, as its ROM has them; the 64's root emits the pieces that
;; macro groups in its own ROM's order, with its own sign-on. Including this file emits no bytes.
;;
;; Commodore's names, from its listings of the VIC-20's BASIC (BV20) and the 64's (BC64), are kept in each
;; definition's `Also:`.

;; The screen's clear code, which the sign-on starts with.
CLEAR_SCREEN = $93

;; Emits <ColdStart>.
.macro CommodoreKernalColdStart

    ;; Cold-starts BASIC: sets the RAM vectors, the workspace and the character reader, prints the sign-on and the
    ;; free bytes, and enters <ReadyForCommand> with the stack reset (on the 64, through `ReadyThroughErrorVector`).
    ;; See: <InitializeVectors>, <InitializeWorkspace>, <PrintSignOn>
    ;; Also: INIT (M6502, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
    .proc ColdStart
        jsr InitializeVectors
        jsr InitializeWorkspace
        jsr PrintSignOn
        ldx #<(STACK_END-$100)
        txs
        .if READY_THROUGH_ERROR_VECTOR
            bne ReadyThroughErrorVector     ; always: X is the stack's top
        .else
            jmp ReadyForCommand
        .endif
    .endproc
.endmacro

;; Emits the workspace's set-up, the sign-on, the RAM vectors' defaults and the warm start, in the VIC-20's order.
.macro CommodoreKernalInitialization
    CommodoreKernalWorkspace
    CommodoreKernalSignOnMessages
    CommodoreKernalVectors
    CommodoreKernalWarmStart
.endmacro

;; Emits `InitializeWorkspace` and `PrintSignOn`.
.macro CommodoreKernalWorkspace

    ;; Sets up the workspace: the `USR` jump (at $00, or the 64's at $0310) and the function jump, the conversion
    ;; vectors, the character reader and the random seed, the flags, and the bottom and top of BASIC's RAM from the
    ;; kernal, with a zero before the first line.
    ;; Out: ProgramStart = the first line's address, one after the kernal's bottom of memory; MemoryTop and
    ;;   StringsBottom = the kernal's top of memory
    ;; Also: INITCZ (BV20, BC64)
    .proc InitializeWorkspace
        lda #$4C                        ; the JMP opcode for the vectors
        sta FunctionJump
        sta UserVector
        lda #<IllegalQuantityError
        ldy #>IllegalQuantityError
        sta UserVector+1
        sty UserVector+2
        lda #<ReturnSignedWord
        ldy #>ReturnSignedWord
        sta IntegerToFloatVector
        sty IntegerToFloatVector+1
        lda #<FacToSignedWord
        ldy #>FacToSignedWord
        sta FloatToIntegerVector
        sty FloatToIntegerVector+1
        ldx #<(RandomValue+4-GetNextCharacter)

        ;; Copies the character reader and the random seed to page zero.
        ;; Also: MOVCHG (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
        CopyCharacterReader:
        lda CharacterReaderTemplate,x
        sta GetNextCharacter,x
        dex
        bpl CopyCharacterReader

        ; The flags, and the bytes before the input buffer nonzero for the line chaining.
        lda #DESCRIPTOR_SIZE
        sta CollectorStep
        lda #$00
        sta ShiftFill
        sta CurrentChannel
        sta LastTemporary+1
        ldx #$01
        stx InputBuffer-3
        stx InputBuffer-4
        ldx #TemporaryDescriptors
        stx NextTemporary

        ; The RAM the kernal found.
        sec
        jsr KernalMemoryBottom
        stx ProgramStart
        sty ProgramStart+1
        sec
        jsr KernalMemoryTop

        ;; Sets <MemoryTop> and <StringsBottom> from X and Y; nothing branches here, and the label is kept for its old
        ;; name.
        ;; Also: USEDEF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
        SetMemoryTop:
        stx MemoryTop
        sty MemoryTop+1
        stx StringsBottom
        sty StringsBottom+1
        ldy #$00
        tya
        sta (ProgramStart),y
        inc ProgramStart
        bne Return
        inc ProgramStart+1

        ;; Returns.
        ;; Also: INIT20 (BV20, BC64)
        Return:
        rts
    .endproc

    ;; Prints the sign-on and the number of bytes free, and clears the program.
    ;; See: <EraseProgram>
    ;; Also: INITMS (BV20, BC64)
    .proc PrintSignOn
        lda ProgramStart
        ldy ProgramStart+1
        jsr CheckFreeMemory
        lda #<SignOnMessage
        ldy #>SignOnMessage
        jsr PrintText
        lda MemoryTop
        sec
        sbc ProgramStart
        tax
        lda MemoryTop+1
        sbc ProgramStart+1
        jsr Float::PrintDecimalAX
        lda #<BytesFreeMessage
        ldy #>BytesFreeMessage
        jsr PrintText
        jmp EraseProgram
    .endproc
.endmacro

;; Emits the VIC-20's sign-on and free-memory suffix; the 64's root has its own.
.macro CommodoreKernalSignOnMessages

;; The free-memory count's suffix.
;; Also: WORDS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
BytesFreeMessage:
    .byte " BYTES FREE", CARRIAGE_RETURN, $00

;; The sign-on, printed on a cleared screen before the free-memory count.
;; Also: FREMES (M6502, CBM4S79, HV2, HV4, HV4R, BV20, BC64)
SignOnMessage:
    .byte CLEAR_SCREEN, "**** CBM BASIC V2 ****", CARRIAGE_RETURN, $00
.endmacro

;; Emits `VectorDefaults` and `InitializeVectors`.
.macro CommodoreKernalVectors

;; The RAM vectors' defaults, copied to <ErrorVector> and the five vectors after it: the ROM's own routines.
;; Also: BVTRS (BV20, BC64)
VectorDefaults:
    .if READY_THROUGH_ERROR_VECTOR
        .word ReportErrorOrReady, CommandLoop::Default, Tokenize::Default
    .else
        .word ReportError::Default, CommandLoop::Default, Tokenize::Default
    .endif
    .word Statements::List::CheckTokenDefault, ExecuteStatement::Default, EvaluateOperand::Default
    VECTOR_DEFAULTS_SIZE = * - VectorDefaults

    ;; Points BASIC's RAM vectors at the ROM's routines.
    ;; Out: X = $FF
    ;; Keeps: Y
    ;; Also: INITV (BV20, BC64)
    .proc InitializeVectors
        ldx #VECTOR_DEFAULTS_SIZE - 1

        ;; Copies the defaults, from the last byte down.
        ;; Also: INITV1 (BV20, BC64)
        CopyVector:
        lda VectorDefaults,x
        sta ErrorVector,x
        dex
        bpl CopyVector
        rts
    .endproc
.endmacro

;; Emits `WarmStart`, and where <READY_THROUGH_ERROR_VECTOR> is 1 the `ReadyThroughErrorVector` it falls into and the
;; error vector's default, `ReportErrorOrReady`.
.macro CommodoreKernalWarmStart

    ;; Warm-starts BASIC, as STOP-RESTORE and BRK do: puts the channels back to the keyboard and screen, resets the
    ;; stack, turns interrupts on and prints READY.
    ;; See: <ReadyForCommand>
    ;; Also: PANIC (BV20, BC64)
    .proc WarmStart
        jsr KernalResetChannels
        lda #$00
        sta CurrentChannel
        jsr ResetStack
        cli
        .if READY_THROUGH_ERROR_VECTOR
            ; Falls into ReadyThroughErrorVector.
        .else
            jmp ReadyForCommand
        .endif
    .endproc

    .if READY_THROUGH_ERROR_VECTOR
        ;; Goes to READY through <ErrorVector>, with X = $80 where an error would have its number, so that a
        ;; program's handler there sees READY as well as the errors. Commodore's listing of the 64's BASIC names this
        ;; READY, and the routine it reaches READYX.
        ;; See: <ReportErrorOrReady>
        .proc ReadyThroughErrorVector
            ldx #READY_CODE
            jmp (ErrorVector)
        .endproc

        ;; The error vector's default: reports the error numbered X, or with bit 7 of X set goes to READY.
        ;; Commodore's listing of the 64's BASIC names this NERROR, and the error report it reaches NERROX.
        ;; In: X = the error's number, or <READY_CODE>
        ;; Errors: the error numbered X
        ;; See: <ReportError>, <ReadyForCommand>
        .proc ReportErrorOrReady
            txa
            bmi ToReady
            jmp ReportError::Default

            ;; Goes to READY.
            ;; Also: NREADY (BC64)
            ToReady:
            jmp ReadyForCommand
        .endproc

        ;; What <ReadyThroughErrorVector> passes in X, for <ReportErrorOrReady>: bit 7 set, which no error's number
        ;; has.
        READY_CODE = $80
    .endif
.endmacro
