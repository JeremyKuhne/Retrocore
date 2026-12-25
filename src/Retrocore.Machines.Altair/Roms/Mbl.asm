; retrocore: style=strict
;; Altair Multi-Boot Loader (MBL), the PROM at $FE00-$FEFF.
;;
;; MITS's MBL loads a MITS paper tape or cassette from any of the terminal boards, without the bootstrap that an
;; operator would otherwise key in. The operator sets the sense switches A11 to A8 to the device the tape is on, which
;; <TapeDevices> lists, then starts at $FE00. MBL doesn't read A15 to A12, but BASIC 4.0 and later does, for the board
;; the terminal is on.
;;
;; A tape is a leader of bytes that each give the length of the checksum loader after it, the checksum loader, then load
;; records, each $3C, a byte count, a load address, that many bytes and a checksum of the address and the bytes, and an
;; end record, $78 and the program's start address. The key-in bootstraps load the checksum loader, which loads the
;; rest, and differ from one version to another. MBL skips it and reads the records itself, so it loads every version.
;;
;; <LoadTape> sets up the boards that the tape might be on, finds the top of RAM, and builds a routine near it that
;; reads a byte from the device, with the stack below. The routine has to be in RAM because an 8080's IN has its port in
;; the instruction, and PROM can't be changed to suit the device.
;;
;; On an error <DeviceError> stores a code at $0000 and HL after it, lights the front panel's INTE lamp by enabling
;; interrupts, and sends the code to every terminal board forever: 'I' for a device number above 6, 'M' for RAM that did
;; not keep a byte or that ended other than at a page's start, 'O' for a load that would overwrite the reading routine,
;; and 'C' for a checksum that did not match. HL is the address that failed for 'M', and otherwise the reading
;; routine's.
;;
;; The old names are those of Geoff Harrison's disassembly (MBLGH), of a dump that Grant Stockly provided.
;;
;; Maintained by hand. It assembles byte-identically to the PROM, which AltairDiskTests checks.

.cpu I8080

; The front panel.

;; The sense switches, A15 to A8.
SenseSwitches = $FF

;; The switches that say which device the tape is on, A11 to A8.
SENSE_DEVICE = $0F

; The boards the tape might be on, and that an error code is sent to.

;; The 88-SIO's data.
SioData = $01

;; The 88-PIO's data.
PioData = $05

;; The data of the 88-ACR, the cassette interface.
AcrData = $07

;; The 88-2SIO's first port's control register, an MC6850 ACIA's.
Sio2Control = $10

;; The 88-2SIO's first port's data.
Sio2Data = $11

; The 88-4PIO's first two ports, each an MC6820 PIA with a section A and a section B. A section's data register says
; which of its bits are outputs while bit 2 of its control register is 0.

;; Port 0's section A's control register, and its status when read.
Pio4ControlA0 = $20

;; Port 0's section A's data, where a tape reader is.
Pio4DataA0 = $21

;; Port 0's section B's control register.
Pio4ControlB0 = $22

;; Port 0's section B's data, where a terminal's output goes.
Pio4DataB0 = $23

;; Port 1's section A's control register, and its status when read.
Pio4ControlA1 = $24

;; Port 1's section A's data, where the high-speed paper tape reader's bytes come.
Pio4DataA1 = $25

;; Port 1's section B's control register.
Pio4ControlB1 = $26

;; Port 1's section B's data. It probably takes commands to the high-speed paper tape reader, whose bytes come in the
;; port's section A.
Pio4DataB1 = $27

;; Resets an MC6850.
ACIA_RESET = %00000011

;; Sets up an MC6850 for 8 bits, no parity and two stop bits, with its clock divided by 16.
ACIA_8_BITS_CLOCK_16 = %00010001

;; Sets up a section of an MC6820 to pulse its strobe line, C2, as its data is read (A) or written (B).
PIA_STROBE = %00101100

;; Sets up a section of an MC6820 with its line C2 as an input, which sets a status bit, and asks for an interrupt, as
;; it falls.
PIA_INPUT = %00001100

; The tape.

;; Starts a load record.
LOAD_RECORD = $3C

;; Starts the end record.
END_RECORD = $78

; The 8080's instructions that the reading routine is built from, or that wait in it.

;; IN, before its port.
OPCODE_IN = $DB

;; ANI, before its mask.
OPCODE_ANI = $E6

;; JZ, before its address.
OPCODE_JZ = $CA

;; JNZ, before its address.
OPCODE_JNZ = $C2

;; PUSH PSW.
OPCODE_PUSH_PSW = $F5

;; ADD B.
OPCODE_ADD_B = $80

;; MOV B,A.
OPCODE_MOV_B_A = $47

;; POP PSW.
OPCODE_POP_PSW = $F1

;; RET.
OPCODE_RET = $C9

;; The bytes of the reading routine, and of the room left between it and the top of RAM, which nothing uses.
READER_BYTES = 14

;; An entry of <TapeDevices>.
.struct TapeDevice
    ;; The port of its data. Its status is at the port below.
    DATA_PORT .byte
    ;; The jump that goes on waiting, <OPCODE_JZ> where the status bit is 1 when a byte has come, or <OPCODE_JNZ> where
    ;; it is 0.
    WAIT_JUMP .byte
    ;; The status bit.
    READY_MASK .byte
.endstruct

;; Makes an entry of <TapeDevices>, a <TapeDevice>.
;; Parameters:
;;   dataPort = the port of its data
;;   waitJump = the jump that goes on waiting
;;   readyMask = the status bit
.macro DefineDevice dataPort, waitJump, readyMask
    .byte dataPort, waitJump, readyMask
.endmacro

.org $FE00

;; Sets up the boards, finds the top of RAM, builds the reading routine for the device that the sense switches say, then
;; loads the tape and runs the program.
;;
;; The routine is built by pushing it, so its last bytes go first. It adds each byte to a checksum in B:
;;
;;     Wait:
;;         in status
;;         ani mask
;;         jz Wait         ; or jnz
;;         in data
;;         push psw
;;         add b
;;         mov b,a
;;         pop psw
;;         ret
.proc LoadTape
    di                              ; the INTE lamp off: no error yet

    ; The 88-4PIO's sections A as inputs and B as outputs, whether or not it is there.
    xra a
    out Pio4ControlA0
    out Pio4DataA0
    out Pio4ControlA1
    out Pio4DataA1
    out Pio4ControlB1
    out Pio4ControlB0
    cma
    out Pio4DataB0
    out Pio4DataB1
    mvi a,PIA_INPUT
    out Pio4ControlA1
    mvi a,PIA_STROBE
    out Pio4ControlA0
    out Pio4ControlB0
    out Pio4ControlB1

    ; The 88-2SIO. Its reset also goes to the high-speed reader's port.
    mvi a,ACIA_RESET
    out Pio4DataB1
    out Sio2Control
    mvi a,ACIA_8_BITS_CLOCK_16
    out Sio2Control

    lxi h,$FFFF

    ;; Looks for the top of RAM: the first byte, from $0000, that doesn't keep its complement.
    ;; Also: SCANRAM (MBLGH)
    ScanRam:
    inx h
    mov a,m
    mov b,a
    cma
    mov m,a
    cmp m
    mov m,b
    jz ScanRam

    ; It must be a page's start.
    xra a
    cmp l
    jnz LoadRecord::CheckStored

    ; The stack starts where the reading routine will end, so that pushing the routine puts it there and the calls'
    ; return addresses go below it. HL is where the routine will start.
    lxi b,$10000 - READER_BYTES
    dad b
    sphl
    dad b
    push h

    ; The device's entry in TapeDevices.
    in SenseSwitches
    ani SENSE_DEVICE
    cpi TAPE_DEVICES
    jp DeviceError
    lxi h,TapeDevices
    inr b                           ; from $FF to 0
    mov c,a
    .assert .sizeof(TapeDevice) = 3, "A device's number is multiplied by 3."
    add a
    add c
    mov c,a
    dad b

    ; The reading routine, from its end. DE is its start, for the jump.
    pop d
    lxi b,(OPCODE_RET << 8) | OPCODE_POP_PSW
    push b
    lxi b,(OPCODE_MOV_B_A << 8) | OPCODE_ADD_B
    push b
    mvi b,OPCODE_PUSH_PSW
    mov c,m                         ; TapeDevice::DATA_PORT
    mov a,c
    push b
    mvi b,OPCODE_IN
    mov c,d
    push b
    mov b,e
    inx h
    mov c,m                         ; TapeDevice::WAIT_JUMP
    push b
    inx h
    mov b,m                         ; TapeDevice::READY_MASK
    mvi c,OPCODE_ANI
    push b
    dcr a                           ; the status port
    mov b,a
    mvi c,OPCODE_IN
    push b
    xchg

    ; What this does isn't known, to the disassembly either. As the last byte sent before the tape is read, and to the
    ; port the high-speed paper tape reader is on, it may start the reader.
    mvi a,$04
    out Pio4DataB1

    ; The leader. Its first byte, after one thrown away, is the checksum loader's length.
    call ReadByte
    call ReadByte
    mov c,a

    ;; Skips the rest of the leader, to the first byte that differs, which is the checksum loader's first.
    ;; Also: LEADINSKIP (MBLGH)
    SkipLeader:
    call ReadByte
    cmp c
    jz SkipLeader

    dcr c

    ;; Skips the rest of the checksum loader.
    ;; Also: STAGE2SKIP (MBLGH)
    SkipLoader:
    call ReadByte
    dcr c
    jnz SkipLoader

    ;; Looks for the next record. What comes between records is skipped.
    ;; Also: FINDTOKEN (MBLGH)
    FindRecord:
    call ReadByte
    cpi LOAD_RECORD
    jz LoadRecord
    cpi END_RECORD
    jnz FindRecord

    ;; Reads the program's start address into HL, for <ReadByte> to jump to.
    ;; Also: EOF (MBLGH)
    EndOfTape:
    call ReadByte
    mov c,a
    call ReadByte
    mov l,c
    mov h,a
    ; Falls into ReadByte.
.endproc

;; Reads a byte from the tape, by jumping to the routine that <LoadTape> built. At the end of the tape, where HL is the
;; program's start address, this runs the program.
;; In: HL = the reading routine, B = the checksum so far
;; Out: A = the byte, B = the checksum with it added
;; Keeps: C, D, E, H, L
;; Also: LINK (MBLGH)
.proc ReadByte
    pchl
.endproc

;; Reads a load record after its first byte, and goes back to <LoadTape::FindRecord> for the next.
;; In: HL = the reading routine
;; Entry:
;;   CheckStored = where zero is clear, gives up with 'M', for the address in HL
;; Also: LOADRECORD (MBLGH)
.proc LoadRecord
    ; The count, then the address, in DE. The checksum starts after the count.
    call ReadByte
    mov c,a
    mvi b,0
    call ReadByte
    mov e,a
    call ReadByte
    mov d,a

    ;; Loads the next byte, unless it would go in the reading routine's page.
    ;; Also: LOADREC2 (MBLGH)
    NextByte:
    mov a,d
    cmp h
    mvi a,'O'
    jz DeviceError::GiveUp
    call ReadByte
    xchg
    mov m,a
    cmp m

    ;; Gives up if memory did not keep the byte.
    ;; Also: MERROR (MBLGH)
    CheckStored:
    mvi a,'M'
    jnz DeviceError::GiveUp
    inx h
    xchg
    dcr c
    jnz NextByte

    ; The record's checksum, against the one before it was added.
    mov c,b
    call ReadByte
    cmp c
    jz LoadTape::FindRecord
    mvi a,'C'
    .assert * + 1 = DeviceError, "The LXI B must skip DeviceError's first instruction."
    .byte $01                       ; LXI B, over the next instruction
    ; Falls into DeviceError, after its first instruction.
.endproc

;; Gives up on a device number that <TapeDevices> doesn't have: stores 'I' at $0000 and HL after it, lights the INTE
;; lamp and sends the code to every terminal board, forever.
;; In: HL = the address to store
;; Entry:
;;   GiveUp = does so with the code in A
;; Also: IERROR (MBLGH)
.proc DeviceError
    mvi a,'I'

    ;; Stores the code in A, and HL.
    ;; Also: ERREXIT (MBLGH)
    GiveUp:
    sta $0000
    shld $0001
    ei                              ; the INTE lamp on

    ;; Sends the code.
    ;; Also: FOREVER (MBLGH)
    SendForever:
    out SioData
    out Sio2Data
    out PioData
    out Pio4DataB0
    jmp SendForever
.endproc

;; The devices a tape can be on, by the number in the sense switches: each a <TapeDevice>.
;;
;; Numbers 0 and 1 are the same here, as <LoadTape> sets the 88-2SIO for two stop bits either way.
;; Also: TABLE1 (MBLGH)
TapeDevices:
    DefineDevice Sio2Data, OPCODE_JZ, $01       ; 0: the 88-2SIO, for a terminal with two stop bits
    DefineDevice Sio2Data, OPCODE_JZ, $01       ; 1: the 88-2SIO, for one with one stop bit
    DefineDevice SioData, OPCODE_JNZ, $01       ; 2: the 88-SIO
    DefineDevice AcrData, OPCODE_JNZ, $01       ; 3: the 88-ACR
    DefineDevice Pio4DataA0, OPCODE_JZ, $80     ; 4: the 88-4PIO
    DefineDevice PioData, OPCODE_JZ, $02        ; 5: the 88-PIO
    DefineDevice Pio4DataA1, OPCODE_JZ, $40     ; 6: the high-speed paper tape reader

;; The number of <TapeDevices>.
TAPE_DEVICES = (* - TapeDevices) / .sizeof(TapeDevice)

.assert * = $FF00, "The PROM is 256 bytes."
