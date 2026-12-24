; retrocore: style=strict
;
; TI-99/4A: the sectors of CorComp's disk controller ROM, version of 1986
;
;; The first part of the second bank of [the ROM](Ti99CorComp.asm): the start of the Disk Manager, and the routines for
;; a sector and for a disk's format. Those of 1989 are in [another file](Ti99CorCompSectors.asm).
;;
;; Maintained by hand. Ti99RomSourceTests check that it assembles byte-identically to the ROM.

;; The routines of this bank, for <ToSecondBank>. They end with <ToFirstBank>.
RoutineTable:
    .dbyt 0                             ; not used
    .dbyt MoveMemory                    ; MOVE
    .dbyt ExecuteCode                   ; EXECUTE
    .dbyt PeekMemory                    ; PEEK
    .dbyt PeekVideo                     ; VIDEO_PEEK
    .dbyt PokeMemory                    ; POKE
    .dbyt PokeVideo                     ; VIDEO_POKE
    .dbyt WriteRegister2                ; WRITE_REGISTER
    .dbyt ResetRoutine                  ; RESET
    .dbyt SectorCall::AccessRoutine     ; ACCESS_SECTOR
    .dbyt FormatRoutine                 ; FORMAT_DISK
    .dbyt PowerUpRoutine                ; RUN_AT_POWER_UP
    .dbyt AddCommandsRoutine            ; ADD_COMMANDS
    .dbyt InitLowMemory                 ; INIT
    .dbyt ManagerRoutine                ; RUN_MANAGER
    .dbyt SetBufferKind                 ; SET_BUFFER_KIND
    .dbyt LoadAndRun                    ; LOAD_RUN
    .dbyt LinkCode                      ; LINK
    .dbyt RunFile                       ; RUN
    .dbyt AddBasicRoutine               ; ADD_BASIC_COMMANDS

Copyright:
    .byte "(C) 1986 BY Millers Graphics"

;; Runs the Disk Manager for CALL MGR. If there is none it returns from the statement.
.proc ManagerRoutine
    bl   @StartManager
    li   R11, ToReturn
    b    @ToFirstBank
.endproc

;; Runs the Disk Manager at power-up. If there is none the power-up goes on.
.proc PowerUpRoutine
    bl   @StartManager
    li   R11, AtLastCard::Finish
    b    @ToFirstBank
.endproc

;; Finds a disk with the Disk Manager, loads the program into the memory expansion, and starts it. Without one it
;; returns after a sound. The program's list is in the third sector of its disk, after the letters MA. An item has the
;; number of sectors, the first one, its address in memory, and 0 when another item follows, or else a word that is not
;; 0 and then the program's start.
.proc StartManager
    mov  R11, @ManagerReturn

    ; The console's reset vector, for R10 and R11 of the workspace of `XOP 1`, $FFD8 in the memory expansion.
    mov  @$0000, @$FFEC
    mov  @$0002, @$FFEE
    li   R12, CARD_CRU
    li   R1, 1
    mov  R1, @ManagerDrive

    NextDrive:
    ; Reads the third sector of the drive's disk.
    li   R1, ManagerBuffer
    mov  R1, @Buffer
    li   R1, 2
    mov  R1, @Sector
    mov  @ManagerDrive, R1
    ai   R1, $0100
    ci   R1, $0401
    jh   NoManager

    ; The drive is in the high byte, and the low one is not 0, to read.
    mov  R1, @ManagerDrive
    mov  R1, @Drive
    bl   @SetBootFlags
    bl   @SectorCall
    movb @Result, R1
    jne  NextDrive
    mov  @ManagerBuffer, R2
    ci   R2, 'M' << 8 | 'A'
    jne  NextDrive
    li   R1, ManagerBuffer + $20

    NextItem:
    mov  *R1+, @ManagerSectors
    mov  *R1+, @Sector
    mov  *R1+, @Buffer
    mov  R1, @ManagerItem

    NextSector:
    bl   @SetBootFlags
    bl   @SectorCall
    movb @Result, R1
    jne  NoManager
    inc  @Sector
    mov  @Sector, @Result
    a    @OneSector, @Buffer            ; $0100
    dec  @ManagerSectors
    jne  NextSector
    mov  @ManagerItem, R1
    mov  *R1+, R2
    jeq  NextItem
    movb @ZeroFlags, @RamHighFlags      ; $00, $FF
    mov  *R1, R1
    b    *R1

    ; Nothing comes here.
    movb @ZeroFlags, @RamHighFlags      ; $00, $FF
    mov  @ManagerReturn, R11
    b    *R11
.endproc

;; The tone of <NoManager>: off, the volume, and the two bytes of the frequency.
Tone:
    .byte $9F
    .byte $90
    .byte $8A, $38

;; Sounds a tone, and returns from <StartManager>.
.proc NoManager
    movb @Tone+1, @SoundChip            ; $90
    movb @Tone+2, @SoundChip            ; $8A
    movb @Tone+3, @SoundChip            ; $38
    li   R1, 10000

    Wait:
    dec  R1
    jne  Wait
    movb @Tone, @SoundChip              ; $9F
    movb @ZeroFlags, @RamHighFlags      ; $00, $FF
    mov  @ManagerReturn, R11
    b    *R11
.endproc

;; Tells <SectorCall> that its caller is <StartManager>, with a buffer in the processor's memory.
.proc SetBootFlags
    li   R1, BOOTING | BUFFER_IN_RAM
    movb R1, @RamHighFlags              ; $FF
    b    *R11
.endproc

;; Keeps the drive's byte, whose highest bit says that the buffer is in the processor's memory.
.proc SetBufferKind
    movb @Drive, @RamDriveKind          ; $00
    b    @ToFirstBank
.endproc

OneSector:
    .dbyt $0100

ZeroFlags:
    .dbyt 0

;; Nothing reads it: it is the place in <DriveDensity> for a drive 0.
NoDensity:
    .dbyt $1D17

;; The bits of R5 for the drives with a disk in single density. The first two bytes are also a 1 and a 0, and the third
;; one is a 2.
DriveDensity:
    .dbyt SINGLE_DENSITY_1
    .dbyt SINGLE_DENSITY_1 << 1
    .dbyt SINGLE_DENSITY_1 << 2
    .dbyt SINGLE_DENSITY_1 << 3

OwnOrder:
    .dbyt OWN_ORDER

BufferInRam:
    .dbyt BUFFER_IN_RAM

Booting:
    .dbyt BOOTING

HighBit:
    .dbyt $8000

;; The other bits of a word. Nothing reads them.
LowBits:
    .dbyt $0001, $0002, $0004, $0008
    .dbyt $0010, $0020, $0040, $0080

;; The bit of an instruction that makes `*R2` its source `*R2+`.
AutoIncrement:
    .dbyt $0020

;; The bit that makes `*R2` the destination `*R2+`.
AutoIncrementDestination:
    .dbyt $0800

;; The sectors of a track, in single density and in double.
SingleSectors:
    .dbyt SINGLE_SECTORS

DoubleSectors:
    .dbyt DOUBLE_SECTORS

OneSide:
    .dbyt 1

Zero:
    .dbyt 0

LastDrive:
    .byte DRIVES
    .byte $FC                           ; nothing reads it
    .byte $FF                           ; nor this

IdMark:
    .byte $FE

WriteCheck:
    .byte WRITE_CHECK                   ; the CRC, in what the controller writes to a track
    .byte $4E                           ; nothing reads it

;; What follows the sector's number in single density: the length's code, the CRC, the gap before the data, and the
;; data's mark.
SingleGap:
    .byte 1, WRITE_CHECK
    .res 11, $FF
    .res 6
    .byte $FB

;; The order of the sectors in a track.
SingleOrder:
    .byte 0, 7, 5, 3, 1, 8, 6, 4, 2

;; The marks in double density: the first fifteen bytes are what is before an ID, and all of it is before the data.
DoubleMark:
    .res 12
    .byte $F5, $F5, $F5

DataMark:
    .byte $FB

DoubleOrder:
    .byte $00, $0B, $04, $0F, $08, $01, $0C, $05, $10
    .byte $09, $02, $0D, $06, $11, $0A, $03, $0E, $07
    .byte 0

;; Reads or writes a sector, for this bank and for <ToSecondBank>. After an error it tries again in the other density,
;; five times at most. After a write it reads the sector to compare it.
;;
;; The bits of R5 are:
;;
;; - `STEP_LOW` and `STEP_HIGH`: the drive's step rate, from the card's switches.
;; - `SINGLE_DENSITY_1`, and the next three: the drives' densities.
;; - `OWN_ORDER`, `BUFFER_IN_RAM` and `BOOTING`: flags in the card's RAM. The transfer's own flag for the buffer is in
;;   <RamDriveKind>.
;; - `CHANGED`: the drive isn't the last one, and later that a sector is being transferred.
;;
;; In: Sector = the sector; Drive = the drive; Reading = 0 to write; Buffer = the buffer; <RamDriveKind> negative for a
;;   buffer in the processor's memory.
;; Out: Result = 0, or the error.
;; Entry: AccessRoutine = for <ToSecondBank>
;; Entry: EndTransfer = after a transfer that didn't compare
.proc SectorCall
    mov  R11, @SectorReturn - Pad(R9)

    AccessRoutine:
    bl   @SetUp

    ; The flags from the card's RAM. The sign of the byte that <SetBufferKind> kept says where the buffer is.
    mov  @RamDensities, R5              ; $FFFF
    movb @RamDriveKind, R11             ; $00
    jgt  HasBuffer
    jeq  HasBuffer
    ori  R5, BUFFER_IN_RAM >> 8

    HasBuffer:
    andi R5, $F0F0
    mov  R5, R0
    srl  R5, 4
    swpb R0
    soc  R0, R5
    andi R5, $FF00
    bl   @GetStepRate
    li   R4, 6

    Again:
    movb @Zero, @Result - Pad(R9)       ; $00
    bl   @SelectDrive
    clr  R10
    movb @Drive - Pad(R9), R10
    srl  R10, 7
    coc  @DriveDensity-2(R10), R5
    jeq  Single
    sbz  SINGLE_DENSITY
    jmp  HasDensity

    Single:
    sbo  SINGLE_DENSITY

    HasDensity:
    ; The drive's track. $FF is one that isn't known.
    mov  @CardRam(R10), R0
    andi R0, $F0F0
    mov  R0, R1
    sla  R1, 4
    soc  R1, R0
    andi R0, $FF00
    ci   R0, (TRACKS - 1) << 8
    jle  KnownTrack
    bl   @RestoreHead
    clr  R0

    KnownTrack:
    ; The track and the sector in it.
    sbz  SIDE
    movb R0, @DiskSetTrack              ; $FF
    mov  @Sector - Pad(R9), R1
    clr  R0
    coc  @DriveDensity-2(R10), R5
    jeq  InSingle
    div  @DoubleSectors, R0             ; $0012
    jmp  HasTrack

    InSingle:
    div  @SingleSectors, R0             ; $0009

    HasTrack:
    ; The second side's tracks go from the inside out.
    ci   R0, TRACKS
    jl   Seek
    li   R3, 2 * TRACKS - 1
    s    R0, R3
    jlt  TooLarge
    sbo  SIDE
    mov  R3, R0

    Seek:
    swpb R0
    movb R0, @CardRam(R10)
    src  R0, 12
    movb R0, @RamFlags(R10)
    src  R0, 4
    movb R0, @DiskSetData               ; $FF
    swpb R1
    movb R1, @DiskSetSector             ; $FF
    cb   R0, @DiskTrack                 ; $FF
    jeq  OnTrack
    bl   @SendStep
    .dbyt SEEK
    bl   @WaitForEnd::Test
    sla  R0, 13
    joc  SeekFailed

    OnTrack:
    mov  @Buffer - Pad(R9), R2
    movb @Reading - Pad(R9), R0
    jeq  WriteIt
    coc  @BufferInRam, R5               ; $2000
    jeq  ReadIt
    bl   @SetVdpWrite2
    li   R2, $8C00

    ReadIt:
    bl   @SendCommand
    .dbyt READ_SECTOR
    li   R6, 256
    socb @HighBit, R5                   ; $80
    clr  R0
    movb @Reading - Pad(R9), R0
    jeq  Compare
    sbo  WAIT
    bl   *R9
    jmp  ReadDone

    Compare:
    ; <CompareSectorBytes> goes to <EndTransfer> when a byte isn't the same.
    sbo  WAIT
    bl   @CompareSectorBytes - PutSectorBytes(R9)

    ReadDone:
    szcb @HighBit, R5                   ; $80

    EndTransfer:
    bl   @WaitForEnd

    ; The bits of the controller's status, which are now one place lower.
    sla  R0, 13
    joc  NotFound
    jlt  BadCheck
    coc  @HighBit, R5                   ; $8000
    jeq  Different
    sla  R0, 2
    joc  LostData

    Done:
    b    @Finish

    NotFound:
    bl   @Retry
    .dbyt READ_NOT_FOUND << 8

    BadCheck:
    bl   @Retry
    .dbyt READ_CRC << 8

    LostData:
    bl   @Retry
    .dbyt READ_LOST << 8

    Different:
    bl   @Retry
    .dbyt NOT_VERIFIED << 8

    SeekFailed:
    bl   @Retry
    .dbyt SEEK_ERROR << 8

    ; Nothing comes here.
    bl   @FailSector
    .dbyt BAD_REQUEST << 8

    TooLarge:
    bl   @Retry
    .dbyt BAD_REQUEST << 8

    WriteIt:
    coc  @BufferInRam, R5               ; $2000
    jeq  SendWrite
    bl   @SetVdpRead2
    li   R2, $8800

    SendWrite:
    bl   @SendCommand
    .dbyt WRITE_SECTOR
    li   R6, 256
    sbo  WAIT
    bl   *R9
    bl   @WaitForEnd
    sla  R0, 11
    joc  WriteProtected
    sla  R0, 2
    joc  WriteNotFound
    sla  R0, 2
    joc  WriteLost

    ; A program that has set `NO_VERIFY` in the card's RAM doesn't want the check.
    movb @RamFlags, R2                  ; $FF
    coc  @OwnOrder, R2                  ; $1000
    jeq  Done
    mov  @Buffer - Pad(R9), R2
    coc  @BufferInRam, R5               ; $2000
    jeq  ReadIt
    bl   @SetVdpRead2
    li   R2, $8800
    jmp  ReadIt

    WriteProtected:
    bl   @FailSector
    .dbyt NO_WRITING << 8

    WriteNotFound:
    bl   @Retry
    .dbyt WRITE_NOT_FOUND << 8

    WriteLost:
    bl   @Retry
    .dbyt WRITE_LOST << 8
.endproc

;; The switches of the drives' step rates: for each of the drives 1 to 4 the low bit and the high bit.
StepSwitches:
    tb   18
    tb   22
    tb   21
    tb   15
    tb   20
    tb   14
    tb   19
    tb   17

;; Gets the drive's step rate from the card's switches.
;;
;; Out: R5 = with the bits of the step rate; R10 = the drive, times 2.
.proc GetStepRate
    clr  R10
    movb @Drive - Pad(R9), R10
    srl  R10, 6
    x    @StepSwitches-4(R10)
    jne  HasLow
    ori  R5, STEP_LOW

    HasLow:
    x    @StepSwitches-2(R10)
    jne  Done
    ori  R5, STEP_HIGH

    Done:
    srl  R10, 1
    b    *R11
.endproc

;; Saves the part of the scratchpad for the transfer's code in the card's RAM, and puts the code in the scratchpad:
;; <GetSectorBytes>, or <PutSectorBytes> and <CompareSectorBytes>.
.proc SetUp
    mov  R11, R7
    socb @BufferInRam, @RamFlags        ; $20, $FF
    li   R6, (PutSectorBytes - GetSectorBytes) / 2
    movb @Reading - Pad(R9), R0
    jne  HasSize
    ai   R6, (Finish - PutSectorBytes) / 2 - (PutSectorBytes - GetSectorBytes) / 2
    szcb @BufferInRam, @RamFlags        ; $20, $FF

    HasSize:
    movb @RamDriveKind, R11             ; $00
    jgt  HasDrive
    jeq  HasDrive
    szcb @HighBit, @Drive - Pad(R9)     ; $80

    HasDrive:
    movb @Drive - Pad(R9), R0
    jeq  NoDrive
    cb   R0, @LastDrive                 ; $04
    jh   NoDrive
    mov  R9, R2
    li   R3, RamPad

    SaveNext:
    mov  *R2+, R0
    mov  R0, *R3+
    sla  R0, 4
    mov  R0, *R3+
    dec  R6
    jne  SaveNext
    mov  R9, R2
    movb @Reading - Pad(R9), R0
    jne  ToRead
    li   R3, PutSectorBytes
    li   R6, (Finish - PutSectorBytes) / 2
    jmp  CopyNext

    ToRead:
    li   R6, (PutSectorBytes - GetSectorBytes) / 2
    li   R3, GetSectorBytes

    CopyNext:
    mov  *R3+, *R2+
    dec  R6
    jne  CopyNext

    ; A buffer in the processor's memory: the instructions step the address.
    movb @RamHighFlags, R8              ; $FF
    coc  @BufferInRam, R8               ; $2000
    jeq  Step
    movb @RamDriveKind, R11             ; $00
    jgt  Done
    jeq  Done

    Step:
    movb @Reading - Pad(R9), R0
    jne  StepRead
    soc  @AutoIncrement, *R9            ; $0020
    soc  @AutoIncrementDestination, @CompareSectorBytes - PutSectorBytes(R9) ; $0800
    jmp  Done

    StepRead:
    soc  @AutoIncrementDestination, *R9 ; $0800

    Done:
    b    *R7

    NoDrive:
    bl   @FailSector
    .dbyt BAD_REQUEST << 8
.endproc

;; Reads R6 bytes from the controller to the address in R2. It runs in the scratchpad.
.proc GetSectorBytes
    movb @DiskData, *R2                 ; $FF
    dec  R6
    jne  GetSectorBytes
    b    *R11
.endproc

;; Writes R6 bytes to the controller from the address in R2. It runs in the scratchpad.
.proc PutSectorBytes
    movb *R2, @DiskSetData              ; $FF
    dec  R6
    jne  PutSectorBytes
    b    *R11
.endproc

;; Compares R6 bytes from the controller with those at the address in R2. It runs in the scratchpad.
.proc CompareSectorBytes
    cb   @DiskData, *R2                 ; $FF
    jne  Different
    dec  R6
    jne  CompareSectorBytes
    b    *R11

    Different:
    b    @SectorCall::EndTransfer
.endproc

;; Restores the scratchpad, keeps the drives' densities, and returns.
.proc Finish
    li   R6, (PutSectorBytes - GetSectorBytes) / 2
    movb @RamFlags, R0                  ; $FF
    coc  @BufferInRam, R0               ; $2000
    jeq  HasSize
    ai   R6, (Finish - PutSectorBytes) / 2 - (PutSectorBytes - GetSectorBytes) / 2

    HasSize:
    andi R5, BOOTING | SINGLE_DENSITY_1 * $F
    movb R5, @RamHighFlags              ; $FF
    src  R5, 12
    movb R5, @RamDensities              ; $FF
    src  R5, 4
    mov  @Volume - Pad(R9), R2

    ; The drive goes where TI's controller has it in VDP RAM.
    ai   R2, DRIVE_STATUS
    bl   @SetVdpWrite2
    movb @CardRam, R0                   ; $FF
    srl  R0, 4
    movb R0, @VdpWriteData
    mov  R9, R2
    li   R3, RamPad

    RestoreNext:
    mov  *R3+, R0
    andi R0, $F0F0
    mov  *R3+, R1
    andi R1, $F0F0
    srl  R1, 4
    soc  R1, R0
    mov  R0, *R2+
    dec  R6
    jne  RestoreNext
    coc  @Booting, R5                   ; $4000
    jne  ToCaller
    mov  @SectorReturn - Pad(R9), R11
    b    *R11

    ToCaller:
    movb @RamDriveKind, R11             ; $00
    jgt  Leave
    jeq  Leave
    socb @HighBit, @Drive - Pad(R9)     ; $80
    clr  @RamDriveKind                  ; $00

    Leave:
    b    @ReturnToFirstBank::Go
.endproc

HighHalf:
    .dbyt $F000

;; Formats a disk, and writes $E5 to all of its sectors. After each track it steps in. The second side follows from the
;; outside too.
;;
;; In: Drive = the drive; Reading = the tracks; Result = 2 for double density; Sides = the sides; Buffer = a buffer in
;;   VDP RAM for a track; <SectorOrder> = the order of the sectors, for `OWN_ORDER`.
;; Out: Sector = the disk's sectors; Result = 0, or the error.
.proc FormatRoutine
    ; More than 40 tracks are those of two sides.
    clr  R1
    movb @Reading - Pad(R9), R1
    ci   R1, TRACKS << 8
    jle  HasTracks
    srl  R1, 1
    movb R1, @Reading - Pad(R9)
    movb @DriveDensity+2, @Sides - Pad(R9) ; $02

    HasTracks:
    movb @Sides - Pad(R9), R1
    jeq  OnlyOneSide
    cb   R1, @DriveDensity+2            ; $02
    jle  HasSides

    OnlyOneSide:
    movb @DriveDensity, @Sides - Pad(R9) ; $01

    HasSides:
    szcb @HighHalf, @Drive - Pad(R9)    ; $F0

    ; <Reading> has the number of tracks here, but is 0 for <SetUp>, which then takes the code that writes.
    movb @Reading - Pad(R9), R1
    movb @DriveDensity+1, @Reading - Pad(R9) ; $00
    bl   @SetUp
    movb R1, @Reading - Pad(R9)
    mov  @RamDensities, R5              ; $FFFF
    andi R5, $F0F0
    mov  R5, R0
    srl  R5, 4
    swpb R0
    socb R0, R5
    andi R5, $FF00
    bl   @GetStepRate
    bl   @SelectDrive
    sbz  SIDE
    bl   @RestoreHead
    clr  R10
    cb   @Result - Pad(R9), @DriveDensity+2 ; $02
    jne  Single
    sbz  SINGLE_DENSITY
    b    @DoubleDensity

    Single:
    ; Single density.
    sbo  SINGLE_DENSITY

    NextSide:
    clr  R3

    NextTrack:
    ; Makes the track in the buffer.
    mov  @Buffer - Pad(R9), R2
    bl   @SetVdpWrite2
    clr  R2
    seto R0
    bl   @FillTrack
    .dbyt 12

    NextSector:
    ; A sector's ID: the track, the side, the sector, and the length.
    clr  R0
    bl   @FillTrack
    .dbyt 6
    movb @IdMark, @VdpWriteData         ; $FE
    nop
    movb R3, @VdpWriteData
    nop
    movb R10, @VdpWriteData
    coc  @OwnOrder, R5                  ; $1000
    jeq  FromTable
    movb @SingleOrder(R2), @VdpWriteData
    jmp  AddGap

    FromTable:
    movb @SectorOrder(R2), @VdpWriteData

    AddGap:
    li   R6, -(SingleOrder - SingleGap)

    NextOfGap:
    movb @SingleOrder(R6), @VdpWriteData
    inc  R6
    jne  NextOfGap

    ; The data and its CRC.
    li   R0, $E5E5
    bl   @FillTrack
    .dbyt 256
    movb @WriteCheck, @VdpWriteData     ; $F7
    seto R0
    bl   @FillTrack
    .dbyt 36
    inc  R2
    ci   R2, SINGLE_SECTORS
    jl   NextSector
    bl   @FillTrack
    .dbyt 240

    ; Writes the track. The address has only the buffer's high byte: the low one is the number of sectors, which only
    ; makes the first gap shorter, or 0 for another attempt.
    li   R4, 3

    TryWrite:
    movb @Buffer - Pad(R9), R2
    bl   @SetVdpRead2
    li   R2, $8800
    bl   @SendCommand
    .dbyt WRITE_TRACK
    li   R6, 3159
    sbo  WAIT
    bl   *R9
    bl   @WaitForEnd
    sla  R0, 11
    joc  WriteProtected
    sla  R0, 4
    joc  LostData

    ; The next track.
    bl   @SendStep
    .dbyt STEP_IN
    bl   @WaitForEnd::Test
    ai   R3, $0100
    cb   R3, @Reading - Pad(R9)
    jl   NextTrack
    ai   R10, $0100
    cb   R10, @Sides - Pad(R9)
    jhe  Written
    sbo  SIDE
    bl   @RestoreHead
    jmp  NextSide

    Written:
    ; The number of sectors, and what the caller has to know about the disk.
    bl   @RestoreHead
    movb @Reading - Pad(R9), R0
    srl  R0, 8
    mpy  @SingleSectors, R0             ; $0009
    cb   @OneSide+1, @Sides - Pad(R9)   ; $01
    jeq  HasTotal
    a    R1, R1

    HasTotal:
    mov  R1, @Sector - Pad(R9)
    movb @SingleSectors+1, @Reading - Pad(R9) ; $09
    movb @Zero, @Result - Pad(R9)       ; $00
    b    @Finish

    WriteProtected:
    bl   @FailSector
    .dbyt NO_WRITING << 8

    LostData:
    dec  R4
    jne  TryWrite
    bl   @FailSector
    .dbyt WRITE_LOST << 8

    DoubleDensity:
    ; Double density.
    clr  R3

    NextDoubleTrack:
    mov  @Buffer - Pad(R9), R2
    bl   @SetVdpWrite2
    clr  R2
    li   R0, $4E00
    bl   @FillTrack
    .dbyt 32

    NextDoubleSector:
    li   R6, -(DataMark - DoubleMark)

    NextOfMark:
    movb @DataMark(R6), @VdpWriteData
    inc  R6
    jne  NextOfMark

    ; A sector's ID.
    movb @IdMark, @VdpWriteData         ; $FE
    nop
    movb R3, @VdpWriteData
    nop
    movb R10, @VdpWriteData
    coc  @OwnOrder, R5                  ; $1000
    jeq  FromDoubleTable
    movb @DoubleOrder(R2), @VdpWriteData
    jmp  AddDoubleGap

    FromDoubleTable:
    movb @SectorOrder(R2), @VdpWriteData
    nop

    AddDoubleGap:
    movb @DriveDensity, @VdpWriteData   ; $01
    nop
    movb @WriteCheck, @VdpWriteData     ; $F7
    li   R0, $4E00
    bl   @FillTrack
    .dbyt 22
    li   R6, -(DoubleOrder - DoubleMark)

    NextOfDataMark:
    movb @DoubleOrder(R6), @VdpWriteData
    inc  R6
    jne  NextOfDataMark

    ; The data and its CRC.
    li   R0, $E5E5
    bl   @FillTrack
    .dbyt 256
    movb @WriteCheck, @VdpWriteData     ; $F7
    li   R0, $4E00
    bl   @FillTrack
    .dbyt 28
    inc  R2
    ci   R2, DOUBLE_SECTORS
    jl   NextDoubleSector
    bl   @FillTrack
    .dbyt 190
    li   R4, 3

    TryDoubleWrite:
    movb @Buffer - Pad(R9), R2
    bl   @SetVdpRead2
    li   R2, $8800
    bl   @SendCommand
    .dbyt WRITE_TRACK
    li   R6, 6414
    sbo  WAIT
    bl   *R9
    bl   @WaitForEnd
    sla  R0, 11
    joc  DoubleProtected
    sla  R0, 4
    joc  DoubleLostData

    ; The next track.
    bl   @SendStep
    .dbyt STEP_IN
    bl   @WaitForEnd::Test
    ai   R3, $0100
    cb   R3, @Reading - Pad(R9)
    jl   NextDoubleTrack
    ai   R10, $0100
    cb   R10, @Sides - Pad(R9)
    jhe  DoubleWritten
    sbo  SIDE
    bl   @RestoreHead
    jmp  DoubleDensity

    DoubleWritten:
    bl   @RestoreHead
    movb @Reading - Pad(R9), R0
    srl  R0, 8
    mpy  @DoubleSectors, R0             ; $0012
    cb   @OneSide+1, @Sides - Pad(R9)   ; $01
    jeq  HasDoubleTotal
    a    R1, R1

    HasDoubleTotal:
    mov  R1, @Sector - Pad(R9)
    movb @DoubleSectors+1, @Reading - Pad(R9) ; $12
    movb @Zero, @Result - Pad(R9)       ; $00
    b    @Finish

    DoubleProtected:
    bl   @FailSector
    .dbyt NO_WRITING << 8

    DoubleLostData:
    dec  R4
    jne  TryDoubleWrite
    bl   @FailSector
    .dbyt WRITE_LOST << 8
.endproc

;; Writes a byte to VDP RAM as often as the word after the call says.
;;
;; In: R0 = the byte, in the high half.
.proc FillTrack
    mov  *R11+, R6

    Again:
    movb R0, @VdpWriteData
    dec  R6
    jne  Again
    b    *R11
.endproc

;; Waits for the end of a command.
;;
;; Out: R0 = the controller's status, with bit 0 in the carry already.
;; Entry: Test = leaves the processor's wait on
.proc WaitForEnd
    sbz  WAIT

    Test:
    movb @DiskStatus, R0                ; $FF
    jlt  NotReady
    src  R0, 9
    joc  Test
    b    *R11

    NotReady:
    bl   @FailSector
    .dbyt NOT_READY << 8
.endproc

;; Selects the drive.
;;
;; Out: R5 = the flags with `CHANGED` for another drive than the last one.
.proc SelectDrive
    mov  R11, R7
    szcb @HighBit, R5                   ; $80
    movb @CardRam, R0                   ; $FF
    srl  R0, 4
    cb   R0, @Drive - Pad(R9)
    jeq  HasChange
    socb @HighBit, R5                   ; $80

    HasChange:
    movb @Drive - Pad(R9), R0
    sla  R0, 4
    movb R0, @CardRam                   ; $FF
    srl  R0, 12
    li   R2, $80
    sla  R2, 0
    ai   R12, DRIVE_1 * 2
    ldcr R2, 4
    ai   R12, -DRIVE_1 * 2
    sbz  DRIVE_4
    ci   R0, DRIVES
    jne  Selected
    sbo  DRIVE_4

    Selected:
    ; Another drive's head has to settle.
    coc  @HighBit, R5                   ; $8000
    jne  Done
    li   R0, 3200

    Wait:
    swpb R5
    swpb R5
    dec  R0
    jne  Wait

    Done:
    b    *R7
.endproc

;; Moves the head to track 0.
.proc RestoreHead
    mov  R11, R8
    bl   @SendStep
    .dbyt RESTORE_HEAD

    Wait:
    movb @DiskStatus, R0                ; $FF
    jlt  WaitForEnd::NotReady
    src  R0, 9
    joc  Wait
    movb @DiskStatus, R0                ; $FF
    sla  R0, 6
    joc  AtTrack0
    b    @WaitForEnd::NotReady

    AtTrack0:
    clr  R6
    movb @Drive - Pad(R9), R6
    srl  R6, 7
    mov  @Zero, @CardRam(R6)            ; $0000
    b    *R8
.endproc

;; Tries again in the other density, or fails after the last attempt, with the error in the word after the call.
.proc Retry
    dec  R4
    jeq  FailSector
    clr  R1
    movb @Drive - Pad(R9), R1
    srl  R1, 7
    xor  @DriveDensity-2(R1), R5
    bl   @RestoreHead
    b    @SectorCall::Again
.endproc

;; Ends the operation with the error in the word after the call.
.proc FailSector
    mov  *R11+, R0
    movb R0, @Result - Pad(R9)
    ci   R0, NOT_READY << 8
    jne  Leave

    ; Stops the controller, whose track isn't known now.
    bl   @SendCommand
    .dbyt FORCE_INTERRUPT << 8

    WaitForStop:
    movb @DiskStatus, R0                ; $FF
    src  R0, 9
    joc  WaitForStop
    clr  R6
    movb @Drive - Pad(R9), R6
    srl  R6, 7
    li   R0, $FFFF
    mov  R0, @CardRam(R6)

    Leave:
    b    @Finish
.endproc

;; Sends a command for the head with the drive's step rate.
;;
;; The word after the call is the command, for the high byte.
.proc SendStep
    mov  R5, R0
    sla  R0, 2
    andi R0, $0300
    soc  *R11+, R0
    jmp  SendCommand::Send
.endproc

;; Sends a command, and starts the motors, or lets them go on. If the drive wasn't ready it waits until they have the
;; speed.
;;
;; The word after the call is the command, for the high byte.
;; Entry: Send = with the command in R0
.proc SendCommand
    mov  *R11+, R0

    Send:
    movb @DiskStatus, R6                ; $FF
    sla  R6, 1
    sbz  MOTOR
    sbo  MOTOR
    jnc  IsRunning
    li   R6, 33000

    WaitForSpeed:
    swpb R5
    swpb R5
    dec  R6
    jne  WaitForSpeed

    IsRunning:
    movb R0, @DiskSetCommand            ; $FF
    sbo  HEAD
    swpb R5
    swpb R5
    swpb R5
    swpb R5
    swpb R5
    swpb R5
    b    *R11
.endproc

;; Sets the VDP to write to the address in R2.
.proc SetVdpWrite2
    movb @GplWs + 5 - Pad(R9), *R15
    ori  R2, VDP_WRITE
    movb R2, *R15
    andi R2, VDP_ADDRESS
    b    *R11
.endproc

;; Sets the VDP to read from the address in R2.
.proc SetVdpRead2
    movb @GplWs + 5 - Pad(R9), *R15
    andi R2, VDP_ADDRESS
    movb R2, *R15
    b    *R11
.endproc

;; Resets the card's RAM: no drive is selected, no track is known, and all disks may be in double density.
.proc ResetRoutine
    ; Only the high half of each byte is there.
    li   R0, $0F0F
    li   R6, CardRam
    mov  R0, *R6+
    sla  R0, 4
    mov  R0, *R6+
    mov  R0, *R6+
    mov  R0, *R6+
    mov  R0, *R6+
    srl  R0, 4
    mov  R0, *R6
    bl   @WaitForEnd
    movb @Zero, @Result - Pad(R9)       ; $00
    b    @ReturnToFirstBank::Go
.endproc
