; retrocore: style=strict
;; Altair Disk Boot Loader 4.1 (DBL), the PROM at $FF00-$FFFF.
;;
;; MITS's 88-DBL boots drive 0 of the 88-DCDD, the 8-inch disk system: the operator sets the front panel's address
;; switches to $FF00 and runs. The PROM is too slow to read a disk from, so <CopyLoader> first copies the rest of it
;; into RAM at <RunAddress> and jumps there. <LoadDisk> sets up the terminal boards, waits for drive 0 to be ready,
;; loads its head and steps it out to track 0, then reads the disk from track 0, sector 0 into memory from
;; <LoadAddress>, until it has read as many bytes as the sectors' headers say, and jumps to the first.
;;
;; <Sector> is what a sector holds. The loader reads one into a buffer after itself, then moves the data to its place,
;; checking that memory kept each byte and adding up the checksum, and looks at the stop byte and the checksum after. A
;; bad sector is read up to 16 times in all. The sectors are interleaved 2:1, so that there is time to do all this
;; between two of them: a track's even sectors are read first and then its odd ones.
;;
;; On an error <SectorError> and <MemoryError> store a code at <LoadAddress>, 'C' for a sector that could not be read or
;; 'M' for memory that did not keep what was written, and the address involved after it, light the front panel's INTE
;; lamp by enabling interrupts, and send the code to every terminal board forever.
;;
;; The old names are those of Martin Eberhard's 2012 disassembly (DBL41), of an EPROM labeled "DBL 4.1" from a MITS
;; turnkey board. Its names for ports and bits that the loader doesn't use are left out: SIO2S0, SIO2R0, SIO2C1, SIO2S1,
;; SIO2T1, SIO2R1, SIOCTRL, SIOSTAT, SIORXD, PIOCTRL, PIOSTAT, PIORXD, PIO4CA0, PIO4DA0, HDUNLD, INTEN, INTDE,
;; HCS and WRITEN. So is OFFSET, which it takes from each address in the loader to give the one in RAM:
;; `.logicalorg` does that here.
;;
;; Maintained by hand. It assembles byte-identically to the PROM, which AltairDiskTests checks.

.cpu I8080

; Addresses.

;; Where the program on the disk goes, and where it starts. An error leaves its code and address here.
;; Also: DMAADR (DBL41)
LoadAddress = $0000

;; Where the loader runs, copied from the PROM.
;; Also: RUNLOC (DBL41)
RunAddress = $2C00

; The front panel.

;; The sense switches, A15 to A8.
;; Also: SENSE (DBL41)
SenseSwitches = $FF

;; The switch, A12, that is up when the terminal on the 88-2SIO takes one stop bit, and down for two.
SENSE_ONE_STOP_BIT = $10

; The terminal boards the loader sets up, and sends an error code to.

;; The 88-SIO's data.
;; Also: SIOTXD (DBL41)
SioData = $01

;; The 88-PIO's data.
;; Also: PIOTXD (DBL41)
PioData = $05

;; The 88-2SIO's first port's control register, an MC6850 ACIA's.
;; Also: SIO2C0 (DBL41)
Sio2Control = $10

;; The 88-2SIO's first port's data.
;; Also: SIO2T0 (DBL41)
Sio2Data = $11

;; The 88-4PIO's first port's control register for its section B, an MC6820 PIA's.
;; Also: PIO4CB0 (DBL41)
Pio4ControlB0 = $22

;; The 88-4PIO's first port's section B: its data, or which of its bits are outputs while bit 2 of <Pio4ControlB0> is 0.
;; Also: PIO4DB0 (DBL41)
Pio4DataB0 = $23

;; Resets an MC6850.
;; Also: SIO2RST (DBL41)
ACIA_RESET = %00000011

;; Sets up an MC6850 for 8 bits, no parity and two stop bits, with its clock not divided. <ACIA_ONE_STOP_BIT> added to
;; it makes that one stop bit.
ACIA_8_BITS = %00010000

;; The bit of an MC6850's control register that, with <ACIA_8_BITS>, chooses one stop bit.
ACIA_ONE_STOP_BIT = %00000100

;; Sets up a section of an MC6820 to pulse its strobe line, CB2, on each write to its data.
PIA_STROBE = %00101100

; The 88-DCDD's registers.

;; The selected drive's status, when read. Each bit is 0 when what it says is true.
;; Also: DSTAT (DBL41)
DiskStatus = $08

;; Selects a drive, when written.
;; Also: DSLCT (DBL41)
DiskSelect = $08

;; The sector under the head, when read: <SECTOR_STARTS>, and its number in bits 1 to 5.
;; Also: DSECTR (DBL41)
DiskSector = $09

;; Commands to the selected drive, when written.
;; Also: DCTRL (DBL41)
DiskControl = $09

;; The bytes read from the disk.
;; Also: DDATA (DBL41)
DiskData = $0A

; DiskSector's bit.

;; A sector starts, 0 when true.
;; Also: SECTRU (DBL41)
SECTOR_STARTS = $01

; DiskStatus's bits. The top one is 0 when a byte has come, which the code tests as the sign.

;; The head may be stepped.
;; Also: MOVEOK (DBL41)
STATUS_MOVE_OK = $02

;; A drive is selected, with a disk in it and its door shut.
;; Also: ENABLD (DBL41)
STATUS_ENABLED = $08

;; The head is on track 0.
;; Also: TRACK0 (DBL41)
STATUS_TRACK_ZERO = $40

; What is written to DiskSelect and DiskControl.

;; Written to <DiskSelect>, deselects every drive.
;; Also: DISABL (DBL41)
SELECT_NONE = $80

;; Written to <DiskControl>, steps the head in a track.
;; Also: STEPIN (DBL41)
CONTROL_STEP_IN = $01

;; Written to <DiskControl>, steps the head out a track.
;; Also: STEPOT (DBL41)
CONTROL_STEP_OUT = $02

;; Written to <DiskControl>, loads the head against the disk.
;; Also: HDLOAD (DBL41)
CONTROL_HEAD_LOAD = $04

; The disk.

;; How many times a bad sector is read before the loader gives up.
;; Also: RETRIES (DBL41)
READ_TRIES = $10

;; The sectors on a track.
SECTORS = 32

;; The bytes of the program in a sector.
SECTOR_DATA_BYTES = 128

;; What follows a sector's data.
STOP_BYTE = $FF

;; The first 134 of a sector's 137 bytes, which are all that the loader reads.
.struct Sector
    ;; The track's number, with bit 7 set, which the loader doesn't check.
    TRACK .byte
    ;; How many bytes there are to load from the whole disk.
    COUNT .word
    ;; The program's next bytes.
    DATA .res SECTOR_DATA_BYTES
    ;; Always <STOP_BYTE>.
    STOP .byte
    ;; The low byte of the sum of the data.
    CHECKSUM .byte
    ;; Read, so as to read two at a time, and not used.
    UNUSED .byte
.endstruct

;; The room for the stack, after the buffer.
STACK_BYTES = 8

.org $FF00

;; Copies the loader into RAM at <RunAddress> and runs it there.
.proc CopyLoader
    lxi h,LoaderImage
    lxi d,RunAddress
    mvi c,Buffer - LoadDisk

    ;; Copies the next byte.
    ;; Also: MLUP (DBL41)
    NextByte:
    mov a,m
    stax d
    inx h
    inx d
    dcr c
    jnz NextByte
    jmp RunAddress
.endproc

;; The loader as the PROM holds it: <LoadDisk> and all that follows, assembled for <RunAddress>.
;; Also: RCODE (DBL41)
LoaderImage:
.logicalorg RunAddress

;; Sets up the terminal boards and drive 0, seeks track 0, reads the program into memory from <LoadAddress> and runs it.
;;
;; Two bytes are read each time around <LoadDisk::WaitForData>, the second without looking whether it has come: the
;; controller holds each byte for 32 us, until the next, and the second IN comes 66 to 90 cycles of 0.5 us after the
;; first byte did. Burcon's CP/M has a NOP before that IN, which this PROM lacks, so it leaves little margin for a drive
;; that turns slowly.
.proc LoadDisk
    di                              ; the INTE lamp off: no error yet

    ; The 88-4PIO's section B as outputs, for an error code. The disassembly says as inputs, but the MC6820's direction
    ; bits are 1 for an output.
    xra a
    out Pio4ControlB0
    cma
    out Pio4DataB0
    mvi a,PIA_STROBE
    out Pio4ControlB0

    ; The 88-2SIO's first port, with the stop bits that A12 says.
    mvi a,ACIA_RESET
    out Sio2Control
    in SenseSwitches
    ani SENSE_ONE_STOP_BIT
    rrc
    rrc
    .assert SENSE_ONE_STOP_BIT >> 2 = ACIA_ONE_STOP_BIT, "Two shifts make the switch the ACIA's bit."
    adi ACIA_8_BITS
    out Sio2Control

    lxi sp,StackTop

    ;; Selects drive 0 until it is ready.
    ;; Also: WAITEN (DBL41)
    WaitForDrive:
    xra a
    out DiskSelect
    in DiskStatus
    ani STATUS_ENABLED
    jnz WaitForDrive

    mvi a,CONTROL_HEAD_LOAD
    out DiskControl
    jmp CheckTrackZero

    ;; Steps out a track, once the head may move.
    ;; Also: SEEK00 (DBL41)
    SeekTrackZero:
    in DiskStatus
    ani STATUS_MOVE_OK
    jnz SeekTrackZero
    mvi a,CONTROL_STEP_OUT
    out DiskControl

    ;; Goes on stepping out until the head is on track 0.
    ;; Also: CHK00 (DBL41)
    CheckTrackZero:
    in DiskStatus
    ani STATUS_TRACK_ZERO
    jnz SeekTrackZero

    lxi d,LoadAddress

    ;; Reads a track, from sector 0. DE is where its data goes.
    ;; Also: NXTRAC (DBL41)
    NextTrack:
    mvi b,0

    ;; Reads sector B, with all its tries left.
    ;; Also: NXTSEC (DBL41)
    NextSector:
    mvi a,READ_TRIES

    ;; Reads sector B into <Buffer>, with A tries left, for DE.
    ;; Also: RDSECT (DBL41)
    ReadSector:
    push psw
    push d
    push b
    push d
    lxi d,$8000 | .sizeof(Sector)   ; the count in E; D isn't used
    lxi h,Buffer

    ;; Waits for sector B to start.
    ;; Also: WSECT (DBL41)
    WaitForSector:
    in DiskSector
    .assert SECTOR_STARTS = 1, "RAR moves the bit to carry."
    rar                             ; SECTOR_STARTS to carry, and the number to bits 0 to 4
    jc WaitForSector
    ani SECTORS - 1
    cmp b
    jnz WaitForSector

    ;; Reads two bytes, once the first has come.
    ;; Also: DWAIT (DBL41)
    WaitForData:
    in DiskStatus
    ora a
    jm WaitForData
    in DiskData
    mov m,a
    inx h
    dcr e
    jz SectorRead                   ; never, as the count is even
    dcr e
    in DiskData
    mov m,a
    inx h
    jnz WaitForData

    ;; Goes on with the sector in <Buffer>.
    ;; Also: SECDON (DBL41)
    SectorRead:

    ; The data's place in HL, the data in DE, and the checksum so far and the count in B and C.
    pop h
    lxi d,Buffer + Sector::DATA
    lxi b,SECTOR_DATA_BYTES

    ;; Moves the next byte to its place, checks that memory kept it, and adds it to the checksum.
    ;; Also: MOVLUP (DBL41)
    MoveByte:
    ldax d
    mov m,a
    cmp m
    jnz MemoryError
    add b
    mov b,a
    inx d
    inx h
    dcr c
    jnz MoveByte

    ; The stop byte, then the checksum.
    ldax d
    cpi STOP_BYTE
    jnz Checked
    inx d
    ldax d
    cmp b

    ;; Goes to <BadSector> if either was wrong, with where in <Buffer> in HL.
    ;; Also: RDDONE (DBL41)
    Checked:
    pop b
    xchg
    jnz BadSector

    ; The sector is good: drops the tries and the place kept for another. The program has been read once DE, where the
    ; next sector's data would go, has reached the count in the header.
    pop psw
    pop psw
    lhld Buffer + Sector::COUNT
    call Compare
    jnc Done

    ; Two sectors on: the next even one, or after them the first odd one, or after those the next track.
    inr b
    inr b
    mov a,b
    cpi SECTORS
    jc NextSector
    mvi b,1
    jz NextSector

    ;; Steps in a track, once the head may move.
    ;; Also: WAITHD (DBL41)
    WaitToStep:
    in DiskStatus
    ani STATUS_MOVE_OK
    jnz WaitToStep
    mvi a,CONTROL_STEP_IN
    out DiskControl
    jmp NextTrack

    ;; Deselects the drive and runs the program.
    ;; Also: DONE (DBL41)
    Done:
    mvi a,SELECT_NONE
    out DiskSelect
    jmp LoadAddress

    ;; Reads the sector again, until its tries run out.
    ;; Also: BADSEC (DBL41)
    BadSector:
    pop d
    pop psw
    dcr a
    jnz ReadSector
    ; Falls into SectorError.
.endproc

;; Gives up on a sector: goes on as <MemoryError> does, with 'C' for the code.
;; In: HL = where in <Buffer> the sector was wrong, its stop byte or its checksum
;; Also: SECERR (DBL41)
.proc SectorError
    mvi a,'C'
    .assert * + 1 = MemoryError, "The LXI B must skip MemoryError's first instruction."
    .byte $01                       ; LXI B, over the next instruction
    ; Falls into MemoryError, after its first instruction.
.endproc

;; Gives up on memory that did not keep a byte, with 'M' for the code: stores the code at <LoadAddress> and the address
;; after it, lights the INTE lamp, deselects the drive and sends the code to every terminal board, forever.
;; <SectorError> enters it after its first instruction, with its own code in A.
;; In: HL = the address
;; Also: MEMERR (DBL41)
.proc MemoryError
    mvi a,'M'
    ei                              ; the INTE lamp on
    sta LoadAddress
    shld LoadAddress + 1
    mov b,a
    mvi a,SELECT_NONE
    out DiskSelect
    mov a,b

    ;; Sends the code in A.
    ;; Also: ERHANG (DBL41)
    SendForever:
    out SioData
    out Sio2Data
    out PioData
    out Pio4DataB0
    jmp SendForever
.endproc

;; Compares DE with HL.
;; In: DE, HL = the values
;; Out: carry = set if HL is greater, zero = set if they are equal
;; Keeps: B, C, D, E, H, L
;; Also: CMP16 (DBL41)
.proc Compare
    mov a,d
    cmp h
    rnz
    mov a,e
    cmp l
    ret
.endproc

;; The <Sector> being read, in RAM after the loader. The PROM holds only its first two bytes, which fill the PROM.
;; Also: BUFFER (DBL41)
Buffer:
    .word 0
.logicalorg

.assert * = $10000, "The PROM is 256 bytes."

;; The stack's room, after the buffer.
;; Also: STSP (DBL41)
StackSpace = Buffer + .sizeof(Sector)

;; The stack's top.
;; Also: STACK (DBL41)
StackTop = StackSpace + STACK_BYTES
