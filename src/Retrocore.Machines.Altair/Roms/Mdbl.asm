; retrocore: style=strict
;; MITS's Minidisk Boot Loader (MDBL), the 256-byte PROM at $FF00 that boots an 88-MDS Minidisk in drive 0: the
;; operator sets the front panel's address switches to $FF00 and runs. It assembles byte-identically to the PROM
;; (AltairPromSourceTests).
;;
;; <CopyLoader> copies the rest into RAM at <RunAddress>, as the 1702A PROM is too slow to keep up with a disk, and
;; jumps to it. <StartDrive> sets the terminal's board up, waits for a disk, and steps the head out to track 0;
;; <ReadDisk> then reads the disk into memory from <LoadAddress> until it has as many bytes as the sectors' headers
;; say, turns the drive off, and runs what it read.
;;
;; A <Sector> is 137 bytes, of which the loader reads the first 134. The sectors of a program are every other one on
;; the disk, so a track's even sectors are read first and then its odd ones.
;;
;; An error ends the load: 'C' for a sector that could not be read in <TRIES> tries, or 'M' for memory that did not
;; keep a byte. <Fail> leaves the letter at $0000 and an address at $0001, lights the front panel's INTE light, and
;; sends the letter to every kind of terminal board for good.
;;
;; The loader is DBL 4.1's (Dbl.asm), changed for the 88-MDS: it restarts the controller's disable timer where DBL loads
;; the head, reads a byte for each pass of its loop rather than two, as a Minidisk's bytes come at half the speed, has
;; 16 sectors to a track, and runs at $4C00, not $2C00. MITS's manual lists the PROM in octal (MDS77); the historical
;; names are those of Martin Eberhard's disassembly of it. Its names for ports and bits that the loader doesn't use are
;; left out: SIOCTL, SIOSTA, ACSTAT, ACRDF, ACTDE, PIOCTL, PIOSTA, P4CA0, P4DA0, ENWDAT, HDSTAT, INTSTA, IENABL, IDSABL
;; and WENABL. So are those for what this source works out or writes in place: NRDA and SECVAL, the bits the loader
;; tests as a sign and a carry, PROMAD, SECSIZ, SECMSK, CERMSG, MERMSG, MOVSIZ, and OFFSET, which it takes from each
;; address in the loader to give the one in RAM, as `.logicalorg` does here. RPTERR is where <Fail>'s two errors meet.

.cpu I8080

;; Where the program goes, and where it starts.
;; Also: DMAADR (MDBL14)
LoadAddress = $0000

;; Where the loader runs, copied from the PROM.
;; Also: RUNLOC (MDBL14)
RunAddress = $4C00

;; How many times a sector is tried.
;; Also: RETRYS (MDBL14)
TRIES = 16

;; The sectors on a track.
;; Also: SPT (MDBL14)
SECTORS_PER_TRACK = 16

;; The front panel's sense switches: A12 up for one stop bit on the 88-2SIO.
;; Also: SWTCHS (MDBL14)
SenseSwitches = $FF

;; The switches the loader puts in the ACIA's control byte: A12, for a stop bit, and A8, which would raise its RTS.
;; Also: ACINIT (MDBL14)
CONTROL_SWITCHES = %00010001

; The terminal boards the loader sets up, and sends an error's letter to.

;; The 88-SIO's data port.
;; Also: SIODAT (MDBL14)
SioData = $01

;; The 88-PIO's data port.
;; Also: PIODAT (MDBL14)
PioData = $05

;; The 88-2SIO's first ACIA's control register.
;; Also: ACCTRL (MDBL14)
Sio2Control = $10

;; The 88-2SIO's first ACIA's data register.
;; Also: ACDATA (MDBL14)
Sio2Data = $11

;; The 88-4PIO's first port's section B control register.
;; Also: P4CB0 (MDBL14)
Pio4ControlB0 = $22

;; The 88-4PIO's first port's section B data register, or its directions while its control register's bit 2 is 0.
;; Also: P4DB0 (MDBL14)
Pio4DataB0 = $23

;; Resets an ACIA.
;; Also: ACRST (MDBL14)
ACIA_RESET = %00000011

;; An ACIA's character: 8 bits and two stop bits, at the rate of its clock, undivided.
ACIA_8_BITS = %00010000

;; Makes the 88-4PIO's section strobe its CB2 line at each byte sent.
PIO4_STROBED = %00101100

; The 88-MDS's registers.

;; The drive's status, when read. Each bit is 0 when what it says is true.
;; Also: MDSTAT (MDBL14)
DiskStatus = $08

;; Turns a drive on, by its number, when written.
;; Also: MDENBL (MDBL14)
DiskSelect = $08

;; The sector under the head, when read: bit 0 is 0 as it starts, and its number is above that.
;; Also: MDSECT (MDBL14)
DiskSector = $09

;; Commands to the drive, when written.
;; Also: MDCTRL (MDBL14)
DiskControl = $09

;; The bytes read from the disk.
;; Also: MDDATA (MDBL14)
DiskData = $0A

;; <DiskStatus>: the head may be stepped.
;; Also: MVHEAD (MDBL14)
MAY_STEP = $02

;; <DiskStatus>: a drive is on, with a disk in it.
;; Also: DRVRDY (MDBL14)
READY = $08

;; <DiskStatus>: the head is on track 0.
;; Also: TRACK0 (MDBL14)
TRACK_ZERO = $40

;; <DiskSelect>: turns the drive off.
;; Also: DDISBL (MDBL14)
TURN_OFF = $80

;; <DiskControl>: steps the head in a track.
;; Also: STEPIN (MDBL14)
STEP_IN = $01

;; <DiskControl>: steps the head out a track.
;; Also: STPOUT (MDBL14)
STEP_OUT = $02

;; <DiskControl>: restarts the 6.4 seconds after which the controller turns an idle drive off.
;; Also: TMRSET (MDBL14)
RESTART_TIMER = $04

;; The sector's number in <DiskSector>, once its low bit is shifted out.
SECTOR_MASK = $1F

;; A sector as the loader reads it, without the last 3 bytes.
.struct Sector
    TRACK .byte     ;; the track, with bit 7 set so that the controller finds the first byte
    END .word       ;; the address the program ends before
    DATA .res 128   ;; the program's bytes
    STOP .byte      ;; <STOP_BYTE>
    CHECKSUM .byte  ;; the sum of the data
    SPARE .byte     ;; 0
.endstruct

;; What follows a sector's data.
STOP_BYTE = $FF

.org $FF00

;; Copies the loader into RAM and runs it.
.proc CopyLoader
    lxi h,LoaderImage
    lxi d,RunAddress
    mvi c,<(SectorBuffer - StartDrive)

    ;; Copies a byte.
    ;; Also: MLOOP (MDBL14)
    NextByte:
    mov a,m
    stax d
    inx h
    inx d
    dcr c
    jnz NextByte
    jmp StartDrive
.endproc

;; The loader in the PROM.
;; Also: RCODE (MDBL14)
LoaderImage:

.logicalorg RunAddress

;; Sets the terminal boards and drive 0 up, and steps the head out to track 0.
;; Out: DE = <LoadAddress>
.proc StartDrive
    di

    ; The 88-4PIO's section B sends, for an error's letter.
    xra a
    out Pio4ControlB0
    cma
    out Pio4DataB0
    mvi a,PIO4_STROBED
    out Pio4ControlB0

    ; The 88-2SIO, with one stop bit if A12 is up and two if it isn't.
    mvi a,ACIA_RESET
    out Sio2Control
    in SenseSwitches
    ani CONTROL_SWITCHES
    rrc
    rrc
    adi ACIA_8_BITS
    out Sio2Control

    lxi sp,StackTop

    ;; Turns drive 0 on, which stays off until it has a disk.
    ;; Also: WAITEN (MDBL14)
    WaitForDisk:
    xra a
    out DiskSelect
    in DiskStatus
    ani READY
    jnz WaitForDisk
    mvi a,RESTART_TIMER
    out DiskControl
    jmp CheckTrack

    ;; Steps out a track, once the head may move.
    ;; Also: SEEK00 (MDBL14)
    StepOut:
    in DiskStatus
    ani MAY_STEP
    jnz StepOut
    mvi a,STEP_OUT
    out DiskControl

    ;; Goes on stepping out until the head is on track 0.
    ;; Also: CHK00 (MDBL14)
    CheckTrack:
    in DiskStatus
    ani TRACK_ZERO
    jnz StepOut
    lxi d,LoadAddress
    ; Falls into ReadDisk.
.endproc

;; Reads the disk from the track the head is on, turns the drive off and runs the program.
;; In: DE = where the program goes
.proc ReadDisk
    ;; Starts a track, with its even sectors.
    ;; Also: NXTRAC (MDBL14)
    NextTrack:
    mvi b,0

    ;; Reads sector B, with all its tries.
    ;; Also: NXTSEC (MDBL14)
    NextSector:
    mvi a,TRIES

    ;; Reads sector B, with A tries left, for DE. The three are kept on the stack for another try. The $80 in D has no
    ;; use.
    ;; Also: RDSECT (MDBL14)
    TrySector:
    push psw
    push d
    push b
    push d
    lxi d,$8000 | .sizeof(Sector)
    lxi h,SectorBuffer

    ;; Waits for the sector's start, which its low bit shows for 30 microseconds.
    ;; Also: FNDSEC (MDBL14)
    WaitForSector:
    in DiskSector
    rar
    jc WaitForSector
    ani SECTOR_MASK
    cmp b
    jnz WaitForSector

    ;; Reads a byte, once bit 7 of the status is 0.
    ;; Also: DWAIT (MDBL14)
    NextByte:
    in DiskStatus
    ora a
    jm NextByte
    in DiskData
    mov m,a
    inx h
    dcr e
    jnz NextByte

    ; Moves the data to its place, with its sum in B.
    pop h
    lxi d,SectorBuffer + Sector::DATA
    lxi b,Sector::STOP - Sector::DATA

    ;; Moves a byte, and checks that memory keeps it.
    ;; Also: MOVLUP (MDBL14)
    MoveByte:
    ldax d
    mov m,a
    cmp m
    jnz Fail::Memory
    add b
    mov b,a
    inx d
    inx h
    dcr c
    jnz MoveByte

    ; The stop byte, then the sum.
    ldax d
    cpi STOP_BYTE
    jnz Checked
    inx d
    ldax d
    cmp b

    ;; Goes on if zero is set, and tries the sector again if it isn't.
    ;; Also: RDDONE (MDBL14)
    Checked:
    pop b
    xchg
    jnz TryAgain

    ; Drops the address and the tries, and is done once DE has reached the program's end.
    pop psw
    pop psw
    lhld SectorBuffer + Sector::END
    call Compare
    jnc Done

    ; Two sectors on: after the last even one the first odd one, and after the last odd one the next track.
    inr b
    inr b
    mov a,b
    cpi SECTORS_PER_TRACK
    jc NextSector
    mvi b,1
    jz NextSector

    ;; Steps in, once the head may move.
    ;; Also: WAITHD (MDBL14)
    StepIn:
    in DiskStatus
    ani MAY_STEP
    jnz StepIn
    mvi a,STEP_IN
    out DiskControl
    jmp NextTrack

    ;; Turns the drive off and runs the program.
    ;; Also: LDDONE (MDBL14)
    Done:
    mvi a,TURN_OFF
    out DiskSelect
    jmp LoadAddress

    ;; Tries a sector again, unless its tries have run out.
    ;; Also: BADSEC (MDBL14)
    TryAgain:
    pop d
    pop psw
    dcr a
    jnz TrySector
    ; Falls into Fail.
.endproc

;; Gives up on a sector: leaves 'C' at $0000 and at $0001 the address in <SectorBuffer> of the byte that was wrong, its
;; <Sector::STOP> or <Sector::CHECKSUM>.
;; In: HL = the address
.proc Fail
    mvi a,'C'

    ; The first byte of LXI B, which takes the next instruction as its operand.
    .byte $01

    ;; Gives up on memory that did not keep a byte: leaves 'M' at $0000 and the byte's address at $0001.
    ;; Also: MEMERR (MDBL14)
    Memory:
    mvi a,'M'

    ; Lights INTE, and turns the drive off.
    ei
    sta LoadAddress
    shld LoadAddress + 1
    mov b,a
    mvi a,TURN_OFF
    out DiskSelect
    mov a,b

    ;; Sends the letter to the terminal, whichever board it is on.
    ;; Also: ERHANG (MDBL14)
    SendLetter:
    out SioData
    out Sio2Data
    out PioData
    out Pio4DataB0
    jmp SendLetter
.endproc

;; Compares two addresses.
;; In: DE, HL = the addresses
;; Out: carry = set if HL is the higher, zero = set if they are the same
;; Keeps: B, C, D, E, H, L
;; Also: CMP16 (MDBL14)
.proc Compare
    mov a,d
    cmp h
    rnz
    mov a,e
    cmp l
    ret
.endproc

;; The <Sector> being read, in RAM after the loader. Its first bytes fill the PROM.
;; Also: SECBUF (MDBL14)
SectorBuffer:
.logicalorg
    .res $10000 - *

;; The bytes the loader's stack has, after <SectorBuffer>.
;; Also: SSIZE (MDBL14)
STACK_SIZE = 8

;; The stack's top.
;; Also: STACK (MDBL14)
StackTop = SectorBuffer + .sizeof(Sector) + STACK_SIZE
