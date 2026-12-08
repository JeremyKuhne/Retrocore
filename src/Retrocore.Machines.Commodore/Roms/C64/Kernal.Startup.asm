; retrocore: style=strict ignore=unlinked-name:PAL -- the television standard in prose
; COMMODORE 64 KERNAL: START-UP AND THE SYSTEM CALLS ($FCE2-$FE42)

; Start-up's part here: the reset, the cartridge test, the RAM vectors' defaults and the RAM test.
.scope Startup continued

; The values start-up uses.

;; The stack pointer at reset: the stack empty, so that the first byte pushed goes to $01FF.
STACK_TOP = $FF

;; The first page the RAM test tests: $0400, the screen's, above the system's pages.
RAM_TEST_START_PAGE = $04

;; The RAM test's first pattern, alternate bits set; rotating it left with carry set gives the second, $AB.
TEST_PATTERN = $55

;; <MemoryStart>'s page: BASIC's RAM always starts at $0800, after the screen (the listings' RAMLOC).
BASIC_START_PAGE = $08

;; <ScreenPage>: the screen is always at $0400.
SCREEN_PAGE = >ScreenMemory

; CIA 1's port A at start-up drives the keyboard's column 7, the STOP key's, with the value that turns the CIAs'
; interrupts off, stored there too.
.assert Editor::STOP_COLUMN = CIA_INTERRUPTS_ALL, "InitializeIo stores one value in both."

;; CIA 2's port A at start-up: bits 0 and 1 high, for the VIC-II's bank at $0000-$3FFF (the bank is their
;; complement); bit 2 high, RS-232's TXD idle; bits 3-5 low, the serial bus's ATN, CLK and DATA released (the bus's
;; lines are driven through inverters).
CIA2_PORT_A_SETUP = %00000111

;; CIA 2's port A's directions: bits 0-5 outputs, the VIC-II's bank, TXD and the serial bus's three lines out; bits 6
;; and 7 inputs, the bus's CLK and DATA in.
CIA2_PORT_A_DIRECTIONS = %00111111

;; The 6510's port at start-up, at $01: bits 0-2 set, BASIC, the kernal and the I/O seen at $A000, $E000 and $D000;
;; bit 3 clear, the tape's write line; bit 5 set, the tape's motor off; bits 6 and 7, not connected, set.
PROCESSOR_PORT_SETUP = %11100111

;; The 6510's port's directions, at $00: bits 0-3 and 5 outputs, bit 4 an input (the tape's button sense) and bits 6
;; and 7 inputs.
PROCESSOR_PORT_DIRECTIONS = %00101111

;; The processor's reset vector's target: starts an auto-start cartridge, or else the 64 itself and BASIC.
;;
;; The stack is emptied, interrupts are held off and binary arithmetic is set. A cartridge whose signature
;; <FindCartridge> finds is started at once through <CartridgeColdStart>, with nothing else set up: it must call
;; <InitializeIo>, <TestMemory>, <RestoreVectors> and the screen editor's set-up itself. Otherwise the VIC-II is let
;; run, those run here, in that order (the listing moved the I/O first in 1982 to cure a problem with the disk drive),
;; and then the screen editor's set-up: <Editor::Initialize> in 901227-01, and `InitializeEditor`, which also finds out
;; whether the 64 is a PAL or an NTSC one, in -02 and -03. Then interrupts are let in and BASIC starts cold through
;; <BasicColdStart>. Neither returns.
;; Also: START (K64R1, K64R2, K64R3)
.proc Reset
    ldx #STACK_TOP
    sei
    txs
    cld

    ; A cartridge with the signature is started before anything else.
    jsr FindCartridge
    bne NoCartridge
    jmp (CartridgeColdStart)

    ;; No cartridge: the 64's own start-up, at $FCEF, which a program can jump to to start again without the cartridge
    ;; test.
    ;;
    ;; X is the place of the signature's byte that differed, 1 to 5, and goes to <VicControl2>, so that its bit 5 is
    ;; clear: set, it stops the VIC-II, which refreshes the RAM, on the first VIC-IIs.
    ;; Also: START1 (K64R1, K64R2, K64R3)
    NoCartridge:
    stx VicControl2
    jsr InitializeIo
    jsr TestMemory
    jsr RestoreVectors
    .if REVISION = 1
    jsr Editor::Initialize
    .endif
    .if REVISION >= 2
    jsr InitializeEditor
    .endif
    cli
    jmp (BasicColdStart)
.endproc

;; Tells whether an auto-start cartridge is at $8000: zero set when the five bytes at <CartridgeSignatureArea> are
;; <CartridgeSignature>'s.
;;
;; <Reset> asks at start-up, and the NMI handler when the RESTORE key is pressed.
;; Out: zero = set when the signature is there, X = 0 then, or else the place (5 to 1) of the first byte that
;;   differs, counting from the last
;; Keeps: Y
;; Also: A0INT (K64R1, K64R2, K64R3)
.proc FindCartridge
    ldx #CARTRIDGE_SIGNATURE_LENGTH

    ;; Compares each byte, from the last.
    ;; Also: A0IN1 (K64R1, K64R2, K64R3)
    Next:
    lda CartridgeSignature - 1,x
    cmp CartridgeSignatureArea - 1,x
    bne Done
    dex
    bne Next

    ;; Returns: zero set if every byte matched, clear at the first that differs.
    ;; Also: A0IN2 (K64R1, K64R2, K64R3)
    Done:
    rts
.endproc

;; The signature of an auto-start cartridge, at $8004 after its two start addresses: CBM with each letter's high bit
;; set, then 80 ($C3 $C2 $CD $38 $30).
;; Also: TBLA0R (K64R1, K64R2, K64R3)
CartridgeSignature:
    .byte 'C' | $80, 'B' | $80, 'M' | $80, "80"

;; The cartridge signature's length, 5 bytes.
;; Also: TBLA0E (K64R1, K64R2, K64R3)
CARTRIDGE_SIGNATURE_LENGTH = * - CartridgeSignature
.assert CARTRIDGE_SIGNATURE_LENGTH = 5, "CBM and 80: five bytes."

;; RESTOR's target: puts every RAM vector back to the kernal's own routine, from <DefaultVectors>, falling into
;; <RestoreVectors::Copy> with carry clear.
;;
;; Start-up comes here, and so do STOP-RESTORE and BRK before BASIC's warm start.
;; Commodore's listings and *Mapping the Commodore 64* name it RESTOR (K64R1, K64R2, K64R3, M64, M64C), the name of
;; <KernalRestoreVectors>.
;; Out: IrqVector..SaveVector+1 = <DefaultVectors>
;; Entry:
;;   Copy = VECTOR's target: with carry set, reads the 16 RAM vectors into the 32 bytes at X/Y; with carry clear,
;;     sets them from those bytes.
.proc RestoreVectors
    ldx #<DefaultVectors
    ldy #>DefaultVectors
    clc

    ;; VECTOR's target: copies the 16 RAM vectors, <IrqVector> to <SaveVector>, to or from the 32 bytes at X/Y.
    ;;
    ;; With carry set the vectors are read into the bytes at X/Y, and written back to themselves unchanged; with carry
    ;; clear the bytes at X/Y are written into the vectors, and back to themselves. A program changes a vector by
    ;; reading them all, changing its copy, and setting them all from it. Interrupts are not held off: with them on, an
    ;; IRQ that comes between the writes of <IrqVector>'s two bytes goes through a vector half changed.
    ;; Commodore's listings and *Mapping the Commodore 64* name it VECTOR (K64R1, K64R2, K64R3, M64, M64C), the name of
    ;; <KernalCopyVectors>.
    ;; In: carry = set to read the vectors, clear to set them, X/Y = the address of the 32 bytes
    ;; Keeps: X, carry
    Copy:
    stx Temporary
    sty Temporary + 1
    ldy #RAM_VECTORS_SIZE - 1

    ;; Each byte, from the last: from the RAM vectors with carry set, from the bytes at X/Y with carry clear.
    ;; Also: MOVOS1 (K64R1, K64R2, K64R3)
    Next:
    lda IrqVector,y
    bcs Store
    lda (Temporary),y

    ;; Stores the byte both at X/Y and in the RAM vectors.
    ;; Also: MOVOS2 (K64R1, K64R2, K64R3)
    Store:
    sta (Temporary),y
    sta IrqVector,y
    dey
    bpl Next
    rts
.endproc

;; The RAM vectors' defaults, in their order from <IrqVector> to <SaveVector>: the jiffy interrupt, BRK, the NMI, the
;; channel routines, BRK's again for the 14th vector at $032E, which the kernal does not use, then LOAD and SAVE.
;; Also: VECTSS (K64R1, K64R2, K64R3)
DefaultVectors:
    .word Interrupts::Jiffy                 ; IrqVector
    .word Interrupts::NmiHandler::Break     ; BreakVector
    .word Interrupts::NmiHandler            ; NmiVector
    .word Channels::Open                    ; OpenVector
    .word Channels::Close                   ; CloseVector
    .word Channels::SelectInput             ; SelectInputVector
    .word Channels::SelectOutput            ; SelectOutputVector
    .word Channels::ResetChannels           ; ResetChannelsVector
    .word Channels::CharacterIn             ; CharacterInVector
    .word Channels::CharacterOut            ; CharacterOutVector
    .word Channels::TestStopKey             ; TestStopKeyVector
    .word Channels::GetInput                ; GetInputVector
    .word Channels::CloseAll                ; CloseAllFilesVector
    .word Interrupts::NmiHandler::Break     ; $032E, not used
    .word Channels::Load                    ; LoadVector
    .word Channels::Save                    ; SaveVector

;; The RAM vectors' size, 32 bytes: 16 vectors.
;; Also: VECTSE (K64R1, K64R2, K64R3)
RAM_VECTORS_SIZE = * - DefaultVectors
.assert RAM_VECTORS_SIZE = SaveVector + 2 - IrqVector, "One default for each RAM vector."

;; RAMTAS's target: clears the system's pages and finds the top of the RAM, for BASIC.
;;
;; $0002-$0101 (page 0 but the 6510's port, and the stack's first two bytes), page 2 and page 3 are cleared, the RAM
;; vectors with them (<RestoreVectors> sets those next), and <TapeBuffer> is pointed at the tape buffer. The test then
;; writes <TEST_PATTERN> and its rotation to each byte from $0400 up, putting the byte back after, until one does not
;; hold them: the first that fails, $A000 on a 64 with BASIC's ROM in, is the top of BASIC's RAM, plus one. That
;; byte keeps the pattern written to it; at $A000 it goes to the RAM under BASIC's ROM. Commodore's listing calls the
;; test "a $55,$AA test", but the second pattern is $AB, since it is rotated left with the carry the equal compare
;; set. The bottom is always $0800, and the screen always at $0400.
;; Commodore's listings and *Mapping the Commodore 64* name it RAMTAS (K64R1, K64R2, K64R3, M64, M64C), the name of
;; <KernalTestMemory>.
;; Out: MemoryStart = $0800, MemoryEnd = the first byte that failed, ScreenPage = <SCREEN_PAGE>, TapeBuffer =
;;   <TapeBufferArea>
.proc TestMemory
    lda #0
    tay

    ;; Zeroes $0002-$0101, page 2 and page 3.
    ;; Also: RAMTZ0 (K64R1, K64R2, K64R3)
    ClearPages:
    sta a:$0002,y
    sta $0200,y
    sta $0300,y
    iny
    bne ClearPages

    ; The tape buffer's pointer.
    ldx #<TapeBufferArea
    ldy #>TapeBufferArea
    stx TapeBuffer
    sty TapeBuffer + 1

    ;; The top of the RAM: from $0400, with Y = 0 and the pointer's low byte cleared with page 0.
    ;; Also: RAMTBT (K64R1, K64R2, K64R3)
    SeekTop:
    tay
    lda #RAM_TEST_START_PAGE - 1
    sta Pointer + 1

    ;; The next page.
    ;; Also: RAMTZ1 (K64R1, K64R2, K64R3)
    NextPage:
    inc Pointer + 1

    ;; Tests the byte at (<Pointer>),Y with $55 and $AB, and puts its value back if it holds them.
    ;; Also: RAMTZ2 (K64R1, K64R2, K64R3)
    Check:
    lda (Pointer),y
    tax
    lda #TEST_PATTERN
    sta (Pointer),y
    cmp (Pointer),y
    bne TopFound
    rol a                           ; $AB: carry is set by the equal compare
    sta (Pointer),y
    cmp (Pointer),y
    bne TopFound
    txa
    sta (Pointer),y
    iny
    bne Check
    beq NextPage

    ;; The byte failed: it is the top of BASIC's RAM, plus one; then the bottom and the screen, which are fixed.
    ;; Also: SIZE (K64R1, K64R2, K64R3)
    TopFound:
    tya
    tax
    ldy Pointer + 1
    clc
    jsr MemoryTop::SetTop
    lda #BASIC_START_PAGE
    sta MemoryStart + 1
    lda #SCREEN_PAGE
    sta ScreenPage
    rts
.endproc

.endscope

; The tape's part here: its table of interrupt routines.
.scope Tape continued

;; The interrupt routines the tape points <IrqVector> at, as <SetIrqVector> picks them by X: <WriteLeader> for a leader
;; or trailer, <WriteData::Interrupt> for a block's bytes, <Interrupts::Jiffy> again at the end, and <ReadInterrupt> for
;; reading.
;; Also: BSIT (K64R1, K64R2, K64R3)
InterruptHandlers:
    .word WriteLeader, WriteData::Interrupt, Interrupts::Jiffy, ReadInterrupt
.endscope

; Start-up's part here: the CIAs' and the 6510's port's set-up.
.scope Startup continued

;; IOINIT's target: sets both CIAs, the SID and the 6510's port up for the 64's devices, and starts the jiffy
;; interrupt.
;;
;; Every CIA interrupt source is turned off and every timer stopped, in one-shot mode; CIA 1's port A drives the
;; keyboard's columns, all outputs, with the STOP key's column selected, and its port B reads the rows; CIA 2's port B,
;; the user port, is all inputs, and its port A set as <CIA2_PORT_A_SETUP> and <CIA2_PORT_A_DIRECTIONS> say. The
;; SID's volume goes to 0, and the 6510's port maps BASIC, the kernal and the I/O in, with the tape's motor off. Then
;; <InitializeIo::StartJiffyTimer> follows, which ends with the serial bus's CLK pulled.
;;
;; In 901227-02 and -03 the timer's count depends on `PalSystem`, which at power-on this reads before anything has set
;; it; <Reset> runs <TestMemory>, which clears it, and `InitializeEditor`, which sets it and starts the timer again,
;; after.
;; Commodore's listings and *Mapping the Commodore 64* name it IOINIT (K64R1, K64R2, K64R3, M64, M64C), the name of
;; <KernalInitializeIo>.
;; Keeps: Y
;; Entry:
;;   StartJiffyTimer = sets CIA 1's timer A to interrupt 60 times a second (about 61.4 on an NTSC 64 and 59.1 on a PAL
;;     one in 901227-01), starts it with its interrupt on, and pulls the serial bus's CLK; keeps X, Y
.proc InitializeIo
    lda #CIA_INTERRUPTS_ALL
    sta Cia1InterruptControl
    sta Cia2InterruptControl
    sta Cia1PortA                   ; Editor::STOP_COLUMN

    ; The timers stopped.
    lda #CIA_TIMER_ONE_SHOT
    sta Cia1ControlA
    sta Cia2ControlA
    sta Cia1ControlB
    sta Cia2ControlB

    ; The ports: the keyboard's rows and the user port in, the SID silent, the keyboard's columns out.
    ldx #0
    stx Cia1DirectionB
    stx Cia2DirectionB
    stx SidVolume
    dex
    stx Cia1DirectionA
    lda #CIA2_PORT_A_SETUP
    sta Cia2PortA
    lda #CIA2_PORT_A_DIRECTIONS
    sta Cia2DirectionA

    ; The 6510's port: what it drives, then which lines are outputs.
    lda #PROCESSOR_PORT_SETUP
    sta ProcessorPort
    lda #PROCESSOR_PORT_DIRECTIONS
    sta ProcessorPortDirection

    ;; Sets CIA 1's timer A to interrupt 60 times a second, from <JIFFY_TIMER_COUNT>, or in 901227-02 and -03 from
    ;; `JIFFY_TIMER_COUNT_PAL` on a PAL 64 (`PalSystem` not 0); then turns its interrupt on, starts it and pulls the
    ;; serial bus's CLK, through `StartJiffyInterrupt` in -02 and -03. The tape routines come here when they finish.
    ;; 901227-01's count is a sixtieth of a second at 1 MHz, so its interrupt comes about 61.4 times a second on an NTSC
    ;; 64 and 59.1 on a PAL one.
    ;;
    ;; Commodore's listings say the last step releases the CLK line, but it jumps to <Serial::PullClock>, which pulls
    ;; it: the -03 listing jumps to <Serial::ReleaseClock> instead, which would release it, but the -03 chip, like the
    ;; others, has <Serial::PullClock>'s address.
    ;; Keeps: X, Y
    ;; Also: IOKEYS (K64R1, K64R2, K64R3)
    StartJiffyTimer:
    .if REVISION >= 2
    lda PalSystem
    beq NtscTimer
    lda #<JIFFY_TIMER_COUNT_PAL
    sta Cia1TimerA
    lda #>JIFFY_TIMER_COUNT_PAL
    jmp SetTimerHigh

    ;; An NTSC 64's count.
    ;; Also: IO010 (K64R2, K64R3)
    NtscTimer:
    .endif
    lda #<JIFFY_TIMER_COUNT
    sta Cia1TimerA
    lda #>JIFFY_TIMER_COUNT
    .if REVISION >= 2

    ;; The count's high byte.
    ;; Also: IO020 (K64R2, K64R3)
    SetTimerHigh:
    .endif
    sta Cia1TimerAHigh
    .if REVISION = 1

    ; Timer A's interrupt on, and the timer started, free-running, keeping the time of day clock's 50 Hz bit.
    lda #CIA_INTERRUPTS_ON | CIA_INTERRUPT_TIMER_A
    sta Cia1InterruptControl
    lda Cia1ControlA
    and #CIA_TOD_50_HZ
    ora #CIA_TIMER_LOAD | CIA_TIMER_START
    sta Cia1ControlA
    jmp Serial::PullClock           ; pulls CLK, where the listing says it releases it
    .endif
    .if REVISION >= 2
    jmp StartJiffyInterrupt
    .endif
.endproc

.endscope

; The channels' part here: the calls that set a file's name and numbers, and read the status.
.scope Channels continued

;; SETNAM's target: sets the file name for the next OPEN, LOAD or SAVE.
;; Commodore's listings and *Mapping the Commodore 64* name it SETNAM (K64R1, K64R2, K64R3, M64, M64C), the name of
;; <KernalSetFileName>.
;; In: A = the name's length, 0 for none, X/Y = its address
;; Out: FileNameLength = A, FileName = X/Y
;; Keeps: A, X, Y
.proc SetFileName
    sta FileNameLength
    stx FileName
    sty FileName + 1
    rts
.endproc

;; SETLFS's target: sets the logical file number, the device and the secondary address for the next OPEN, LOAD or
;; SAVE.
;; Commodore's listings and *Mapping the Commodore 64* name it SETLFS (K64R1, K64R2, K64R3, M64, M64C), the name of
;; <KernalSetFile>.
;; In: A = the logical file number, X = the device, Y = the secondary address, $FF for none
;; Out: LogicalFile = A, Device = X, SecondaryAddress = Y
;; Keeps: A, X, Y
.proc SetFile
    sta LogicalFile
    stx Device
    sty SecondaryAddress
    rts
.endproc

;; READST's target: returns the status of the last input or output, <IoStatus>, or for device 2 RS-232's,
;; <Rs232::Status>, which it then clears.
;;
;; The VIC-20's kernal loads 0 over RS-232's status before it returns; the 64's keeps it on the stack while it clears
;; the byte, and returns it. <IoStatus> is not cleared.
;; *Mapping the Commodore 64* names it READST (M64, M64C), the name of <KernalReadStatus>.
;; In: Device = the current device
;; Out: A = <IoStatus>, or <Rs232::Status> for device 2, zero = set when A is 0, negative = A's bit 7
;; Keeps: X, Y
;; Entry:
;;   SetMessages = SETMSG's target: sets <MessageMode> from A, then returns <IoStatus> in A
;;   SetStatus = adds A's bits to <IoStatus> and returns the result in A: how the serial bus, the tape and LOAD report
;;     what went wrong
;; Also: READSS (K64R1, K64R2, K64R3)
.proc ReadStatus
    lda Device
    cmp #DEVICE_RS232
    bne ReadIoStatus
    lda Rs232::Status
    pha
    lda #0
    sta Rs232::Status
    pla
    rts

    ;; SETMSG's target: sets which messages the kernal prints, and falls into <ReadStatus::ReadIoStatus>.
    ;; Commodore's listings and *Mapping the Commodore 64* name it SETMSG (K64R1, K64R2, K64R3, M64, M64C), the name of
    ;; <KernalSetMessages>.
    ;; In: A = the messages: bit 7 the control messages, bit 6 the error messages
    ;; Out: MessageMode = A, A = <IoStatus>
    ;; Keeps: X, Y
    SetMessages:
    sta MessageMode

    ;; Returns <IoStatus> in A, through <ReadStatus::SetStatus> with its own bits.
    ;; Commodore's listings name it READST (K64R1, K64R2, K64R3), the name of <KernalReadStatus>.
    ;; Out: A = <IoStatus>
    ;; Keeps: X, Y
    ReadIoStatus:
    lda IoStatus

    ;; Adds A's bits to <IoStatus>: the serial bus, the tape and LOAD report what went wrong here.
    ;; In: A = the bits to add
    ;; Out: IoStatus = IoStatus or A, A = IoStatus
    ;; Keeps: X, Y
    ;; Also: UDST (K64R1, K64R2, K64R3)
    SetStatus:
    ora IoStatus
    sta IoStatus
    rts
.endproc

.endscope

; The serial bus's part here: SETTMO.
.scope Serial continued

;; SETTMO's target: stores A in <TimeoutFlag>, the PET's IEEE-488 timeout switch, which the 64's serial routines never
;; read.
;; Commodore's listings and *Mapping the Commodore 64* name it SETTMO (K64R1, K64R2, K64R3, M64, M64C), the name of
;; <KernalSetTimeout>.
;; In: A = the switch
;; Keeps: A, X, Y
.proc SetTimeout
    sta TimeoutFlag
    rts
.endproc

.endscope

; Start-up's part here: the calls for the memory's top and bottom.
.scope Startup continued

;; MEMTOP's target: reads or sets the top of BASIC's RAM, <MemoryEnd>.
;; Commodore's listings and *Mapping the Commodore 64* name it MEMTOP (K64R1, K64R2, K64R3, M64, M64C), the name of
;; <KernalMemoryTop>.
;; In: carry = set to read, clear to set, X/Y = the new top, to set it
;; Out: X/Y = <MemoryEnd>
;; Keeps: A, carry
;; Entry:
;;   Read = reads <MemoryEnd> into X/Y, and stores it back (RS-232's OPEN and CLOSE use it for its buffers)
;;   SetTop = sets <MemoryEnd> from X/Y (the RAM test and RS-232's OPEN use it)
.proc MemoryTop
    bcc SetTop

    ;; Reads <MemoryEnd> into X/Y, falling into <MemoryTop::SetTop>, which stores it back (RS-232's OPEN and CLOSE use
    ;; it for its buffers).
    ;; Out: X/Y = <MemoryEnd>
    ;; Keeps: A, carry
    ;; Also: GETTOP (K64R1, K64R2, K64R3)
    Read:
    ldx MemoryEnd
    ldy MemoryEnd + 1

    ;; Sets <MemoryEnd> from X/Y.
    ;; In: X/Y = the top of BASIC's RAM, plus one
    ;; Out: MemoryEnd = X/Y
    ;; Keeps: A, X, Y, carry
    ;; Also: SETTOP (K64R1, K64R2, K64R3)
    SetTop:
    stx MemoryEnd
    sty MemoryEnd + 1
    rts
.endproc

;; MEMBOT's target: reads or sets the bottom of BASIC's RAM, <MemoryStart>.
;; Commodore's listings and *Mapping the Commodore 64* name it MEMBOT (K64R1, K64R2, K64R3, M64, M64C), the name of
;; <KernalMemoryBottom>.
;; In: carry = set to read, clear to set, X/Y = the new bottom, to set it
;; Out: X/Y = <MemoryStart>
;; Keeps: A, carry
.proc MemoryBottom
    bcc SetBottom
    ldx MemoryStart
    ldy MemoryStart + 1

    ;; Sets <MemoryStart> from X/Y.
    ;; Also: SETBOT (K64R1, K64R2, K64R3)
    SetBottom:
    stx MemoryStart
    sty MemoryStart + 1
    rts
.endproc

.endscope
