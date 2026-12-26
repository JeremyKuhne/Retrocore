; retrocore: style=strict
;; The IIc's serial ports' ROM pages, $C100-$C2FF: `BASIC`'s and Pascal's entries of both ports, the characters sent
;; with the printer's line kept in step with `BASIC`'s tabs, the input with terminal mode, and the ports' settings at
;; the first call. From the second ROM on the work with the chips and the buffers is in the second ROM bank.

;; $Cn0C of the serial ports: a serial or parallel card.
PASCAL_SERIAL_CARD = $31

;; Port 1's page: the entries at the addresses that programs know.
;;
;; `PR#1` and `IN#1` call the page's first byte, and the hook then goes to <Port1::InputEntry> or <Port1::OutputEntry>.
;; Their sec and clc, with the two bytes after them, tell programs of Pascal's entries.
.scope Port1

;; `PR#1`'s and `IN#1`'s entry: V, set by bit on an rts, says that it is the first call.
;;
;; At $C100.
;; In: A = the character to print, or the one under the cursor
;; Also: SERSLOT (IICREF84)
.proc FirstEntry
    .assert * = $C100, "Port1::FirstEntry must stay at $C100."
    .if ROM_VERSION = $FF
    bit SaveRegisters::Return
    .else
    bit Serial::SendDone
    .endif
    bvs Enter
.endproc

;; `BASIC`'s input entry. The port has no input for `BASIC` unless its settings make it a communications port.
;;
;; At $C105.
;; In: A = the character under the cursor
.proc InputEntry
    .assert * = $C105, "Port1::InputEntry must stay at $C105."
    sec
    ; Falls into OutputEntry past its clc, which this bcc takes as its operand.
    .byte OPCODE_BCC
.endproc

;; `BASIC`'s output entry.
;;
;; At $C107.
;; In: A = the character to print
;; Keeps: A, X, Y
.proc OutputEntry
    .assert * = $C107, "Port1::OutputEntry must stay at $C107."
    clc
    clv
    bvc Enter
.endproc

;; Pascal's table: the signature, the kind of device, and the entries for init, read, write and status.
;;
;; At $C10B.
PascalTable:
.assert * = $C10B, "Port1::PascalTable must stay at $C10B."
    .byte PASCAL_SIGNATURE, PASCAL_SERIAL_CARD
    .byte <PascalInitialize, <PascalRead, <PascalWrite, <PascalStatus

;; Goes on for `BASIC` with X = port 1.
;; Also: ENTR1 (IICREF84)
.proc Enter
    phx
    ldx #Serial::PORT1
    jmp Serial::Call
.endproc

.endscope

; Serial: the output.
.scope Serial continued

;; `BASIC`'s output, and the end of an input call for a port that has no input.
;;
;; It first moves the printer to the column where `BASIC`'s <CursorColumn> has gone by a tab: it sends blanks until it
;; is there, and a Return when the line is full. After the character it sets <CursorColumn> so that `BASIC`'s
;; commas and tabs work: near the line's end it is near the window's right edge, and otherwise 0; with the echo on it
;; leaves it alone. With <Serial::LineWidth> 0 it does none of this.
;; In: A = the port's <Serial::Flags>, X = the port, carry = set for input, and on the stack the character, Y and X
;; Out: Y = as it was pushed, and A and X too, but for the later ROMs' input, which ends in `TypeNames`
;; Also: SERPORT (IICREF84)
.proc PrintForBasic
    bcc Print

    .if ROM_VERSION = $FF
    ; Input: gives up the hooks, so BASIC goes back to the keyboard and the screen.
    jsr ResetHooks
    bra Done
    .else
    ; Input: types the names, and gives up the hooks.
    jmp TypeNames
    .endif

    ;; Puts the echo flag in the carry and the character, which the first ply takes from the stack, in Y.
    ;; Also: SERISOUT (IICREF84)
    Print:
    asl a
    ply
    phy
    lda LineWidth,x
    beq SendCharacter
    lda CursorColumn
    bcs CheckWindow

    ; No echo. A column past the printer's line is taken as the printer's own.
    cmp LineWidth,x
    bcc CompareColumns
    lda LineColumn,x

    ;; A column behind the printer's: 0-16 is a comma's or a tab's from a cursor that was kept near 0, so the printer's
    ;; last multiple of 16 is added, with the low bits that both columns have.
    ;; Also: CHOK (IICREF84)
    CompareColumns:
    cmp LineColumn,x
    bcs SetColumn
    cmp #COMMA_COLUMN + 1
    bcs MoveToColumn
    ora #COMMA_MASK
    and LineColumn,x
    adc CursorColumn

    ;; Also: FIXCH (IICREF84)
    SetColumn:
    sta CursorColumn
    bra MoveToColumn

    ;; With the echo, a column past the window goes back to its left edge.
    ;; Also: SERVID (IICREF84)
    CheckWindow:
    cmp WindowWidth
    bcc MoveToColumn
    stz CursorColumn

    ;; Sends a blank or a Return until the printer is at <CursorColumn> or past it. The character's bit 7 goes into
    ;; each.
    ;; Also: PRNT (IICREF84)
    MoveToColumn:
    ply
    phy
    lda LineColumn,x
    cmp LineWidth,x
    bcs EndLine
    cmp CursorColumn
    bcs SendCharacter
    lda #Ascii::SP << 1
    bra SendWithBit7

    ;; The printer's line is full.
    ;; Also: TOOFAR (IICREF84)
    EndLine:
    lda #Ascii::CR << 1

    ;; Shifts the bit 7 of the character in Y into the one in A, and sends that.
    ;; Also: TAB (IICREF84)
    SendWithBit7:
    cpy #NORMAL_BIT
    ror a
    jsr SendDirect
    bra MoveToColumn

    ;; Sends the character, then sets <CursorColumn>.
    ;; Also: PRNOW (IICREF84)
    SendCharacter:
    tya
    jsr Send
    lda LineWidth,x
    beq Done
    bit Flags,x
    bmi Done

    ; The columns left, as a negative number: with 1-8, the cursor is as far from the window's right edge. The carry
    ; is the bit 7 of the character sent, and clear after a command's: the number is then one less.
    lda LineColumn,x
    sbc LineWidth,x
    cmp #<-NEAR_COLUMNS
    bcc StartOfWindow
    clc
    adc WindowWidth

    ; Skips the next instruction.
    .byte OPCODE_LDY_ABSOLUTE

    ;; Also: SETCH (IICREF84)
    StartOfWindow:
    lda #0
    sta CursorColumn

    ;; Also: DONE (IICREF84)
    Done:
    pla
    ply
    plx
    ; Falls into SendDone.
.endproc

;; The return of <Serial::PrintForBasic>, and of <Serial::Send> after a character that belonged to a command.
;; Also: SOCMD (IICREF84)
.proc SendDone
    rts
.endproc

;; `BASIC`'s comma columns are 16 apart.
COMMA_COLUMN = 16

;; The bits of a column's multiple of <Serial::COMMA_COLUMN>.
COMMA_MASK = $F0

;; How near the printer's line's end `BASIC` is told of it.
NEAR_COLUMNS = 8

;; Sends a character, unless it belongs to a command (<Serial::TakeCommand>).
;; In: A = the character, X = the port
;; Keeps: A, X
;; Also: SEROUT (IICREF84)
.proc Send
    jsr TakeCommand
    bcc SendDone
    ; Falls into SendAndEcho.
.endproc

;; Sends a character, and shows it on the screen when the port's echo is on. An XON does not show.
;; In: A = the character, X = the port
;; Keeps: A, X
;; Also: SEROUT2 (IICREF84)
.proc SendAndEcho
    bit Flags,x
    bpl SendDirect
    cmp #KEY_XON
    beq SendDirect
    jsr ScreenOut
    ; Falls into SendDirect.
.endproc

.if ROM_VERSION = $FF

;; Waits until the serial chip can take a character and the other end is ready, and sends it. After a Return it sends
;; the line feed, when the port has <Serial::FLAG_LINE_FEED>, and starts the line's count again.
;;
;; Reading the chip's status ends its interrupt, so with one waiting it does the interrupt handler's work first, with
;; interrupts off (`Serial::ServicePort`).
;; In: A = the character, X = the port
;; Keeps: A, X
;; Also: SEROUT3 (IICREF84)
.proc SendDirect
    ldy ChipIndex,x
    pha

    ; Counts all but the control characters: the rts there is $60, the bits of which every other character has one.
    bit SaveRegisters::Return
    beq Wait
    inc LineColumn,x

    ;; Also: SORDY (IICREF84)
    Wait:
    php
    sei
    lda ChipStatus,y
    bpl CheckStatus

    ; The chip interrupts. ServicePort leaves writes going to main memory, so auxiliary memory is put back.
    pha
    phy
    bit AuxWriteState
    php
    jsr ServicePort
    plp
    bpl MainMemory
    sta AuxWriteOn

    ;; Also: SOMAIN (IICREF84)
    MainMemory:
    ply
    pla

    ;; Also: SORDY2 (IICREF84)
    CheckStatus:
    plp
    and #STATUS_CAN_SEND | STATUS_NOT_READY
    cmp #STATUS_CAN_SEND
    bne Wait
    pla
    pha
    sta ChipData,y

    ; A Return, with or without bit 7, which the shift leaves in the carry for the line feed.
    bit Flags,x
    eor #Ascii::CR
    asl a
    bne Done
    bvc StartLine
    lda #Ascii::LF << 1
    ror a
    jsr SendDirect

    ;; Also: CLRCOL (IICREF84)
    StartLine:
    stz CursorColumn
    stz LineColumn,x

    ;; Also: SODONE (IICREF84)
    Done:
    pla
    rts
.endproc
.else

;; Waits until the serial chip can take a character and the other end is ready, and sends it (`Serial::SendToChip`).
;; In: A = the character, X = the port
;; Keeps: A, X
;; Also: SEROUT3 (IICREF84)
.proc SendDirect
    jmp SendToChip
.endproc
.endif

.endscope

; Port 1's Pascal entries, which port 2's go on to.
.scope Port1 continued

.if ROM_VERSION = $FF

;; Pascal's entry that starts the port, with its settings but without its flags: no echo, no line feeds, and no
;; terminal mode.
;;
;; <Pascal10::Initialize> comes here too.
;; In: X = the port
;; Out: X = 0
;; Keeps: A
;; Also: P1INIT (IICREF84), PLINIT (IICREF84)
.proc PascalInitialize
    pha
    jsr Serial::LoadSettings
    stz Serial::Flags,x
    pla
    bra PascalRead::NoError
.endproc

;; Pascal's entry that waits for a character.
;; In: X = the port
;; Out: A = the character, X = 0
;; Entry:
;;   NoError = returns X = 0
;; Also: P1READ (IICREF84), PLREAD (IICREF84)
.proc PascalRead
    jsr Serial::Receive
    bcc PascalRead

    ;; Returns X = 0, for no error.
    ;; Keeps: A, Y
    ;; Also: P1READ2 (IICREF84), PLREAD2 (IICREF84)
    NoError:
    ldx #0
    rts
.endproc

;; Pascal's entry that sends a character.
;; In: A = the character, X = the port
;; Out: X = 0
;; Keeps: A
;; Also: P1WRITE (IICREF84), PLWRITE (IICREF84)
.proc PascalWrite
    jsr Serial::Send
    bra PascalRead::NoError
.endproc

;; Pascal's entry that says whether the port can send, or has a character: <Port2::PascalStatus> does it for both.
;; Also: P1STATUS (IICREF84), PLSTATUS (IICREF84)
.proc PascalStatus
    bra Port2::PascalStatus

    ; Unused.
    .byte $00, $00, $00
.endproc
.else

;; Pascal's entry that starts the port, with its settings but without its flags: no echo, no line feeds, and no
;; terminal mode.
;;
;; <Pascal10::Initialize> comes here too.
;; In: X = the port
;; Out: X = 0
;; Keeps: A, Y
;; Also: P1INIT (IICREF84), PLINIT (IICREF84)
.proc PascalInitialize
    phy
    pha
    jsr Serial::LoadSettings
    stz Serial::Flags,x
    bra PascalRead::NoError
.endproc

;; Pascal's entry that waits for a character. The IIc Plus's keeps Y, the ones before only when a character is there at
;; once.
;; In: X = the port
;; Out: A = the character, X = 0
;; Entry:
;;   NoError = pulls A and Y, and returns X = 0
;; Also: P1READ (IICREF84), PLREAD (IICREF84)
.proc PascalRead
    phy

    ;; Looks for a character until there is one.
    Wait:
    jsr Serial::Receive
    .if ROM_VERSION = 5
    bcc Wait
    .else
    ; The branch goes one byte too far back, so each time around pushes Y once more. Only when the first look finds a
    ; character does the ply get the caller's Y, and the rts the caller's address.
    bcc PascalRead
    .endif

    ; Skips the pla: the carry is set, and the bcc takes it as its operand.
    .byte OPCODE_BCC

    ;; Pulls A and Y, and returns X = 0, for no error.
    ;; Keeps: carry
    NoError:
    pla
    ply
    ldx #0
    rts
.endproc

;; Pascal's entry that sends a character.
;; In: A = the character, X = the port
;; Out: X = 0
;; Keeps: A, Y
;; Also: P1WRITE (IICREF84), PLWRITE (IICREF84)
.proc PascalWrite
    phy
    pha
    jsr Serial::Send
    bra PascalRead::NoError
.endproc

;; Pascal's entry that says whether the port can send, or has a character, for both ports.
;;
;; It is only ready to send while the other end is ready too. A character that waits is not reported while the other end
;; is not ready either.
;; In: A = 0 to send, 1 to receive, X = the port
;; Out: carry = set for yes, X = 0, or <PASCAL_BAD_STATUS> for another A
;; Keeps: A, Y
;; Also: P1STATUS (IICREF84), PLSTATUS (IICREF84)
.proc PascalStatus
    phy
    pha
    lsr a
    bne BadRequest
    php
    jsr Serial::ReadStatus
    plp
    bcc Send
    and #Serial::STATUS_RECEIVED | Serial::STATUS_NOT_READY

    ; The bit for a character goes where the other's is.
    asl a
    bra Test

    ;; Whether the port can send.
    Send:
    and #Serial::STATUS_CAN_SEND | Serial::STATUS_NOT_READY

    ;; Equal, the carry is set.
    Test:
    cmp #Serial::STATUS_CAN_SEND
    beq PascalRead::NoError
    clc
    bra PascalRead::NoError

    ;; Any other request.
    BadRequest:
    ldx #PASCAL_BAD_STATUS
    pla
    ply
    clc
    rts
.endproc
.if ROM_VERSION >= 3 && ROM_VERSION <= 5

;; What the memory card's page shows when the card has no program to start (<MemoryCard::Start>).
MemoryCardMessage:
    .byte "UNABLE TO START FROM MEMORY CARD", 0
.endif

    ; Unused.
    .res $C200 - *
.endif

.endscope

;; Port 2's page: the entries at the addresses that programs know, as in <Port1>.
.scope Port2

;; `PR#2`'s and `IN#2`'s entry: V set says that it is the first call.
;;
;; At $C200.
;; In: A = the character to print, or the one under the cursor
;; Also: COMSLOT (IICREF84)
.proc FirstEntry
    .assert * = $C200, "Port2::FirstEntry must stay at $C200."
    .if ROM_VERSION = $FF
    bit SaveRegisters::Return
    .else
    bit Serial::SendDone
    .endif
    bvs Enter
.endproc

;; `BASIC`'s input entry.
;;
;; At $C205.
;; It keeps Y, and X too, but for the later ROMs' with a port that is not set for communications.
;; In: A = the character under the cursor
;; Out: A = the character read
;; Also: SIN (IICREF84)
.proc InputEntry
    .assert * = $C205, "Port2::InputEntry must stay at $C205."
    sec
    ; Falls into OutputEntry past its clc, which this bcc takes as its operand.
    .byte OPCODE_BCC
.endproc

;; `BASIC`'s output entry.
;;
;; At $C207.
;; In: A = the character to print
;; Keeps: A, X, Y
;; Also: SOUT (IICREF84)
.proc OutputEntry
    .assert * = $C207, "Port2::OutputEntry must stay at $C207."
    clc
    clv
    bvc Enter
.endproc

;; Pascal's table: the signature, the kind of device, and the entries for init, read, write and status.
;;
;; At $C20B.
PascalTable:
.assert * = $C20B, "Port2::PascalTable must stay at $C20B."
    .byte PASCAL_SIGNATURE, PASCAL_SERIAL_CARD
    .byte <PascalInitialize, <PascalRead, <PascalWrite, <PascalStatus

;; Pascal's entry that starts the port: <Port1::PascalInitialize>.
;; Also: P2INIT (IICREF84)
.proc PascalInitialize
    bra Port1::PascalInitialize
.endproc

;; Pascal's entry that waits for a character: <Port1::PascalRead>.
;; Also: P2READ (IICREF84)
.proc PascalRead
    bra Port1::PascalRead
.endproc

;; Pascal's entry that sends a character: <Port1::PascalWrite>.
;; Also: P2WRITE (IICREF84)
.proc PascalWrite
    bra Port1::PascalWrite
.endproc

.if ROM_VERSION = $FF

;; Pascal's entry that says whether a port can send, or has a character.
;;
;; It also looks at whether the other end is ready, but that never changes the answer.
;; In: A = 0 to send, 1 to receive, Y = the port times 16
;; Out: carry = set for yes, X = 0, or <PASCAL_BAD_STATUS> for another A
;; Keeps: Y
;; Also: P2STATUS (IICREF84)
.proc PascalStatus
    ldx #PASCAL_BAD_STATUS
    lsr a
    bne No
    tax
    lda #Serial::STATUS_RECEIVED
    bcs Test
    asl a                           ; Serial::STATUS_CAN_SEND

    ;; Also: PSTAT2 (IICREF84)
    Test:
    ora #Serial::STATUS_NOT_READY
    and Serial::ChipStatus + Serial::CHIP_BASE - $10,y
    beq No
    eor #Serial::STATUS_NOT_READY
    sec
    bne Yes

    ;; Also: NOTRDY (IICREF84)
    No:
    clc

    ;; Also: ISRDY (IICREF84)
    Yes:
    rts
.endproc
.else

;; Pascal's entry that says whether a port can send, or has a character: <Port1::PascalStatus>.
;; Also: P2STATUS (IICREF84)
.proc PascalStatus
    bra Port1::PascalStatus
.endproc
.endif

;; Goes on for `BASIC` with X = port 2.
;; Also: ENTR (IICREF84)
.proc Enter
    phx
    ldx #Serial::PORT2
    ; Falls into Serial::Call.
.endproc

.endscope

; Serial: the calls from BASIC, and the input.
.scope Serial continued

;; A call from `BASIC`: at the first one it loads the port's settings and points the hook at the input or the output
;; entry, then prints or reads.
;;
;; `IN#` after `PR#` for the same port finds both hooks in the port's page, and leaves the settings as they are.
;; In: X = the port, overflow = set for the first call, carry = set for input, and X pushed
;; Also: SETUP (IICREF84)
.proc Call
    phy
    pha
    stx ExpansionRomSlot
    bvc Choose

    ; The settings, unless one hook is new and the other already in the port's page.
    lda OutputHook
    eor InputHook
    beq Load
    lda OutputHookHigh
    cmp InputHookHigh
    beq SetHook

    ;; Also: SUDODEF (IICREF84)
    Load:
    jsr LoadSettings

    ;; The input hook is $Cn00 when `IN#` made this call.
    ;; Also: SUNODEF (IICREF84)
    SetHook:
    txa
    eor InputHookHigh
    ora InputHook
    bne Output
    lda #<Port2::InputEntry
    sta InputHook
    sec
    bra Choose

    ;; Also: SUOUT (IICREF84)
    Output:
    lda #<Port2::OutputEntry
    sta OutputHook
    clc

    ;; Input is for a communications port only.
    ;; Also: SUDONE (IICREF84)
    Choose:
    lda Flags,x
    bit #FLAG_COMMUNICATIONS
    bne Communications

    ;; Also: COMOUT (IICREF84)
    Print:
    jmp PrintForBasic

    ;; Also: COMMPORT (IICREF84)
    Communications:
    bcc Print
    pla
    bra Read
.endproc

;; A key that is no command: in terminal mode it goes to the port, and otherwise it is `BASIC`'s.
;; In: A = the key, X = the port
;; Also: NOESC (IICREF84)
.proc TakeKey
    bit Mode,x
    bvc CheckKeyboard::Return
    jsr SendAndEcho
    bra Read
.endproc

;; Blinks the cursor, and looks for a key while the port has no character. A key can belong to a command
;; (<Serial::TakeCommand>).
;; In: X = the port, and on the stack the character under the cursor, Y and X
;; Entry:
;;   Return = returns A to `BASIC`, with Y and X from the stack
;; Also: TESTKBD (IICREF84)
.proc CheckKeyboard
    pla
    jsr UpdateCursor
    bpl Read::CheckPort
    jsr TakeCommand
    bcs TakeKey

    ; The commands Q and R end the input.
    and #CAPITAL_BITS
    cmp #'Q' & ASCII_BITS
    beq Cancel
    cmp #'R' & ASCII_BITS
    bne Read

    ;; A Control-X, for which `BASIC` cancels its line.
    ;; Also: EXITX (IICREF84)
    Cancel:
    lda #KEY_CONTROL_X

    ;; Returns A to `BASIC`, with Y and X from the stack.
    ;; Also: EXIT1 (IICREF84)
    Return:
    ply
    plx
    rts
.endproc

;; A Control-R from the port: ends terminal mode.
;; In: X = the port
;; Also: GOREMOTE (IICREF84)
.proc EndTerminalMode
    clc
    ; Falls into StartTerminalMode.
.endproc

;; A Control-T from the port: starts terminal mode, or with the carry clear ends it.
;; In: X = the port, carry = set to start it
;; Also: GOTERM (IICREF84)
.proc StartTerminalMode
    jsr SetTerminalMode
    ; Falls into Read.
.endproc

;; Reads a character for `BASIC` from the port, or from the keyboard when a key comes first. In terminal mode it stays
;; here: what comes from the port goes to the screen, and keys go to the port, until a command ends it.
;;
;; Characters from the port get bit 7, and XONs, $FF and line feeds are left out. Control-R and Control-T from the port
;; end and start terminal mode. With no <Serial::CommandCharacter> they all come as they are, but the later ROMs' second
;; bank leaves out the line feeds first, unless a command turned that off, and with XON and XOFF turned on those too.
;; In: X = the port, and on the stack Y and X
;; Out: A = the character or key, X, Y = as they were pushed
;; Entry:
;;   CheckPort = goes on with A = the character under the cursor
;; Also: TERM1 (IICREF84)
.proc Read
    jsr ShowCursor

    ;; Looks for a character, with the one under the cursor in A.
    ;; Also: SERIN (IICREF84)
    CheckPort:
    pha
    .if ROM_VERSION = $FF
    jsr Receive
    bcc CheckKeyboard
    .else

    ;; Looks for a character again.
    CheckAgain:
    jsr Receive
    bcs GotCharacter
    lda Flags,x
    and #FLAG_NO_KEYBOARD
    beq CheckKeyboard
    bra CheckAgain
    .endif

    ;; Takes the cursor off the screen.
    GotCharacter:
    tay
    pla
    phy
    jsr StoreAtCursor
    pla
    ldy CommandCharacter,x
    beq Take
    ora #NORMAL_BIT
    .if ROM_VERSION = $FF
    cmp #KEY_LINE_FEED
    beq Read
    .endif
    cmp #KEY_XON
    beq Read
    cmp #$FF
    beq Read
    cmp #KEY_REMOTE
    beq EndTerminalMode
    cmp #KEY_TERMINAL
    beq StartTerminalMode

    ;; Also: SINOMOD (IICREF84)
    Take:
    bit Mode,x
    bvc CheckKeyboard::Return
    jsr CharacterOut
    bra Read
.endproc

;; Control-R, with which the other end ends terminal mode.
KEY_REMOTE = Ascii::DC2 | $80

;; Control-T, with which the other end starts terminal mode.
KEY_TERMINAL = Ascii::DC4 | $80

;; Loads a port's settings from auxiliary memory, where <PortDefaults> goes at power-up and a program can change them:
;; the serial chip's control and command registers, the port's flags, and its line's width.
;;
;; It first copies the interrupt vector to the language card (<CopyInterruptVector>). It sets the command character:
;; Control-I, or Control-A for a communications port, whose value is the flag's.
;; In: X = the port
;; Keeps: X
;; Also: DEFAULT (IICREF84)
.proc LoadSettings
    jsr CopyInterruptVector
    ldy LastSetting - PORT1,x

    ;; Pushes the port's four settings, from the last: 7 to 4, or 3 to 0.
    ;; Also: DEFLOOP (IICREF84)
    Next:
    jsr ReadAuxiliaryHole
    pha
    dey
    bmi Store
    cpy #SETTINGS_PER_PORT - 1
    bne Next

    ;; Also: DEFFF (IICREF84)
    Store:
    jsr CopyInterruptVector
    pla
    ldy ChipIndex,x
    sta ChipControl,y
    pla
    sta ChipCommand,y
    pla
    sta Flags,x
    and #FLAG_COMMUNICATIONS
    bne SetCommandCharacter
    lda #Ascii::HT

    ;; Also: DEFCOM (IICREF84)
    SetCommandCharacter:
    sta CommandCharacter,x
    pla
    sta LineWidth,x
    stz Mode,x
    rts
.endproc

;; Each port's settings in <PortDefaults> and in auxiliary memory: control, command, flags and width.
SETTINGS_PER_PORT = 4

;; The index of each port's last setting.
;; Also: DEFIDX (IICREF84)
LastSetting:
    .byte SETTINGS_PER_PORT - 1, 2 * SETTINGS_PER_PORT - 1

    .if ROM_VERSION = $FF

    ; Unused.
    .byte $00, $00
.else

;; Y for each port's chip, indexed by the port: $A0 for port 1's and $B0 for port 2's.
;; Also: DEVNO (IICREF84)
ChipIndex = * - PORT1
    .byte CHIP_BASE, CHIP_BASE + $10
.endif

.endscope
.if ROM_VERSION = 5

;; The Monitor's <Monitor:Delay> on the IIc Plus: has the second ROM bank count, at the speed of the other models.
;;
;; At $C2EE. The Monitor's code at `$FCAC` swaps the banks, and the second bank's goes on from there and comes back.
;; In: A = the delay
;; Out: A = 0
;; Keeps: X, Y
.proc DelayAtNormalSpeed
    .assert * = $C2EE, "DelayAtNormalSpeed must stay at $C2EE."
    phx
    jsr SwitchRomInOnly
    jsr DelayInSecondBank
    inc Keyboard,x
    plx
    lda #0
    rts
.endproc
.endif
.if ROM_VERSION != $FF

    ; Unused.
    .res $C300 - *
.endif
