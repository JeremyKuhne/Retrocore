; retrocore: style=strict
;; Setting the card up from its switches, and Pascal's reads
;;
;; Pascal 1.0 calls <PascalInitialize> and <SetUpCard::PascalReadOld> by address, so they stay at $C800 and $C84D: the
;; second sits in the middle of <SetUpCard>, which branches over it.

.assert * = $C800, "Pascal 1.0 calls the start of the shared pages to initialize."

;; Sets the card up for Pascal, at $C800.
;; In: X = $Cn, Y = $n0
;; Also: PASCALINIT (SSCM81)
.proc PascalInitialize
    jsr EnterFromPascal

    ; The echo, line feeds and Control-S are all off.
    lda #MODE_PASCAL | MODE_COMMUNICATIONS | MODE_KEYBOARD
    ; Falls into SetUpCard.
.endproc

;; Sets the card's variables and its 6551 from the switches.
;;
;; The mode the switches choose decides which of the caller's modes stay on. The overflow flag tells the
;; steps the modes share which it is: clear for communications.
;; In: A = the modes the caller wants (MODE_*), X = $Cn, Y = $n0
;; Entry:
;;   Printers = goes on, in the modes for printers
;;   StoreModes = stores the modes on the stack, with A as the command character
;; Also: INIT1 (SSCM81)
.proc SetUpCard
    ;; The second switch block, until the 6551's format is set.
    SwitchBits = KeptBits

    pha

    ; No command, delay, error or width, and column 0.
    lda #0
    sta CommandState,x
    sta Options,x
    sta SentCount,x
    sta ErrorStatus,x
    sta PrinterWidth,x
    sta PrinterColumn,x

    ; SW2-5 off: no line feed after a carriage return.
    lda Switches2,y
    sta SwitchBits
    lsr a
    lsr a
    bcc ChooseMode
    pla
    and #.lobyte(~MODE_ADD_FEEDS)
    pha

    ;; Also: INIT1A (SSCM81)
    ChooseMode:
    ; SW1-6 off is an emulation; if it is on, SW1-5 off is the printer mode and on is communications.
    clv
    lda Switches1,y
    lsr a
    bcs Emulation
    lsr a
    bcs NotCommunications

    ; Communications: commands start with Control-A.
    lda #'A' - '@'
    bne StoreModes                  ; Always.

    ;; Also: INIT2 (SSCM81)
    Emulation:
    ; SW1-5 off is P8A, which has a query character; on is P8, which ends long lines.
    lsr a
    lda #END_OF_TEXT
    bcs StoreState
    lda #FLAG_FORCE_RETURN

    ;; Also: INIT2A (SSCM81)
    StoreState:
    sta CommandState,x

    ;; Also: INIT2B (SSCM81)
    NotCommunications:
    ; The Monitor's RTS, $60, sets the overflow flag with its bit 6.
    bit SaveRegisters::Return

    ; SW2-2 on: a delay after each carriage return. The switch's bit is that of a quarter of a second.
    lda SwitchBits
    and #SWITCH_2_2
    eor #SWITCH_2_2
    sta Options,x
    bvs Printers                    ; Always, over Pascal's entry.

    .assert * = $C84D, "Pascal 1.0 calls $C84D to read."

    ;; Reads a character for Pascal 1.0, which takes it from the <ErrorStatus> screen hole.
    ;; Also: PREAD0 (SSCM81)
    PascalReadOld:
    jsr PascalRead
    ldx ExpansionRomSlot
    sta ErrorStatus,x
    rts

    ;; Also: INIT3 (SSCM81)
    Printers:
    ; SW2-3 and SW2-4 choose the line width.
    lda SwitchBits
    lsr a
    lsr a
    and #SWITCHES_2_3_4 >> 2
    tay
    beq StoreWidth

    ; Any but 40 columns turns the screen off.
    pla
    and #.lobyte(~MODE_ECHO)
    pha

    ;; Also: INIT4 (SSCM81)
    StoreWidth:
    lda PrinterWidths,y
    sta PrinterWidth,x
    ldy SlotOffset

    ; These start with no communications mode, tabs, Control-S or discarded line feeds. Commands start with Control-I.
    pla
    and #MODE_ECHO | MODE_PASCAL | MODE_KEYBOARD | MODE_ADD_FEEDS
    pha
    lda #'I' - '@'

    ;; Also: INIT5 (SSCM81)
    StoreModes:
    sta CommandCharacter,x
    pla
    sta Modes,x

    ;; Also: INITACIA (SSCM81)
    SetChip:
    ; SW2-1 off is two stop bits. In communications mode, SW2-2 off is seven data bits.
    lda SwitchBits
    pha
    and #SWITCH_STOP_BITS | SWITCH_2_2
    bvc StoreFormat
    and #SWITCH_STOP_BITS

    ;; Also: INITACIA1 (SSCM81)
    StoreFormat:
    jsr Commands::SetFormat::Store
    jsr Commands::SetBaud::FromSwitches

    ; In communications mode, SW2-3 and SW2-4 are the parity: they become the command register's bits 6 and 5.
    pla
    and #SWITCHES_2_3_4
    bvc StoreParity
    lda #0

    ;; Also: INITACIA2 (SSCM81)
    StoreParity:
    asl a
    asl a
    asl a
    ora #COMMAND_READY
    sta SerialCommand,y

    ; Whatever the chip had received is lost.
    lda SerialData,y
    rts
.endproc

;; Reads a character for Pascal, from the serial line or, if it is enabled, the keyboard.
;; In: X = $Cn, Y = $n0
;; Out: A = the character, with bit 7 clear, X = the errors, Y = $Cn
;; Entry:
;;   Exit = returns to Pascal with the errors in X
;; Also: PASCALREAD (SSCM81)
.proc PascalRead
    jsr EnterFromPascal

    ;; Also: PASCALREAD1 (SSCM81)
    Get:
    jsr GetCharacter
    and #.lobyte(~HIGH_BIT)

    ;; Also: PASEXIT (SSCM81)
    Exit:
    ldy ExpansionRomSlot
    ldx ErrorStatus,y
    rts
.endproc

;; Waits for a character from the serial line or, if it is enabled, the keyboard.
;; In: X = $Cn
;; Out: A = the character, with bit 7 set
;; Keeps: X
;; Also: GETCHAR (SSCM81)
.proc GetCharacter
    jsr ReceiveCharacter
    bcs Done
    jsr CheckKeyboard
    bcc GetCharacter

    ;; Also: GETCHAR1 (SSCM81)
    Done:
    rts
.endproc
