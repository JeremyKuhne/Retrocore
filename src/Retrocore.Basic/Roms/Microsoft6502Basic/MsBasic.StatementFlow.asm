; retrocore: style=strict
; Derived from Microsoft's BASIC for 6502 (m6502.asm, MIT license; see LICENSE in this folder).

.include "MsBasic.Families.asm"

; MICROSOFT 6502 BASIC: DATA, REM, IF AND ON
;
; The three macros are emitted consecutively before the line-number parser. The scanner can retain an earlier
; quote-branch ordering and an optional stack-unwind entry used by a platform's POP statement.

;; Emits the <Statements::Data> entry and its scanners.
;; Parameters: quoteFirst = 1 to branch on a quote first, 0 to branch on a non-quote first;
;;   popExit = 1 to include the entry that removes three stack bytes for POP
.macro StatementScan quoteFirst, popExit
    .assert quoteFirst = 0 || quoteFirst = 1, "quoteFirst must be 0 or 1."
    .assert popExit = 0 || popExit = 1, "popExit must be 0 or 1."

    .scope Statements continued

    ;; Skips DATA fields up to an unquoted colon or end of line.
    ;; See: <FindStatementEnd>, <Statements::Read>
    ;; Also: DATA (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
    .proc Data
        jsr FindStatementEnd
    .endproc
    .endscope

    ;; Advances <TextPointer> by Y, to the terminator found by <FindStatementEnd> or <FindLineEnd>.
    ;; In: Y = offset of the terminator
    ;; Entry:
    ;;   Done = returns; <FindLineEnd>'s terminator branches return through it
    ;; Also: ADDON (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
    .proc AdvanceTextPointer
        tya
        clc
        adc TextPointer
        sta TextPointer
        bcc Done
        inc TextPointer+1
        ;; Returns; <FindLineEnd>'s terminator branches return through it.
        ;; Also: REMRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
        Done:
        rts
    .endproc

    ;; Scans from <TextPointer> to an unquoted colon or a zero byte.
    ;; Out: Y = terminator offset, A = the terminator, zero = set
    ;; See: <Statements::Data>, <AssignVariableList::SearchData>, <FindLineEnd>
    ;; Also: DATAN (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
    .proc FindStatementEnd
        ldx #':'
        .byte $2C                   ; BIT absolute skips <FindLineEnd>'s LDX
    .endproc

    ;; Scans from <TextPointer> to the end-of-line zero.
    ;; Out: Y = terminator offset, A = 0, zero = set
    ;; Also: REMN (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
    .proc FindLineEnd
        ldx #$00
        stx Delimiter
        ldy #$00
        sty EndDelimiter
        ;; Exchanges <Delimiter> and <EndDelimiter> (on entry and at each quote).
        ;; Also: EXCHQT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
        SwapDelimiters:
        lda EndDelimiter
        ldx Delimiter
        sta Delimiter
        stx EndDelimiter
        ;; Zero or <EndDelimiter> ends; a quote swaps.
        ;; Also: REMER (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
        NextCharacter:
        lda (TextPointer),y
        beq AdvanceTextPointer::Done
        cmp EndDelimiter
        beq AdvanceTextPointer::Done
        iny
        cmp #'"'
        .if quoteFirst
            beq SwapDelimiters
            bne NextCharacter
        .else
            bne NextCharacter
            beq SwapDelimiters
        .endif
    .endproc

    .if popExit
        .scope Statements continued

        ;; AppleSoft: pulls the three GOSUB frame bytes left and returns, for POP.
        .proc PopFinish
            pla
            pla
            pla
            rts
        .endproc
        .endscope
    .endif

.endmacro

;; Emits the <Statements::If> and <Statements::Rem> statement entries.
.macro ConditionalStatements

    .scope Statements continued

    ;; Evaluates the condition; false skips the line, true executes the THEN statement or jumps to a line.
    ;; See: <Statements::Rem>, <Statements::GoTo>, <DispatchStatement>
    ;; Also: IF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
    .proc If
        jsr EvaluateExpression
        jsr GetCurrentCharacter
        cmp #TOKEN_GOTO
        beq Test
        lda #TOKEN_THEN
        jsr CheckCharacter
        ;; <FacExponent> nonzero: true.
        ;; Also: OKGOTO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
        Test:
        lda FacExponent
        bne IfTrue
    .endproc

    ;; Skips the rest of the line.
    ;; Also: REM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
    .proc Rem
        jsr FindLineEnd
        beq AdvanceTextPointer
    .endproc
    ;; A digit after `THEN` goes to its line through <Statements::GoTo>; anything else, `GOTO` included, runs as a
    ;; statement through <DispatchStatement>.
    ;; Also: DOCOND (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
    .proc IfTrue
        jsr GetCurrentCharacter
        bcs ToExecuteStatement
        jmp GoTo
        ;; Jumps to <DispatchStatement>.
        ;; Also: DOCO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
        ToExecuteStatement:
        jmp DispatchStatement
    .endproc
    .endscope

.endmacro

;; Emits the <Statements::On> statement entry.
.macro OnStatement

    .scope Statements continued

    ;; Selects a one-based entry in a <Statements::GoTo> or <Statements::GoSub> line-number list.
    ;;
    ;; Proceeds past the list when the selector is 0 or exceeds the number of entries: a selector of 0 counts down
    ;; through $FF and walks every entry.
    ;; Entry:
    ;;   RequireGoto = requires <TOKEN_GOTO> in A, else a syntax error; <ReadLineNumber> branches here for a line
    ;;     number that is too large, with its high byte in A
    ;;   Done = returns; <ReadLineNumber> exits through it at a non-digit
    ;; Also: ONGOTO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
    .proc On
        jsr EvaluateByte
        pha
        cmp #TOKEN_GOSUB
        beq NextEntry
        ;; Requires <TOKEN_GOTO> in A, else a syntax error. <ReadLineNumber> branches here for a line number that is too
        ;; large, with its high byte in A, so a high byte equal to the token continues into the loop below.
        ;; Also: SNERR3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
        RequireGoto:
        cmp #TOKEN_GOTO
        bne Return::ToSyntaxError
        ;; Decrements the selector; zero: dispatches the GOTO/GOSUB.
        ;; Also: ONGLOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
        NextEntry:
        dec FacMantissa4
        bne SkipEntry
        pla
        jmp DispatchStatement::WithToken
        ;; Reads a line number; a comma continues.
        ;; Also: ONGLP1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
        SkipEntry:
        jsr GetNextCharacter
        jsr ReadLineNumber
        cmp #','
        beq NextEntry
        pla
        ;; Returns; <ReadLineNumber> exits through it at a non-digit.
        ;; Also: ONGRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
        Done:
        rts
    .endproc
    .endscope

.endmacro
