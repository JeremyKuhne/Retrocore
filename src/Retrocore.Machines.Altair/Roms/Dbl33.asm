; retrocore: style=strict
;; An early version of MITS's Disk Boot Loader (DBL), taken to be 3.3: the 256-byte PROM at $FF00 that boots an
;; 88-DCDD's 8-inch disk in drive 0. The operator sets the front panel's address switches to $FF00 and runs. It
;; assembles byte-identically to the PROM (AltairPromSourceTests).
;;
;; <CopyLoader> copies the loader into RAM at <RunAddress>, as the PROM is too slow to keep up with a disk, and jumps
;; to it. <StartDrive> steps the head out to track 0; <ReadDisk> then reads the disk into memory from <LoadAddress>
;; until it has as many bytes as the sectors' headers say, deselects the drive, and runs what it read.
;;
;; A <Sector> is 137 bytes, of which the loader reads the first 134. The sectors of a program are every other one on
;; the disk, so a track's even sectors are read first and then its odd ones.
;;
;; It differs from DBL 4.1 (Dbl.asm) in these ways:
;;
;; - The loader runs at $4C00, not $2C00.
;; - The PROM has <CassetteBootstrap> too, at $FF13, which loads MITS's cassettes of version 3.2, such as Extended
;;   BASIC.
;; - It sets up no terminal's board, and doesn't light the front panel's INTE light at an error.
;; - It selects drive 0 once and does not wait for it to have a disk. Without one it hangs.
;; - It waits for the head to settle before it looks for a track's sectors.
;; - A program that ends above the PROM's start is an error, 'O'.
;; - An error's letter goes only to the 88-SIO, and nothing is left in memory. The others are 'C' for a sector that
;;   could not be read in <TRIES> tries and 'M' for memory that did not keep a byte.
;;
;; The historical names are those of Mike Douglas's disassembly, which found the version by its cassette loader:
;; MITS's first Disk BASIC was 3.3 and its other BASICs were 3.2. Its names for bits that the loader doesn't use are
;; left out: cHDUNLD, cINTEN, cINTDIS, cHCSON, cWRTEN, sENWD, sDSKEN and sINTEN. So are sNRDA and sNEWSEC, the bits it
;; tests as a sign and a carry; start, <CopyLoader>'s address less the distance the loader moves; IMGOFF and IMGEND, the
;; loader's offset in the PROM and its end; and ROMOFF, that distance, as `.logicalorg` gives the addresses here.

.cpu I8080

;; Where the program goes, and where it starts.
;; Also: LOADADR (DBL17)
LoadAddress = $0000

;; Where the loader runs, copied from the PROM.
;; Also: RAMLOC (DBL17)
RunAddress = $4C00

;; Where the PROM is.
;; Also: ROMLOC (DBL17)
PromAddress = $FF00

;; How many times a sector is tried.
;; Also: RETRIES (DBL17)
TRIES = 16

;; The sectors on a track.
SECTORS_PER_TRACK = 32

;; The 88-SIO's data port, where an error's letter goes.
;; Also: SIODATA (DBL17)
SioData = $01

;; The 88-ACR's status port, whose bit 0 is low when a byte waits.
;; Also: ACRCTL (DBL17)
CassetteStatus = $06

;; The 88-ACR's data port.
;; Also: ACRDATA (DBL17)
CassetteData = $07

; The 88-DCDD's registers.

;; The drive's status, when read. Each bit is 0 when what it says is true.
;; Also: DSTATUS (DBL17)
DiskStatus = $08

;; Selects a drive, by its number, when written.
;; Also: DSELECT (DBL17)
DiskSelect = $08

;; The sector under the head, when read: bit 0 is 0 as it starts, and its number is above that.
;; Also: DSECTOR (DBL17)
DiskSector = $09

;; Commands to the drive, when written.
;; Also: DCMD (DBL17)
DiskControl = $09

;; The bytes read from the disk.
;; Also: DDATA (DBL17)
DiskData = $0A

;; <DiskStatus>: the head may be stepped.
;; Also: sMOVEOK (DBL17)
MAY_STEP = $02

;; <DiskStatus>: the head is loaded and has settled.
;; Also: sHDSTAT (DBL17)
HEAD_SETTLED = $04

;; <DiskStatus>: the head is on track 0.
;; Also: sTRACK0 (DBL17)
TRACK_ZERO = $40

;; <DiskSelect>: deselects the drive.
;; Also: cDSLCT (DBL17)
DESELECT = $80

;; <DiskControl>: steps the head in a track.
;; Also: cSTEPI (DBL17)
STEP_IN = $01

;; <DiskControl>: steps the head out a track.
;; Also: cSTEPO (DBL17)
STEP_OUT = $02

;; <DiskControl>: loads the head.
;; Also: cHDLOAD (DBL17)
LOAD_HEAD = $04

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

.org PromAddress

;; Copies the loader into RAM and runs it.
.proc CopyLoader
    lxi h,LoaderImage
    lxi d,RunAddress
    mvi c,<(SectorBuffer - StartDrive)

    ;; Copies a byte.
    ;; Also: moveLp (DBL17)
    NextByte:
    mov a,m
    stax d
    inx h
    inx d
    dcr c
    jnz NextByte
    jmp StartDrive
.endproc

;; Where MITS's cassettes of version 3.2 want their checksum loader to end. Its low byte is both the loader's length and
;; the byte the tape's leader is of.
CassetteLoaderEnd = $4EAE

;; Loads a MITS cassette of version 3.2 from the 88-ACR, when run at $FF13, as the bootstrap an operator otherwise
;; keys in does: it passes over the tape's leader, reads the checksum loader after it into memory from its last byte
;; to its first, and runs that.
.proc CassetteBootstrap
    lxi h,CassetteLoaderEnd

    ;; Reads a byte, if one waits. Each return below comes back here, by the address the stack pointer is set to.
    ;; Also: casLoop (DBL17)
    NextByte:
    lxi sp,ReturnAddress
    in CassetteStatus
    rar
    rc
    in CassetteData

    ; The leader's byte is L's until the loader begins.
    cmp l
    rz

    ; Runs the loader once its first byte is in.
    dcr l
    mov m,a
    rnz
    pchl

    ;; The stack: where the returns go.
    ;; Also: jmpStk (DBL17)
    ReturnAddress:
    .word NextByte
.endproc

;; The loader in the PROM.
LoaderImage:

.logicalorg RunAddress

;; Selects drive 0, loads its head and steps it out to track 0.
;; Out: DE = <LoadAddress>
;; Also: ramImg (DBL17)
.proc StartDrive
    di
    lxi sp,StackTop
    xra a
    out DiskSelect
    mvi a,LOAD_HEAD
    out DiskControl
    jmp CheckTrack

    ;; Steps out a track, once the head may move.
    ;; Also: home (DBL17)
    StepOut:
    in DiskStatus
    ani MAY_STEP
    jnz StepOut
    mvi a,STEP_OUT
    out DiskControl

    ;; Goes on stepping out until the head is on track 0.
    ;; Also: chkTrk0 (DBL17)
    CheckTrack:
    in DiskStatus
    ani TRACK_ZERO
    jnz StepOut
    lxi d,LoadAddress
    ; Falls into ReadDisk.
.endproc

;; Reads the disk from the track the head is on, deselects the drive and runs the program.
;; In: DE = where the program goes
.proc ReadDisk
    ;; Starts a track, with its even sectors.
    ;; Also: loadTrk (DBL17)
    NextTrack:
    mvi b,0

    ;; Waits for the head to settle.
    ;; Also: waitHd (DBL17)
    WaitForHead:
    in DiskStatus
    ani HEAD_SETTLED
    jnz WaitForHead

    ;; Reads sector B, with all its tries.
    ;; Also: nextSec (DBL17)
    NextSector:
    mvi a,TRIES

    ;; Reads sector B, with A tries left, for DE. The three are kept on the stack for another try. The $80 in D has no
    ;; use.
    ;; Also: readSec (DBL17)
    TrySector:
    push psw
    push d
    push b
    push d
    lxi d,$8000 | .sizeof(Sector)
    lxi h,SectorBuffer

    ;; Waits for the sector's start, which its low bit shows for 30 microseconds.
    ;; Also: waitSec (DBL17)
    WaitForSector:
    in DiskSector
    rar
    jc WaitForSector
    ani SECTOR_MASK
    cmp b
    jnz WaitForSector

    ;; Reads two bytes: one once bit 7 of the status is 0, and the next without looking, which has come by then.
    ;; Also: rdLoop (DBL17)
    NextBytes:
    in DiskStatus
    ora a
    jm NextBytes
    in DiskData
    mov m,a
    inx h
    dcr e
    jz MoveData
    dcr e
    in DiskData
    mov m,a
    inx h
    jnz NextBytes

    ;; Moves the data to its place, with its sum in B.
    ;; Also: secDone (DBL17)
    MoveData:
    pop h
    lxi d,SectorBuffer + Sector::DATA
    lxi b,Sector::STOP - Sector::DATA

    ;; Moves a byte, and checks that memory keeps it.
    ;; Also: movLoop (DBL17)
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
    ;; Also: movDone (DBL17)
    Checked:
    pop b
    xchg
    jnz TryAgain

    ; Drops the address and the tries, and is done once DE has reached the program's end, which must not be above
    ; the PROM's start.
    pop psw
    pop psw
    lhld SectorBuffer + Sector::END
    push d
    lxi d,PromAddress
    call Compare
    pop d
    jc Fail::Overwrite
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
    ;; Also: stepNxt (DBL17)
    StepIn:
    in DiskStatus
    ani MAY_STEP
    jnz StepIn
    mvi a,STEP_IN
    out DiskControl
    jmp NextTrack

    ;; Deselects the drive and runs the program.
    ;; Also: done (DBL17)
    Done:
    mvi a,DESELECT
    out DiskSelect
    jmp LoadAddress

    ;; Tries a sector again, unless its tries have run out.
    ;; Also: readErr (DBL17)
    TryAgain:
    pop d
    pop psw
    dcr a
    jnz TrySector
    ; Falls into Fail.
.endproc

;; Gives up on a sector, with the letter 'C'.
;; Also: secErr (DBL17)
.proc Fail
    mvi a,'C'

    ; The first byte of LXI B, which takes the next instruction as its operand.
    .byte $01

    ;; Gives up on a program that ends above the PROM's start, with the letter 'O'.
    ;; Also: oWrtErr (DBL17)
    Overwrite:
    mvi a,'O'

    ; Another LXI B.
    .byte $01

    ;; Gives up on memory that did not keep a byte, with the letter 'M'.
    ;; Also: memErr (DBL17)
    Memory:
    mvi a,'M'

    mov b,a
    mvi a,DESELECT
    out DiskSelect
    mov a,b

    ;; Sends the letter to the 88-SIO for good, whether or not it is ready for it.
    ;; Also: errHang (DBL17)
    SendLetter:
    out SioData
    jmp SendLetter
.endproc

;; Compares two addresses.
;; In: DE, HL = the addresses
;; Out: carry = set if HL is the higher, zero = set if they are the same
;; Keeps: B, C, D, E, H, L
;; Also: cmpDEHL (DBL17)
.proc Compare
    mov a,d
    cmp h
    rnz
    mov a,e
    cmp l
    ret
.endproc

;; The <Sector> being read, in RAM after the loader. Its first bytes fill the PROM.
;; Also: dskBuf (DBL17)
SectorBuffer:
.logicalorg
    .res $10000 - *

;; The bytes the loader's stack has, after <SectorBuffer>.
STACK_SIZE = 8

;; The stack's top.
;; Also: STACK (DBL17)
StackTop = SectorBuffer + .sizeof(Sector) + STACK_SIZE
