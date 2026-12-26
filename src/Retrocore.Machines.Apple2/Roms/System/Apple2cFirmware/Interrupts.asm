; retrocore: style=strict
;; The IIc's interrupt handler, $C800-$C9C6: the memory state that it saves and puts back, the serial ports' and the
;; keyboard's interrupts with their buffers, and the routines that read a character or a key from a buffer or the port.
;; Pascal 1.0's three entries are among them, at the addresses it calls in an interface card's expansion ROM.

; The memory state that HandleInterrupt pushes, a bit for each switch it changes. For a BRK it goes to
; SavedMachineState.

;; The auxiliary zero page and stack were in.
STATE_AUX_ZERO_PAGE = %10000000

;; 80STORE and PAGE2 were both on, so auxiliary memory's text page was in.
STATE_PAGE2 = %01000000

;; Reads came from auxiliary memory.
STATE_AUX_READ = %00100000

;; Writes went to auxiliary memory.
STATE_AUX_WRITE = %00010000

;; The language card's RAM was read, in bank 1: two writes to <LanguageCardBank1ReadWrite> bring it back.
STATE_BANK1 = %00001100

;; The language card's RAM was read, in bank 2: a write to each bank's switch brings it back, bank 2's last.
STATE_BANK2 = %00001010

;; The status register's bit that an interrupt pushes as 1 for a BRK.
BREAK_FLAG = %00010000

;; The 6502's stack page. While the auxiliary one is in, its first byte has main's stack pointer, by the IIe's
;; convention.
MainStackPointer = $0100

;; Where <HandleInterrupt> keeps the auxiliary stack's pointer, in that page, while it runs on main's.
AuxStackPointer = $0101

;; The entries that the first Pascal system, 1.0, calls in an interface card's expansion ROM. The other one, for
;; writing, is further on.
.scope Pascal10

;; Pascal 1.0's init: <Port1::PascalInitialize>.
;;
;; At $C800.
;; In: X = the port
.proc Initialize
    .assert * = $C800, "Pascal10::Initialize must stay at $C800."
    jmp Port1::PascalInitialize
.endproc

.endscope

;; The IRQ and BRK handler: saves the registers and the memory state on the stack, switches to main memory and ROM, and
;; handles the interrupt or passes it on.
;;
;; The mouse's and the serial ports' handlers see an interrupt first; one that they leave goes through <UserIrqVector>,
;; whose rti comes back to <EndInterrupt>. A BRK goes to the Monitor. <IrqVector> points here, in the ROM and, by
;; <CopyInterruptVector>, in the language card's RAM.
;; Entry:
;;   WithStatus = enters with the status pulled into A
;; Also: NEWIRQ (IICREF84)
.proc HandleInterrupt
    .assert * = $C803, "HandleInterrupt must stay at $C803."

    ; A goes to the stack, and the pointer back above it, to look at the status. Another interrupt can't come to
    ; overwrite it.
    pha
    pla
    pla

    ;; Enters with the status pulled into A, and the caller's A in the byte below.
    ;; Also: IRQ1 (IICREF84)
    WithStatus:
    pha
    cld

    ; The carry is set for a BRK.
    and #BREAK_FLAG
    adc #<-BREAK_FLAG

    ; Steps over the caller's A, so that it is pushed.
    txa
    tsx
    dex
    txs
    pha
    phy
    ldx MouseX1
    ldy MouseY1

    ; The state, in A. While 80STORE is on, PAGE2 chooses the text page's memory.
    lda Store80State
    and Page2State
    and #$80
    beq AuxRead
    sta Page2Off
    lda #STATE_PAGE2

    ;; Also: IRQ2 (IICREF84)
    AuxRead:
    bit AuxReadState
    bpl AuxWrite
    sta AuxReadOff
    ora #STATE_AUX_READ

    ;; Also: IRQ3 (IICREF84)
    AuxWrite:
    bit AuxWriteState
    bpl CheckOurs
    sta AuxWriteOff
    ora #STATE_AUX_WRITE

    ;; An interrupt of the mouse, the serial ports or the keyboard needs no more of the state.
    ;; Also: IRQ4 (IICREF84)
    CheckOurs:
    bcs LanguageCard
    pha
    jsr Mouse::HandleInterrupt
    bcc EndInterrupt
    jsr Serial::HandleInterrupt
    bcc EndInterrupt
    pla
    clc
    bra LanguageCard

    ; Unused.
    .byte $34

    ; Pascal 1.0's read, at $C84D.
    .assert * = $C84D, "Pascal 1.0's read must stay at $C84D."
    jmp Port1::PascalRead

    ;; Also: IRQ5 (IICREF84), PASSKIP1 (IICREF84)
    LanguageCard:
    bit LanguageCardRamState
    bpl ZeroPage
    ora #STATE_BANK1
    bit LanguageCardBank2State
    bpl SwitchRom
    eor #STATE_BANK1 ^ STATE_BANK2

    ;; Also: IRQ6 (IICREF84)
    SwitchRom:
    sta LanguageCardRomWriteBank2

    ;; Also: IRQ7 (IICREF84)
    ZeroPage:
    bit AuxZeroPageState
    bpl PassOn
    tsx
    stx AuxStackPointer
    ldx MainStackPointer
    txs
    sta AuxZeroPageOff
    ora #STATE_AUX_ZERO_PAGE

    ;; The program's handler gets a stack as an interrupt leaves it, with <EndInterrupt> as its return address and a
    ;; status with interrupts off.
    ;; Also: IRQ8 (IICREF84)
    PassOn:
    bcs GoToBreak
    pha
    lda #>EndInterrupt
    pha
    lda #<EndInterrupt
    pha
    lda #INTERRUPTS_OFF
    pha
    jmp (UserIrqVector)
.endproc

;; The status register with only its interrupt mask set.
INTERRUPTS_OFF = %00000100

;; Puts the memory state and the registers back, and returns from the interrupt.
;;
;; The stack has the state, and under it, or on the auxiliary stack if that was in, Y, X, A, and what the interrupt
;; pushed.
;; Also: IRQDONE (IICREF84)
.proc EndInterrupt
    pla
    bpl RestoreSwitches
    sta AuxZeroPageOn
    ldx AuxStackPointer
    txs

    ;; Each bit from the state's bit 6 down has its switch in <InterruptSwitchBytes>, from the last.
    ;; Also: IRQDNE1 (IICREF84)
    RestoreSwitches:
    asl a
    ldy #STATE_SWITCHES - 1

    ;; Also: IRQDNE2 (IICREF84)
    Next:
    ldx InterruptSwitchBytes,y
    dey
    asl a
    bcc Skip
    sta Keyboard,x

    ;; Also: IRQDNE3 (IICREF84)
    Skip:
    bne Next
    ply
    plx
    pla
    rti
.endproc

;; Passes a BRK on to the Monitor, with the memory state in A and Y, X and A on the stack.
;;
;; After a BRK with the auxiliary stack in, they are on that one, but the Monitor takes what main's stack has.
;; Also: GOBREAK (IICREF84)
.proc GoToBreak
    jmp BreakFromFirmware
.endproc

;; Copies the interrupt vector from ROM to the language card's RAM, of main and of auxiliary memory, so that an
;; interrupt reaches the firmware while a program reads that RAM.
;; Keeps: X
;; Also: MOVEIRQ (IICREF84)
.proc CopyInterruptVector
    jsr SwitchRomIn
    lda AuxZeroPageState
    asl a
    ldy #1

    ;; Also: MIRQLP (IICREF84)
    Next:
    lda IrqVector,y
    sta AuxZeroPageOn
    sta IrqVector,y
    sta AuxZeroPageOff
    sta IrqVector,y
    dey
    bpl Next
    bcc Done
    sta AuxZeroPageOn

    ;; Also: MIRQSTD (IICREF84)
    Done:
    jmp RestoreLanguageCard
.endproc

.scope Serial continued

;; Takes a character that came from the port, out of the buffer when the port has it, or else from the chip.
;; In: X = the port
;; Out: carry = set for a character, A = the character
;; Keeps: X
;; Also: XRDSER (IICREF84)
.proc Receive
    cpx SerialBufferOwner
    bne FromChip
    ldy #SERIAL_BUFFER
    ; Falls into TakeFromBuffer.
.endproc

;; Takes the next character out of a buffer.
;; In: Y = <Serial::SERIAL_BUFFER> or <Serial::KEY_BUFFER>
;; Out: carry = set for a character, A = the character
;; Keeps: X
;; Also: GETBUF (IICREF84)
.proc TakeFromBuffer
    lda ReadPosition,y
    cmp WritePosition,y
    beq FromChip::Nothing
    pha
    inc a
    bit #BUFFER_POSITION_BITS
    bne StorePosition
    tya

    ;; Also: GBNOOVR (IICREF84)
    StorePosition:
    sta ReadPosition,y
    ply

    ; The buffer is in auxiliary memory. The carry keeps whether the caller reads that already.
    lda AuxReadState
    asl a
    sta AuxReadOn
    lda Buffer,y
    bcs ReceiveDone
    sta AuxReadOff
    sec
    rts
.endproc

;; Takes a character from the port's chip.
;; In: X = the port
;; Out: carry = set for a character, A = the character
;; Keeps: X
;; Entry:
;;   Nothing = returns with the carry clear, for no character, with zero set
;;   NotServed = returns with the carry set
;; Also: XNOSBUF (IICREF84)
.proc FromChip
    ldy ChipIndex,x
    lda ChipStatus,y
    and #STATUS_RECEIVED

    ;; Returns with the carry clear when zero is set.
    ;; Also: GBEMPTY (IICREF84)
    Nothing:
    clc
    beq ReceiveDone
    lda ChipData,y

    ;; Returns with the carry set: a character came, or for <Serial::HandlePort> the interrupt is not its own.
    ;; Also: NOTACIA (IICREF84)
    NotServed:
    sec
    ; Falls into ReceiveDone.
.endproc

;; The return that the routines before and after share.
;; Also: ACDONE (IICREF84), XRDSNO (IICREF84)
.proc ReceiveDone
    rts
.endproc

;; Handles an interrupt of either serial port, port 2 first. Port 2's chip also has the keyboard's.
;; Out: carry = clear when it is done, set when the program has to handle it, or it was another interrupt
;; Also: ACIAINT (IICREF84)
.proc HandleInterrupt
    ldx #PORT2
    jsr HandlePort
    bcc ReceiveDone
    dex
    ; Falls into HandlePort.
.endproc

;; Handles an interrupt of one port.
;;
;; A port whose transmitter interrupts is the program's, and its status is not read.
;; In: X = the port
;; Out: carry = clear when it is done, set when the program has to handle it, or the port did not interrupt
;; Keeps: X
;; Also: ACIATST (IICREF84)
.proc HandlePort
    ldy ChipIndex,x
    lda #COMMAND_TRANSMIT_INTERRUPT
    eor ChipCommand,y
    and #COMMAND_TRANSMITTER
    beq FromChip::NotServed
    lda ChipStatus,y
    sta InterruptStatus,x
    bpl FromChip::NotServed
    ; Falls into ServicePort.
.endproc

;; Does what a port's status asks for: a key into its buffer, or a character into the serial buffer.
;;
;; The external interrupt, at the chip's DSR input, is a line of the external drive's connector on port 1, and the
;; keyboard's on port 2. By <Serial::ExternalInterruptMode> it goes to the program or is dropped, and a key can be
;; buffered. While keys are buffered, Control-X with Closed Apple down empties their buffer.
;;
;; A character that came is only taken when the chip's receiver interrupts and the port has the buffer. Without the
;; receiver's interrupt the character waits in the chip; without the buffer it is the program's.
;; In: A = the chip's status, X = the port, Y = the port's byte in <ChipIndex>
;; Out: carry = clear when it is done, set when the program has to handle it
;; Keeps: X
;; Also: AITST2 (IICREF84)
.proc ServicePort
    cpx #PORT2
    bcs CheckExternal

    ; Port 1's DSR has the other sense.
    eor #STATUS_DSR

    ;; Also: AIPORT2 (IICREF84)
    CheckExternal:
    bit ExternalInterruptMode,x
    bvs CheckCharacter
    bpl DropExternal
    bcc DropExternal
    bit #STATUS_DSR
    beq CheckCharacter

    ; A key, for the buffer.
    lda Keyboard
    ldy #KEY_BUFFER
    jsr PutInBuffer
    cmp #KEY_CONTROL_X
    bne EndKey
    lda Button1
    bpl EndKey
    jsr FlushKeys

    ;; Also: AINOFLSH (IICREF84)
    EndKey:
    lda KeyboardStrobe

    ;; The chip of port 2 again, and its status, which ends the interrupt.
    ;;
    ;; The instruction's two bytes, ldy's opcode $A0 and the $B0 it loads, are <Serial::ChipIndex>'s too.
    Port2Chip:
    ldy #CHIP_BASE + $10
    lda ChipStatus,y

    ;; Also: AIEATIT (IICREF84)
    DropExternal:
    and #<~STATUS_DSR

    ;; The carry takes the external interrupt that is left for the program, and bit 5 whether a character came.
    ;; Also: AIPASS (IICREF84)
    CheckCharacter:
    asl a
    asl a
    and #STATUS_RECEIVED << 2
    beq PutInBuffer::Done
    lda ChipCommand,y
    eor #COMMAND_DTR
    and #COMMAND_DTR | COMMAND_NO_RECEIVE_INTERRUPT
    bne PutInBuffer::Done
    txa
    eor SerialBufferOwner
    bne FromChip::NotServed
    lda ChipData,y
    ldy #SERIAL_BUFFER
    ; Falls into PutInBuffer.
.endproc

;; Puts a character into a buffer. When the buffer is full, the character is lost.
;;
;; It leaves writes going to main memory.
;; In: A = the character, Y = <Serial::SERIAL_BUFFER> or <Serial::KEY_BUFFER>
;; Keeps: A, X, Y, carry
;; Entry:
;;   Done = the return, which <Serial::ServicePort> shares
;; Also: PUTBUF (IICREF84)
.proc PutInBuffer
    phx
    pha
    lda WritePosition,y
    tax
    inc a
    bit #BUFFER_POSITION_BITS
    bne CheckFull
    tya

    ;; Also: PBOK (IICREF84)
    CheckFull:
    php
    cmp ReadPosition,y
    beq Store
    sta WritePosition,y

    ;; Also: PBFULL (IICREF84)
    Store:
    plp
    pla
    sta AuxWriteOn
    sta Buffer,x
    sta AuxWriteOff
    plx

    ;; Also: ACIADONE (IICREF84)
    Done:
    rts
.endproc

;; Y for each port's chip, indexed by the port: $A0 for port 1's and $B0 for port 2's.
;;
;; They are two bytes of <Serial::ServicePort>'s code.
;; Also: DEVNO (IICREF84)
ChipIndex = ServicePort::Port2Chip - PORT1

.endscope

;; The switch for each bit of the memory state from bit 1 up, as its address's low byte in page $C0.
;; Also: IRQTBLE (IICREF84)
InterruptSwitchBytes:
    .byte <LanguageCardBank2ReadWrite, <LanguageCardBank1ReadWrite, <LanguageCardBank1ReadWrite
    .byte <AuxWriteOn, <AuxReadOn, <Page2On

;; How many switches <InterruptSwitchBytes> has.
STATE_SWITCHES = * - InterruptSwitchBytes

;; Reads a key if there is one: out of the buffer when keys are buffered, or else from the keyboard.
;; Out: negative = set for a key, A = the key
;; Keeps: X, Y
;; Also: XRDKBD (IICREF84)
.proc ReadKeyIfAny
    jsr TestKeyboard
    bpl FromKeyboard::Done
    bcc FromKeyboard
    phy
    ldy #Serial::KEY_BUFFER
    jsr Serial::TakeFromBuffer
    ply
    ora #0
    rts
.endproc

;; Reads the key from the keyboard, unless the interrupt handler has put it into the buffer since.
;; Out: negative = set for a key, A = the key
;; Keeps: X, Y
;; Entry:
;;   Done = the return, which <ReadKeyIfAny> shares
;; Also: XRKBD1 (IICREF84)
.proc FromKeyboard
    lda Keyboard
    bpl ReadKeyIfAny
    sta KeyboardStrobe

    ;; Also: XNOKEY (IICREF84)
    Done:
    rts

    ; Unused.
    .byte $34
.endproc

.scope Pascal10 continued

;; Pascal 1.0's write: <Port1::PascalWrite>.
;;
;; At $C9AA.
;; In: A = the character, X = the port
.proc Write
    .assert * = $C9AA, "Pascal10::Write must stay at $C9AA."
    jmp Port1::PascalWrite
.endproc

.endscope

;; Tells whether there is a key, in the buffer when keys are buffered, or at the keyboard.
;; Out: negative = set for a key, carry = set for one in the buffer
;; Keeps: A, X, Y
;; Also: XBITKBD (IICREF84)
.proc TestKeyboard
    bit Serial::KeyInterruptMode
    bpl Direct

    ; Negative is set here and the carry too, for a buffer that is not empty.
    sec
    php
    pha
    lda Serial::KeyReadPosition
    cmp Serial::KeyWritePosition
    beq Empty
    pla
    plp
    rts

    ;; Also: XBKB1 (IICREF84)
    Empty:
    pla
    plp

    ;; Also: XBKB2 (IICREF84)
    Direct:
    bit Keyboard
    clc
    rts
.endproc
