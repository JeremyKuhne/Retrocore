; retrocore: style=strict ignore=unlinked-name:PAL -- the television standard in prose
; COMMODORE 64 KERNAL: THE CHANNELS, FILES, LOAD, SAVE AND THE CLOCK ($F0BD-$F72B)
;
; The messages; CHRIN, GETIN and CHROUT, which pass each character to the device in use; CHKIN, CHKOUT, CLRCHN and
; CLALL, which pick the devices; OPEN and CLOSE with the table of open files; LOAD and SAVE; the jiffy clock; and the
; errors. RS-232's OPEN sits among them. The same addresses in all three chips, 901227-01, -02 and -03; only RS-232's
; OPEN differs between them.

; RS-232: the values its OPEN and CLOSE use (the rest of RS-232 is in Kernal.Rs232.asm).
.scope Rs232 continued

;; How many bytes of the file name OPEN takes as RS-232's settings: <Control>, <Command> and the two bytes of
;; <HalfBitTime>.
PARAMETER_BYTES = 4

;; What RS-232's OPEN and CLOSE return in A, with carry set: BASIC's I/O error check takes $F0 as a signal, not an
;; error, sets its own top of memory to X and Y and clears its variables (a CLR), since the buffers moved the top.
MEMORY_TOP_MOVED = $F0

;; <Control>'s bits 0-3: the baud rate, 1 to 10 for 50 to 2400 baud, an index into the baud rate tables; 0 for the rate
;; in <HalfBitTime>.
CONTROL_BAUD_RATE = %00001111

.endscope

; The channels: the messages, the character routines, the devices' selection, OPEN and CLOSE.
.scope Channels continued

; Characters and the messages.

;; Bit 7, set on a message's last character.
MESSAGE_END = $80

; The file table and the secondary addresses.

;; The most files open at once: the size of <FileNumbers>, <FileDevices> and <FileSecondaryAddresses>.
OPEN_FILES_LIMIT = 10

;; Added to every secondary address OPEN stores: for the serial bus, the command that names a channel for its data, the
;; channel being the low nibble, as <Serial::SendSecondary> and <Serial::SendTalkSecondary> send it. A secondary address
;; of $FF, none, stays $FF.
SECONDARY_DATA = $60

;; The channel's bits of a secondary address: 0 to 15.
SECONDARY_CHANNEL = $0F

;; The serial bus's command that opens a channel with a file name, ORed with the channel.
SECONDARY_OPEN = $F0

;; The serial bus's command that closes a channel, ORed with the channel.
SECONDARY_CLOSE = $E0

;; The secondary address the serial bus's LOAD uses: channel 0, from which a disk drive reads a program.
SECONDARY_LOAD = SECONDARY_DATA | 0

;; The secondary address the serial bus's SAVE uses: channel 1, to which a disk drive writes a program.
SECONDARY_SAVE = SECONDARY_DATA | 1

;; A tape file opened with secondary address 0, for reading, as OPEN stores it; any other is for writing.
SECONDARY_TAPE_READ = SECONDARY_DATA | 0

;; A tape SAVE's secondary address, bit 0: the program is saved as a fixed one (<TAPE_PROGRAM_FIXED>), which loads where
;; it was saved from.
SECONDARY_TAPE_FIXED = 1

;; A tape file's secondary address, bit 1: an end-of-tape header (<TAPE_END_OF_TAPE>) is written after it.
SECONDARY_TAPE_END = 2

; The rest.

;; <StopKeyRow> with STOP down: the keyboard's rows for column 7, with only row 7, STOP's, low.
STOP_KEY_DOWN = $7F

;; The opcode of BIT zero page, which skips a 1-byte instruction after it the same way.
OPCODE_BIT_ZERO_PAGE = $24

;; The kernal's messages, one table: the code picks one by its offset from here, in Y, for <PrintControlMessage>, and
;; each one's last character has bit 7 set (<MESSAGE_END>). The first is the start of the error message, I/O ERROR #.
;; Also: MS1 (K64R1, K64R2, K64R3)
Messages:
    .byte CARRIAGE_RETURN, "I/O ERROR ", '#' | MESSAGE_END

;; SEARCHING, before the tape or the serial bus looks for a file.
;; Also: MS5 (K64R1, K64R2, K64R3)
SearchingMessage:
    .byte CARRIAGE_RETURN, "SEARCHING", ' ' | MESSAGE_END

;; FOR, between SEARCHING and the file name.
;; Also: MS6 (K64R1, K64R2, K64R3)
ForMessage:
    .byte "FOR", ' ' | MESSAGE_END

;; PRESS PLAY ON TAPE, the tape's prompt for reading.
;; Also: MS7 (K64R1, K64R2, K64R3)
PressPlayMessage:
    .byte CARRIAGE_RETURN, "PRESS PLAY ON TAP", 'E' | MESSAGE_END

;; PRESS RECORD & PLAY ON TAPE, the tape's prompt for writing.
;; Also: MS8 (K64R1, K64R2, K64R3)
PressRecordMessage:
    .byte "PRESS RECORD & PLAY ON TAP", 'E' | MESSAGE_END

;; LOADING, before a program is read.
;; Also: MS10 (K64R1, K64R2, K64R3)
LoadingMessage:
    .byte CARRIAGE_RETURN, "LOADIN", 'G' | MESSAGE_END

;; SAVING, before the file name, when a program is written.
;; Also: MS11 (K64R1, K64R2, K64R3)
SavingMessage:
    .byte CARRIAGE_RETURN, "SAVING", ' ' | MESSAGE_END

;; VERIFYING, before a program is compared.
;; Also: MS21 (K64R1, K64R2, K64R3)
VerifyingMessage:
    .byte CARRIAGE_RETURN, "VERIFYIN", 'G' | MESSAGE_END

;; FOUND, before the name of a tape header found.
;; Also: MS17 (K64R1, K64R2, K64R3)
FoundMessage:
    .byte CARRIAGE_RETURN, "FOUND", ' ' | MESSAGE_END

;; OK, once the tape's key is down.
;; Also: MS18 (K64R1, K64R2, K64R3)
OkMessage:
    .byte CARRIAGE_RETURN, "OK", CARRIAGE_RETURN | MESSAGE_END

;; Prints the message at offset Y in <Messages>, through <KernalCharacterOut>, if <MessageMode>'s bit 7 lets the
;; kernal's control messages through (SEARCHING, LOADING and the like).
;; In: Y = the message's offset from <Messages>
;; Out: carry = clear, Y = the offset past the message, if it was printed
;; Keeps: X
;; Entry:
;;   Always = prints the message whatever <MessageMode> says (the tape's prompts and the error message come here)
;; Also: SPMSG (K64R1, K64R2, K64R3)
.proc PrintControlMessage
    bit MessageMode
    bpl Done

    ;; Prints the message at offset Y whatever <MessageMode> says, a character at a time to the one with bit 7 set.
    ;; Also: MSG (K64R1, K64R2, K64R3)
    Always:
    lda Messages,y
    php
    and #<~MESSAGE_END
    jsr KernalCharacterOut
    iny
    plp
    bpl Always

    ;; Carry clear.
    ;; Also: MSG10 (K64R1, K64R2, K64R3)
    Done:
    clc
    rts
.endproc

;; <GetInputVector>'s default, GETIN: a character from the input device, without waiting for one.
;;
;; From the keyboard it is the keyboard buffer's first key, or 0 when the buffer is empty; from RS-232, the input
;; buffer's next byte, or 0 when it is empty. Every other device is read as <CharacterIn> reads it, which waits.
;; *Mapping the Commodore 64* names it GETIN (M64, M64C), the name of <KernalGetInput>.
;; In: InputDevice = the device
;; Out: A = the character, or 0 for none, carry = clear (but see <CharacterIn> for the tape)
;; Entry:
;;   FromRs232 = RS-232's next byte, or 0, with Y kept (<CharacterIn> comes here too)
;; Also: NGETIN (K64R1, K64R2, K64R3)
.proc GetInput
    lda InputDevice
    bne NotKeyboard

    ; The keyboard: A = 0 if its buffer is empty; otherwise its first key, with interrupts off while the rest move up.
    lda KeyboardBufferCount
    beq Done
    sei
    jmp Editor::TakeKey

    ;; Not the keyboard: RS-232 here, the other devices through <CharacterIn>.
    ;; Also: GN10 (K64R1, K64R2, K64R3)
    NotKeyboard:
    cmp #DEVICE_RS232
    bne CharacterIn::NotKeyboard

    ;; RS-232's next byte, or 0 when the input buffer is empty (<Rs232::CharacterIn> then sets bit 3 of
    ;; <Rs232::Status>), with Y kept in <SavedX> meanwhile.
    ;; Also: GN232 (K64R1, K64R2, K64R3)
    FromRs232:
    sty SavedX
    jsr Rs232::CharacterIn
    ldy SavedX

    ;; Carry clear.
    ;; Also: GN20 (K64R1, K64R2, K64R3)
    Done:
    clc
    rts
.endproc

;; <CharacterInVector>'s default, CHRIN: the next character from the input device, waiting for it.
;;
;; From the keyboard, the first call waits, with the cursor blinking, while a line is typed and RETURN pressed; each
;; call then returns the next character of that line as the screen shows it, from where the cursor was, and RETURN at
;; its end. From the screen, the logical line is read the same way from the cursor's column, with nothing typed. From
;; the tape, it is the buffer's next byte, the file's next block being read when the buffer is used up; the 0 after the
;; file's last character sets the end-of-file bit in <IoStatus>. From RS-232, the next byte that isn't 0, or RETURN once
;; <Rs232::Status> says DSR is missing. From the serial bus, the byte <Serial::ReceiveByte> brings, or RETURN once
;; <IoStatus> is not 0: after the last byte, or an error.
;; *Mapping the Commodore 64* names it CHRIN (M64, M64C), the name of <KernalCharacterIn>.
;; In: InputDevice = the device
;; Out: A = the character, carry = clear
;; Errors: carry = set, A = 0, from the tape when STOP is pressed while a block is wanted
;; Keeps: X
;; Entry:
;;   NotKeyboard = any device but the keyboard, by its number in A (<GetInput> comes here for all but the keyboard
;;     and RS-232)
;; Also: NBASIN (K64R1, K64R2, K64R3)
.proc CharacterIn
    lda InputDevice
    bne NotKeyboard

    ; The keyboard: the line starts where the cursor is.
    lda Editor::Column
    sta Editor::InputColumn
    lda Editor::Row
    sta Editor::InputRow
    jmp Editor::Input::NextCharacter

    ;; Any device but the keyboard, by its number in A: the screen reads the logical line from the cursor's column to
    ;; its last column (<GetInput> comes here for all but the keyboard and RS-232).
    ;; Also: BN10 (K64R1, K64R2, K64R3)
    NotKeyboard:
    cmp #DEVICE_SCREEN
    bne NotScreen
    sta Editor::InputFromScreen
    lda Editor::LineLength
    sta Editor::LineEnd
    jmp Editor::Input::NextCharacter

    ;; The serial bus (carry set by the compare with 3), RS-232, or the tape, which reads a character and looks at the
    ;; byte after it, with X kept in <SavedX>.
    ;; Also: BN20 (K64R1, K64R2, K64R3)
    NotScreen:
    bcs FromSerial
    cmp #DEVICE_RS232
    beq FromRs232
    stx SavedX
    jsr NextTapeByte
    bcs TapeReturn
    pha
    jsr NextTapeByte
    bcs TapeError
    bne TapeCharacter

    ; The byte after it is 0: this character is the file's last.
    lda #STATUS_END_OF_FILE
    jsr ReadStatus::SetStatus

    ;; Puts back the byte looked at, for the next call, and returns the character with X restored; carry clear.
    ;; Also: JTG35 (K64R1, K64R2, K64R3)
    TapeCharacter:
    dec Tape::BufferIndex
    ldx SavedX
    pla
    rts

    ;; STOP while looking at the next byte: the character is dropped, and A = the 0 that came back.
    ;; Also: JTG36 (K64R1, K64R2, K64R3)
    TapeError:
    tax
    pla
    txa

    ;; Returns carry set, with X restored.
    ;; Also: JTG37 (K64R1, K64R2, K64R3)
    TapeReturn:
    ldx SavedX
    rts

    ;; The tape buffer's next byte. When the buffer is used up, the file's next block is read into it and the index
    ;; starts again past the block's type byte; carry set and A = 0 if STOP gives that up.
    ;; Also: JTGET (K64R1, K64R2, K64R3)
    NextTapeByte:
    jsr Tape::NextBufferByte
    bne FromBuffer
    jsr Tape::ReadHeader
    bcs Return
    lda #0
    sta Tape::BufferIndex
    beq NextTapeByte

    ;; A = the byte at Y, <Tape::BufferIndex>, with zero set if it is 0; carry clear.
    ;; Also: JTG10 (K64R1, K64R2, K64R3)
    FromBuffer:
    lda (TapeBuffer),y
    clc
    rts

    ;; The serial bus: once <IoStatus> is not 0 (the last byte has come, with EOI, or there was an error), A = RETURN,
    ;; and nothing more is asked for.
    ;; Also: BN30 (K64R1, K64R2, K64R3)
    FromSerial:
    lda IoStatus
    beq ReceiveByte

    ;; A = RETURN, the end of the input (RS-232 comes here once DSR is missing too).
    ;; Also: BN31 (K64R1, K64R2, K64R3)
    EndOfInput:
    lda #CARRIAGE_RETURN

    ;; Carry clear.
    ;; Also: BN32 (K64R1, K64R2, K64R3)
    Done:
    clc

    ;; Returns.
    ;; Also: BN33 (K64R1, K64R2, K64R3)
    Return:
    rts

    ;; On to <Serial::ReceiveByte>, which returns the byte.
    ;; Also: BN35 (K64R1, K64R2, K64R3)
    ReceiveByte:
    jmp Serial::ReceiveByte

    ;; RS-232: waits for a byte that isn't 0, since 0 is what an empty input buffer gives (so a real 0 is passed over),
    ;; unless <Rs232::Status> says DSR (or DCD, which nothing sets) is missing: then A = RETURN.
    ;; Also: BN50 (K64R1, K64R2, K64R3)
    FromRs232:
    jsr GetInput::FromRs232
    bcs Return                      ; never taken: GetInput::FromRs232 clears carry
    cmp #0
    bne Done
    lda Rs232::Status
    and #Rs232::STATUS_NO_DSR | Rs232::STATUS_NO_DCD
    bne EndOfInput
    beq FromRs232
.endproc

;; <CharacterOutVector>'s default, CHROUT: sends A to the output device.
;;
;; The screen prints it or carries out its control code (<ScreenOut>); the serial bus buffers it, sending the byte
;; before it (<Serial::SendByte>); the tape puts it in the tape buffer, writing the buffer as a block when it is full;
;; RS-232 puts it in the output buffer, starting the sender if it is idle (<Rs232::CharacterOut>), and waits while the
;; buffer is full. A, X and Y are kept, except that STOP on the tape returns A = 0.
;;
;; Device 0, the keyboard, which CHKOUT refuses, would go to RS-232: the tape and RS-232 are told apart by the device
;; number's bit 0.
;; *Mapping the Commodore 64* names it CHROUT (M64, M64C), the name of <KernalCharacterOut>.
;; In: A = the character, OutputDevice = the device
;; Out: A = the character, carry = clear
;; Errors: carry = set, A = 0, from the tape when STOP is pressed while a full buffer is written
;; Keeps: X, Y
;; Entry:
;;   ToTape = into the tape buffer with carry set, to RS-232 with carry clear (<Close> comes here for the end of file's
;;     0)
;; Also: NBSOUT (K64R1, K64R2, K64R3)
.proc CharacterOut
    pha
    lda OutputDevice
    cmp #DEVICE_SCREEN
    bne NotScreen
    pla
    jmp ScreenOut

    ;; Not the screen: a serial device (carry set by the compare with 3) gets it through <Serial::SendByte>.
    ;; Also: BO10 (K64R1, K64R2, K64R3)
    NotScreen:
    bcc NotSerial
    pla
    jmp Serial::SendByte

    ;; The tape or RS-232: carry = the device's bit 0, set for the tape (1) and clear for RS-232 (2).
    ;; Also: BO20 (K64R1, K64R2, K64R3)
    NotSerial:
    lsr a
    pla

    ;; Into the tape buffer with carry set, or to RS-232 with carry clear, with X and Y saved; the character waits in
    ;; <Temporary1> (<Close> comes here for the end of file's 0).
    ;; Also: CASOUT (K64R1, K64R2, K64R3)
    ToTape:
    sta Temporary1
    txa
    pha
    tya
    pha
    bcc ToRs232
    jsr Tape::NextBufferByte
    bne Store

    ; The buffer is full: it is written as a block, and the next one starts with its type byte.
    jsr Tape::WriteBuffer
    bcs Restore
    lda #TAPE_DATA
    ldy #0
    sta (TapeBuffer),y
    iny
    sty Tape::BufferIndex

    ;; Stores the character at Y, <Tape::BufferIndex>.
    ;; Also: JTP10 (K64R1, K64R2, K64R3)
    Store:
    lda Temporary1
    sta (TapeBuffer),y

    ;; Carry clear (RS-232 comes here too).
    ;; Also: RSTOA (K64R1, K64R2, K64R3)
    Success:
    clc

    ;; Restores X and Y, and A = the character from <Temporary1>; after STOP, A = 0 with carry set.
    ;; Also: RSTOR (K64R1, K64R2, K64R3)
    Restore:
    pla
    tay
    pla
    tax
    lda Temporary1
    bcc Done
    lda #0

    ;; Returns.
    ;; Also: RSTOR1 (K64R1, K64R2, K64R3)
    Done:
    rts

    ;; RS-232: <Rs232::CharacterOut> takes the character from <Temporary1>.
    ;; Also: BO50 (K64R1, K64R2, K64R3)
    ToRs232:
    jsr Rs232::CharacterOut
    jmp Success
.endproc

;; <SelectInputVector>'s default, CHKIN: makes logical file X the input for CHRIN and GETIN, and the current file.
;;
;; A serial device is told to talk, with the file's secondary address; RS-232 is <Rs232::SelectInput>'s, which sets
;; <InputDevice> and waits as its handshake needs; the keyboard and the screen need nothing; a tape file must have been
;; opened for reading.
;; *Mapping the Commodore 64* names it CHKIN (M64, M64C), the name of <KernalSelectInput>.
;; In: X = the logical file
;; Out: InputDevice = the file's device, carry = clear
;; Errors: carry = set, A = 3 if the file is not open, 6 for a tape file being written, 5 if a serial device does not
;;   answer, the channels reset by <Error>
;; Also: NCHKIN (K64R1, K64R2, K64R3)
.proc SelectInput
    jsr FindFile
    beq Found
    jmp Error::FileNotOpen

    ;; The file is open: it becomes the current file. The keyboard and the screen need nothing more.
    ;; Also: JX310 (K64R1, K64R2, K64R3)
    Found:
    jsr FetchFile
    lda Device
    beq SetDevice
    cmp #DEVICE_SCREEN
    beq SetDevice
    bcs SerialDevice
    cmp #DEVICE_RS232
    bne OnTape
    jmp Rs232::SelectInput

    ;; The tape: the file must have been opened for reading, with secondary address 0.
    ;; Also: JX315 (K64R1, K64R2, K64R3)
    OnTape:
    ldx SecondaryAddress
    cpx #SECONDARY_TAPE_READ
    beq SetDevice
    jmp Error::NotInputFile

    ;; <InputDevice> = A, the device; carry clear.
    ;; Also: JX320 (K64R1, K64R2, K64R3)
    SetDevice:
    sta InputDevice
    clc
    rts

    ;; The serial bus: TALK, then the secondary address, which also turns the bus around, or with none just the
    ;; turnaround.
    ;; Also: JX330 (K64R1, K64R2, K64R3)
    SerialDevice:
    tax
    jsr Serial::Talk
    lda SecondaryAddress
    bpl SendSecondary
    jsr Serial::TurnAround
    jmp CheckPresent

    ;; The secondary address, through <Serial::SendTalkSecondary>.
    ;; Also: JX340 (K64R1, K64R2, K64R3)
    SendSecondary:
    jsr Serial::SendTalkSecondary

    ;; A = the device again: `DEVICE NOT PRESENT` if <IoStatus>'s bit 7 says nothing answered.
    ;; Also: JX350 (K64R1, K64R2, K64R3)
    CheckPresent:
    txa
    bit IoStatus
    bpl SetDevice
    jmp Error::DeviceNotPresent
.endproc

;; <SelectOutputVector>'s default, CHKOUT: makes logical file X the output for CHROUT, and the current file.
;;
;; A serial device is told to listen, with the file's secondary address; RS-232 is <Rs232::SelectOutput>'s, which sets
;; <OutputDevice> and waits as its handshake needs; the screen needs nothing; the keyboard can't be written, and a tape
;; file must have been opened for writing.
;; *Mapping the Commodore 64* names it CHKOUT (M64, M64C), the name of <KernalSelectOutput>.
;; In: X = the logical file
;; Out: OutputDevice = the file's device, carry = clear
;; Errors: carry = set, A = 3 if the file is not open, 7 for the keyboard or a tape file being read, 5 if a serial
;;   device does not answer, the channels reset by <Error>
;; Also: NCKOUT (K64R1, K64R2, K64R3)
.proc SelectOutput
    jsr FindFile
    beq Found
    jmp Error::FileNotOpen

    ;; The file is open: it becomes the current file. The keyboard can't be written.
    ;; Also: CK5 (K64R1, K64R2, K64R3)
    Found:
    jsr FetchFile
    lda Device
    bne NotKeyboard

    ;; `NOT OUTPUT FILE`: the keyboard, or a tape file opened for reading.
    ;; Also: CK20 (K64R1, K64R2, K64R3)
    NotOutputFile:
    jmp Error::NotOutputFile

    ;; The screen needs nothing; RS-232 goes to <Rs232::SelectOutput>.
    ;; Also: CK10 (K64R1, K64R2, K64R3)
    NotKeyboard:
    cmp #DEVICE_SCREEN
    beq SetDevice
    bcs SerialDevice
    cmp #DEVICE_RS232
    bne OnTape
    jmp Rs232::SelectOutput

    ;; The tape: the file must have been opened for writing, with a secondary address other than 0.
    ;; Also: CK15 (K64R1, K64R2, K64R3)
    OnTape:
    ldx SecondaryAddress
    cpx #SECONDARY_TAPE_READ
    beq NotOutputFile

    ;; <OutputDevice> = A, the device; carry clear.
    ;; Also: CK30 (K64R1, K64R2, K64R3)
    SetDevice:
    sta OutputDevice
    clc
    rts

    ;; The serial bus: LISTEN, then the secondary address, or with none ATN released.
    ;;
    ;; The BNE after <Serial::ReleaseAtn> counts on CIA 2's port A not reading 0 once ATN's bit is cleared: its bits 0
    ;; and 1, which pick the VIC-II's 16K bank, are both 1 for the bank start-up chooses, and bit 2, RS-232's send line,
    ;; is high while idle. Were they all 0, it would fall through and send A = 0 to the device as a secondary address.
    ;; Also: CK40 (K64R1, K64R2, K64R3)
    SerialDevice:
    tax
    jsr Serial::Listen
    lda SecondaryAddress
    bpl SendSecondary
    jsr Serial::ReleaseAtn
    bne CheckPresent

    ;; The secondary address, through <Serial::SendSecondary>, which releases ATN after it.
    ;; Also: CK50 (K64R1, K64R2, K64R3)
    SendSecondary:
    jsr Serial::SendSecondary

    ;; A = the device again: `DEVICE NOT PRESENT` if <IoStatus>'s bit 7 says nothing answered.
    ;; Also: CK60 (K64R1, K64R2, K64R3)
    CheckPresent:
    txa
    bit IoStatus
    bpl SetDevice
    jmp Error::DeviceNotPresent
.endproc

;; <CloseVector>'s default, CLOSE: closes logical file A and takes it out of the file tables.
;;
;; A tape file being written gets its end-of-file 0 and its last block, and an end-of-tape header after it when it
;; was opened with secondary address 2; a serial file gets its close command (<CloseSerialFile>); RS-232 turns its
;; NMIs off (<Rs232::ResetPort>) and gives its buffers' pages back to the top of memory, returning as <Rs232::Open>
;; does: carry set, A = <Rs232::MEMORY_TOP_MOVED>, X and Y = the new top. A file that isn't open is no error.
;; *Mapping the Commodore 64* names it CLOSE (M64, M64C), the name of <KernalClose>.
;; In: A = the logical file
;; Out: carry = clear (set for RS-232, as above)
;; Errors: carry = set, A = 0, after STOP while a tape file's last block is written; the file stays in the tables
;; Entry:
;;   Remove = removes table entry A, moving the last entry into its place (RS-232 comes here)
;; Also: NCLOSE (K64R1, K64R2, K64R3)
.proc Close
    jsr FindFile::FileInA
    beq Found
    clc
    rts

    ;; The file is open: it becomes the current file, and its table index goes on the stack. Then by the device: the
    ;; keyboard and the screen need nothing.
    ;; Also: JX050 (K64R1, K64R2, K64R3)
    Found:
    jsr FetchFile
    txa
    pha
    lda Device
    beq RemoveEntry
    cmp #DEVICE_SCREEN
    beq RemoveEntry
    bcs SerialDevice
    cmp #DEVICE_RS232
    bne OnTape

    ; RS-232: out of the tables at once, and its lines and NMIs reset.
    pla
    jsr Remove
    jsr Rs232::ResetPort

    ; Each buffer's page goes back: the top of memory, in X and Y, a page higher for each.
    jsr Startup::MemoryTop::Read
    lda Rs232::InputBuffer + 1
    beq InputFreed
    iny

    ;; The input buffer's page is back, if it had one; now the output buffer's.
    ;; Also: CLS010 (K64R1, K64R2, K64R3)
    InputFreed:
    lda Rs232::OutputBuffer + 1
    beq Deallocate
    iny

    ;; Both buffers' pointers cleared, and the top of memory set to X and Y through <Rs232::Open::LowerMemoryTop>.
    ;; Also: CLS020 (K64R1, K64R2, K64R3)
    Deallocate:
    lda #0
    sta Rs232::InputBuffer + 1
    sta Rs232::OutputBuffer + 1
    jmp Rs232::Open::LowerMemoryTop

    ;; The tape: a file being read needs nothing; one being written gets its end-of-file 0 in the buffer, through
    ;; <CharacterOut::ToTape> with carry set, and its last block. <Tape::BufferAddress>'s answer, whether the buffer has
    ;; been taken away, is not looked at.
    ;; Also: JX115 (K64R1, K64R2, K64R3)
    OnTape:
    lda SecondaryAddress
    and #SECONDARY_CHANNEL
    beq RemoveEntry
    jsr Tape::BufferAddress
    lda #0
    sec
    jsr CharacterOut::ToTape
    jsr Tape::WriteBuffer
    bcc LastBlockWritten

    ; STOP: the table index dropped, A = 0 with carry set, and the file left in the tables.
    pla
    lda #0
    rts

    ;; The last block is written: a file opened with secondary address 2 gets an end-of-tape header after it.
    ;; Also: JX117 (K64R1, K64R2, K64R3)
    LastBlockWritten:
    lda SecondaryAddress
    cmp #SECONDARY_DATA | SECONDARY_TAPE_END
    bne RemoveEntry
    lda #TAPE_END_OF_TAPE
    jsr Tape::WriteHeader
    jmp RemoveEntry

    ;; The serial bus: <CloseSerialFile>.
    ;; Also: JX120 (K64R1, K64R2, K64R3)
    SerialDevice:
    jsr CloseSerialFile

    ;; Takes the file's table index back off the stack.
    ;; Also: JX150 (K64R1, K64R2, K64R3)
    RemoveEntry:
    pla

    ;; Removes table entry A: <OpenFileCount> goes down one, and unless the entry was the last, the last one moves into
    ;; its place (RS-232 comes here).
    ;; Also: JXRMV (K64R1, K64R2, K64R3)
    Remove:
    tax
    dec OpenFileCount
    cpx OpenFileCount
    beq Done
    ldy OpenFileCount
    lda FileNumbers,y
    sta FileNumbers,x
    lda FileDevices,y
    sta FileDevices,x
    lda FileSecondaryAddresses,y
    sta FileSecondaryAddresses,x

    ;; Carry clear.
    ;; Also: JX170 (K64R1, K64R2, K64R3)
    Done:
    clc

    ;; Returns.
    ;; Also: JX175 (K64R1, K64R2, K64R3)
    Return:
    rts
.endproc

;; Clears <IoStatus> and looks logical file X up in <FileNumbers>, from the last entry down.
;; In: X = the logical file
;; Out: zero = set if found, X = its index, or $FF if not found, A = the logical file
;; Keeps: Y
;; Entry:
;;   FileInA = looks up logical file A, leaving <IoStatus> as it is (<Close> enters here)
;; Also: LOOKUP (K64R1, K64R2, K64R3)
.proc FindFile
    lda #0
    sta IoStatus
    txa

    ;; Looks up logical file A, leaving <IoStatus> as it is (<Close> enters here).
    ;; Also: JLTLK (K64R1, K64R2, K64R3)
    FileInA:
    ldx OpenFileCount

    ;; Each entry, from the last: zero is clear when X goes below 0.
    ;; Also: JX600 (K64R1, K64R2, K64R3)
    Next:
    dex
    bmi FetchFile::Done
    cmp FileNumbers,x
    bne Next
    rts
.endproc

;; Makes table entry X the current file: <LogicalFile>, <Device> and <SecondaryAddress> = the entry's.
;; In: X = the entry's index
;; Out: A = the secondary address
;; Keeps: X, Y
;; Entry:
;;   Done = returns (<FindFile> ends here when the file is not found)
;; Also: JZ100 (K64R1, K64R2, K64R3)
.proc FetchFile
    lda FileNumbers,x
    sta LogicalFile
    lda FileDevices,x
    sta Device
    lda FileSecondaryAddresses,x
    sta SecondaryAddress

    ;; Returns (<FindFile> ends here when the file is not found).
    ;; Also: JZ101 (K64R1, K64R2, K64R3)
    Done:
    rts
.endproc

;; <CloseAllFilesVector>'s default, CLALL: forgets every open file, sending no device its close command, and falls into
;; <ResetChannels>.
;; *Mapping the Commodore 64* names it CLALL (M64, M64C), the name of <KernalCloseAll>.
;; Out: OpenFileCount = 0, OutputDevice = 3, InputDevice = 0, A = 0, X = 3
;; Keeps: Y
;; Also: NCLALL (K64R1, K64R2, K64R3)
.proc CloseAll
    lda #0
    sta OpenFileCount
    ; Falls into ResetChannels.
.endproc

;; <ResetChannelsVector>'s default, CLRCHN: puts input back on the keyboard and output on the screen, first sending
;; UNLISTEN to a serial device that was the output and UNTALK to one that was the input.
;; *Mapping the Commodore 64* names it CLRCHN (M64, M64C), the name of <KernalResetChannels>.
;; Out: OutputDevice = 3, the screen, InputDevice = 0, the keyboard, A = 0, X = 3
;; Keeps: Y
;; Also: NCLRCH (K64R1, K64R2, K64R3)
.proc ResetChannels
    ldx #DEVICE_SCREEN
    cpx OutputDevice
    bcs CheckInput
    jsr Serial::Unlisten

    ;; The input device: UNTALK if it is on the serial bus.
    ;; Also: JX750 (K64R1, K64R2, K64R3)
    CheckInput:
    cpx InputDevice
    bcs Defaults
    jsr Serial::Untalk

    ;; <OutputDevice> = 3, the screen, and <InputDevice> = 0, the keyboard.
    ;; Also: CLALL2 (K64R1, K64R2, K64R3)
    Defaults:
    stx OutputDevice
    lda #DEVICE_KEYBOARD
    sta InputDevice
    rts
.endproc

;; <OpenVector>'s default, OPEN: opens the current file, as SETLFS and SETNAM set it, and adds it to the file tables.
;;
;; The secondary address is stored with <SECONDARY_DATA> added. A serial file with a secondary address and a name gets
;; its open command (<OpenSerialFile>); RS-232 is set up by <Rs232::Open>; the tape asks for PLAY and finds the file,
;; or with a secondary address other than 0 asks for RECORD and writes a data file's header; the keyboard and the
;; screen need nothing.
;;
;; The file stays in the tables when its device then fails, and STOP while a tape header is written is not reported. On
;; the tape, an end-of-tape header ends the search as STOP does, carry set with no error and A = 5; and since
;; <Tape::FindHeader> loads <VerifyFlag> back into A, STOP during the search reports `FILE NOT FOUND` when the last LOAD
;; was a VERIFY.
;; *Mapping the Commodore 64* names it OPEN (M64, M64C), the name of <KernalOpen>.
;; In: LogicalFile = the file's number, Device = its device, SecondaryAddress = 0-15, or $FF for none, FileName = the
;;   name, FileNameLength = its length
;; Out: carry = clear (set for RS-232: see <Rs232::Open>)
;; Errors: carry = set, A = 6 for logical file 0, 2 if the file is open, 1 if ten are, 9 if <TapeBuffer> has been taken
;;   away, 4 if the tape has no such file, 5 if a serial device does not answer, 0 after STOP on the tape
;; Entry:
;;   Success = carry clear (<OpenSerialFile> returns here when it sends nothing)
;; Also: NOPEN (K64R1, K64R2, K64R3)
.proc Open
    ldx LogicalFile
    bne NotKeyboard
    jmp Error::NotInputFile

    ;; Not logical file 0, which is refused as `NOT INPUT FILE`: `FILE OPEN` if this one is open already.
    ;; Also: OP98 (K64R1, K64R2, K64R3)
    NotKeyboard:
    jsr FindFile
    bne NotOpen
    jmp Error::FileOpen

    ;; Not open yet: `TOO MANY FILES` if <OPEN_FILES_LIMIT> are.
    ;; Also: OP100 (K64R1, K64R2, K64R3)
    NotOpen:
    ldx OpenFileCount
    cpx #OPEN_FILES_LIMIT
    bcc AddEntry
    jmp Error::TooManyFiles

    ;; The new table entry, with <SECONDARY_DATA> added to the secondary address. Then by the device: the keyboard and
    ;; the screen are done, and a serial file gets <OpenSerialFile>.
    ;; Also: OP110 (K64R1, K64R2, K64R3)
    AddEntry:
    inc OpenFileCount
    lda LogicalFile
    sta FileNumbers,x
    lda SecondaryAddress
    ora #SECONDARY_DATA
    sta SecondaryAddress
    sta FileSecondaryAddresses,x
    lda Device
    sta FileDevices,x
    beq Success
    cmp #DEVICE_SCREEN
    beq Success
    bcc OnTape
    jsr OpenSerialFile
    bcc Success                     ; always taken: OpenSerialFile returns carry clear

    ;; RS-232, through <Rs232::Open>, or the tape.
    ;; Also: OP150 (K64R1, K64R2, K64R3)
    OnTape:
    cmp #DEVICE_RS232
    bne NotRs232
    jmp Rs232::Open

    ;; The tape: `ILLEGAL DEVICE NUMBER` if <TapeBuffer> has been taken away (moved below $0200).
    ;; Also: OP152 (K64R1, K64R2, K64R3)
    NotRs232:
    jsr Tape::BufferAddress
    bcs Buffer
    jmp Error::IllegalDevice

    ;; Secondary address 0 reads: PRESS PLAY ON TAPE, SEARCHING, and the file by its name, or the next header with none.
    ;; Also: OP155 (K64R1, K64R2, K64R3)
    Buffer:
    lda SecondaryAddress
    and #SECONDARY_CHANNEL
    bne Write
    jsr Tape::WaitForPlay
    bcs Done
    jsr PrintSearching
    lda FileNameLength
    beq AnyFile
    jsr Tape::FindFile
    bcc SetBuffer
    beq Done

    ;; `FILE NOT FOUND`.
    ;; Also: OP160 (K64R1, K64R2, K64R3)
    NotFound:
    jmp Error::FileNotFound

    ;; No name: the next header, of any kind.
    ;; Also: OP170 (K64R1, K64R2, K64R3)
    AnyFile:
    jsr Tape::FindHeader
    beq Done
    bcc SetBuffer
    bcs NotFound

    ;; Any other secondary address writes: PRESS RECORD & PLAY ON TAPE, then a data file's header with the name.
    ;; Also: OP200 (K64R1, K64R2, K64R3)
    Write:
    jsr Tape::WaitForRecord
    bcs Done
    lda #TAPE_DATA_HEADER
    jsr Tape::WriteHeader

    ;; The buffer index: at the buffer's end for a file being read, so that the first CHRIN reads a block; after the
    ;; block's type byte, <TAPE_DATA>, for one being written.
    ;; Also: OP171 (K64R1, K64R2, K64R3)
    SetBuffer:
    lda #TAPE_BUFFER_SIZE - 1
    ldy SecondaryAddress
    cpy #SECONDARY_TAPE_READ
    beq SetIndex
    ldy #0
    lda #TAPE_DATA
    sta (TapeBuffer),y
    tya

    ;; <Tape::BufferIndex> = A.
    ;; Also: OP172 (K64R1, K64R2, K64R3)
    SetIndex:
    sta Tape::BufferIndex

    ;; Carry clear (<OpenSerialFile> returns here when it sends nothing).
    ;; Also: OP175 (K64R1, K64R2, K64R3)
    Success:
    clc

    ;; Returns.
    ;; Also: OP180 (K64R1, K64R2, K64R3)
    Done:
    rts
.endproc

;; Sends a serial file's open command: LISTEN, the secondary address with <SECONDARY_OPEN>, the file name, UNLISTEN.
;; A file with no secondary address ($FF) or no name gets nothing, and <IoStatus> is left as it is; otherwise it is
;; cleared first.
;;
;; If the device does not answer, it drops its own return address and goes to <Error::DeviceNotPresent>, so its
;; caller (<Open>, <Load> or <Save>) returns with the error. The length is checked again at
;; <OpenSerialFile::SendName>, where it can't be 0.
;; In: Device = the device, SecondaryAddress = with <SECONDARY_DATA> added, FileName = the name, FileNameLength = its
;;   length
;; Out: carry = clear
;; Errors: carry = set, A = 5, DEVICE NOT PRESENT, returned from the caller's caller
;; Keeps: X
;; Also: OPENI (K64R1, K64R2, K64R3)
.proc OpenSerialFile
    lda SecondaryAddress
    bmi Open::Success
    ldy FileNameLength
    beq Open::Success

    ; <IoStatus> cleared, then LISTEN and the open command.
    lda #0
    sta IoStatus
    lda Device
    jsr Serial::Listen
    lda SecondaryAddress
    ora #SECONDARY_OPEN
    jsr Serial::SendSecondary
    lda IoStatus
    bpl SendName

    ; No device answered: the error, returned from the caller.
    pla
    pla
    jmp Error::DeviceNotPresent

    ;; The name, if it has one.
    ;; Also: OP35 (K64R1, K64R2, K64R3)
    SendName:
    lda FileNameLength
    beq Unlisten
    ldy #0

    ;; Each character, through <Serial::SendByte>.
    ;; Also: OP40 (K64R1, K64R2, K64R3)
    NextCharacter:
    lda (FileName),y
    jsr Serial::SendByte
    iny
    cpy FileNameLength
    bne NextCharacter

    ;; UNLISTEN, which sends the last character with EOI, and carry clear, through <CloseSerialFile::Unlisten>.
    ;; Also: OP45 (K64R1, K64R2, K64R3)
    Unlisten:
    jmp CloseSerialFile::Unlisten
.endproc

.endscope

; RS-232: its OPEN, which sits among the channels.
.scope Rs232 continued

;; Opens RS-232 on the user port, device 2, for <Channels::Open>: its lines reset (<ResetPort>), the file name's first
;; four bytes as the settings, the bit time for the baud rate, and a 256-byte buffer each way, taken from the top of
;; memory.
;;
;; The name's bytes go to <Control> (the baud rate, word length and stop bits) and <Command> (parity, duplex and
;; handshake), as a 6551's registers have them, and to the two bytes of <HalfBitTime>, a rate of the caller's own. The
;; bit time, <Rs232::BitTime>, is twice a half bit's time less <START_BIT_LATENCY> plus twice <START_BIT_LATENCY>: a
;; whole bit's time, in clock cycles.
;;
;; In 901227-01 the half bit's time is the baud rate's entry in <BaudRates>, worked out for a 1 MHz clock, or
;; <HalfBitTime> for rate 0. 901227-02 and -03 take the entry from <BaudRates> on an NTSC machine and from the PAL table
;; they add in the patch area on a PAL one (as the TV standard flag they add says), for the two machines' clocks, and
;; keep it in <HalfBitTime>, from which the NMI also times the start bit; rate 0 still uses <HalfBitTime> as given. In
;; every revision, rates 11 to 15 read past the tables' ten entries.
;;
;; With x-line handshaking (<Command>'s bit 0), DSR (bit 7 of <Cia2PortB>) must be on. In 901227-01 it returns at once
;; if it isn't, through <SelectOutput::DsrError>, with <Status> = <STATUS_NO_DSR>, carry clear and no buffers: a buffer
;; pointer still 0 would then put RS-232's bytes in page 0 once the file is used. 901227-02 and -03 call
;; <SelectOutput::DsrError> and go on, so the buffers are always there.
;; In: FileName = the settings, FileNameLength = how many, up to 4
;; Out: carry = set, A = <MEMORY_TOP_MOVED>, X = the new top of memory's low byte, Y = its high byte
;; Errors: carry = clear, A = <STATUS_NO_DSR>, in 901227-01 when x-line handshaking finds DSR off
;; Entry:
;;   LowerMemoryTop = sets the top of memory to X and Y and returns carry set with A = <MEMORY_TOP_MOVED>, which BASIC
;;     takes as the signal to use the new top (<Channels::Close> comes here to raise it again)
;; Also: OPN232 (K64R1, K64R2, K64R3)
.proc Open
    jsr ResetPort
    sty Status

    ;; Up to four bytes of the file name, into <Control> and on.
    ;; Also: OPN020 (K64R1, K64R2, K64R3)
    CopyParameters:
    cpy FileNameLength
    beq Bits
    lda (FileName),y
    sta Control,y
    iny
    cpy #PARAMETER_BYTES
    bne CopyParameters

    ;; <WordBits> = <CountWordBits>'s count: the word's bits plus one. Then the baud rate.
    ;; Also: OPN025 (K64R1, K64R2, K64R3)
    Bits:
    jsr CountWordBits
    stx WordBits
    lda Control
    and #CONTROL_BAUD_RATE
    .if REVISION = 1
    ; 901227-01: rates 1 to 15 from the table at BaudTime; rate 0 from HalfBitTime, doubled here.
    bne BaudTime
    .else
    ; 901227-02 and -03: rates 1 to 15 from the standard's table into HalfBitTime; rate 0 keeps it as it is.
    beq BitTime
    asl a
    tax
    lda PalSystem
    bne PalRate
    ldy BaudRates - 1,x
    lda BaudRates - 2,x
    jmp StoreRate

    ;; PAL: the rate's entry in <PalBaudRates>.
    ;; Also: OPN026 (K64R2, K64R3)
    PalRate:
    ldy PalBaudRates - 1,x
    lda PalBaudRates - 2,x

    ;; <HalfBitTime> = the rate's entry, the half bit's time less <START_BIT_LATENCY>.
    ;; Also: OPN027 (K64R2, K64R3)
    StoreRate:
    sty HalfBitTime + 1
    sta HalfBitTime

    ;; <Rs232::BitTime> = twice <HalfBitTime> plus twice <START_BIT_LATENCY>, the doubling started here and finished by
    ;; <SetBitTime>.
    ;; Also: OPN028 (K64R2, K64R3)
    BitTime:
    .endif
    lda HalfBitTime
    asl a
    .if REVISION = 1
    tay
    lda HalfBitTime + 1
    jmp AddLatency

    ;; A rate from the table: its entry in <BaudRates>, doubled.
    ;; Also: OPN010 (K64R1)
    BaudTime:
    asl a
    tax
    lda BaudRates - 2,x
    asl a
    tay
    lda BaudRates - 1,x

    ;; <Rs232::BitTime> = the doubled time, its low byte in Y and the high byte's carry still to come in, plus twice
    ;; <START_BIT_LATENCY>.
    ;; Also: OPN015 (K64R1)
    AddLatency:
    rol a
    pha
    tya
    adc #START_BIT_LATENCY + START_BIT_LATENCY
    sta Rs232::BitTime
    pla
    adc #0
    sta Rs232::BitTime + 1
    .else
    jsr SetBitTime
    .endif

    ;; With x-line handshaking (<Command>'s bit 0), DSR (<Cia2PortB>'s bit 7) must be on, or <SelectOutput::DsrError>
    ;; records it missing.
    ;; Also: OPN030 (K64R1, K64R2, K64R3)
    CheckDsr:
    lda Command
    lsr a
    bcc ResetBuffers
    lda Cia2PortB
    asl a
    bcs ResetBuffers
    .if REVISION = 1
    ; 901227-01 returns from OPEN here, with no buffers.
    jmp SelectOutput::DsrError
    .else
    ; 901227-02 and -03 record the error and take the buffers all the same.
    jsr SelectOutput::DsrError
    .endif

    ;; Both buffers empty.
    ;; Also: OPN050 (K64R1, K64R2, K64R3)
    ResetBuffers:
    lda InputEnd
    sta InputStart
    lda OutputEnd
    sta OutputStart

    ;; The input buffer, if it has no page yet, gets the one below the top of memory, which <Startup::MemoryTop::Read>
    ;; leaves in X and Y.
    ;; Also: OPN055 (K64R1, K64R2, K64R3)
    TakeInputPage:
    jsr Startup::MemoryTop::Read
    lda Rs232::InputBuffer + 1
    bne TakeOutputPage
    dey
    sty Rs232::InputBuffer + 1
    stx Rs232::InputBuffer

    ;; The output buffer, if it has no page yet, gets the one below that.
    ;; Also: OPN060 (K64R1, K64R2, K64R3)
    TakeOutputPage:
    lda OutputBuffer + 1
    bne LowerMemoryTop
    dey
    sty OutputBuffer + 1
    stx OutputBuffer

    ;; Sets the top of memory to X and Y, and returns carry set with A = <MEMORY_TOP_MOVED>, which BASIC takes as the
    ;; signal to use the new top (<Channels::Close> comes here to raise it again).
    ;; Also: MEMTCF (K64R1, K64R2, K64R3)
    LowerMemoryTop:
    sec
    lda #MEMORY_TOP_MOVED
    jmp Startup::MemoryTop::SetTop
.endproc

;; Puts RS-232's lines at rest, for OPEN and CLOSE: CIA 2's NMIs all off and none enabled in <EnabledInterrupts>, RTS
;; and DTR made outputs and raised, and the send line high.
;; Out: Y = 0
;; Keeps: X
;; Also: CLN232 (K64R1, K64R2, K64R3)
.proc ResetPort
    lda #CIA_INTERRUPTS_ALL
    sta Cia2InterruptControl
    lda #REQUEST_TO_SEND | DATA_TERMINAL_READY
    sta Cia2DirectionB
    sta Cia2PortB
    lda #CIA2_RS232_SEND
    ora Cia2PortA
    sta Cia2PortA
    ldy #0
    sty EnabledInterrupts
    rts
.endproc

.endscope

; The channels go on: LOAD and SAVE.
.scope Channels continued

;; The jump table's LOAD, at $FFD5: <LoadAddress> = X and Y, where a program loads when the secondary address is 0, then
;; on through <LoadVector>, falling into <LoadThroughVector>.
;; *Mapping the Commodore 64* names it LOAD (M64, M64C), the name of <KernalLoad>.
;; In: A = 0 to load, otherwise to verify, X = the load address's low byte, Y = its high byte
;; Also: LOADSP (K64R1, K64R2, K64R3)
.proc LoadToAddress
    stx LoadAddress
    sty LoadAddress + 1
    ; Falls into LoadThroughVector.
.endproc

;; Goes on through <LoadVector>: to <Load>, unless a program has pointed the vector at its own code.
;; Commodore's listings name it LOAD (K64R1, K64R2, K64R3), the name of <KernalLoad>.
.proc LoadThroughVector
    jmp (LoadVector)
.endproc

;; <LoadVector>'s default: LOAD or VERIFY of the current file from the tape or the serial bus, into memory at
;; <LoadAddress> or at the file's own address.
;;
;; With secondary address 0 a program loads at <LoadAddress>, otherwise at the address it was saved from; on the tape, a
;; fixed program (<TAPE_PROGRAM_FIXED>) always does. VERIFY compares instead of storing, and a byte that differs sets
;; <STATUS_SECOND_PASS_ERROR> in <IoStatus>. The serial bus needs a name: it reads the file on channel 0
;; (<SECONDARY_LOAD>), its address first, then the bytes until EOI, asking again for a byte that times out, and STOP
;; ends it. The tape finds the first program whose name starts with the one given, or with no name the next program, and
;; reads it as one block; read errors are left in <IoStatus>.
;;
;; On the tape, an end-of-tape header ends the search as STOP does, carry set with no error and A = 5; and since
;; <Tape::FindHeader> loads <VerifyFlag> back into A, STOP during a VERIFY's search reports `FILE NOT FOUND`.
;; In: A = 0 to load, otherwise to verify, Device = the device, SecondaryAddress = 0 to load at <LoadAddress>,
;;   LoadAddress = where to load, FileName = the name, FileNameLength = its length
;; Out: carry = clear, X = the low byte of the address after the last byte loaded, Y = its high byte
;; Errors: carry = set, A = 9 for the keyboard, the screen or RS-232, or if <TapeBuffer> has been taken away, 8 for the
;;   serial bus with no name, 4 if the file is not found, 5 if a serial device does not answer, 16 if the tape's header
;;   could not be read, 0 after STOP
;; Also: NLOAD (K64R1, K64R2, K64R3)
.proc Load
    sta VerifyFlag
    lda #0
    sta IoStatus
    lda Device
    bne NotKeyboard

    ;; `ILLEGAL DEVICE NUMBER`: the keyboard or the screen.
    ;; Also: LD10 (K64R1, K64R2, K64R3)
    BadDevice:
    jmp Error::IllegalDevice

    ;; Not the keyboard: the screen can't load either, the tape and RS-232 go on at <Load::OnTape>, and the serial bus
    ;; needs a name.
    ;; Also: LD20 (K64R1, K64R2, K64R3)
    NotKeyboard:
    cmp #DEVICE_SCREEN
    beq BadDevice
    bcc OnTape
    ldy FileNameLength
    bne SerialDevice
    jmp Error::MissingFileName

    ;; The serial bus: the secondary address kept in X, SEARCHING, the file opened on channel 0, TALK, and the file's
    ;; first two bytes, its address; a read timeout on the first is `FILE NOT FOUND`.
    ;; Also: LD25 (K64R1, K64R2, K64R3)
    SerialDevice:
    ldx SecondaryAddress
    jsr PrintSearching
    lda #SECONDARY_LOAD
    sta SecondaryAddress
    jsr OpenSerialFile
    lda Device
    jsr Serial::Talk
    lda SecondaryAddress
    jsr Serial::SendTalkSecondary
    jsr Serial::ReceiveByte
    sta EndAddress
    lda IoStatus
    lsr a
    lsr a
    bcs NotFound                    ; the read timeout bit
    jsr Serial::ReceiveByte
    sta EndAddressHigh

    ; A secondary address other than 0 loads at the file's address, the one just read; 0 at <LoadAddress>.
    txa
    bne Loading
    lda LoadAddress
    sta EndAddress
    lda LoadAddress + 1
    sta EndAddressHigh

    ;; LOADING or VERIFYING.
    ;; Also: LD30 (K64R1, K64R2, K64R3)
    Loading:
    jsr PrintLoading

    ;; Each byte until EOI: the read timeout bit cleared, and STOP checked, which closes the file.
    ;; Also: LD40 (K64R1, K64R2, K64R3)
    NextByte:
    lda #<~STATUS_READ_TIMEOUT
    and IoStatus
    sta IoStatus
    jsr KernalTestStopKey
    bne Receive
    jmp Save::Break

    ;; A byte; one that timed out is asked for again. VERIFY compares it with memory, and sets
    ;; <STATUS_SECOND_PASS_ERROR> in <IoStatus> when it differs.
    ;; Also: LD45 (K64R1, K64R2, K64R3)
    Receive:
    jsr Serial::ReceiveByte
    tax
    lda IoStatus
    lsr a
    lsr a
    bcs NextByte                    ; the read timeout bit
    txa
    ldy VerifyFlag
    beq Store
    ldy #0
    cmp (EndAddress),y
    beq Advance
    lda #STATUS_SECOND_PASS_ERROR
    jsr ReadStatus::SetStatus
    .byte OPCODE_BIT                ; skips the store

    ;; Stores the byte (Y = 0, from <VerifyFlag>).
    ;; Also: LD50 (K64R1, K64R2, K64R3)
    Store:
    sta (EndAddress),y

    ;; On to the next address.
    ;; Also: LD60 (K64R1, K64R2, K64R3)
    Advance:
    inc EndAddress
    bne CheckEnd
    inc EndAddressHigh

    ;; Until the byte that came with EOI: then UNTALK, and the file's close command.
    ;; Also: LD64 (K64R1, K64R2, K64R3)
    CheckEnd:
    bit IoStatus
    bvc NextByte
    jsr Serial::Untalk
    jsr CloseSerialFile
    bcc Success                     ; always taken: CloseSerialFile returns carry clear

    ;; `FILE NOT FOUND`.
    ;; Also: LD90 (K64R1, K64R2, K64R3)
    NotFound:
    jmp Error::FileNotFound

    ;; Device 1 or 2: carry = its bit 0, so RS-232 (2) can't load, `ILLEGAL DEVICE NUMBER`.
    ;; Also: LD100 (K64R1, K64R2, K64R3)
    OnTape:
    lsr a
    bcs NotRs232
    jmp Error::IllegalDevice

    ;; The tape: `ILLEGAL DEVICE NUMBER` if <TapeBuffer> has been taken away.
    ;; Also: LD102 (K64R1, K64R2, K64R3)
    NotRs232:
    jsr Tape::BufferAddress
    bcs Buffer
    jmp Error::IllegalDevice

    ;; PRESS PLAY ON TAPE, then SEARCHING.
    ;; Also: LD104 (K64R1, K64R2, K64R3)
    Buffer:
    jsr Tape::WaitForPlay
    bcs Done
    jsr PrintSearching

    ;; The next header, by the name if there is one: the end of the tape and STOP return (as above), and any other
    ;; failure is `FILE NOT FOUND`.
    ;; Also: LD112 (K64R1, K64R2, K64R3)
    Search:
    lda FileNameLength
    beq AnyHeader
    jsr Tape::FindFile
    bcc HeaderFound
    beq Done
    bcs NotFound

    ;; No name: the next header of any kind.
    ;; Also: LD150 (K64R1, K64R2, K64R3)
    AnyHeader:
    jsr Tape::FindHeader
    beq Done
    bcs NotFound

    ;; A header, of type X: if it could not be read, carry set with A = <STATUS_SECOND_PASS_ERROR>; a data file's is
    ;; passed over.
    ;; Also: LD170 (K64R1, K64R2, K64R3)
    HeaderFound:
    lda IoStatus
    and #STATUS_SECOND_PASS_ERROR
    sec
    bne Done
    cpx #TAPE_PROGRAM
    beq Relocatable
    cpx #TAPE_PROGRAM_FIXED
    bne Search

    ;; A fixed program, or a secondary address other than 0: <LoadAddress> = the address it was saved from, the header's
    ;; bytes 1 and 2.
    ;; Also: LD177 (K64R1, K64R2, K64R3)
    Fixed:
    ldy #1
    lda (TapeBuffer),y
    sta LoadAddress
    iny
    lda (TapeBuffer),y
    sta LoadAddress + 1
    bcs SetEnd                      ; always taken: carry is set from the compare that matched

    ;; A relocatable program loads at <LoadAddress>, unless the secondary address asks for its own.
    ;; Also: LD178 (K64R1, K64R2, K64R3)
    Relocatable:
    lda SecondaryAddress
    bne Fixed

    ;; <EndAddress> = <LoadAddress> plus the program's length, the header's end address less its start, and
    ;; <Tape::LoadAddress> = <LoadAddress>; then LOADING or VERIFYING, and the program, as one block, through
    ;; <Tape::ReadBlock>.
    ;; Also: LD179 (K64R1, K64R2, K64R3)
    SetEnd:
    ldy #3
    lda (TapeBuffer),y
    ldy #1
    sbc (TapeBuffer),y
    tax
    ldy #4
    lda (TapeBuffer),y
    ldy #2
    sbc (TapeBuffer),y
    tay
    clc
    txa
    adc LoadAddress
    sta EndAddress
    tya
    adc LoadAddress + 1
    sta EndAddressHigh
    lda LoadAddress
    sta Tape::LoadAddress
    lda LoadAddress + 1
    sta Tape::LoadAddressHigh
    jsr PrintLoading
    jsr Tape::ReadBlock
    .byte OPCODE_BIT_ZERO_PAGE      ; skips the CLC: carry as Tape::ReadBlock left it, set after STOP

    ;; Carry clear; X and Y = the address after the last byte.
    ;; Also: LD180 (K64R1, K64R2, K64R3)
    Success:
    clc
    ldx EndAddress
    ldy EndAddressHigh

    ;; Returns.
    ;; Also: LD190 (K64R1, K64R2, K64R3)
    Done:
    rts
.endproc

;; Prints SEARCHING, and FOR and the file name when there is one, if <MessageMode> lets the control messages through.
;; In: FileName = the name, FileNameLength = its length
;; Keeps: X
;; Entry:
;;   PrintName = prints the file name, if there is one, whatever <MessageMode> says (<PrintSaving> comes here)
;; Also: LUKING (K64R1, K64R2, K64R3)
.proc PrintSearching
    lda MessageMode
    bpl Done
    ldy #SearchingMessage - Messages
    jsr PrintControlMessage::Always
    lda FileNameLength
    beq Done
    ldy #ForMessage - Messages
    jsr PrintControlMessage::Always

    ;; Prints the file name, if there is one, whatever <MessageMode> says (<PrintSaving> comes here).
    ;; Also: OUTFN (K64R1, K64R2, K64R3)
    PrintName:
    ldy FileNameLength
    beq Done
    ldy #0

    ;; Each character, through <KernalCharacterOut>.
    ;; Also: LD110 (K64R1, K64R2, K64R3)
    NextCharacter:
    lda (FileName),y
    jsr KernalCharacterOut
    iny
    cpy FileNameLength
    bne NextCharacter

    ;; Returns.
    ;; Also: LD115 (K64R1, K64R2, K64R3)
    Done:
    rts
.endproc

;; Prints LOADING, or VERIFYING when <VerifyFlag> is set, if <MessageMode> lets the control messages through.
;; In: VerifyFlag = 0 for LOAD
;; Out: carry = clear
;; Keeps: X
;; Also: LODING (K64R1, K64R2, K64R3)
.proc PrintLoading
    ldy #LoadingMessage - Messages
    lda VerifyFlag
    beq Print
    ldy #VerifyingMessage - Messages

    ;; Prints the message in Y through <PrintControlMessage>.
    ;; Also: LD410 (K64R1, K64R2, K64R3)
    Print:
    jmp PrintControlMessage
.endproc

;; The jump table's SAVE, at $FFD8: the memory from the address the zero-page pointer at A holds up to X and Y. It
;; sets <Tape::LoadAddress> and <EndAddress>, and falls into <SaveThroughVector>.
;; *Mapping the Commodore 64* names it SAVE (M64, M64C), the name of <KernalSave>.
;; In: A = the zero-page address of a pointer to the first byte, X = the low byte of the address after the last byte,
;;   Y = its high byte
;; Also: SAVESP (K64R1, K64R2, K64R3)
.proc SaveRange
    stx EndAddress
    sty EndAddressHigh
    tax
    lda $00,x                       ; the pointer's low byte
    sta Tape::LoadAddress
    lda $01,x                       ; and its high byte
    sta Tape::LoadAddressHigh
    ; Falls into SaveThroughVector.
.endproc

;; Goes on through <SaveVector>: to <Save>, unless a program has pointed the vector at its own code.
;; Commodore's listings name it SAVE (K64R1, K64R2, K64R3), the name of <KernalSave>.
.proc SaveThroughVector
    jmp (SaveVector)
.endproc

;; <SaveVector>'s default: saves the memory from <Tape::LoadAddress> up to <EndAddress> as the current file, to the tape
;; or the serial bus.
;;
;; The serial bus needs a name: the file is opened on channel 1 (<SECONDARY_SAVE>) and gets the start address, then
;; the bytes; STOP closes it. The tape is <SaveToTape>'s.
;; In: Tape::LoadAddress = the first byte, EndAddress = the address after the last, Device = the device,
;;   SecondaryAddress = for the tape, <SECONDARY_TAPE_FIXED> and <SECONDARY_TAPE_END>, FileName = the name,
;;   FileNameLength = its length
;; Out: carry = clear
;; Errors: carry = set, A = 9 for the keyboard, the screen or RS-232, or if <TapeBuffer> has been taken away, 8 for the
;;   serial bus with no name, 5 if a serial device does not answer, 0 after STOP
;; Entry:
;;   BadDevice = ILLEGAL DEVICE NUMBER (<SaveToTape> comes here when <TapeBuffer> has been taken away)
;;   Break = STOP: closes the serial file and returns A = 0, carry set (<Load> comes here too)
;; Also: NSAVE (K64R1, K64R2, K64R3)
.proc Save
    lda Device
    bne NotKeyboard

    ;; `ILLEGAL DEVICE NUMBER`: the keyboard or the screen.
    ;; Also: SV10 (K64R1, K64R2, K64R3)
    BadDevice:
    jmp Error::IllegalDevice

    ;; Not the keyboard: the screen can't be saved to either, the tape and RS-232 are <SaveToTape>'s, and the serial bus
    ;; uses channel 1 and needs a name.
    ;; Also: SV20 (K64R1, K64R2, K64R3)
    NotKeyboard:
    cmp #DEVICE_SCREEN
    beq BadDevice
    bcc SaveToTape
    lda #SECONDARY_SAVE
    sta SecondaryAddress
    ldy FileNameLength
    bne SerialDevice
    jmp Error::MissingFileName

    ;; The serial bus: the file opened, SAVING, LISTEN on channel 1, and the start address's two bytes first.
    ;; Also: SV25 (K64R1, K64R2, K64R3)
    SerialDevice:
    jsr OpenSerialFile
    jsr PrintSaving
    lda Device
    jsr Serial::Listen
    lda SecondaryAddress
    jsr Serial::SendSecondary
    ldy #0
    jsr Tape::ResetAddress
    lda StartAddress
    jsr Serial::SendByte
    lda StartAddressHigh
    jsr Serial::SendByte

    ;; Each byte up to <EndAddress>, with STOP checked after each.
    ;; Also: SV30 (K64R1, K64R2, K64R3)
    NextByte:
    jsr Tape::CompareAddresses
    bcs Unlisten
    lda (StartAddress),y
    jsr Serial::SendByte
    jsr KernalTestStopKey
    bne Advance

    ;; STOP: closes the file; A = 0, carry set (<Load> comes here too).
    ;; Also: BREAK (K64R1, K64R2, K64R3)
    Break:
    jsr CloseSerialFile
    lda #0
    sec
    rts

    ;; On to the next address (only a wrap to $0000 falls through).
    ;; Also: SV40 (K64R1, K64R2, K64R3)
    Advance:
    jsr Tape::NextAddress
    bne NextByte

    ;; UNLISTEN, which sends the last byte with EOI, then falls into <CloseSerialFile>.
    ;; Also: SV50 (K64R1, K64R2, K64R3)
    Unlisten:
    jsr Serial::Unlisten
    ; Falls into CloseSerialFile.
.endproc

;; Sends a serial file's close command: LISTEN, the secondary address with <SECONDARY_CLOSE>, UNLISTEN. A file with no
;; secondary address gets nothing.
;; In: Device = the device, SecondaryAddress = with <SECONDARY_DATA> added
;; Out: carry = clear
;; Keeps: X, Y
;; Entry:
;;   Unlisten = UNLISTEN, and carry clear (<OpenSerialFile> ends here)
;; Also: CLSEI (K64R1, K64R2, K64R3)
.proc CloseSerialFile
    bit SecondaryAddress
    bmi Done
    lda Device
    jsr Serial::Listen

    ; The close command: the bit that tells an open command from a close cleared (it is already clear in a secondary
    ; address OPEN stored), then the close command's bits.
    lda SecondaryAddress
    and #<~(SECONDARY_OPEN ^ SECONDARY_CLOSE)
    ora #SECONDARY_CLOSE
    jsr Serial::SendSecondary

    ;; UNLISTEN (<OpenSerialFile> ends here).
    ;; Also: CUNLSN (K64R1, K64R2, K64R3)
    Unlisten:
    jsr Serial::Unlisten

    ;; Carry clear.
    ;; Also: CLSEI2 (K64R1, K64R2, K64R3)
    Done:
    clc
    rts
.endproc

;; <Save>'s tape half: RS-232 can't save; RECORD and PLAY, SAVING, a program header, the program as a block, and an
;; end-of-tape header after it when the secondary address has <SECONDARY_TAPE_END>.
;;
;; The header is a relocatable program's (<TAPE_PROGRAM>), or a fixed one's (<TAPE_PROGRAM_FIXED>) when the secondary
;; address has <SECONDARY_TAPE_FIXED>.
;; In: A = the device, 1 or 2, SecondaryAddress = the secondary address as SETLFS set it
;; Out: carry = clear
;; Errors: carry = set, A = 9 for RS-232, or if <TapeBuffer> has been taken away, 0 after STOP
;; Entry:
;;   Done = returns (<PrintSaving> comes here with the messages off)
;; Also: SV100 (K64R1, K64R2, K64R3)
.proc SaveToTape
    lsr a
    bcs NotRs232
    jmp Error::IllegalDevice

    ;; The tape (device 1, carry set by its bit 0): `ILLEGAL DEVICE NUMBER` if <TapeBuffer> has been taken away; then
    ;; PRESS RECORD & PLAY ON TAPE, and SAVING.
    ;; Also: SV102 (K64R1, K64R2, K64R3)
    NotRs232:
    jsr Tape::BufferAddress
    bcc Save::BadDevice
    jsr Tape::WaitForRecord
    bcs Done
    jsr PrintSaving

    ;; The header's type in X: a fixed program's if the secondary address asks for one, otherwise a relocatable one's.
    ;; Also: SV105 (K64R1, K64R2, K64R3)
    ChooseHeader:
    ldx #TAPE_PROGRAM_FIXED
    lda SecondaryAddress
    and #SECONDARY_TAPE_FIXED
    bne WriteHeader
    ldx #TAPE_PROGRAM

    ;; The header, then the program; then the end-of-tape header if it is asked for.
    ;; Also: SV106 (K64R1, K64R2, K64R3)
    WriteHeader:
    txa
    jsr Tape::WriteHeader
    bcs Done
    jsr Tape::WriteBlock
    bcs Done
    lda SecondaryAddress
    and #SECONDARY_TAPE_END
    beq Success
    lda #TAPE_END_OF_TAPE
    jsr Tape::WriteHeader
    .byte OPCODE_BIT_ZERO_PAGE      ; skips the CLC: carry as Tape::WriteHeader left it

    ;; Carry clear.
    ;; Also: SV110 (K64R1, K64R2, K64R3)
    Success:
    clc

    ;; Returns (<PrintSaving> comes here with the messages off).
    ;; Also: SV115 (K64R1, K64R2, K64R3)
    Done:
    rts
.endproc

;; Prints SAVING and the file name, if <MessageMode> lets the control messages through.
;; In: FileName = the name, FileNameLength = its length
;; Keeps: X
;; Also: SAVING (K64R1, K64R2, K64R3)
.proc PrintSaving
    lda MessageMode
    bpl SaveToTape::Done
    ldy #SavingMessage - Messages
    jsr PrintControlMessage::Always
    jmp PrintSearching::PrintName
.endproc

.endscope

; The jiffy clock, <JiffyClock>: three bytes that the IRQ, timed by CIA 1's timer A, counts up 60 times a second, a
; jiffy each time, which BASIC reads as TI and TI$. (901227-01 sets the timer for a 1 MHz clock, so its jiffies come
; about 61.4 times a second on an NTSC machine and 59.1 on a PAL one; 901227-02 and -03 set it for each standard's
; clock.)
.scope Clock continued

;; A day's jiffies, 24 hours of 60 a second: 5,184,000.
JIFFIES_PER_DAY = 24 * 60 * 60 * 60

;; The count <Tick> sets the clock back to 0 at: one past <JIFFIES_PER_DAY>, so for one jiffy the clock reads a whole
;; day before it starts again.
CLOCK_WRAP = JIFFIES_PER_DAY + 1

;; <KeyboardColumns> with columns 1 and 6 driven low: the columns of the left SHIFT key (row 7) and the right one (row
;; 4).
SHIFT_KEY_COLUMNS = <~(1 << 1 | 1 << 6)

;; Counts a jiffy on <JiffyClock>, setting the clock back to 0 at <CLOCK_WRAP>, and copies the keyboard's rows for
;; column 7 into <StopKeyRow> for the STOP test, unless STOP is down with a key of the SHIFT keys' columns.
;;
;; The IRQ calls it every jiffy, through the jump table at $FFEA, before the keyboard scan, which leaves column 7
;; selected in <KeyboardColumns>. With STOP down, it selects the SHIFT keys' columns instead and reads the rows: any key
;; down there, not only a SHIFT, leaves <StopKeyRow> as it was, so that SHIFT with STOP (RUN) isn't taken for STOP. It
;; then puts back in <KeyboardColumns> the rows it read for column 7, which is column 7's selection, $7F, only when STOP
;; is the one key of that column down; with another one too (CTRL, the Commodore key, Q, 1, 2, the space bar or the left
;; arrow) it selects that key's column as well, until the next scan sets <KeyboardColumns> again.
;; Commodore's listings and *Mapping the Commodore 64* name it UDTIM (K64R1, K64R2, K64R3, M64, M64C), the name of
;; <KernalTickClock>.
;; Out: A = the keyboard's rows for column 7
;; Keeps: Y
;; Entry:
;;   ReadStopRow = reads the STOP key's column into <StopKeyRow>, without counting a jiffy (the NMI, for RESTORE, and
;;     the tape's wait for the end of an operation come here)
.proc Tick
    ldx #0

    ;; One jiffy more on the clock.
    ;; Also: UD20 (K64R1, K64R2, K64R3)
    Count:
    inc JiffyClock + 2
    bne CheckWrap
    inc JiffyClock + 1
    bne CheckWrap
    inc JiffyClock

    ;; At <CLOCK_WRAP>, back to 0: the clock, less the count, without a borrow.
    ;; Also: UD30 (K64R1, K64R2, K64R3)
    CheckWrap:
    sec
    lda JiffyClock + 2
    sbc #<CLOCK_WRAP
    lda JiffyClock + 1
    sbc #<(CLOCK_WRAP >> 8)
    lda JiffyClock
    sbc #<(CLOCK_WRAP >> 16)
    bcc ReadStopRow
    stx JiffyClock
    stx JiffyClock + 1
    stx JiffyClock + 2

    ;; Reads <KeyboardRows> until two reads agree; bit 7 set means STOP is up, and the rows go to <StopKeyRow>.
    ;; Also: UD60 (K64R1, K64R2, K64R3)
    ReadStopRow:
    lda KeyboardRows
    cmp KeyboardRows
    bne ReadStopRow
    tax
    bmi StoreRow

    ; STOP is down: the SHIFT keys' columns selected.
    ldx #SHIFT_KEY_COLUMNS
    stx KeyboardColumns

    ;; Reads <KeyboardRows> until two reads agree; then <KeyboardColumns> gets column 7's rows back, and any key down
    ;; leaves <StopKeyRow> alone.
    ;; Also: UD70 (K64R1, K64R2, K64R3)
    ReadShiftRows:
    ldx KeyboardRows
    cpx KeyboardRows
    bne ReadShiftRows
    sta KeyboardColumns
    inx
    bne Done

    ;; <StopKeyRow> = the rows for column 7.
    ;; Also: UD80 (K64R1, K64R2, K64R3)
    StoreRow:
    sta StopKeyRow

    ;; Returns.
    ;; Also: UD90 (K64R1, K64R2, K64R3)
    Done:
    rts
.endproc

;; Reads the jiffy clock into A, X and Y, lowest byte first, with interrupts off so the IRQ can't count between the
;; bytes; it falls into <Set>, which stores the same bytes back and turns interrupts on.
;;
;; So it returns with interrupts on, even if they were off when it was called. The jump table's RDTIM, at $FFDE,
;; comes here.
;; Commodore's listings and *Mapping the Commodore 64* name it RDTIM (K64R1, K64R2, K64R3, M64, M64C), the name of
;; <KernalReadClock>.
;; Out: A = the lowest byte, X = the middle byte, Y = the highest, interrupt = clear
.proc Read
    sei
    lda JiffyClock + 2
    ldx JiffyClock + 1
    ldy JiffyClock
    ; Falls into Set.
.endproc

;; Sets the jiffy clock from A, X and Y, lowest byte first, with interrupts off meanwhile; it returns with them on.
;; The jump table's SETTIM, at $FFDB, comes here.
;; Commodore's listings and *Mapping the Commodore 64* name it SETTIM (K64R1, K64R2, K64R3, M64, M64C), the name of
;; <KernalSetClock>.
;; In: A = the lowest byte, X = the middle byte, Y = the highest
;; Out: interrupt = clear
;; Keeps: A, X, Y
.proc Set
    sei
    sta JiffyClock + 2
    stx JiffyClock + 1
    sty JiffyClock
    cli
    rts
.endproc

.endscope

; The channels go on: the STOP test and the errors.
.scope Channels continued

;; <TestStopKeyVector>'s default, STOP: whether STOP was down at the last jiffy, from <StopKeyRow>. If it was, the
;; channels are reset (<KernalResetChannels>) and the keyboard buffer emptied.
;; *Mapping the Commodore 64* names it STOP (M64, M64C), the name of <KernalTestStopKey>.
;; Out: zero = set if STOP is down, A = <StopKeyRow> if it isn't, 0 if it is
;; Keeps: Y
;; Also: NSTOP (K64R1, K64R2, K64R3)
.proc TestStopKey
    lda StopKeyRow
    cmp #STOP_KEY_DOWN
    bne Done

    ; STOP: the channels reset, which leaves A = 0, and the keyboard buffer emptied with it.
    php
    jsr KernalResetChannels
    sta KeyboardBufferCount
    plp

    ;; Returns.
    ;; Also: STOP2 (K64R1, K64R2, K64R3)
    Done:
    rts
.endproc

;; The kernal's errors: each entry loads its number (one of the KERNAL_ERROR_* constants) and skips the entries after it
;; with <OPCODE_BIT>, so all of them reach the same end: the channels reset (<KernalResetChannels>), I/O ERROR # and the
;; number printed if <MessageMode>'s bit 6 lets the error messages through, and A = the number with carry set.
;;
;; A routine jumps to its error, so the error returns to that routine's caller.
;; Out: A = the error number, carry = set
;; Entry:
;;   TooManyFiles = error 1, `TOO MANY FILES`, at the start
;;   FileOpen = error 2, `FILE OPEN`
;;   FileNotOpen = error 3, `FILE NOT OPEN`
;;   FileNotFound = error 4, `FILE NOT FOUND`
;;   DeviceNotPresent = error 5, `DEVICE NOT PRESENT`
;;   NotInputFile = error 6, `NOT INPUT FILE`
;;   NotOutputFile = error 7, `NOT OUTPUT FILE`
;;   MissingFileName = error 8, `MISSING FILE NAME`
;;   IllegalDevice = error 9, `ILLEGAL DEVICE NUMBER`, which every error goes on from
.proc Error
    ;; `TOO MANY FILES`, error 1: OPEN with ten files open. <Error> itself starts here.
    ;; Also: ERROR1 (K64R1, K64R2, K64R3)
    TooManyFiles:
    lda #KERNAL_ERROR_TOO_MANY_FILES
    .byte OPCODE_BIT                ; skips the next LDA

    ;; `FILE OPEN`, error 2: OPEN of a logical file that is open already.
    ;; Also: ERROR2 (K64R1, K64R2, K64R3)
    FileOpen:
    lda #KERNAL_ERROR_FILE_OPEN
    .byte OPCODE_BIT                ; skips the next LDA

    ;; `FILE NOT OPEN`, error 3: CHKIN or CHKOUT of a logical file that isn't open.
    ;; Also: ERROR3 (K64R1, K64R2, K64R3)
    FileNotOpen:
    lda #KERNAL_ERROR_FILE_NOT_OPEN
    .byte OPCODE_BIT                ; skips the next LDA

    ;; `FILE NOT FOUND`, error 4: LOAD or OPEN found no such file.
    ;; Also: ERROR4 (K64R1, K64R2, K64R3)
    FileNotFound:
    lda #KERNAL_ERROR_FILE_NOT_FOUND
    .byte OPCODE_BIT                ; skips the next LDA

    ;; `DEVICE NOT PRESENT`, error 5: nothing answered on the serial bus.
    ;; Also: ERROR5 (K64R1, K64R2, K64R3)
    DeviceNotPresent:
    lda #KERNAL_ERROR_DEVICE_NOT_PRESENT
    .byte OPCODE_BIT                ; skips the next LDA

    ;; `NOT INPUT FILE`, error 6: CHKIN of a tape file being written, or OPEN of logical file 0.
    ;; Also: ERROR6 (K64R1, K64R2, K64R3)
    NotInputFile:
    lda #KERNAL_ERROR_NOT_INPUT_FILE
    .byte OPCODE_BIT                ; skips the next LDA

    ;; `NOT OUTPUT FILE`, error 7: CHKOUT of the keyboard or of a tape file being read.
    ;; Also: ERROR7 (K64R1, K64R2, K64R3)
    NotOutputFile:
    lda #KERNAL_ERROR_NOT_OUTPUT_FILE
    .byte OPCODE_BIT                ; skips the next LDA

    ;; `MISSING FILE NAME`, error 8: LOAD or SAVE on the serial bus with no name.
    ;; Also: ERROR8 (K64R1, K64R2, K64R3)
    MissingFileName:
    lda #KERNAL_ERROR_MISSING_FILE_NAME
    .byte OPCODE_BIT                ; skips the next LDA

    ;; `ILLEGAL DEVICE NUMBER`, error 9: LOAD or SAVE on the keyboard, the screen or RS-232, or the tape with its buffer
    ;; taken away. Every error goes on from here: the channels reset, I/O ERROR # and the number printed if the error
    ;; messages are on, and A = the number with carry set.
    ;; Also: ERROR9 (K64R1, K64R2, K64R3)
    IllegalDevice:
    lda #KERNAL_ERROR_ILLEGAL_DEVICE

    ; Every error: the number kept, and the channels reset.
    pha
    jsr KernalResetChannels

    ; I/O ERROR # and the number, as a digit, if <MessageMode>'s bit 6 lets the error messages through.
    ldy #Messages - Messages
    bit MessageMode
    bvc Return
    jsr PrintControlMessage::Always
    pla
    pha
    ora #'0'
    jsr KernalCharacterOut

    ;; A = the error number, carry set.
    ;; Also: EREXIT (K64R1, K64R2, K64R3)
    Return:
    pla
    sec
    rts
.endproc

.endscope
