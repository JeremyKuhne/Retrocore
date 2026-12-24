; retrocore: style=strict
;; The card's own page, $Cn00
;;
;; Programs and the Monitor know the card by the bytes at $Cn05, $Cn07, $Cn0B and $Cn0C; $Cn05 and $Cn07 are also the
;; opcodes of <BasicInput> and <BasicOutput>. Nothing here has an absolute address in the page, since the page is
;; wherever the card is.

;; Where `PR#n` and `IN#n` go. The overflow flag, set, says so.
;; Also: BINIT (SSCM81)
.proc BasicInitialize
    bit SaveRegisters::Return
    bvs BasicEntry                  ; Always.
.endproc

.assert .lobyte(*) = $05, "The card is known by the SEC at $Cn05."

;; Reads a character for BASIC, at $Cn05: the carry, set, says so.
;; Out: A = the character
;; Keeps: X, Y
;; Also: IENTRY (SSCM81)
.proc BasicInput
    sec
    .byte OPCODE_BCC                ; Never taken: it hides the CLC.
    ; Falls into BasicOutput.
.endproc

.assert .lobyte(*) = $07, "The card is known by the CLC at $Cn07."

;; Sends a character for BASIC, at $Cn07: the carry, clear, says so.
;; In: A = the character
;; Keeps: X, Y
;; Also: OENTRY (SSCM81)
.proc BasicOutput
    clc
    clv
    bvc BasicEntry                  ; Always, over Pascal's table.
.endproc

.assert .lobyte(*) = $0B, "Pascal 1.1 finds its table at $Cn0B."

;; What Pascal 1.1 knows a card by: that it follows its firmware protocol, what it is, and its routines' offsets.
PascalTable:
    .byte PASCAL_GENERIC
    .byte DEVICE_SERIAL
    .lobytes PascalInitializeEntry, PascalReadEntry, PascalWriteEntry, PascalStatusEntry

;; Starts every BASIC call: finds the slot, sets the card up if it needs it, and goes to the input or the output.
;; In: A = the character, overflow = from <BasicInitialize>, carry = input
;; Also: BENTRY (SSCM81)
.proc BasicEntry
    ;; The caller's X: on input, where the next character goes in <InputBuffer>.
    BufferIndex = Work

    sta Character
    stx BufferIndex
    txa
    pha
    tya
    pha
    php

    ; Take the shared pages. An interrupt here could use another card's, or write over the address on the stack.
    sei
    sta ExpansionRomOff
    jsr SaveRegisters::Return
    tsx
    lda StackPage,x                 ; The high byte of the return address the JSR left: $Cn.
    sta ExpansionRomSlot
    tax
    asl a
    asl a
    asl a
    asl a
    sta SlotOffset
    tay
    plp
    bvc CallRoutine

    ; Initializing always allows commands again.
    asl CommandCharacter,x
    lsr CommandCharacter,x

    ; The 6551's command register is 0 after a reset: the card is not set up yet.
    lda SerialCommand,y
    and #COMMAND_LINES
    bne SetHooks
    lda #.lobyte(~MODE_PASCAL)
    jsr SetUpCard

    ;; Also: BINIT1 (SSCM81)
    SetHooks:
    ; PR# has put $Cn00 in the output hook, or IN# in the input hook. Find which, and point it at its own entry.
    cpx OutputHookHigh
    bne ForInput
    lda #.lobyte(BasicOutput)
    cmp OutputHook
    beq ForInput                    ; It is already done, so the call came through the input hook.
    sta OutputHook

    ;; Also: FROMOUT (SSCM81)
    ForOutput:
    clc
    bcc CallRoutine                 ; Always.

    ;; Also: FROMIN (SSCM81)
    ForInput:
    cpx InputHookHigh
    bne ForOutput
    lda #.lobyte(BasicInput)
    sta InputHook                   ; The compare set the carry, for input.

    ;; Also: NORMIO (SSCM81)
    CallRoutine:
    lda Modes,x
    and #MODE_COMMUNICATIONS
    php
    bcc Output
    jmp ReadForBasic

    ;; Also: BOUTPUT (SSCM81)
    Output:
    ; If the last character read was a lowercase letter, this is the Monitor's echo of it, which it has made uppercase:
    ; make it lowercase again, in the input buffer too.
    lda CommandState,x
    pha
    asl a
    bpl ClearLowercase
    ldx BufferIndex
    lda Character
    ora #LOWERCASE_BIT
    sta InputBuffer,x
    sta Character
    ldx ExpansionRomSlot

    ;; Also: BOUTPUT1 (SSCM81)
    ClearLowercase:
    pla
    and #.lobyte(~FLAG_LOWERCASE_READ)
    sta CommandState,x
    plp
    beq ToPrinter
    jsr SendCharacter
    jmp ExitCommunications

    ;; Also: BOUTPUT2 (SSCM81)
    ToPrinter:
    jmp WriteForBasic
.endproc

;; Sets the card up for Pascal 1.1.
;; In: X = $Cn, Y = $n0
;; Out: X = 0, no error
;; Also: PINIT (SSCM81)
.proc PascalInitializeEntry
    jsr PascalInitialize
    ldx #0
    rts
.endproc

;; Reads a character for Pascal 1.1.
;; In: X = $Cn, Y = $n0
;; Out: A = the character, X = the errors
;; Also: PREAD (SSCM81)
.proc PascalReadEntry
    jmp PascalRead
.endproc

;; Sends a character for Pascal 1.1.
;; In: A = the character, X = $Cn, Y = $n0
;; Out: X = the errors
;; Also: PWRITE (SSCM81)
.proc PascalWriteEntry
    jmp PascalWrite
.endproc

;; Says whether the card can send, or has a character, for Pascal 1.1.
;; In: A = 0 to ask whether it can send, 1 whether it has a character, X = $Cn, Y = $n0
;; Out: carry = yes, X = the errors
;; Also: PSTATUS (SSCM81)
.proc PascalStatusEntry
    lsr a
    jsr EnterFromPascal
    bcs CheckInput
    jsr CheckSend
    beq Exit                        ; The compare left the carry set.
    clc
    bcc Exit                        ; Always.

    ;; Also: PSTATIN (SSCM81)
    CheckInput:
    jsr CheckReceived

    ;; Also: PSTATUS2 (SSCM81)
    Exit:
    lda ErrorStatus,x
    tax
    rts
.endproc

;; Shows a character through another card, whose slot is in <CommandState>, as <CharacterOut>
;; would with that card's hook.
;;
;; It runs in the card's own page since the other card takes the shared pages. <ShowCharacter> comes here by an RTS.
;; In: X = $Cn, Character = the character
;; Out: X = $Cn
;; Also: SENDCD (SSCM81)
.proc SendToCard
    ; Save both hooks, the last byte first.
    ldx #HOOK_BYTES - 1

    ;; Also: SAVEHOOK (SSCM81)
    SaveHook:
    lda OutputHook,x
    pha
    dex
    bpl SaveHook

    ; Point the output at the card's entry.
    ldx ExpansionRomSlot
    lda ScreenEntry,x
    sta OutputHook
    lda CommandState,x
    and #SCREEN_SLOT
    lsr a
    lsr a
    lsr a
    ora #SLOT_PAGES
    sta OutputHookHigh

    ; Cards that show 80 columns want bit 7 set.
    txa
    pha
    lda Character
    pha
    ora #HIGH_BIT
    jsr CharacterOut

    ; Take back what the other card may have changed.
    pla
    sta Character
    pla
    sta ExpansionRomSlot
    tax
    asl a
    asl a
    asl a
    asl a
    sta SlotOffset
    sta ExpansionRomOff

    ; The first call goes to $Cn00, which points the hook at its real entry: keep that for the next.
    lda OutputHook
    sta ScreenEntry,x

    ; Restore the hooks.
    ldx #0

    ;; Also: RESTORHOOK (SSCM81)
    RestoreHook:
    pla
    sta OutputHook,x
    inx
    cpx #HOOK_BYTES
    bcc RestoreHook
    ldx ExpansionRomSlot
    rts
.endproc

;; The opcode of BCC.
OPCODE_BCC = $90

;; $Cn0B: a firmware card with the generic Pascal 1.1 signature.
PASCAL_GENERIC = $01

;; $Cn0C: a serial card, type 3, of which this is number 1.
DEVICE_SERIAL = $31

;; The bytes of the output and input hooks together.
HOOK_BYTES = 4

;; The high byte of slot 0's page, which each slot's adds its number to.
SLOT_PAGES = $C0

    ; The name, and at $CnFF the byte $08, whose meaning the listing doesn't give.
    .byte 'A' | HIGH_BIT, 'P' | HIGH_BIT, 'P' | HIGH_BIT, 'L' | HIGH_BIT, 'E' | HIGH_BIT
    .byte $08
