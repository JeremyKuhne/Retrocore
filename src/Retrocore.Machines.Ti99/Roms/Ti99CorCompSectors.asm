; retrocore: style=strict
;
; TI-99/4A: the sectors of CorComp's disk controller ROM, version of 1989
;
;; The first part of the second bank of [the ROM](Ti99CorComp.asm): the start of the Disk Manager, and the routines for
;; a sector and for a disk's format.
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

;; Runs the Disk Manager for CALL MGR. If there is none it returns from the statement.
.proc ManagerRoutine
    bl   @StartManager
    li   R11, ToReturn
    b    @ToFirstBank
.endproc

;; Runs the Disk Manager at power-up. If there is none the power-up goes on.
.proc PowerUpRoutine
    bl   @StartManager
    li   R11, PowerUp::Finish + 4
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
    jh   Fail

    ; The drive is in the high byte, and the low one is not 0, to read.
    mov  R1, @ManagerDrive
    mov  R1, @Drive
    movb @BootFlags, @RamHighFlags      ; $60, $FF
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
    movb @BootFlags, @RamHighFlags      ; $60, $FF
    bl   @SectorCall
    movb @Result, R1
    jne  Fail
    inc  @Sector
    a    @OneSector, @Buffer            ; $0100
    dec  @ManagerSectors
    jne  NextSector
    mov  @ManagerItem, R1
    mov  *R1+, R2
    jeq  NextItem
    movb @ZeroFlags, @RamHighFlags      ; $00, $FF
    mov  *R1, R1
    b    *R1

    Fail:
    ; A tone.
    movb @Tone, @SoundChip              ; $8A
    movb @Tone+1, @SoundChip            ; $38
    movb @Tone+2, @SoundChip            ; $90
    li   R1, 10000

    Wait:
    dec  R1
    jne  Wait
    movb @Tone+3, @SoundChip            ; $9F
    movb @ZeroFlags, @RamHighFlags      ; $00, $FF
    mov  @ManagerReturn, R11
    b    *R11
.endproc

OneSector:
    .dbyt $0100

ZeroFlags:
    .byte 0

BootFlags:
    .byte (BOOTING | BUFFER_IN_RAM) >> 8

Tone:
    .byte $8A, $38, $90
    .byte $9F                           ; and off

;; Keeps the drive's byte, whose highest bit says that the buffer is in the processor's memory.
.proc SetBufferKind
    movb @Drive, @RamDriveKind          ; $FF
    b    @ToFirstBank
.endproc

Zero:
    .dbyt 0

;; The bit of R5 for a disk's second side.
SecondSide:
    .dbyt SECOND_SIDE

;; The bit of an instruction that makes `*R2` its source `*R2+`.
AutoIncrement:
    .dbyt $0020

;; The bits of R5 for the drives with a disk in single density. The first byte is also a 1, and the third one a 2.
DriveDensity:
    .dbyt SINGLE_DENSITY_1
    .dbyt SINGLE_DENSITY_1 << 1
    .dbyt SINGLE_DENSITY_1 << 2

;; The bit, in the high byte, that makes `*R2` the destination `*R2+`, and the controller's bit for the second side. It
;; is also the fourth drive's in <DriveDensity>.
AutoIncrementDestination:
    .dbyt SINGLE_DENSITY_1 << 3

OwnOrder:
    .dbyt OWN_ORDER

BufferInRam:
    .dbyt BUFFER_IN_RAM

Booting:
    .dbyt BOOTING

HighBit:
    .dbyt $8000

HighHalf:
    .dbyt $F000

;; The sectors of a track, in single density and in double.
SingleSectors:
    .dbyt SINGLE_SECTORS

DoubleSectors:
    .dbyt DOUBLE_SECTORS

StopCommand:
    .byte FORCE_INTERRUPT

WriteCheck:
    .byte WRITE_CHECK                   ; the CRC, in what the controller writes to a track

IdMark:
    .byte $FE

;; What follows the sector's number in single density: the length's code, the CRC, the gap before the data, and the
;; data's mark.
SingleGap:
    .byte 1, WRITE_CHECK
    .res 11, $FF
    .res 6
    .byte $FB

;; How much further on in the order each track begins than the one before.
SingleSkew:
    .byte 6

;; The order of the sectors in a track.
SingleOrder:
    .byte 0, 5, 1, 6, 2, 7, 3, 8, 4

;; The marks in double density: the first fifteen bytes are what is before an ID, and all of it is before the data.
DoubleMark:
    .res 12
    .byte $F5, $F5, $F5

DataMark:
    .byte $FB

DoubleSkew:
    .byte 12

DoubleOrder:
    .byte $00, $06, $0C, $01, $07, $0D, $02, $08, $0E
    .byte $03, $09, $0F, $04, $0A, $10, $05, $0B, $11

;; Reads or writes a sector, for this bank and for <ToSecondBank>. After an error it tries again in the other density,
;; five times at most. After a write it reads the sector to compare it.
;;
;; The bits of R5 are:
;;
;; - `SECOND_SIDE`: the second side.
;; - `STEP_LOW` and `STEP_HIGH`: the drive's step rate, from the card's switches.
;; - `SINGLE_DENSITY_1`, and the next three: the drives' densities.
;; - `OWN_ORDER`, `BUFFER_IN_RAM` and `BOOTING`: flags in the card's RAM.
;; - `CHANGED`: the drive isn't the last one, and later that a write is being checked.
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
    bl   @SelectDrive
    li   R4, 6

    Again:
    movb @Zero, @Result - Pad(R9)       ; $00
    czc  @DriveDensity-2(R10), R5
    jeq  Double
    sbo  SINGLE_DENSITY
    jmp  HasDensity

    Double:
    sbz  SINGLE_DENSITY

    HasDensity:
    ; The drive's track. $FF is one that isn't known.
    mov  @CardRam(R10), R0
    andi R0, $F0F0
    mov  R0, R1
    sla  R1, 4
    socb R1, R0
    ci   R0, TRACKS << 8
    jl   KnownTrack
    bl   @RestoreHead
    clr  R0

    KnownTrack:
    ; The track and the sector in it.
    movb R0, @DiskSetTrack              ; $FF
    clr  R0
    mov  @Sector - Pad(R9), R1
    czc  @DriveDensity-2(R10), R5
    jeq  InDouble
    div  @SingleSectors, R0             ; $0009
    jmp  HasTrack

    InDouble:
    div  @DoubleSectors, R0             ; $0012

    HasTrack:
    ; The second side's tracks go from the inside out.
    ci   R0, TRACKS
    jl   FirstSide
    neg  R0
    ai   R0, 2 * TRACKS - 1
    jlt  TooLarge
    sbo  SIDE
    soc  @SecondSide, R5                ; $0001
    jmp  Seek

    FirstSide:
    sbz  SIDE
    szc  @SecondSide, R5                ; $0001

    Seek:
    swpb R0
    movb R0, @CardRam(R10)
    movb R0, R2
    sla  R2, 4
    movb R2, @RamFlags(R10)
    swpb R1
    movb R1, @DiskSetSector             ; $FF
    cb   R0, @DiskTrack                 ; $FF
    jeq  OnTrack
    movb R0, @DiskSetData               ; $FF
    bl   @SendStep
    .dbyt SEEK

    WaitForSeek:
    bl   @WaitForEnd::Test
    srl  R0, 4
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
    bl   @SendSide
    .dbyt READ_SECTOR
    li   R6, 256
    sbo  WAIT
    movb @Reading - Pad(R9), R0
    jeq  Compare
    bl   *R9
    jmp  ReadDone

    Compare:
    ; <CompareSectorBytes> goes to <EndTransfer> when a byte isn't the same.
    socb @HighBit, R5                   ; $80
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
    jlt  LostData

    Done:
    b    @Finish

    TooLarge:
    bl   @Retry
    .dbyt BAD_REQUEST << 8

    SeekFailed:
    bl   @Retry
    .dbyt SEEK_ERROR << 8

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

    WriteIt:
    coc  @BufferInRam, R5               ; $2000
    jeq  SendWrite
    bl   @SetVdpRead2
    li   R2, $8800

    SendWrite:
    bl   @SendSide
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
    movb @RamFlags, R0                  ; $FF
    coc  @OwnOrder, R0                  ; $1000
    jeq  Done
    mov  @Buffer - Pad(R9), R2
    coc  @BufferInRam, R5               ; $2000
    jeq  ReadIt
    bl   @SetVdpRead2
    li   R2, $8800
    jmp  ReadIt

    WriteNotFound:
    bl   @Retry
    .dbyt WRITE_NOT_FOUND << 8

    WriteLost:
    bl   @Retry
    .dbyt WRITE_LOST << 8

    WriteProtected:
    bl   @FailSector
    .dbyt NO_WRITING << 8
.endproc

;; Tries again in the other density, or fails after the last attempt, with the error in the word after the call.
.proc Retry
    dec  R4
    jne  TryAgain
    b    @FailSector

    TryAgain:
    xor  @DriveDensity-2(R10), R5
    bl   @RestoreHead
    b    @SectorCall::Again
.endproc

;; Formats a disk, and writes $E5 to all of its sectors. After each track it steps in. The second side follows from the
;; outside too.
;;
;; In: Drive = the drive; Reading = the tracks; Result = 2 for double density; Sides = the sides; Buffer = a buffer in
;;   VDP RAM for a track; <SectorOrder> = the order of the sectors, for `OWN_ORDER`.
;; Out: Sector = the disk's sectors; Result = 0, or the error.
.proc FormatRoutine
    ; More than 40 tracks are those of two sides.
    movb @Reading - Pad(R9), R0
    ci   R0, (TRACKS + 1) << 8
    jl   HasTracks
    srl  R0, 1
    movb R0, @Reading - Pad(R9)
    movb @DriveDensity+2, @Sides - Pad(R9) ; $02

    HasTracks:
    movb @Sides - Pad(R9), R0
    jeq  OneSide
    ci   R0, 3 << 8
    jl   HasSides

    OneSide:
    movb @DriveDensity, @Sides - Pad(R9) ; $01

    HasSides:
    szcb @HighHalf, @Drive - Pad(R9)    ; $F0

    ; <Reading> has the number of tracks here, but is 0 for <SetUp>, which then takes the code that writes.
    movb @Reading - Pad(R9), R1
    movb @Zero, @Reading - Pad(R9)      ; $00
    bl   @SetUp
    movb R1, @Reading - Pad(R9)
    bl   @SelectDrive
    sbz  SIDE
    bl   @RestoreHead
    clr  R7
    cb   @Result - Pad(R9), @DriveDensity+2 ; $02
    jne  Single
    b    @DoubleDensity

    Single:
    ; Single density.
    sbo  SINGLE_DENSITY
    coc  @OwnOrder, R5                  ; $1000
    jeq  FindSkew
    movb @SingleSkew, R8                ; $06
    srl  R8, 8
    jmp  HasSkew

    FindSkew:
    li   R0, SectorOrder
    bl   @GetSkew
    .dbyt SINGLE_SECTORS, 3

    HasSkew:
    mov  R8, @Sector - Pad(R9)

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
    movb R7, @VdpWriteData
    jne  Side2

    ; The second side's tracks start where the first side's ended.
    movb R3, R0
    jmp  HasNumber

    Side2:
    li   R0, $4F00
    sb   R3, R0

    HasNumber:
    srl  R0, 8
    mpy  @Sector - Pad(R9), R0
    a    R2, R1
    div  @SingleSectors, R0             ; $0009
    coc  @OwnOrder, R5                  ; $1000
    jeq  FromTable
    movb @SingleOrder(R1), @VdpWriteData
    jmp  AddGap

    FromTable:
    movb @SectorOrder(R1), @VdpWriteData

    AddGap:
    li   R6, -(SingleSkew - SingleGap)

    NextOfGap:
    movb @SingleSkew(R6), @VdpWriteData
    inc  R6
    jne  NextOfGap

    ; The data and its CRC.
    li   R0, $E500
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
    .dbyt 236

    ; Writes the track.
    li   R4, 3

    TryWrite:
    mov  @Buffer - Pad(R9), R2
    bl   @SetVdpRead2
    li   R2, $8800
    bl   @SendCommand
    .dbyt WRITE_TRACK
    li   R6, 3155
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
    ai   R7, $0100
    cb   R7, @Sides - Pad(R9)
    jhe  Written
    sbo  SIDE
    bl   @RestoreHead
    b    @NextSide

    Written:
    ; The number of sectors, and what the caller has to know about the disk.
    bl   @RestoreHead
    movb @Reading - Pad(R9), R0
    srl  R0, 8
    mpy  @SingleSectors, R0             ; $0009
    cb   @DriveDensity, @Sides - Pad(R9) ; $01
    jeq  HasTotal
    a    R1, R1

    HasTotal:
    mov  R1, @Sector - Pad(R9)
    movb @SingleSectors+1, @Reading - Pad(R9) ; $09
    movb @Zero, @Result - Pad(R9)       ; $00
    b    @Finish

    LostData:
    dec  R4
    jne  TryWrite
    bl   @FailSector
    .dbyt WRITE_LOST << 8

    WriteProtected:
    bl   @FailSector
    .dbyt NO_WRITING << 8

    DoubleDensity:
    ; Double density.
    sbz  SINGLE_DENSITY
    coc  @OwnOrder, R5                  ; $1000
    jeq  FindDoubleSkew
    movb @DoubleSkew, R8                ; $0C
    srl  R8, 8
    jmp  HasDoubleSkew

    FindDoubleSkew:
    li   R0, SectorOrder
    bl   @GetSkew
    .dbyt DOUBLE_SECTORS, 4

    HasDoubleSkew:
    mov  R8, @Sector - Pad(R9)

    NextDoubleSide:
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
    movb R7, @VdpWriteData
    jne  DoubleSide2
    movb R3, R0
    jmp  HasDoubleNumber

    DoubleSide2:
    li   R0, $4F00
    sb   R3, R0

    HasDoubleNumber:
    srl  R0, 8
    mpy  @Sector - Pad(R9), R0
    a    R2, R1
    div  @DoubleSectors, R0             ; $0012
    coc  @OwnOrder, R5                  ; $1000
    jeq  FromDoubleTable
    movb @DoubleOrder(R1), @VdpWriteData
    jmp  AddDoubleGap

    FromDoubleTable:
    movb @SectorOrder(R1), @VdpWriteData
    nop

    AddDoubleGap:
    movb @DriveDensity, @VdpWriteData   ; $01
    nop
    movb @WriteCheck, @VdpWriteData     ; $F7
    li   R0, $4E00
    bl   @FillTrack
    .dbyt 22
    li   R6, -(DoubleSkew - DoubleMark)

    NextOfDataMark:
    movb @DoubleSkew(R6), @VdpWriteData
    inc  R6
    jne  NextOfDataMark

    ; The data and its CRC.
    li   R0, $E500
    bl   @FillTrack
    .dbyt 256
    movb @WriteCheck, @VdpWriteData     ; $F7
    li   R0, $4E00
    bl   @FillTrack
    .dbyt 24
    inc  R2
    ci   R2, DOUBLE_SECTORS
    jl   NextDoubleSector
    bl   @FillTrack
    .dbyt 158
    li   R4, 3

    TryDoubleWrite:
    mov  @Buffer - Pad(R9), R2
    bl   @SetVdpRead2
    li   R2, $8800
    bl   @SendCommand
    .dbyt WRITE_TRACK
    li   R6, 6310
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
    ai   R7, $0100
    cb   R7, @Sides - Pad(R9)
    jhe  DoubleWritten
    sbo  SIDE
    bl   @RestoreHead
    b    @NextDoubleSide

    DoubleWritten:
    bl   @RestoreHead
    movb @Reading - Pad(R9), R0
    srl  R0, 8
    mpy  @DoubleSectors, R0             ; $0012
    cb   @DriveDensity, @Sides - Pad(R9) ; $01
    jeq  HasDoubleTotal
    a    R1, R1

    HasDoubleTotal:
    mov  R1, @Sector - Pad(R9)
    movb @DoubleSectors+1, @Reading - Pad(R9) ; $12
    movb @Zero, @Result - Pad(R9)       ; $00
    b    @Finish

    DoubleLostData:
    dec  R4
    jne  TryDoubleWrite
    bl   @FailSector
    .dbyt WRITE_LOST << 8

    DoubleProtected:
    bl   @FailSector
    .dbyt NO_WRITING << 8
.endproc

;; Finds the skew for an order of sectors, so that the head is ready for the next track's first sector after the last.
;;
;; In: R0 = the order; the first word after the call = the sectors; the second one = the sectors that pass during a
;;   step.
;; Out: R8 = how much further on in the order each track begins than the one before.
.proc GetSkew
    mov  *R11+, R8
    clr  R6

    NextPlace:
    movb *R0+, R1
    srl  R1, 8
    jne  NotFirst
    mov  R6, R2
    jmp  Go

    NotFirst:
    dec  R1
    jne  NotSecond
    mov  R6, R3
    jmp  Go

    NotSecond:
    inct R1
    c    R1, R8
    jne  Go
    mov  R6, R4

    Go:
    inc  R6
    c    R6, R8
    jne  NextPlace

    ; From the first sector to the second one, the last sector's place, and the step.
    s    R2, R3
    a    R4, R3
    a    *R11+, R3
    a    R8, R3
    clr  R2
    div  R8, R2
    s    R3, R8
    b    *R11
.endproc

;; Writes a byte to VDP RAM as often as the word after the call says.
;;
;; In: R0 = the byte, in the high half.
;; Entry: Again = with the count in R6
.proc FillTrack
    mov  *R11+, R6

    Again:
    movb R0, @VdpWriteData
    dec  R6
    jne  Again
    b    *R11
.endproc

;; Gets the flags from the card's RAM, saves the part of the scratchpad for the transfer's code there, and puts the code
;; in the scratchpad: <GetSectorBytes>, or <PutSectorBytes> and <CompareSectorBytes>.
;;
;; Out: R5 = the flags.
.proc SetUp
    movb @RamHighFlags, R5              ; $FF
    andi R5, $F000
    movb @RamDensities, R0              ; $FF
    srl  R0, 4
    socb R0, R5
    movb @RamDriveKind, R0              ; $FF

    ; The sign of the byte that <SetBufferKind> kept.
    jgt  HasKind
    jeq  HasKind
    szcb @HighBit, @Drive - Pad(R9)     ; $80
    socb @BufferInRam, R5               ; $20

    HasKind:
    mov  R9, R2
    li   R3, RamPad
    movb @Reading - Pad(R9), R0
    jne  ToRead
    li   R4, PutSectorBytes
    li   R6, (Finish - PutSectorBytes) / 2
    szcb @BufferInRam, @RamFlags        ; $20, $FF
    jmp  CopyNext

    ToRead:
    li   R4, GetSectorBytes
    li   R6, (PutSectorBytes - GetSectorBytes) / 2
    socb @BufferInRam, @RamFlags        ; $20, $FF

    CopyNext:
    mov  *R2, R0
    mov  R0, *R3+
    sla  R0, 4
    mov  R0, *R3+
    mov  *R4+, *R2+
    dec  R6
    jne  CopyNext

    ; A buffer in the processor's memory: the instructions step the address.
    coc  @BufferInRam, R5               ; $2000
    jne  Done
    movb @Reading - Pad(R9), R0
    jne  StepRead
    soc  @AutoIncrement, *R9            ; $0020
    socb @AutoIncrementDestination, @CompareSectorBytes - PutSectorBytes(R9) ; $08
    jmp  Done

    StepRead:
    socb @AutoIncrementDestination, *R9 ; $08

    Done:
    b    *R11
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
    mov  R9, R2
    li   R3, RamPad
    movb @RamFlags, R0                  ; $FF
    coc  @BufferInRam, R0               ; $2000
    jeq  WasReading
    li   R6, (Finish - PutSectorBytes) / 2
    jmp  RestoreNext

    WasReading:
    li   R6, (PutSectorBytes - GetSectorBytes) / 2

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
    andi R5, BOOTING | SINGLE_DENSITY_1 * $F
    movb R5, @RamHighFlags              ; $FF
    movb R5, R0
    sla  R0, 4
    movb R0, @RamDensities              ; $FF
    mov  @Volume - Pad(R9), R2

    ; The drive goes where TI's controller has it in VDP RAM.
    ai   R2, DRIVE_STATUS
    bl   @SetVdpWrite2
    movb @CardRam, R0                   ; $FF
    srl  R0, 4
    movb R0, @VdpWriteData
    coc  @Booting, R5                   ; $4000
    jne  ToCaller
    mov  @SectorReturn - Pad(R9), R11
    b    *R11

    ToCaller:
    movb @RamDriveKind, R0              ; $FF
    jgt  Leave
    jeq  Leave
    socb @HighBit, @Drive - Pad(R9)     ; $80
    movb @Zero, @RamDriveKind           ; $00, $FF

    Leave:
    b    @ReturnToFirstBank::Go
.endproc

;; The switches of the drives' step rates: the high bit for the drives 1 to 4, and the low bit.
StepSwitches:
    tb   22
    tb   23
    tb   24
    tb   17

StepSwitchesLow:
    tb   18
    tb   21
    tb   20
    tb   19

;; Selects the drive and gets its step rate.
;;
;; Out: R10 = the drive, times 2; R5 = the flags with `CHANGED` for another drive than the last one.
.proc SelectDrive
    clr  R10
    movb @Drive - Pad(R9), R10
    jeq  NoDrive
    ci   R10, DRIVES << 8
    jh   NoDrive
    movb @CardRam, R0                   ; $FF
    srl  R0, 4
    cb   R0, R10
    jeq  SameDrive
    movb R10, R0
    movb R0, R1
    sla  R1, 4
    movb R1, @CardRam                   ; $FF
    socb @HighBit, R5                   ; $80
    jmp  Select

    SameDrive:
    szcb @HighBit, R5                   ; $80

    Select:
    srl  R0, 8
    li   R1, $80
    sla  R1, 0
    ai   R12, DRIVE_1 * 2
    ldcr R1, 3
    ai   R12, -DRIVE_1 * 2
    ci   R0, DRIVES
    jne  NotDrive4
    sbo  DRIVE_4
    jmp  Selected

    NotDrive4:
    sbz  DRIVE_4

    Selected:
    ; Another drive's head has to settle.
    coc  @HighBit, R5                   ; $8000
    jne  GetStepRate
    li   R6, 3214

    Wait:
    swpb R5
    swpb R5
    dec  R6
    jne  Wait

    GetStepRate:
    srl  R10, 7
    x    @StepSwitches-2(R10)
    jne  HasHigh
    ori  R5, STEP_HIGH

    HasHigh:
    x    @StepSwitchesLow-2(R10)
    jne  Done
    ori  R5, STEP_LOW

    Done:
    b    *R11

    NoDrive:
    bl   @FailSector
    .dbyt BAD_REQUEST << 8
.endproc

;; Moves the head to track 0.
.proc RestoreHead
    mov  R11, R8
    bl   @SendStep
    .dbyt RESTORE_HEAD
    bl   @WaitForEnd::Test
    srl  R0, 2
    jnc  WaitForEnd::NotReady
    li   R6, 3214

    Wait:
    dec  R6
    jne  Wait
    clr  @CardRam(R10)
    b    *R8
.endproc

;; Waits for the end of a command.
;;
;; Out: R0 = the controller's status, with bit 0 in the carry already.
;; Entry: Test = leaves the processor's wait on
.proc WaitForEnd
    sbz  WAIT

    Test:
    ; With the motors off the drive has no disk.
    tb   MOTORS_OFF
    jeq  NotReady
    movb @DiskStatus, R0                ; $FF
    srl  R0, 9
    joc  Test
    sbz  HEAD
    b    *R11

    NotReady:
    bl   @FailSector
    .dbyt NOT_READY << 8
.endproc

;; Ends the operation with the error in the word after the call.
.proc FailSector
    mov  *R11, R0
    movb R0, @Result - Pad(R9)
    ci   R0, NOT_READY << 8
    jne  Leave

    ; Stops the controller, whose track isn't known now.
    bl   @SendCommand
    .dbyt FORCE_INTERRUPT << 8

    WaitForStop:
    movb @DiskStatus, R0                ; $FF
    srl  R0, 9
    joc  WaitForStop
    sbz  HEAD
    seto @CardRam(R10)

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

;; Sends a command for a sector, which compares the side.
;;
;; The word after the call is the command, for the high byte.
.proc SendSide
    mov  *R11+, R0
    coc  @SecondSide, R5                ; $0001
    jne  SendCommand::Send
    socb @AutoIncrementDestination, R0  ; $08
    jmp  SendCommand::Send
.endproc

;; Sends a command, and starts the motors, or lets them go on. If they were off it waits until they have the speed.
;;
;; The word after the call is the command, for the high byte.
;; Entry: Send = with the command in R0
.proc SendCommand
    mov  *R11+, R0

    Send:
    tb   MOTORS_OFF
    sbz  MOTOR
    sbo  MOTOR
    jne  IsRunning
    li   R6, 37500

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

;; Resets the controller and the card's RAM.
.proc ResetRoutine
    ; The reset turns all outputs off, the card's and the bank's too, so its code runs in the scratchpad.
    li   R0, ResetCode
    mov  R9, R1
    mov  *R0+, *R1+
    mov  *R0+, *R1+
    mov  *R0+, *R1+
    mov  *R0, *R1
    sbo  16
    bl   *R9
    sbz  16
    inct R12
    ldcr @Zero, 8                       ; $0000
    dect R12
    sbz  SINGLE_DENSITY
    sbz  12
    sbz  13
    sbo  MOTOR
    movb @StopCommand, @DiskSetCommand  ; $D0, $FF

    ; No drive is selected, no track is known, and all disks may be in double density.
    li   R0, CardRam
    clr  *R0+
    seto *R0+
    seto *R0+
    seto *R0+
    seto *R0+
    clr  *R0

    Wait:
    movb @DiskStatus, R0                ; $FF
    srl  R0, 9
    joc  Wait
    movb @Zero, @Result - Pad(R9)       ; $00
    b    @ReturnToFirstBank::Go
.endproc

;; Resets the outputs, as the software reset of a TMS 9901 does, and turns the card and the second bank on again. It
;; runs in the scratchpad.
.proc ResetCode
    sbz  31
    sbo  CARD
    sbo  BANK
    b    *R11
.endproc
