; retrocore: style=strict
; COMMODORE 64 KERNAL: THE TAPE ($F72C-$FCE1)
;
; How the kernal records on the Datasette. The tape holds a square wave: the write line (bit 3 of the 6510's port,
; <ProcessorPort>) is toggled at the end of each half of a pulse, timed by CIA 1's timer B, and the read line (CIA 1's
; FLAG input) interrupts once a pulse, at its falling edge; timer B, started again at each edge, measures the pulse, and
; timer A gives up on a bit that is overdue. The cassette's sense line is the port's bit 4 and its motor the port's bit
; 5 (low runs it). A pulse, one cycle of the wave, is short, long or a marker (longer still). A bit is two pulses, its
; dipole: a 0 is a short then a long, a 1 a long then a short. A byte is a marker followed by a long, its eight bits
; from bit 0, and a parity bit that makes the number of 1s odd. A block is a leader of short pulses, nine countdown
; bytes ($89 down to $81 in the first copy, $09 to $01 in the second), the data, a checksum byte (the exclusive or of
; the data), one more marker to end it and a trailer of 80 short pulses. Every block is written twice, the second copy
; straight after the first's trailer, so a byte the first copy got wrong can be taken from the second.
;
; A file is a header block, the tape buffer with the file's type, addresses and name, then the data: a program's
; memory as one block, or a data file's buffers, one block each.
;
; The format and most of the code are the VIC-20's. What the 64 changes: the CIA's timers and interrupt flags in
; place of the VIAs', the 6510's port for the motor, sense and write lines, the screen blanked while the tape runs
; (so that the VIC-II, which stops the processor on some raster lines, does not upset the timing), and the jiffy
; clock stopped meanwhile.

.scope Tape continued

; The header's layout in the tape buffer.

;; Where a header's file name starts in the tape buffer: after its type (byte 0) and its start and end addresses
;; (bytes 1 to 4).
HEADER_NAME = 5

;; How many characters of a header's name FOUND prints: the name a file was saved with can be longer, padded with
;; spaces to the buffer's end.
FOUND_NAME_LENGTH = 16

; Writing: the leaders and the pulses' lengths.

;; A header's leader, in <Tape::ShortCountHigh>'s counts: 106 times about 256 short pulses, to bring the tape up to
;; speed before a file.
HEADER_LEADER = $69

;; A data block's leader, in <Tape::ShortCountHigh>'s counts: 21 times about 256 short pulses.
DATA_LEADER = 20

;; The short pulses after each copy of a block, its trailer; the second copy's countdown follows straight on.
TRAILER_LENGTH = 80

;; How many countdown bytes come before a block's data, 9 down to 1.
COUNTDOWN_LENGTH = 9

;; Every block is written twice; <Tape::BlockCount> counts the copies down from this.
BLOCK_COPIES = 2

;; The bit set in the first copy's countdown bytes and clear in the second's, so that a reader can tell them apart.
FIRST_COPY = $80

;; Half a short pulse: timer B's count, to which the interrupt's own time adds.
SHORT_HALF = 96

;; Half a long pulse: timer B's count.
LONG_HALF = 176

;; Half a marker pulse, the longest: timer B's count.
MARKER_HALF = 256 + 16

;; Half a leader's short pulse: timer B's count. It is larger than <SHORT_HALF>, presumably because <WriteLeader>
;; runs fewer instructions before it sets the timer than <WriteData> does, so the two come out about the same length.
LEADER_HALF = 120

; Reading: the pulses' lengths, in units of 4 cycles, and the timeouts.

;; A pulse no longer than this (plus <Tape::TimeCorrection>) is noise, and is not counted.
NOISE_LIMIT = 60

;; From the noise limit to the longest short pulse; each limit adds <Tape::TimeCorrection> once more.
SHORT_STEP = 48

;; From the longest short pulse to the longest long one.
LONG_STEP = 38

;; From the longest long pulse to the longest marker; a pulse longer still is an error.
MARKER_STEP = 44

;; How far below its limit a short or a long pulse's ideal length is: <Tape::TimingAdjust> adds up each pulse's distance
;; from its ideal.
IDEAL_MARGIN = 19

;; The short pulses (more than long ones) since the last byte that make block sync: a leader.
SYNC_SHORTS = 16

;; Timer A's time after a data bit's last edge, for <SetTimeout>: a little longer than the next bit takes.
BIT_TIMEOUT = 218

;; Timer A's time after the parity bit's last edge, for <SetTimeout>.
PARITY_TIMEOUT = 166

;; The base of timer A's time after a marker, for <SetTimeout>: the marker's own length is taken off it.
MARKER_TIMEOUT = 147

;; <Tape::FirstPassErrors> must be at most this for another bad byte's address to be logged: 31 addresses of two bytes,
;; <Tape::BadBytes> to $013D.
BAD_BYTES_LIMIT = 61

;; <SetTimeout> reads timer B only once its low byte is at least this, so that the high byte it reads next goes with
;; it.
TIMER_ROLLOVER_MARGIN = 22

;; Timer B is started again from $FFFF at each edge, so the count it has gone down by is the pulse's length.
PULSE_TIMER_START = $FF

;; <Tape::ReadMode>'s bit 7: passing over bytes until the next leader.
READ_IGNORE = $80

;; <Tape::ReadMode>'s bit 6: storing (or verifying) the block's data.
READ_LOADING = $40

;; A countdown byte's count, 9 to 1, in its low bits; <Tape::ReadMode> counts the rest of the countdown in the same
;; bits.
COUNTDOWN_COUNT = $0F

; The interrupt handlers, numbered for <SetIrqVector> as their places in <Tape::InterruptHandlers>, from 8.

;; <WriteLeader>, the leader's and trailer's handler.
LEADER_HANDLER = 8

;; <WriteData>, the data's handler.
DATA_HANDLER = 10

;; <ReadInterrupt>, the read's handler.
READ_HANDLER = 14

; CIA 1, whose timers and FLAG input the tape uses.

; The 6510's port and the VIC-II.

;; The 6510's port lines, bits 0-5; bits 6 and 7 of <ProcessorPort> have none.
PORT_LINES = %00111111

;; The port's bit 3, the cassette's write line.
WRITE_LINE = %00001000

;; The port's bit 4, the cassette's sense line: low while one of the Datasette's keys is down.
CASSETTE_SENSE = %00010000

;; The port's bit 5, the cassette motor's line: set, the motor stops; clear, it runs.
MOTOR_OFF = %00100000

;; <Run>'s delay for the motor's start: this many passes of this many loops, about a third of a second.
MOTOR_DELAY = $FF

;; The VIC-II's control register 1 ($D011), whose bit 4 shows the screen.
VicControl = VicRegisters + 17

;; <VicControl>'s bit 4: clear, the screen is the border's colour and the VIC-II stops taking the processor's cycles
;; to fetch characters.
SCREEN_VISIBLE = %00010000

;; <StopKeyRow>'s value while none of the keys in the STOP key's row is down.
ROW_NO_KEYS = $FF

; The tape's names for shared bytes.

;; Reading: the bit's first pulse, 0 for a short and 1 for a long, to compare with the second (<Editor::Character>).
FirstPulse = Editor::Character

;; Writing: the exclusive or of the block's bytes so far, written after them as the checksum (<Editor::Character>).
WriteChecksum = Editor::Character

;; Writing: bit 7 set once the block's last byte, its checksum, is written, so that the next marker ends the block
;; (<Tape::ByteErrors>, the read's errors for a byte).
BlockEnding = Tape::ByteErrors

;; Reading: the pulse's length, in units of 4 cycles, while <ReadInterrupt> classifies it (<Tape::Temporary>).
PulseLength = Tape::Temporary

;; Reads blocks until a header: a program's, a fixed program's or a data file's, or the end of the tape. With messages
;; on, prints FOUND and the first 16 characters of the header's name, then pauses.
;;
;; Every block is read as a load, whatever <VerifyFlag> says, and <VerifyFlag> is put back after each. Data blocks, and
;; blocks of any other type, are passed over.
;;
;; The pause, after the name, waits for a key in the STOP key's row (STOP, the space bar, C=, CTRL, Q, 1, 2 or the left
;; arrow), as the jiffy interrupt reads that row into <StopKeyRow>. In 901227-01 it has no end without one; 901227-02
;; and -03 also end it when the jiffy clock's middle byte has gone three steps on (in their patch at $E4E0), after about
;; 8.5 to 12.8 seconds.
;; In: TapeBuffer = the tape buffer
;; Out: carry = clear, X = the header's type (<TAPE_PROGRAM>, <TAPE_PROGRAM_FIXED> or <TAPE_DATA_HEADER>), the header in
;;   the tape buffer
;; Errors: carry = set at the end of the tape (A = <TAPE_END_OF_TAPE>) or for STOP (A = <VerifyFlag>, 0 or 1)
;; Keeps: VerifyFlag
;; Also: FAH (K64R1, K64R2, K64R3)
.proc FindHeader
    ; The next block, as a load: a header is never verified.
    lda VerifyFlag
    pha
    jsr ReadHeader
    pla
    sta VerifyFlag
    bcs Done

    ; Its first byte is its type.
    ldy #0
    lda (TapeBuffer),y
    cmp #TAPE_END_OF_TAPE
    beq Done                        ; carry set by the equal compare
    cmp #TAPE_PROGRAM
    beq Found
    cmp #TAPE_PROGRAM_FIXED
    beq Found
    cmp #TAPE_DATA_HEADER
    bne FindHeader

;; A header: X = its type; FOUND and its name, when <MessageMode> lets the control messages through.
;; Also: FAH50 (K64R1, K64R2, K64R3)
Found:
    tax
    bit MessageMode
    bpl Success
    ldy #Channels::FoundMessage - Channels::Messages
    jsr Channels::PrintControlMessage::Always
    ldy #HEADER_NAME

;; Prints the header's first 16 characters of name.
;; Also: FAH55 (K64R1, K64R2, K64R3)
PrintName:
    lda (TapeBuffer),y
    jsr KernalCharacterOut
    iny
    cpy #HEADER_NAME + FOUND_NAME_LENGTH
    bne PrintName

;; The pause after the name: until a key in the STOP key's row is down, or (901227-02 and -03) the time is up.
;; Also: FAH56 (K64R1, K64R2, K64R3)
Pause:
.if REVISION = 1
    ; 901227-01 waits for the key however long it takes.
    lda StopKeyRow
    cmp #ROW_NO_KEYS
    beq Pause
.endif
.if REVISION >= 2
    ; 901227-02 and -03 wait in the patch area for the key or the clock's middle byte. The carry the name's last
    ; compare left set adds one to the patch's 2, so the wait is three steps of the byte; the nop keeps 901227-01's
    ; length.
    lda JiffyClock + 1
    jsr Tape::WaitForKeyOrTimeout
    nop
.endif

;; Returns carry clear, for a header.
;; Also: FAH45 (K64R1, K64R2, K64R3)
Success:
    clc
    dey

;; Returns.
;; Also: FAH40 (K64R1, K64R2, K64R3)
Done:
    rts
.endproc

;; Writes a header of type A: the tape buffer filled with the type, the start and end addresses and the file name,
;; padded with spaces, written as a block with a long leader. <Tape::LoadAddress> and <EndAddress> are the file's
;; addresses on entry and again on return; the block is written from the buffer meanwhile.
;;
;; When <TapeBuffer> no longer points at a buffer (<BufferAddress>), nothing is written, and carry comes back clear.
;; In: A = the header's type, Tape::LoadAddress = the file's start, EndAddress = its end, FileName = the name,
;;   FileNameLength = its length, TapeBuffer = the tape buffer
;; Out: carry = clear, A = 0 (the type when there is no buffer)
;; Errors: carry = set if STOP was pressed (A = 0)
;; Keeps: Tape::LoadAddress, Tape::LoadAddressHigh, EndAddress, EndAddressHigh
;; Also: TAPEH (K64R1, K64R2, K64R3)
.proc WriteHeader
    sta Temporary1
    jsr BufferAddress
    bcc Done

    ; The file's addresses are kept on the stack while the buffer's are in their place.
    lda Tape::LoadAddressHigh
    pha
    lda Tape::LoadAddress
    pha
    lda EndAddressHigh
    pha
    lda EndAddress
    pha
    ldy #TAPE_BUFFER_SIZE - 1
    lda #' '

;; Fills the buffer with spaces, from its end down to byte 1.
;; Also: BLNK2 (K64R1, K64R2, K64R3)
Blank:
    sta (TapeBuffer),y
    dey
    bne Blank

    ; The type, then the start and end addresses.
    lda Temporary1
    sta (TapeBuffer),y
    iny
    lda Tape::LoadAddress
    sta (TapeBuffer),y
    iny
    lda Tape::LoadAddressHigh
    sta (TapeBuffer),y
    iny
    lda EndAddress
    sta (TapeBuffer),y
    iny
    lda EndAddressHigh
    sta (TapeBuffer),y
    iny
    sty Tape::Temporary2
    ldy #0
    sty Temporary1

;; Copies the file name after the addresses: <Temporary1> indexes the name, <Tape::Temporary2> the buffer.
;; Also: TH20 (K64R1, K64R2, K64R3)
CopyName:
    ldy Temporary1
    cpy FileNameLength
    beq Write
    lda (FileName),y
    ldy Tape::Temporary2
    sta (TapeBuffer),y
    inc Temporary1
    inc Tape::Temporary2
    bne CopyName

;; Writes the buffer as a block, with the header's long leader, then puts the file's addresses back.
;; Also: TH30 (K64R1, K64R2, K64R3)
Write:
    jsr BufferBounds
    lda #HEADER_LEADER
    sta Tape::ShortCountHigh
    jsr WriteBlock::WithLeader
    tay
    pla
    sta EndAddress
    pla
    sta EndAddressHigh
    pla
    sta Tape::LoadAddress
    pla
    sta Tape::LoadAddressHigh
    tya

;; Returns.
;; Also: TH40 (K64R1, K64R2, K64R3)
Done:
    rts
.endproc

;; Loads the tape buffer's address, and checks that there is one: a <TapeBuffer> whose high byte is 0 or 1 (in zero page
;; or the stack) means a program has taken the buffer away, and the tape routines then do nothing.
;; In: TapeBuffer = the tape buffer
;; Out: X = its low byte, Y = its high byte, carry = clear if the buffer has been taken away
;; Keeps: A
;; Also: ZZZ (K64R1, K64R2, K64R3)
.proc BufferAddress
    ldx TapeBuffer
    ldy TapeBuffer + 1
    cpy #>InputBuffer
    rts
.endproc

;; Sets <Tape::LoadAddress> and <EndAddress> to the tape buffer's start and its end (plus one), to read or write the
;; buffer as a block.
;; In: TapeBuffer = the tape buffer
;; Out: Tape::LoadAddress = the buffer's start, EndAddress = its end, X = its low byte, Y = its high byte
;; Also: LDAD1 (K64R1, K64R2, K64R3)
.proc BufferBounds
    jsr BufferAddress
    txa
    sta Tape::LoadAddress
    clc
    adc #TAPE_BUFFER_SIZE
    sta EndAddress
    tya
    sta Tape::LoadAddressHigh
    adc #0
    sta EndAddressHigh
    rts
.endproc

;; Reads headers until one whose name starts with the current file name: the name's characters are compared with the
;; header's first ones, so a name of no length matches the first header found.
;; In: FileName = the name, FileNameLength = its length
;; Out: carry = clear, X = the header's type, the header in the tape buffer
;; Errors: carry = set as <FindHeader> reports it: at the end of the tape or for STOP
;; Keeps: VerifyFlag
;; Also: FAF (K64R1, K64R2, K64R3)
.proc FindFile
    jsr FindHeader
    bcs Done
    ldy #HEADER_NAME
    sty Tape::Temporary2
    ldy #0
    sty Temporary1

;; Compares each character of the name: <Temporary1> indexes the name, <Tape::Temporary2> the header.
;; Also: FAF20 (K64R1, K64R2, K64R3)
Compare:
    cpy FileNameLength
    beq Found
    lda (FileName),y
    ldy Tape::Temporary2
    cmp (TapeBuffer),y
    bne FindFile
    inc Temporary1
    inc Tape::Temporary2
    ldy Temporary1
    bne Compare

;; Returns carry clear, for the file.
;; Also: FAF30 (K64R1, K64R2, K64R3)
Found:
    clc

;; Returns.
;; Also: FAF40 (K64R1, K64R2, K64R3)
Done:
    rts
.endproc

;; Moves <Tape::BufferIndex> to the next byte of the tape buffer, for the channel routines' reads and writes.
;; In: Tape::BufferIndex = the byte last used
;; Out: Y = the new index, carry = set when it has reached the buffer's end, X = <TapeBuffer>'s low byte
;; Keeps: A
;; Also: JTP20 (K64R1, K64R2, K64R3)
.proc NextBufferByte
    jsr BufferAddress
    inc Tape::BufferIndex
    ldy Tape::BufferIndex
    cpy #TAPE_BUFFER_SIZE
    rts
.endproc

;; Waits for the Datasette's PLAY: prints PRESS PLAY ON TAPE (whatever <MessageMode> says) and waits until a key is
;; down, then prints OK. Returns at once, printing nothing, when a key is already down.
;;
;; The cassette's sense line cannot tell PLAY from the other keys, so any key that closes it ends the wait.
;; Out: carry = clear
;; Errors: carry = set if STOP was pressed (A = 0, the channels reset by <KernalTestStopKey>)
;; Entry:
;;   Prompt = prints message Y (<WaitForRecord>'s) instead, and waits the same way
;; Also: CSTE1 (K64R1, K64R2, K64R3)
.proc WaitForPlay
    jsr KeysDown
    beq KeysDown::Done
    ldy #Channels::PressPlayMessage - Channels::Messages

;; Prints message Y, and waits; <WaitForRecord> enters here with its own.
;; Also: CS30 (K64R1, K64R2, K64R3)
Prompt:
    jsr Channels::PrintControlMessage::Always

;; Watches STOP and the cassette's keys; then OK.
;; Also: CS40 (K64R1, K64R2, K64R3)
Wait:
    jsr CheckStop
    jsr KeysDown
    bne Wait
    ldy #Channels::OkMessage - Channels::Messages
    jmp Channels::PrintControlMessage::Always
.endproc

;; Checks the Datasette's keys: the cassette's sense line, bit 4 of the 6510's port, is low while one is down. It
;; reads the line a second time before it decides, so a key must still be down.
;; Out: zero = set while a key is down, carry = clear, A = <CASSETTE_SENSE>
;; Keeps: X, Y
;; Entry:
;;   Done = returns carry clear (the prompts return through it when a key is already down)
;; Also: CS10 (K64R1, K64R2, K64R3)
.proc KeysDown
    lda #CASSETTE_SENSE
    bit ProcessorPort
    bne Done
    bit ProcessorPort

;; Returns carry clear (the prompts return through it when a key is already down).
;; Also: CS25 (K64R1, K64R2, K64R3)
Done:
    clc
    rts
.endproc

;; Waits for the Datasette's RECORD and PLAY, as <WaitForPlay> does for PLAY: prints PRESS RECORD & PLAY ON TAPE and
;; waits until a key is down. The sense line cannot tell whether RECORD is down too.
;; Out: carry = clear
;; Errors: carry = set if STOP was pressed (A = 0)
;; Also: CSTE2 (K64R1, K64R2, K64R3)
.proc WaitForRecord
    jsr KeysDown
    beq KeysDown::Done
    ldy #Channels::PressRecordMessage - Channels::Messages
    bne WaitForPlay::Prompt         ; always: the message's offset is not 0
.endproc

;; Reads a block into the tape buffer, as a load: clears <IoStatus> and <VerifyFlag>, sets the buffer's bounds and falls
;; into <ReadBlock>.
;; In: TapeBuffer = the tape buffer
;; Out: carry = clear, A = 0, the block in the tape buffer, IoStatus = the read's errors
;; Errors: carry = set if STOP was pressed (A = 0), IoStatus = the block's errors, as <ReadBlock> reports them
;; Also: RBLK (K64R1, K64R2, K64R3)
.proc ReadHeader
    lda #0
    sta IoStatus
    sta VerifyFlag
    jsr BufferBounds
.endproc

;; Reads a block to <Tape::LoadAddress> up to <EndAddress>, or verifies memory against it: asks for PLAY, then runs
;; <ReadInterrupt> until both copies are read (the second read through even when nothing is needed from it).
;; In: Tape::LoadAddress = where the block goes, EndAddress = its end, VerifyFlag = 1 to verify
;; Out: carry = clear, A = 0, IoStatus = the read's errors
;; Errors: carry = set if STOP was pressed (A = 0), IoStatus = <STATUS_SHORT_BLOCK>, <STATUS_LONG_BLOCK>,
;;   <STATUS_SECOND_PASS_ERROR> or <STATUS_CHECKSUM_ERROR>
;; Also: TRD (K64R1, K64R2, K64R3)
.proc ReadBlock
    jsr WaitForPlay
    bcs WriteBlock::Begin

    ; Nothing found yet: waiting for a countdown, no sync, no errors logged.
    sei
    lda #0
    sta Tape::ReadMode
    sta Tape::SyncFound
    sta Tape::TimeCorrection
    sta Tape::FirstPassErrors
    sta Tape::SecondPassErrors
    sta Tape::ByteMarkerSeen

    ; The FLAG input's edges, through the read's handler.
    lda #CIA_INTERRUPTS_ON | CIA_INTERRUPT_FLAG
    ldx #READ_HANDLER
    bne Run                         ; always
.endproc

;; Writes the tape buffer as a block: sets its bounds and falls into <WriteBlock>.
;; In: TapeBuffer = the tape buffer
;; Out: carry = clear, A = 0
;; Errors: carry = set if STOP was pressed (A = 0)
;; Also: WBLK (K64R1, K64R2, K64R3)
.proc WriteBuffer
    jsr BufferBounds
.endproc

;; Writes <Tape::LoadAddress> up to <EndAddress> as a block, twice, with a data block's leader: asks for RECORD and PLAY
;; first.
;; In: Tape::LoadAddress = the block's start, EndAddress = its end (plus one)
;; Out: carry = clear, A = 0
;; Errors: carry = set if STOP was pressed (A = 0)
;; Entry:
;;   WithLeader = with the leader the caller has put in <Tape::ShortCountHigh> (<WriteHeader>'s is longer)
;;   Begin = with carry set, returns (<ReadBlock> comes here when STOP ended its prompt); clear, starts writing
;; Also: TWRT (K64R1, K64R2, K64R3)
.proc WriteBlock
    lda #DATA_LEADER
    sta Tape::ShortCountHigh

;; With the leader the caller has put in <Tape::ShortCountHigh> (<WriteHeader>'s is longer).
;; Also: TWRT2 (K64R1, K64R2, K64R3)
WithLeader:
    jsr WaitForRecord

;; With carry set (STOP at the prompt), returns; <ReadBlock> comes here for that too. Otherwise starts writing:
;; timer B's interrupts, through the leader's handler.
;; Also: TWRT3 (K64R1, K64R2, K64R3)
Begin:
    bcs CheckStop::ReleaseIrq
    sei
    lda #CIA_INTERRUPTS_ON | CIA_INTERRUPT_TIMER_B
    ldx #LEADER_HANDLER
.endproc

;; Runs a tape operation: takes CIA 1's interrupts and the IRQ over (keeping the vector in <Tape::SavedIrq>), blanks the
;; screen, turns the motor on, and waits until the handler has finished and put the vector back (<Finish>), or STOP
;; is pressed.
;;
;; Timer B is started here, one-shot from whatever its latch holds: writing, its first interrupt begins the leader;
;; reading, the first edge starts it again for the first pulse. Timer A's control, with its 50 Hz bit, is kept in
;; <Tape::TimerAControl> for <SetTimeout>. (Timer B's control gets timer A's bits too, its 50 Hz bit there the alarm
;; bit, until the first half pulse or edge writes it again.)
;;
;; The jiffy interrupt is off meanwhile, so the jiffy clock stands still for the whole operation (the VIC-20's ticks it
;; in this wait). The wait reads the STOP key's row itself (<Clock::Tick::ReadStopRow>), for <CheckStop>. It compares
;; only the vector's high byte, which the tape's handlers ($F92C-$FC92) never share with the kernal's IRQ, $EA31.
;; In: A = the CIA 1 interrupts to turn on, X = the handler (<READ_HANDLER> or <LEADER_HANDLER>), interrupt = set
;;   (masked)
;; Out: carry = clear, A = 0
;; Errors: carry = set if STOP was pressed (A = 0)
;; Also: TAPE (K64R1, K64R2, K64R3)
.proc Run
    ; CIA 1's interrupts off, the jiffy's too, then the operation's on.
    ldy #CIA_INTERRUPTS_ALL
    sty Cia1InterruptControl
    sta Cia1InterruptControl

    ; Timer B started; timer A's control kept for SetTimeout, to start it running again with.
    lda Cia1ControlA
    ora #CIA_TIMER_ONE_SHOT_START
    sta Cia1ControlB
    and #CIA_TOD_50_HZ | CIA_TIMER_LOAD | CIA_TIMER_START
    sta Tape::TimerAControl
    jsr Rs232::Pause

    ; The screen blanked, so that the VIC-II takes no cycles from the timing.
    lda VicControl
    and #<(~SCREEN_VISIBLE)
    sta VicControl

    ; The IRQ vector kept, and pointed at the handler.
    lda IrqVector
    sta Tape::SavedIrq
    lda IrqVector + 1
    sta Tape::SavedIrq + 1
    jsr SetIrqVector

    ; Two copies, a new byte.
    lda #BLOCK_COPIES
    sta Tape::BlockCount
    jsr NewByte

    ; The motor on: its line low (bits 6 and 7, outside the port, cleared too), and CAS1 set from the port (non-zero,
    ; since bit 1 maps this ROM in) so that the jiffy IRQ leaves the motor alone.
    lda ProcessorPort
    and #PORT_LINES & ~MOTOR_OFF
    sta ProcessorPort
    sta CassetteMotorMode
    ldx #MOTOR_DELAY

;; A delay while the motor comes up to speed.
;; Also: TP32 (K64R1, K64R2, K64R3)
Delay:
    ldy #MOTOR_DELAY

;; The delay's inner loop.
;; Also: TP35 (K64R1, K64R2, K64R3)
DelayInner:
    dey
    bne DelayInner
    dex
    bne Delay
    cli

;; Waits until the IRQ vector is back, watching STOP.
;; Also: TP40 (K64R1, K64R2, K64R3)
WaitDone:
    lda Tape::SavedIrq + 1
    cmp IrqVector + 1
    clc
    beq CheckStop::ReleaseIrq
    jsr CheckStop
    jsr Clock::Tick::ReadStopRow
    jmp WaitDone
.endproc

;; Stops the tape if STOP is down: <Finish>es the operation and returns from the routine that called this one, to its
;; caller, with carry set. Otherwise returns at once with carry clear.
;;
;; The STOP test (<KernalTestStopKey>) also resets the channels and empties the keyboard buffer when STOP is down.
;; Out: carry = clear, A = <StopKeyRow>, when STOP is not down
;; Errors: carry = set, A = 0, when STOP stopped the tape: the return skips the caller
;; Entry:
;;   ReleaseIrq = marks <Tape::SavedIrq> as holding no vector (its high byte 0), A = 0, carry as it was (<Run> and
;;     <WriteBlock> return through it)
;; Also: TSTOP (K64R1, K64R2, K64R3)
.proc CheckStop
    jsr KernalTestStopKey
    clc
    bne Done
    jsr Finish
    sec

    ; The caller's return address dropped, so the rts goes to its caller.
    pla
    pla

;; Marks <Tape::SavedIrq> as holding no vector (its high byte 0); A = 0, carry as it was. <Run> and <WriteBlock> return
;; through it.
;; Also: STOP3 (K64R1, K64R2, K64R3)
ReleaseIrq:
    lda #0
    sta Tape::SavedIrq + 1

;; Returns.
;; Also: STOP4 (K64R1, K64R2, K64R3)
Done:
    rts
.endproc

;; Sets CIA 1's timer A to run out when the next bit (or the marker's end) is overdue: (X + 5 times
;; <Tape::TimeCorrection>) times 4 cycles after <ReadInterrupt> started timer B again, just after the edge. It works
;; from timer B's count: timer B started from $FFFF, so its count plus the time is the time left.
;;
;; Timer A is started again running continuously from that time, and <Tape::TimeoutPending> set to say it has not run
;; out yet. Its read of the interrupt flags clears the timer's old flag, and with it the flag of any edge that came
;; meanwhile; for such an edge it calls the IRQ handler itself (<Interrupts::SimulateIrq>), as if the edge had
;; interrupted, so that it is not lost.
;;
;; It ends with interrupts on, so the rest of the handler that called it can itself be interrupted.
;; In: X = the time, in units of 4 cycles, Tape::TimeCorrection = the correction for the tape's speed (signed)
;; Out: interrupt = clear (enabled)
;; Keeps: Y
;; Also: STT1 (K64R1, K64R2, K64R3)
.proc SetTimeout
    ; X plus 5 times the correction.
    stx Tape::Temporary
    lda Tape::TimeCorrection
    asl a
    asl a
    clc
    adc Tape::TimeCorrection
    clc
    adc Tape::Temporary
    sta Tape::Temporary
    lda #0
    bit Tape::TimeCorrection
    bmi Scale
    rol a

;; Times four: A and <Tape::Temporary> are the time in cycles, high and low.
;; Also: STT2 (K64R1, K64R2, K64R3)
Scale:
    asl Tape::Temporary
    rol a
    asl Tape::Temporary
    rol a
    tax

;; Waits while timer B's low byte is about to roll over, so that its high byte read next goes with it; then timer A =
;; timer B's count plus the time, started.
;; Also: STT3 (K64R1, K64R2, K64R3)
WaitTimer:
    lda Cia1TimerB
    cmp #TIMER_ROLLOVER_MARGIN
    bcc WaitTimer
    adc Tape::Temporary
    sta Cia1TimerA
    txa
    adc Cia1TimerBHigh
    sta Cia1TimerAHigh
    lda Tape::TimerAControl
    sta Cia1ControlA
    sta Tape::TimeoutPending

    ; The flags cleared; an edge that came meanwhile is handled now, the handler returning to Resume.
    lda Cia1InterruptControl
    and #CIA_INTERRUPT_FLAG
    beq Resume
    lda #>Resume
    pha
    lda #<Resume
    pha
    jmp Interrupts::SimulateIrq

;; Interrupts on, and returns; the simulated interrupt's return comes here.
;; Also: STT4 (K64R1, K64R2, K64R3)
Resume:
    cli
    rts
.endproc

;; The IRQ handler while reading: times each pulse on CIA 1's timer B, classifies it as noise, a short, a long or a
;; marker, pairs the pulses into bits and the bits into bytes, and hands each byte to the byte handler (from
;; <HandleByte at ReadInterrupt::HandleByte>), which follows the block's countdown, stores or verifies its data, and
;; checks it.
;;
;; The first byte of a block (the countdown) is found by block sync, <SYNC_SHORTS> short pulses from a leader, then byte
;; sync, the first marker after it. The first copy's bad bytes are logged in <Tape::BadBytes>, and only they are taken
;; from the second copy. Errors go to <IoStatus>. When the block is done, <Finish> puts the IRQ vector back, which ends
;; <Run>'s wait.
;;
;; It runs for timer A's interrupt as well as for the read line's edges, and times either as a pulse; reading the
;; interrupt flags clears them, so it keeps them in <Tape::InterruptFlags> to tell later whether timer A has run out. It
;; runs from the kernal's IRQ entry, which has pushed A, X and Y, while <IrqVector> points here, or from <SetTimeout>'s
;; simulated interrupt, and <Interrupts::NmiHandler::Return> ends it, pulling them back. Its low byte's subtraction from
;; timer B uses whatever carry it was entered with, so a length can be one count off.
;; Also: READ (K64R1, K64R2, K64R3)
.proc ReadInterrupt
    ; The time since the last edge: timer B's count from $FFFF, read until its high byte holds still.
    ldx Cia1TimerBHigh
    ldy #PULSE_TIMER_START
    tya
    sbc Cia1TimerB
    cpx Cia1TimerBHigh
    bne ReadInterrupt
    stx Tape::Temporary
    tax

    ; Timer B started again for the next pulse; the interrupt's flags kept (and so cleared); the length's high byte
    ; worked out.
    sty Cia1TimerB
    sty Cia1TimerBHigh
    lda #CIA_TIMER_ONE_SHOT_START
    sta Cia1ControlB
    lda Cia1InterruptControl
    sta Tape::InterruptFlags
    tya
    sbc Tape::Temporary

    ; The length in units of 4 cycles, in PulseLength (bits above the low byte are dropped).
    stx PulseLength
    lsr a
    ror PulseLength
    lsr a
    ror PulseLength

    ; Noise is passed over.
    lda Tape::TimeCorrection
    clc
    adc #NOISE_LIMIT
    cmp PulseLength
    bcs CheckTimer
    ldx Tape::ByteMarkerSeen
    beq ClassifyPulse
    jmp FinishByte

;; Classifies the pulse by its length: a short (X = 0), a long (X = 1), or a marker, against limits that each add
;; <Tape::TimeCorrection> once more. After the parity bit, any pulse is taken as a marker.
;; Also: RJDJ (K64R1, K64R2, K64R3)
ClassifyPulse:
    ldx Tape::BitCount
    bmi ToLongLong
    ldx #0
    adc #SHORT_STEP
    adc Tape::TimeCorrection
    cmp PulseLength
    bcs Short
    inx
    adc #LONG_STEP
    adc Tape::TimeCorrection
    cmp PulseLength
    bcs One
    adc #MARKER_STEP
    adc Tape::TimeCorrection
    cmp PulseLength
    bcc SetError

;; On to <LongLong>, out of a branch's reach.
;; Also: JRAD2 (K64R1, K64R2, K64R3)
ToLongLong:
    jmp LongLong

;; A pulse longer than a marker: once byte sync is found, the byte's <Tape::ReadError> is set.
;; Also: SRER (K64R1, K64R2, K64R3)
SetError:
    lda Tape::SyncFound
    beq CheckTimer
    sta Tape::ReadError
    bne CheckTimer                  ; always

;; A short pulse: <Tape::ZeroesCount> up.
;; Also: RADX2 (K64R1, K64R2, K64R3)
Short:
    inc Tape::ZeroesCount
    bcs Servo                       ; always: the compare set carry

;; A long pulse: <Tape::ZeroesCount> down.
;; Also: RADL (K64R1, K64R2, K64R3)
One:
    dec Tape::ZeroesCount

;; Adds the pulse's distance from its ideal (its limit less <IDEAL_MARGIN>) to <Tape::TimingAdjust>, and moves to the
;; dipole's other pulse. After the first, keeps its kind in <FirstPulse>.
;; Also: RAD5 (K64R1, K64R2, K64R3)
Servo:
    sec
    sbc #IDEAL_MARGIN
    sbc PulseLength
    adc Tape::TimingAdjust
    sta Tape::TimingAdjust
    lda Tape::Dipole
    eor #1
    sta Tape::Dipole
    beq SecondHalf
    stx FirstPulse

;; Once byte sync is found, checks whether timer A has run out, the bit's time up: its flag in this interrupt's
;; flags (<Tape::InterruptFlags>), or <Tape::TimeoutPending> still 0 from the last time out. Otherwise returns.
;; Also: RDBK (K64R1, K64R2, K64R3)
CheckTimer:
    lda Tape::SyncFound
    beq Return
    lda Tape::InterruptFlags
    and #CIA_INTERRUPT_TIMER_A
    bne TimedOut
    lda Tape::TimeoutPending
    bne Return

;; The bit's time is up: it ends with what came, X as its second pulse (a pulse out of range has set <Tape::ReadError>);
;; after the parity bit, on to <LongLong>, for the marker. <Tape::TimeoutPending> is cleared until <SetTimeout> sets the
;; timer again.
;; Also: RADKX (K64R1, K64R2, K64R3)
TimedOut:
    lda #0
    sta Tape::Dipole
    sta Tape::TimeoutPending
    lda Tape::BitCount
    bpl DataBit
    bmi ToLongLong                  ; always

;; After the parity bit: timer A set for the marker, and the parity, over the nine bits' second pulses, must come to
;; 0, or the byte's <Tape::ReadError> is set.
;; Also: RADP (K64R1, K64R2, K64R3)
CheckParity:
    ldx #PARITY_TIMEOUT
    jsr SetTimeout
    lda Tape::Parity
    bne SetError

;; Returns from the interrupt.
;; Also: RADBK (K64R1, K64R2, K64R3)
Return:
    jmp Interrupts::NmiHandler::Return

;; The dipole's second pulse: moves <Tape::TimeCorrection> one step by <Tape::TimingAdjust>'s sign, down for pulses that
;; came short, up for long ones.
;; Also: RAD3 (K64R1, K64R2, K64R3)
SecondHalf:
    lda Tape::TimingAdjust
    beq CompareHalves
    bmi Slower
    dec Tape::TimeCorrection
    .byte $2C                       ; bit absolute: skips the inc

;; The pulses came long: each limit later.
;; Also: ROUT2 (K64R1, K64R2, K64R3)
Slower:
    inc Tape::TimeCorrection

;; Compares the dipole's two pulses. Unlike, they are a data bit. Two longs are an error; two shorts are a leader's, and
;; once <Tape::ZeroesCount> has counted <SYNC_SHORTS> more short pulses than long (about 8 dipoles), they set
;; <Tape::BlockSync>.
;; Also: ROUT1 (K64R1, K64R2, K64R3)
CompareHalves:
    lda #0
    sta Tape::TimingAdjust
    cpx FirstPulse
    bne DataBit
    txa
    bne SetError
    lda Tape::ZeroesCount
    bmi CheckTimer
    cmp #SYNC_SHORTS
    bcc CheckTimer
    sta Tape::BlockSync
    bcs CheckTimer                  ; always

;; A data bit: the second pulse added to the parity; once byte sync is found, the first pulse's kind (the bit's value)
;; shifted into <Tape::ByteBuffer>, and timer A set for the next bit. The ninth is the parity bit.
;; Also: RAD4 (K64R1, K64R2, K64R3)
DataBit:
    txa
    eor Tape::Parity
    sta Tape::Parity
    lda Tape::SyncFound
    beq Return
    dec Tape::BitCount
    bmi CheckParity
    lsr FirstPulse
    ror Tape::ByteBuffer
    ldx #BIT_TIMEOUT
    jsr SetTimeout
    jmp Interrupts::NmiHandler::Return

;; A marker-length pulse: with block sync but not yet byte sync, the marker that starts the block; otherwise see
;; <EndOfByte>.
;; Also: RAD2 (K64R1, K64R2, K64R3)
LongLong:
    lda Tape::BlockSync
    beq EndOfByte
    lda Tape::SyncFound
    beq ByteMarker

;; Within a byte's bits, a marker-length pulse is taken as a long; after the parity bit, it is the next byte's marker.
;; (On the way to <One>, A holds <Tape::BitCount>, not a limit, so <Servo> adds a wrong distance to
;; <Tape::TimingAdjust>.)
;; Also: RAD2Y (K64R1, K64R2, K64R3)
EndOfByte:
    lda Tape::BitCount
    bmi ByteMarker
    jmp One

;; A marker: timer A set from its length, and the next edge (the marker's long) finishes the byte. The first marker
;; after a leader is byte sync: timer A's interrupt goes on, and the nothing read before it is marked bad.
;; Also: RAD2X (K64R1, K64R2, K64R3)
ByteMarker:
    lsr PulseLength
    lda #MARKER_TIMEOUT
    sec
    sbc PulseLength
    adc Tape::TimeCorrection
    asl a
    tax
    jsr SetTimeout
    inc Tape::ByteMarkerSeen
    lda Tape::SyncFound
    bne PassByte
    lda Tape::BlockSync
    beq ReturnFromMarker
    sta Tape::ReadError
    lda #0
    sta Tape::BlockSync
    lda #CIA_INTERRUPTS_ON | CIA_INTERRUPT_TIMER_A
    sta Cia1InterruptControl
    sta Tape::SyncFound

;; Keeps <Tape::BlockSync> in <Tape::BlockSyncSaved> for the byte handler. Block sync while synchronized is the next
;; leader, the block's end: byte sync is dropped, and timer A's interrupt goes off.
;; Also: RADQ2 (K64R1, K64R2, K64R3)
PassByte:
    lda Tape::BlockSync
    sta Tape::BlockSyncSaved
    beq HandBack
    lda #0
    sta Tape::SyncFound
    lda #CIA_INTERRUPT_TIMER_A
    sta Cia1InterruptControl

;; Hands the byte just read on: <Tape::OutputCharacter> = it, <Tape::ByteErrors> = its errors and short pulses counted.
;; Also: RADK (K64R1, K64R2, K64R3)
HandBack:
    lda Tape::ByteBuffer
    sta Tape::OutputCharacter
    lda Tape::ReadError
    ora Tape::ZeroesCount
    sta Tape::ByteErrors

;; Returns; the byte is handled at the marker's next edge.
;; Also: RDBK2 (K64R1, K64R2, K64R3)
ReturnFromMarker:
    jmp Interrupts::NmiHandler::Return

;; The edge after a marker: a new byte begins, timer A is set for its first bit, and the byte handed on is handled.
;; While copies are left, <Tape::ShortCountLow> follows <Tape::BlockCount>.
;; Also: RADJ (K64R1, K64R2, K64R3)
FinishByte:
    jsr NewByte
    sta Tape::ByteMarkerSeen
    ldx #BIT_TIMEOUT
    jsr SetTimeout
    lda Tape::BlockCount
    beq HandleByte
    sta Tape::ShortCountLow

;; The byte handler, by <Tape::ReadMode>: passing over bytes until a leader (<READ_IGNORE>), loading (<READ_LOADING>),
;; counting the countdown down (a count), or waiting for the countdown (0).
;;
;; Passing over: a leader means a countdown comes next. Without one, after the first copy (<Tape::BlockCount> 1), the
;; bytes go on past the block's end: <STATUS_LONG_BLOCK>.
;; Also: RD15 (K64R1, K64R2, K64R3)
HandleByte:
    lda #COUNTDOWN_COUNT
    bit Tape::ReadMode
    bpl Mode
    lda Tape::BlockSyncSaved
    bne WaitForSync
    ldx Tape::BlockCount
    dex
    bne Exit
    lda #STATUS_LONG_BLOCK
    jsr Channels::ReadStatus::SetStatus
    bne Exit                        ; always: the status is not 0

;; A leader: waits for the countdown.
;; Also: RD12 (K64R1, K64R2, K64R3)
WaitForSync:
    lda #0
    sta Tape::ReadMode

;; Returns from the interrupt.
;; Also: RD10 (K64R1, K64R2, K64R3)
Exit:
    jmp Interrupts::NmiHandler::Return

;; Not passing over: loading, counting down, or waiting for the countdown. A good byte while waiting is the countdown's
;; first; its bit 7 says which copy it is, against <Tape::ShortCountLow> (even for the first copy, odd for the second).
;; Also: RD20 (K64R1, K64R2, K64R3)
Mode:
    bvs Loading
    bne Countdown
    lda Tape::BlockSyncSaved
    bne Exit
    lda Tape::ByteErrors
    bne Exit
    lda Tape::ShortCountLow
    lsr a
    lda Tape::OutputCharacter
    bmi CheckBlock
    bcc IgnoreBytes
    clc

;; Carry set here is the wrong copy, passed over; the right one's count goes into <Tape::ReadMode>.
;; Also: RD22 (K64R1, K64R2, K64R3)
CheckBlock:
    bcs IgnoreBytes
    and #COUNTDOWN_COUNT
    sta Tape::ReadMode

;; Counts the countdown down (its later bytes are not checked); at its end, loading begins, at <Tape::LoadAddress>.
;; Also: RD200 (K64R1, K64R2, K64R3)
Countdown:
    dec Tape::ReadMode
    bne Exit
    lda #READ_LOADING
    sta Tape::ReadMode
    jsr ResetAddress
    lda #0
    sta Tape::ShortCountHigh
    beq Exit                        ; always

;; Not the copy wanted: passes over bytes until the next leader.
;; Also: RD40 (K64R1, K64R2, K64R3)
IgnoreBytes:
    lda #READ_IGNORE
    sta Tape::ReadMode
    bne Exit                        ; always

;; While loading, a leader in the data means the block ended early, <STATUS_SHORT_BLOCK>, and the next countdown is
;; waited for.
;; Also: RD60 (K64R1, K64R2, K64R3)
Loading:
    lda Tape::BlockSyncSaved
    beq CheckEnd
    lda #STATUS_SHORT_BLOCK
    jsr Channels::ReadStatus::SetStatus
    lda #0
    jmp SetMode

;; At <EndAddress>, the block is done (the byte is its checksum). Otherwise, on the first copy, a verify that finds
;; memory different marks the byte bad.
;; Also: RD70 (K64R1, K64R2, K64R3)
CheckEnd:
    jsr CompareAddresses
    bcc BeforeEnd
    jmp BlockEnd
BeforeEnd:
    ldx Tape::ShortCountLow
    dex
    beq SecondPass
    lda VerifyFlag
    beq LogError
    ldy #0
    lda Tape::OutputCharacter
    cmp (StartAddress),y
    beq LogError
    lda #1
    sta Tape::ByteErrors

;; The first copy: a bad byte's address is logged in <Tape::BadBytes>, while the log has room (<BAD_BYTES_LIMIT>); a bad
;; byte past it is <STATUS_SECOND_PASS_ERROR> at once, and is not stored. A logged byte is stored all the same.
;; Also: RD80 (K64R1, K64R2, K64R3)
LogError:
    lda Tape::ByteErrors
    beq StoreByte
    ldx #BAD_BYTES_LIMIT
    cpx Tape::FirstPassErrors
    bcc SecondPassError
    ldx Tape::FirstPassErrors
    lda StartAddressHigh
    sta Tape::BadBytes + 1,x
    lda StartAddress
    sta Tape::BadBytes,x
    inx
    inx
    stx Tape::FirstPassErrors
    jmp StoreByte

;; The second copy: only the next logged address is taken again; verifying, it is compared with memory instead.
;; Also: RD58 (K64R1, K64R2, K64R3)
SecondPass:
    ldx Tape::SecondPassErrors
    cpx Tape::FirstPassErrors
    beq Advance
    lda StartAddress
    cmp Tape::BadBytes,x
    bne Advance
    lda StartAddressHigh
    cmp Tape::BadBytes + 1,x
    bne Advance
    inc Tape::SecondPassErrors
    inc Tape::SecondPassErrors
    lda VerifyFlag
    beq CheckRetry
    lda Tape::OutputCharacter
    ldy #0
    cmp (StartAddress),y
    beq Advance
    iny
    sty Tape::ByteErrors

;; A byte the second copy also got wrong is a second pass error; a good one is stored.
;; Also: RD52 (K64R1, K64R2, K64R3)
CheckRetry:
    lda Tape::ByteErrors
    beq StoreByte

;; <IoStatus> gets <STATUS_SECOND_PASS_ERROR>.
;; Also: RD55 (K64R1, K64R2, K64R3)
SecondPassError:
    lda #STATUS_SECOND_PASS_ERROR
    jsr Channels::ReadStatus::SetStatus
    bne Advance                     ; always: the status is not 0

;; Stores the byte at <StartAddress>, unless verifying.
;; Also: RD59 (K64R1, K64R2, K64R3)
StoreByte:
    lda VerifyFlag
    bne Advance
    tay
    lda Tape::OutputCharacter
    sta (StartAddress),y

;; On to the next address; only an address that wraps to $0000 falls into the block's end.
;; Also: RD90 (K64R1, K64R2, K64R3)
Advance:
    jsr NextAddress
    bne ToReturn

;; The block's end: passes over bytes until the next leader.
;; Also: RD160 (K64R1, K64R2, K64R3)
BlockEnd:
    lda #READ_IGNORE

;; <Tape::ReadMode> = A; timer A's interrupt off and the interrupt flags cleared, with interrupts masked (until the
;; interrupt returns); one copy fewer in <Tape::BlockCount> (not below 0).
;; Also: RD161 (K64R1, K64R2, K64R3)
SetMode:
    sta Tape::ReadMode
    sei
    ldx #CIA_INTERRUPT_TIMER_A
    stx Cia1InterruptControl
    ldx Cia1InterruptControl
    ldx Tape::BlockCount
    dex
    bmi NextPass
    stx Tape::BlockCount

;; A copy fewer left in <Tape::ShortCountLow>; with none, the read is done. With no bad bytes on the first copy,
;; <Tape::BlockCount> goes to 0: the second copy is still read through, but nothing is taken from it.
;; Also: RD167 (K64R1, K64R2, K64R3)
NextPass:
    dec Tape::ShortCountLow
    beq AllRead
    lda Tape::FirstPassErrors
    bne ToReturn
    sta Tape::BlockCount
    beq ToReturn                    ; always

;; Both copies read: <Finish> stops the tape and puts the IRQ vector back, and the checksum is worked out over memory.
;; Also: RD175 (K64R1, K64R2, K64R3)
AllRead:
    jsr Finish
    jsr ResetAddress
    ldy #0
    sty Tape::ShortCountHigh

;; The exclusive or of every byte in memory from <Tape::LoadAddress> to <EndAddress>, in <Tape::ShortCountHigh>, against
;; the block's checksum, the last byte read; a difference is <STATUS_CHECKSUM_ERROR>. Verifying, memory was not loaded,
;; so this checks it.
;; Also: VPRTY (K64R1, K64R2, K64R3)
Checksum:
    lda (StartAddress),y
    eor Tape::ShortCountHigh
    sta Tape::ShortCountHigh
    jsr NextAddress
    jsr CompareAddresses
    bcc Checksum
    lda Tape::ShortCountHigh
    eor Tape::OutputCharacter
    beq ToReturn
    lda #STATUS_CHECKSUM_ERROR
    jsr Channels::ReadStatus::SetStatus

;; On to the interrupt's end.
;; Also: RD180 (K64R1, K64R2, K64R3)
ToReturn:
    jmp Interrupts::NmiHandler::Return
.endproc

;; Points <StartAddress> back at the block's start, <Tape::LoadAddress>.
;; In: Tape::LoadAddress = the block's start
;; Out: StartAddress = it, A = its low byte
;; Keeps: X, Y
;; Also: RD300 (K64R1, K64R2, K64R3)
.proc ResetAddress
    lda Tape::LoadAddressHigh
    sta StartAddressHigh
    lda Tape::LoadAddress
    sta StartAddress
    rts
.endproc

;; Clears the counters for a new byte: 8 bits to come, the first pulse of a dipole, no error, even parity and no pulses
;; counted. Writing, <Tape::ReadError> and <Tape::ZeroesCount> say the marker's halves are written, so it clears those
;; too.
;; Out: A = 0, zero = set, Tape::BitCount = 8, Tape::Dipole = 0, Tape::ReadError = 0, Tape::Parity = 0,
;;   Tape::ZeroesCount = 0
;; Keeps: X, Y
;; Also: NEWCH (K64R1, K64R2, K64R3)
.proc NewByte
    lda #8
    sta Tape::BitCount
    lda #0
    sta Tape::Dipole
    sta Tape::ReadError
    sta Tape::Parity
    sta Tape::ZeroesCount
    rts
.endproc

;; Writes half a pulse: loads and starts timer B, whose interrupt ends the half, and toggles the cassette's write line.
;; The half is a short's or a long's by <Tape::OutputCharacter>'s bit 0 (0 short, 1 long). Reading the interrupt flags
;; acknowledges the timer's last interrupt.
;;
;; The line is low between operations, so it is low again when a pulse is done, unless STOP ended a write in a pulse's
;; first half: <Finish> leaves the line as it is (the VIC-20's sets it low).
;; In: Tape::OutputCharacter = the bit in bit 0
;; Out: zero = set when the line went low (the pulse is done), A = the line's bit, X = 0
;; Keeps: Y
;; Entry:
;;   Long = a long's half, whatever the bit
;;   Time = a half of A counts
;;   TimeHigh = a half of X times 256 plus A counts; X is kept
;; Also: WRITE (K64R1, K64R2, K64R3)
.proc WritePulse
    lda Tape::OutputCharacter
    lsr a
    lda #SHORT_HALF
    bcc Time

;; A long's half, whatever the bit.
;; Also: WRTW (K64R1, K64R2, K64R3)
Long:
    lda #LONG_HALF

;; A half of A counts.
;; Also: WRT1 (K64R1, K64R2, K64R3)
Time:
    ldx #0

;; A half of X times 256 plus A counts.
;; Also: WRTX (K64R1, K64R2, K64R3)
TimeHigh:
    sta Cia1TimerB
    stx Cia1TimerBHigh
    lda Cia1InterruptControl
    lda #CIA_TIMER_ONE_SHOT_START
    sta Cia1ControlB
    lda ProcessorPort
    eor #WRITE_LINE
    sta ProcessorPort
    and #WRITE_LINE
    rts
.endproc

;; The IRQ handler while writing a block's bytes, at each half pulse's end. Each byte is a marker and a long, then its
;; eight bits from bit 0 and a parity bit that makes the number of 1s odd, each bit a dipole of two pulses, the second
;; the complement of the first. The countdown comes first, then the data, then the checksum.
;;
;; The routine's first part, which <DataByte at WriteData::DataByte> comes to past the checksum, marks the block's
;; end in <BlockEnding>'s bit 7: the next marker is the last, and the trailer follows it (the VIC-20's marks it in the
;; address's high byte). It runs from the kernal's IRQ entry, which has pushed A, X and Y, while <IrqVector> points at
;; <Interrupt at WriteData::Interrupt>, and each path ends through <Interrupts::NmiHandler::Return>, pulling them back.
;; Entry:
;;   Interrupt = the vector's target: the marker's halves, then the bits'
;;   NextByte = starts a copy's next byte, from the countdown while it lasts (<WriteLeader> comes here, with
;;     <Tape::SyncCountdown> set, when a leader ends)
;;   ToReturn = ends the interrupt (<WriteLeader> and <AllWritten> come here)
;; Also: WRTL3 (K64R1, K64R2, K64R3)
.proc WriteData
    sec
    ror BlockEnding
    bmi Return                      ; always

;; The vector's target: the marker's halves first, then the long's, then the bits'. Past the block's end, the
;; marker's second half goes on to <BlockDone>.
;; Also: WRTN (K64R1, K64R2, K64R3)
Interrupt:
    lda Tape::ReadError
    bne NotLong
    lda #<MARKER_HALF
    ldx #>MARKER_HALF
    jsr WritePulse::TimeHigh
    bne Return
    inc Tape::ReadError
    lda BlockEnding
    bpl Return
    jmp BlockDone

;; The long after the marker.
;; Also: WRTN1 (K64R1, K64R2, K64R3)
NotLong:
    lda Tape::ZeroesCount
    bne DataBit
    jsr WritePulse::Long
    bne Return
    inc Tape::ZeroesCount
    bne Return                      ; always

;; A bit: its dipole's two pulses, the second with <Tape::OutputCharacter>'s bit 0 turned over, which is added to the
;; parity.
;; Also: WRTN2 (K64R1, K64R2, K64R3)
DataBit:
    jsr WritePulse
    bne Return
    lda Tape::Dipole
    eor #1
    sta Tape::Dipole
    beq NextBit
    lda Tape::OutputCharacter
    eor #1
    sta Tape::OutputCharacter
    and #1
    eor Tape::Parity
    sta Tape::Parity

;; Returns from the interrupt.
;; Also: WRT3 (K64R1, K64R2, K64R3)
Return:
    jmp Interrupts::NmiHandler::Return

;; The next bit; after the eighth the parity bit, and after that a new byte.
;; Also: WRT2 (K64R1, K64R2, K64R3)
NextBit:
    lsr Tape::OutputCharacter
    dec Tape::BitCount
    lda Tape::BitCount
    beq ParityBit
    bpl Return

;; A new byte: from the countdown while it lasts (clearing the checksum), then the data. Interrupts go back on.
;; Also: WRTS (K64R1, K64R2, K64R3)
NextByte:
    jsr NewByte
    cli
    lda Tape::SyncCountdown
    beq DataByte
    ldx #0
    stx WriteChecksum

;; The countdown's next byte: its count, A, one fewer left in <Tape::SyncCountdown>.
;; Also: WRTS1 (K64R1, K64R2, K64R3)
NextCount:
    dec Tape::SyncCountdown
    ldx Tape::BlockCount
    cpx #BLOCK_COPIES
    bne CountByte
    ora #FIRST_COPY

;; A countdown byte, 9 to 1, with <FIRST_COPY> set on the first copy.
;; Also: WRT61 (K64R1, K64R2, K64R3)
CountByte:
    sta Tape::OutputCharacter
    bne Return                      ; always

;; At <EndAddress>, the checksum is next, marked by one past <StartAddressHigh>; past it, the block's end.
;; Also: WRT6 (K64R1, K64R2, K64R3)
DataByte:
    jsr CompareAddresses
    bcc FetchByte
    bne WriteData
    inc StartAddressHigh
    lda WriteChecksum
    sta Tape::OutputCharacter
    bcs Return                      ; always

;; The next data byte, added to the checksum. Only an address that wraps to $0000 falls into <ParityBit>.
;; Also: WRT7 (K64R1, K64R2, K64R3)
FetchByte:
    ldy #0
    lda (StartAddress),y
    sta Tape::OutputCharacter
    eor WriteChecksum
    sta WriteChecksum
    jsr NextAddress
    bne Return

;; The parity bit: 1 when the byte's 1s are even, so that they come out odd.
;; Also: WRT4 (K64R1, K64R2, K64R3)
ParityBit:
    lda Tape::Parity
    eor #1
    sta Tape::OutputCharacter

;; On to the interrupt's end.
;; Also: WRTBK (K64R1, K64R2, K64R3)
ToReturn:
    jmp Interrupts::NmiHandler::Return

;; A copy is written. After the last, the motor goes off first, so the last trailer goes out as the tape stops.
;; Also: WRNC (K64R1, K64R2, K64R3)
BlockDone:
    dec Tape::BlockCount
    bne Trailer
    jsr MotorOff

;; The trailer: <TRAILER_LENGTH> short pulses through <WriteLeader>.
;; Also: WREND (K64R1, K64R2, K64R3)
Trailer:
    lda #TRAILER_LENGTH
    sta Tape::ShortCountLow
    ldx #LEADER_HANDLER
    sei
    jsr SetIrqVector
    bne ToReturn                    ; always: the handler's high byte is not 0
.endproc

;; The IRQ handler while writing a leader or a trailer of short pulses, counted in <Tape::ShortCountLow> and
;; <Tape::ShortCountHigh>. At its end, the data's handler takes over with a new countdown, or after the last copy's
;; trailer <AllWritten> ends the operation.
;;
;; <Tape::ShortCountLow> is not set for a leader, so its first count runs from what the byte holds (0 after a tape
;; operation, so 256). It runs from the kernal's IRQ entry, as <WriteData> does.
;; Also: WRTZ (K64R1, K64R2, K64R3)
.proc WriteLeader
    ; A pulse; each 256 a new byte's counters for the data.
    lda #LEADER_HALF
    jsr WritePulse::Time
    bne WriteData::ToReturn
    dec Tape::ShortCountLow
    bne WriteData::ToReturn
    jsr NewByte
    dec Tape::ShortCountHigh
    bpl WriteData::ToReturn

    ; The leader done: the data's handler, SHCNH at 0 for the trailer.
    ldx #DATA_HANDLER
    jsr SetIrqVector
    cli
    inc Tape::ShortCountHigh
    lda Tape::BlockCount
    beq Tape::AllWritten

    ; A copy to write: from its start, after the countdown, the block's end not yet marked.
    jsr ResetAddress
    ldx #COUNTDOWN_LENGTH
    stx Tape::SyncCountdown
    stx BlockEnding
    bne WriteData::NextByte         ; always
.endproc

;; Ends a tape operation: the screen shown again, the motor off, CIA 1's interrupts off and then the jiffy timer and its
;; interrupt started again (<Startup::InitializeIo::StartJiffyTimer>, which also sets the serial bus's clock line as
;; start-up does), and the IRQ vector put back from <Tape::SavedIrq> if it holds one. Interrupts are masked meanwhile,
;; and the status register is put back. The write line is left as it is.
;; In: Tape::SavedIrq = the vector to put back, or a high byte of 0 for none
;; Out: IrqVector = the vector kept in <Tape::SavedIrq>, if any
;; Keeps: X, Y, P
;; Also: TNIF (K64R1, K64R2, K64R3)
.proc Finish
    php
    sei
    lda VicControl
    ora #SCREEN_VISIBLE
    sta VicControl
    jsr MotorOff
    lda #CIA_INTERRUPTS_ALL
    sta Cia1InterruptControl
    jsr Startup::InitializeIo::StartJiffyTimer

    ; The vector, if one was kept.
    lda Tape::SavedIrq + 1
    beq Done
    sta IrqVector + 1
    lda Tape::SavedIrq
    sta IrqVector

;; Puts the status register back and returns.
;; Also: TNIQ (K64R1, K64R2, K64R3)
Done:
    plp
    rts
.endproc

;; The last trailer is written: <Finish>es the operation, then ends the interrupt. <WriteLeader> comes here after the
;; last copy, though it sits after <Finish> in the ROM.
;; Also: STKY (K64R1, K64R2, K64R3)
.proc AllWritten
    jsr Finish
    beq WriteData::ToReturn         ; always: Finish puts back the zero flag from FSBLK's test
.endproc

;; Points <IrqVector> at the tape's handler X names in <Tape::InterruptHandlers>: <LEADER_HANDLER>, <DATA_HANDLER>, 12
;; for the kernal's own IRQ, or <READ_HANDLER>.
;; In: X = the handler's number
;; Out: IrqVector = the handler, A = its high byte, zero = clear
;; Keeps: X, Y
;; Also: BSIV (K64R1, K64R2, K64R3)
.proc SetIrqVector
    lda Tape::InterruptHandlers - LEADER_HANDLER,x
    sta IrqVector
    lda Tape::InterruptHandlers + 1 - LEADER_HANDLER,x
    sta IrqVector + 1
    rts
.endproc

;; Turns the cassette motor off: its line, bit 5 of the 6510's port, high.
;; Out: A = the port's value
;; Keeps: X, Y
;; Also: TNOF (K64R1, K64R2, K64R3)
.proc MotorOff
    lda ProcessorPort
    ora #MOTOR_OFF
    sta ProcessorPort
    rts
.endproc

;; Compares <StartAddress> with <EndAddress>: SAVE and the tape's read and write use it to find the end of a block.
;; In: StartAddress = the address reached, EndAddress = the end
;; Out: carry = set when <StartAddress> has reached <EndAddress>, zero = set when the high bytes' difference is 0 (at
;;   the end itself, clear past it)
;; Keeps: X, Y
;; Also: CMPSTE (K64R1, K64R2, K64R3)
.proc CompareAddresses
    sec
    lda StartAddress
    sbc EndAddress
    lda StartAddressHigh
    sbc EndAddressHigh
    rts
.endproc

;; Moves <StartAddress> up one.
;; In: StartAddress = the address
;; Out: StartAddress = the next, zero = set only when it wrapped to $0000
;; Keeps: A, X, Y, carry
;; Also: INCSAL (K64R1, K64R2, K64R3)
.proc NextAddress
    inc StartAddress
    bne Done
    inc StartAddressHigh

;; Returns.
;; Also: INCR (K64R1, K64R2, K64R3)
Done:
    rts
.endproc

.endscope
