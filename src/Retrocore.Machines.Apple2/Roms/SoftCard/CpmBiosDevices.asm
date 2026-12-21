; retrocore: style=strict
;; SoftCard CP/M 2.20 and 2.20B: the BIOS's console, printer, reader and punch ($AB08-$AD4A)
;;
;; A character's way out has three steps. The IOBYTE picks the device, whose routine is behind a vector in the I/O
;; Configuration Block (CpmLayout.asm), so that a program or CONFIGIO can put its own there. For the console the BIOS
;; first translates terminal codes: programs send the codes of one terminal, those of the software screen function
;; table, and the device gets those of another, the hardware table's. The drivers here are those the vectors lead to on
;; the disk: the keyboard and the 40-column screen, through the Monitor, and Apple's three kinds of interface card. A
;; terminal's driver in the block (CpmConfiguration.asm) runs first, and goes on to these.
;;
;; The cold boot fits the drivers to the cards it finds, by changing the jumps in <Bios::KeyboardInput>,
;; <Bios::ScreenOutput>, <Bios::PrinterOutput>, <Bios::PunchOutput> and <Bios::ReaderInput>.

; Bios: the devices.
.scope Bios continued

;; Returns A = $FF when the console has a character waiting and 0 when not, through its vector.
;; Out: A = $FF or 0
;; Also: const (DRICPM22)
.proc ConsoleStatus
    ld hl,[ConsoleStatusVector]
    jp [hl]
.endproc

;; The built-in keyboard's status.
;;
;; When slot 3 has a communications card the cold boot changes the last byte of the address and the RLA, to
;; `LD A,[$B000]` and `RRA`. That can't be right, as the card's status is at $E0BE and $B000 is memory; it doesn't show,
;; because the driver in the I/O Configuration Block, <Configuration::TerminalStatus>, answers for such a card first.
;; Out: A = $FF when a key is waiting, 0 when not
.proc KeyboardStatus
    .assert * = BIOS_KEYBOARD_STATUS, "The I/O Configuration Block has KeyboardStatus's address."

    ;; Reads the status; the cold boot changes the two bytes at <KeyboardStatus::Load> + 2.
    Load:
    ld a,[Keyboard]
    rla                             ; bit 7 into the carry...
    sbc a,a                         ; ...and into every bit of A
    ret
.endproc

;; Reads a character and redefines it by <KeyTable>.
;;
;; In 2.20 this is behind the vectors of both console inputs, so only the keyboard's keys, or slot 3's terminal's, are
;; redefined. In 2.20B it is the BIOS's CONIN and reads through <ConsoleInput>, so every console device's are. 2.20B's
;; own copy of the vectors, <DefaultVectors>, still names this routine for the console input, which would call itself
;; for ever; the disk's block names <KeyboardInput>, so the copy is not used.
;; Out: A = the character
;; Uses: BC, DE, HL
.proc RedefinedInput
    .assert * = BIOS_REDEFINED_INPUT, "The I/O Configuration Block has RedefinedInput's address."
    .if VERSION_220B
    call ConsoleInput
    .else
    call KeyboardInput
    .endif
    ld hl,KeyTable - 1
    ld b,KEY_PAIRS
    ld c,a

    ;; Compares the character with the next pair's first byte.
    NextPair:
    inc hl
    ld a,[hl]
    inc hl
    or a
    jp m,NoMatch                    ; the table's end
    cp c
    ld a,[hl]
    ret z
    djnz NextPair

    ;; Returns the character as it came.
    NoMatch:
    ld a,c
    ret
.endproc

;; Reads the console's next character: from the keyboard, or from the card the cold boot finds in slot 3.
;; Out: A = the character
.proc KeyboardInput
    .assert * = BIOS_KEYBOARD_INPUT, "The I/O Configuration Block has KeyboardInput's address."
    ld de,CONSOLE_SLOT

    ;; Goes to the driver; the cold boot changes the address for a terminal in slot 3.
    Driver:
    jp ReadKeyboard
.endproc

;; Waits for a key on the Apple's keyboard and takes it.
;; Out: A = the character, with bit 7 clear
;; Keeps: BC, DE, HL
.proc ReadKeyboard
    ld a,[Keyboard]
    rla
    jr nc,ReadKeyboard
    ld [KeyboardStrobe],a
    ccf                             ; bit 7 was set: puts back a clear one
    rra
    ret
.endproc

;; Has the 6502 call a subroutine, and waits until it returns.
;;
;; The write to the card's switch stops the Z80 and lets the 6502 run, from the store that last stopped it in
;; <Configuration::SwitchCode>. The 6502's registers are in <SavedA>, <SavedX> and <SavedY>, before and after. The cold
;; boot sets the switch's address.
;; In: HL = the subroutine's address, as the 6502 sees it
;; Keeps: AF, BC, DE, HL
.proc Call6502
    ld [SubroutineAddress],hl

    ;; The write to the card; the cold boot sets its address.
    Switch:
    ld [$0000],a
    ret
.endproc

;; Prints A on the console, for the cold boot.
;; In: A = the character
.proc PrintA
    ld c,a
    ; Falls into ConsoleOutput.
.endproc

;; Sends C to the console the IOBYTE picks: the translating <OutputCharacter> for TTY:, CRT: and UC1:, and the printer
;; for BAT:.
;; In: C = the character
;; Also: conout (DRICPM22)
.proc ConsoleOutput

    ;; The console's two bits of the IOBYTE.
    FIELD = %00000011

    ;; The field's value for BAT:, the reader for input and the printer for output.
    BATCH = 2

    ld a,[IoByte]
    and FIELD
    cp BATCH
    jr nz,OutputCharacter           ; carry set for TTY: and CRT:, clear for UC1:

    ;; Goes to the printer's driver, LPT:.
    ToPrinter:
    ld hl,[ListOutput1Vector]
    jp [hl]
.endproc

;; Reads the next character from the console the IOBYTE picks.
;; Out: A = the character
;; Entry: Input1 = from console input #1
;; Also: conin (DRICPM22)
.proc ConsoleInput
    ld a,[IoByte]
    and ConsoleOutput::FIELD
    cp ConsoleOutput::BATCH
    ld hl,[ConsoleInput2Vector]
    jr z,FromReader                 ; BAT:
    jr nc,Go                        ; UC1:

    ;; Reads TTY: and CRT:.
    Input1:
    ld hl,[ConsoleInput1Vector]
    jp [hl]

    ;; Reads the paper tape reader, PTR:.
    FromReader:
    ld hl,[ReaderInput1Vector]

    ;; Goes to the routine at HL.
    Go:
    jp [hl]
.endproc

;; Sends C to the printer the IOBYTE picks.
;; In: C = the character
;; Also: list (DRICPM22)
.proc ListOutput

    ;; The printer's two bits of the IOBYTE.
    FIELD = %11000000

    ;; The field's value for LPT:.
    PRINTER = 2 << 6

    ld a,[IoByte]
    and FIELD
    cp PRINTER
    jr c,OutputToTerminal           ; TTY: and CRT:
    jr z,ConsoleOutput::ToPrinter   ; LPT:
    ld hl,[ListOutput2Vector]       ; UL1:
    jp [hl]
.endproc

;; Sends C to the punch the IOBYTE picks.
;;
;; PTP: goes to punch output #2, and UP1: and UP2: to #1; the manual says the opposite (SOFTCARD80, page 2-20).
;; In: C = the character
;; Also: punch (DRICPM22)
.proc Punch

    ;; The punch's two bits of the IOBYTE.
    FIELD = %00110000

    ;; The field's value for PTP:.
    PAPER_TAPE = 1 << 4

    ld a,[IoByte]
    and FIELD
    cp PAPER_TAPE
    jr c,OutputToTerminal           ; TTY:
    ld hl,[PunchOutput1Vector]
    jr nz,ConsoleInput::Go          ; UP1: and UP2:
    ld hl,[PunchOutput2Vector]      ; PTP:
    jp [hl]
.endproc

;; Reads the next character from the reader the IOBYTE picks.
;;
;; The field's values are CP/M's own: 0 for TTY:, 1 for PTR:, 2 and 3 for UR1: and UR2:. The manual's list (SOFTCARD80,
;; page 2-19) gives 1 as CRT: and 2 as PTR:.
;; Out: A = the character
;; Also: reader (DRICPM22)
.proc Reader

    ;; The reader's two bits of the IOBYTE.
    FIELD = %00001100

    ;; The field's value for PTR:.
    PAPER_TAPE = 1 << 2

    ld a,[IoByte]
    and FIELD
    cp PAPER_TAPE
    jr c,ConsoleInput::Input1       ; TTY:
    jr z,ConsoleInput::FromReader   ; PTR:
    ld hl,[ReaderInput2Vector]      ; UR1: and UR2:
    jp [hl]
.endproc

;; Sends C to TTY:, for the printer and the punch.
;; In: C = the character
.proc OutputToTerminal
    scf
    ; Falls into OutputCharacter.
.endproc

;; Sends C to a console device, translating the terminal codes on the way.
;;
;; A program's code is a control character, or a lead-in and a character. <SoftwareScreenTable> says which function it
;; is, and <HardwareScreenTable> what to send for it. The coordinates that follow a cursor address are held until both
;; have come, then sent in the hardware's order with its offset. All else goes through, without its bit 7. A lead-in is
;; dropped when the character after it is no function's.
;;
;; The device's routine gets the function's number in B, 0 for an ordinary character, so the 40-column screen can act on
;; that and leave the hardware table's codes to real terminals.
;; In: C = the character, carry = set for console output #1 (TTY:, CRT:), clear for #2 (UC1:)
.proc OutputCharacter

    ;; What B holds with the second coordinate of a cursor address, after the nine functions; both are in <Cursor>.
    SECOND_COORDINATE = 10

    ;; The coordinates of a cursor address.
    COORDINATES = 2

    ;; The highest control character.
    LAST_CONTROL = $1F

    sbc a,a                         ; $FF for #1, 0 for #2
    ld hl,OutputDevice
    ld [hl],a
    res 7,c
    inc hl                          ; CoordinatesLeft
    ld a,[hl]
    or a
    jr z,NotCoordinate

    ; A coordinate. The offset's bit 7 is set when the column comes first.
    dec [hl]
    ld a,[SoftwareScreenTable + SCREEN_OFFSET]
    ld hl,Cursor + 1                ; the row
    jr z,SecondCoordinate
    or a
    jp p,KeepCoordinate             ; the row comes first
    dec hl                          ; the column

    ;; Stores the coordinate C, less the offset in A, at HL.
    KeepColumnFirst:
    and $7F

    ;; The same, when the offset's bit 7 is clear.
    KeepCoordinate:
    ld e,a
    ld a,c
    sub e
    ld [hl],a
    ret

    ;; The second coordinate: stores it, and sends both.
    SecondCoordinate:
    or a
    jp m,StoreSecond                ; the row comes second
    dec hl                          ; the column

    ;; Stores it at HL.
    StoreSecond:
    call KeepColumnFirst
    ld hl,[Cursor]                  ; H = the row, L = the column
    ld a,[HardwareScreenTable + SCREEN_OFFSET]
    or a
    jp p,SendCoordinates            ; the row goes first
    and $7F
    ld e,l                          ; swaps them
    ld l,h
    ld h,e

    ;; Sends H and then L, with the offset in A added.
    SendCoordinates:
    ld e,a
    add a,h
    ld c,a
    ld a,e
    add a,l
    push af
    ld b,SCREEN_ADDRESS
    call Send
    pop af
    ld b,SECOND_COORDINATE

    ;; Sends A, with B as it is.
    SendA:
    ld c,a
    jr Send

    ;; Not a coordinate: is it a code? B = 0, for an ordinary character.
    NotCoordinate:
    ld b,a
    ld hl,LeadInPending
    ld a,[hl]
    ld e,a                          ; $80 after a lead-in
    or a
    jr nz,FindFunction
    ld a,[SoftwareScreenTable + SCREEN_LEAD_IN]
    or a
    jr z,NotLeadIn
    cp c
    jr nz,NotLeadIn
    ld [hl],$80                     ; a lead-in: notes it
    ret

    ;; Without a lead-in only a control character can be a function.
    NotLeadIn:
    ld a,LAST_CONTROL
    cp c
    jr c,Send

    ;; Looks for the character, with bit 7 set after a lead-in, in the software table, from the last function down.
    FindFunction:
    ld hl,SoftwareScreenTable + SCREEN_FUNCTIONS + SCREEN_FUNCTION_COUNT
    ld b,SCREEN_FUNCTION_COUNT

    ;; Compares it with function B's.
    NextFunction:
    ld a,[hl]
    or a
    jr z,NotThisOne                 ; the function has no code
    xor e
    cp c
    jr z,FoundFunction

    ;; Goes on to the function before.
    NotThisOne:
    dec hl
    djnz NextFunction
    jr Send                         ; none: B = 0

    ;; Function B: sends the hardware's code for it, after its lead-in when it has one.
    FoundFunction:
    ld de,SCREEN_TABLE_SIZE
    add hl,de                       ; the same place in the hardware table
    ld a,[hl]
    or a
    ld c,a
    jp p,SendCode
    and $7F
    ld c,a
    push bc
    ld a,[HardwareScreenTable + SCREEN_LEAD_IN]
    ld b,SCREEN_ADDRESS             ; the 40-column screen does nothing for this one
    call SendA
    pop bc

    ;; Sends the code C; for a cursor address, two coordinates come next.
    SendCode:
    ld a,b
    cp SCREEN_ADDRESS
    jr nz,Send
    ld a,COORDINATES
    ld [CoordinatesLeft],a

    ;; Sends C, with B, to the device.
    Send:
    xor a
    ld [LeadInPending],a
    ld a,[OutputDevice]
    or a
    ld hl,[ConsoleOutput2Vector]
    jr z,Go
    ld hl,[ConsoleOutput1Vector]

    ;; Goes to the device's routine at HL.
    Go:
    jp [hl]
.endproc

;; Sends C to the 40-column screen, or to the card the cold boot finds in slot 3.
;; In: C = the character, B = the screen function it stands for, or 0
.proc ScreenOutput
    .assert * = BIOS_SCREEN_OUTPUT, "The I/O Configuration Block has ScreenOutput's address."
    ld de,CONSOLE_SLOT

    ;; Goes to the driver; the cold boot changes the address for a terminal in slot 3.
    Driver:
    jp WriteScreen
.endproc

;; Prints C on the 40-column screen, or does function B, and shows the cursor.
;;
;; The BIOS's cursor is a flashing character: the one under it is in <CharacterUnderCursor> and goes back before
;; anything is printed.
;; In: C = the character, B = the screen function, or 0
.proc WriteScreen
    ld hl,[CursorAddress]
    ld a,[CharacterUnderCursor]
    ld [hl],a
    call ScreenFunction
    ld hl,[TextBase]                ; the 6502's address, $0400-$07FF
    ld a,[CursorColumn]
    ld e,a
    ld d,APPLE_PAGE_ZERO            ; makes it the Z80's
    add hl,de
    ld [CursorAddress],hl
    ld a,[hl]
    ld [CharacterUnderCursor],a
    cp $E0                          ; a lowercase letter flashes as its uppercase
    jr c,Flash
    xor $20

    ;; Makes the character flash: screen codes $40-$7F.
    Flash:
    and $3F
    or $40
    ld [hl],a
    ret
.endproc

;; Prints C or does screen function B with the Monitor's routines.
;;
;; For a function it pushes <Call6502>'s address and jumps through <ScreenFunctions>; the function returns with the
;; Monitor routine's address in HL, and so goes to it.
;; In: C = the character, B = the function, 1 to 10, or 0
.proc ScreenFunction
    ld a,b
    or a
    jr z,PrintCharacter
    ld hl,Call6502
    push hl
    ld hl,ScreenFunctions - 1
    add a,l
    ld l,a
    ld l,[hl]                       ; H stays: the functions are in the table's page
    jp [hl]

    ;; An ordinary character. A return only moves the cursor to the line's start, as CP/M sends a line feed too.
    PrintCharacter:
    ld a,c
    cp CR
    jr nz,NotReturn
    xor a
    ld [CursorColumn],a
    ret

    ;; Prints it, a lowercase letter with <LowercaseMask> exclusive-ored in.
    NotReturn:
    or $80
    cp $E0
    jr c,Print
    ld hl,LowercaseMask
    xor [hl]

    ;; Has the Monitor print A.
    Print:
    ld [SavedA],a
    ld hl,ScreenOut
    jr SerialOutput::Call

    ;; Function 4: normal characters. The two bytes after are `LD BC`'s operand.
    Normal:
    ld a,NORMAL_MASK
    .byte LD_BC_WORD                ; skips the LD A

    ;; Function 5: inverse characters.
    Inverse:
    ld a,INVERSE_MASK
    ld [InverseMask],a

    ;; Function 7: nothing yet, as the coordinates are kept elsewhere. Drops <Call6502>'s address, to return at once.
    Nothing:
    pop hl
    ret

    ;; Function 9: moves the cursor right.
    Forward:
    ld hl,AdvanceCursor
    ret

    ;; Function 6: moves the cursor to the top left.
    HomeCursor:
    xor a
    ld l,a
    ld h,a
    ld [CursorColumn],hl            ; the column and the row

    ;; Has the Monitor work out the address of line A.
    SetLine:
    ld [SavedA],a
    ld hl,BaseAddress
    ret

    ;; Function 2: clears to the end of the page. It and the three after it make the low byte of a Monitor routine in
    ;; page $FC, each `LD BC` skipping the next one's.
    ClearToEnd:
    ld l,<ClearToEndOfWindow
    .byte LD_BC_WORD

    ;; Function 3: clears to the end of the line.
    ClearLine:
    ld l,<ClearToEndOfLine
    .byte LD_BC_WORD

    ;; Function 8: moves the cursor up.
    Up:
    ld l,<CursorUp
    .byte LD_BC_WORD

    ;; Function 1: clears the screen and moves the cursor to the top left.
    ClearScreen:
    ld l,<::Home
    ld h,>::Home
    ret

    ;; Function 10: the second coordinate has come, so moves the cursor to <Cursor>.
    ;;
    ;; A column off the screen becomes 0. A row off the screen should too, but only the cursor's row does: the line's
    ;; address is worked out from the row in A, which is still the bad one, so the next character goes off the screen.
    AddressCursor:
    ld hl,[Cursor]
    ld a,l
    cp COLUMNS
    jr c,ColumnGood
    ld l,0

    ;; Checks the row.
    ColumnGood:
    ld a,h
    cp ROWS
    jr c,RowGood
    ld h,0

    ;; Sets both.
    RowGood:
    ld [CursorColumn],hl
    jr SetLine

    ;; The screen's columns.
    COLUMNS = 40

    ;; The screen's rows.
    ROWS = 24
.endproc

;; The low bytes of the functions' addresses in <ScreenFunction>, for functions 1 to 10.
ScreenFunctions:
    .byte <ScreenFunction::ClearScreen
    .byte <ScreenFunction::ClearToEnd
    .byte <ScreenFunction::ClearLine
    .byte <ScreenFunction::Normal
    .byte <ScreenFunction::Inverse
    .byte <ScreenFunction::HomeCursor
    .byte <ScreenFunction::Nothing
    .byte <ScreenFunction::Up
    .byte <ScreenFunction::Forward
    .byte <ScreenFunction::AddressCursor
.assert >ScreenFunction::Normal = >ScreenFunctions, "The functions start in the table's page."
.assert >ScreenFunction::AddressCursor = >ScreenFunctions, "The functions end in the table's page."

; The drivers for Apple's interface cards. Each takes the slot in DE.

;; Sends C to the communications card in slot E, when it is ready.
;; In: C = the character, E = the slot
;; Keeps: BC, DE
.proc CommunicationsOutput

    ;; The status's bit that says a character can go.
    READY = 2

    call AciaAddress

    ;; Waits for the card.
    Wait:
    ld a,[hl]
    and READY
    jr z,Wait
    inc l                           ; the data register
    ld [hl],c
    ret
.endproc

;; Sets the 6502's registers for the serial card's firmware, with the character C in its A: enters at
;; <SelectSerialCard>.
;; In: C = the character, E = the slot
;; Out: HL = the card's ROM, $En00
;; Keeps: BC, DE
.proc PrepareSerialOutput
    ld a,c
    ld [SavedA],a
    ; Falls into SelectSerialCard.
.endproc

;; Turns on the expansion ROM of the serial card in slot E and sets the 6502's registers for its firmware: X = $Cn and
;; Y = the slot times 16.
;;
;; The firmware reads the slot times 16 from the screen hole at $06F8 too.
;; In: E = the slot
;; Out: HL = the card's ROM, $En00
;; Keeps: BC, DE
.proc SelectSerialCard

    ;; Slot 0's screen hole at $06F8, where the firmware keeps the slot times 16.
    SerialSlotTimes16 = $F6F8

    ;; What turns $En into the 6502's $Cn.
    IO_OFFSET = $20

    call CardSwitches               ; A = the slot times 16
    ld [SerialSlotTimes16],a
    ld [SavedY],a
    ld a,[ExpansionRomOff]
    call SlotRomAddress
    sub IO_OFFSET
    ld [SavedX],a
    ld a,[hl]                       ; an access to $Cn00 turns on the card's expansion ROM
    ret
.endproc

;; Sends C to the serial card in slot E, through its firmware.
;;
;; The entries at $C84D and $C9AA are those of the card's ROM for its Pascal, which take the character from a screen
;; hole; other cards that pass for a serial card keep them, as Videx's Videoterm does.
;; In: C = the character, DE = the slot
;; Entry: Call = has the 6502 call the routine at HL
.proc SerialOutput

    ;; The screen holes where the firmware takes and leaves a character, at this address plus the slot: $0678 to the
    ;; 6502.
    SerialCharacter = $F678

    ;; The firmware's entry that sends a character.
    SERIAL_WRITE = $C9AA

    call PrepareSerialOutput
    ld hl,SerialCharacter
    add hl,de
    ld [hl],c
    ld hl,SERIAL_WRITE

    ;; Has the 6502 call the routine at HL. <ScreenFunction> uses it too.
    Call:
    jp Call6502
.endproc

;; Waits for the next character from the communications card in slot E.
;; In: E = the slot
;; Out: A = the character
;; Keeps: BC, DE
.proc CommunicationsInput
    call AciaAddress

    ;; Waits for bit 0 of the status.
    Wait:
    ld a,[hl]
    rra
    jr nc,Wait
    inc l                           ; the data register
    ld a,[hl]
    ret
.endproc

;; Reads the next character from the serial card in slot E, through its firmware.
;; In: DE = the slot
;; Out: A = the character
.proc SerialInput

    ;; The firmware's entry that reads a character.
    SERIAL_READ = $C84D

    call SelectSerialCard
    ld hl,SERIAL_READ
    call Call6502
    ld hl,SerialOutput::SerialCharacter
    add hl,de
    ld a,[hl]
    ret
.endproc

;; The printer, list outputs #1 and #2: sends C to the card in slot 1, or nowhere.
;; In: C = the character
.proc PrinterOutput
    .assert * = BIOS_PRINTER_OUTPUT, "The I/O Configuration Block has PrinterOutput's address."
    ld de,PRINTER_SLOT

    ;; Goes to the driver; the cold boot changes the address when slot 1 has a card it knows.
    Driver:
    jp NoDevice
.endproc

;; Sends C to the parallel card in slot E.
;; In: C = the character, E = the slot
;; Keeps: BC, DE
.proc ParallelOutput

    ;; The byte of the card's $Cn00 page whose bit 7 is set while the printer is busy.
    BUSY = $C1

    call SlotRomAddress
    ld l,BUSY

    ;; Waits for the printer.
    Wait:
    ld a,[hl]
    rla
    jr c,Wait
    call CardSwitches
    ld [hl],c
    ; Falls into NoDevice.
.endproc

;; The driver for a device whose slot has no card: does nothing.
;; Keeps: AF, BC, DE, HL
.proc NoDevice
    ret
.endproc

;; The punch, punch outputs #1 and #2: sends C to the card in slot 2, or nowhere.
;; In: C = the character
.proc PunchOutput
    .assert * = BIOS_PUNCH_OUTPUT, "The I/O Configuration Block has PunchOutput's address."
    ld de,READER_SLOT

    ;; Goes to the driver; the cold boot changes the address when slot 2 has a card it knows.
    Driver:
    jp NoDevice
.endproc

;; The reader, reader inputs #1 and #2: reads the next character from the card in slot 2, or the end of a file.
;; Out: A = the character
.proc ReaderInput
    .assert * = BIOS_READER_INPUT, "The I/O Configuration Block has ReaderInput's address."
    ld de,READER_SLOT

    ;; Goes to the driver. The cold boot always changes it: to the card's, or to `LD A,END_OF_FILE` and `RET`.
    Driver:
    jp $0000
.endproc

.endscope
