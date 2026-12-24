; retrocore: style=strict
;
; TI-99/4A: the loader and the utilities that a disk controller's ROM puts in the memory expansion
;
;; Texas Instruments' loader and utilities for assembly programs in the low memory of the memory expansion, $2000-$3FFF,
;; as Editor/Assembler has them (TIEA81 sections 16 and 24). Other makers' disk controllers have them in their ROMs, for
;; CALL statements that load and run programs from TI BASIC without that cartridge. In Myarc's ROMs they are pieces with
;; their size, their address in the low memory, and their bytes, and a size of 0 ends them. CorComp's have three pieces,
;; from <LoaderMemory>, <LoaderCode> and <LoaderNames> on. The source that includes this one sets `CORCOMP` to the year
;; of CorComp's version, 1986 or 1989, or else to 0. For Myarc's cards it sets `CARD_BITS` to the number of outputs that
;; turn the card off.
;;
;; The names of a program's symbols are in a table that grows down from <UtilityNames>. An entry has the name, six
;; characters with spaces, and its address. While a program uses a name that has no definition yet, the entry's first
;; word is negative and the address is that of the last place that needs it, which has the address of the one before.
;;
;; The names in this source are our own; the `Also:` entries have those of TI's manual (TIEA81).
;;
;; Maintained by hand. Ti99RomSourceTests check that the ROMs with it assemble byte-identically.

;; A tag's routine in <TagRoutines>.
.macro tagRoutine routine
    .byte (routine - LoadObject::Tag) >> 1
.endmacro

;; An entry of <UtilityNames>: six characters and the address.
.macro utilityName text, address
    .byte text
    .dbyt address
.endmacro

; The loader's errors. Smaller numbers are those of a PAB.
MEMORY_FULL = $0800
ILLEGAL_TAG = $0A00
CHECKSUM_ERROR = $0B00
DUPLICATE_NAME = $0C00
UNRESOLVED_NAME = $0D00

; The console's ROM.

;; Looks at the keyboard.
;; Also: SCAN (TIEA81)
ConsoleScan = $000E

;; Goes on with the GPL interpreter.
ConsoleInterpreter = $006A

;; The tables of the instruction `XML`.
ConsoleXmlTables = $0CFA

; Ports.
VdpStatus = $8802
SoundChip = $8400
SpeechRead = $9000
SpeechWrite = $9400
GromReadData = $9800
GromReadAddress = $9802
GromWriteData = $9C00
GromWriteAddress = $9C02

; The scratchpad.

;; The stack of GPL: the low byte of the address of its last word.
GplStack = $8373

;; The card that the console's search for a device is at.
SearchCru = $83D0

;; The item of the card's list that the search is at.
SearchItem = $83D2

; The variables in the low memory.
.if CORCOMP

;; <NumberRoutine> while no program runs.
NOT_RUNNING = $AA55
.endif

;; The address where the loaded program starts, or 0.
;; Also: UTLTAB (TIEA81)
LoaderEntry = $2022

;; The sum of the bytes of the record, to compare with the checksum.
LoaderChecksum = $202C

;; The address in VDP RAM of the second byte of the file's PAB.
LoaderPab = $202E

;; The return address of a CALL statement.
LoaderReturn = $2030

;; What <DeviceLink> found: the card's CRU address, the routine, the length and the end of the name, and the number of
;; the item with that name.
DeviceCru = $2032
DeviceRoutine = $2034
DeviceNameLength = $2036
DeviceNameEnd = $2038
DeviceVersion = $203A

;; The loader's record.
LoaderRecord = $203C

;; The device's name.
DeviceNameText = $208C

;; The workspace of the small utilities. The next one overlaps it.
UtilityWs = $2094

;; The workspace of <DeviceLink>.
DeviceWs = $209A

;; The workspace that a program starts with.
ProgramWs = $20BA

;; The workspace of the loader.
LoaderWs = $20DA

; Bytes in the code. CorComp's version has them as data.
.if .not CORCOMP

;; $20: the bit of the status register for equal.
EqualBit = DeviceLink::NoCard + 10

;; $AA: the first byte of a card's ROM.
CardMark = XmlLink + 11

;; A period.
Period = LoadObject + 37
.endif

;; The end of the low memory and of the table of the names.
UtilityNamesEnd = $4000

LoaderMemory:
.if .not CORCOMP
    .dbyt $0008, $2000
.endif
.logicalorg $2000

;; The start of the loader's memory. The mark says that the utilities are there.
LoaderMark:
.if CORCOMP
    .dbyt LinkProgram::Start            ; also the mark
    .dbyt LinkProgram::Start            ; the routine of a CALL LINK
    .dbyt LoadProgram::Start            ; the routine of a CALL LOAD

;; The routine that makes a number, while a program runs, and else a mark.
NumberRoutine:
    .dbyt NOT_RUNNING

;; The two values of <NumberRoutine>.
RunningNumberRoutine:
    .dbyt MakeNumber
StoppedNumberRoutine:
    .dbyt NOT_RUNNING

;; The place in the stack of the return addresses of CALL statements, so that a program can use one too. The first one
;; is in the word after the next routine.
LoaderReturnPlace:
    .dbyt LoaderReturns

;; Puts the return address in R10 on the stack.
.proc PushReturn
    inct @LoaderReturnPlace
    mov  @LoaderReturnPlace, R0
    mov  R10, *R0
.endproc

LoaderReturns:
    b    *R11
    .res 4 * 2
    .dbyt 0                             ; <LoaderEntry>
.else
    .dbyt $A55A                         ; the mark
    .dbyt LinkProgram::Start            ; the routine of a CALL LINK
    .dbyt LoadProgram::Start            ; the routine of a CALL LOAD
    .dbyt MakeNumber                    ; the routine that makes a number

.logicalorg
    .dbyt $0008, $2024
.logicalorg $2024
.endif

;; The first free address of the high memory.
FirstHigh:
    .dbyt $A000

;; The last address there, for programs.
LastHigh:
    .dbyt $FFD7

;; The first free address of the low memory, after the utilities.
FirstLow:
    .dbyt UtilitiesEnd

;; The end of the free low memory, where the table of the names starts. Names go in from the end.
LastLow:
    .dbyt UtilityNames

.logicalorg
.if CORCOMP
.logicalorg * - $2000
.endif

;; The utilities' code.
LoaderCode:
.if CORCOMP
.logicalorg
.logicalorg $20FA

LoaderCodeStart:

;; For <MakeNumber>.
NumberBase:
    .dbyt 100

;; The bit of the status register for equal.
EqualBit:
    .dbyt $2000

;; A period.
Period:
    .byte '.'

;; The first byte of a card's ROM.
CardMark:
    .byte $AA
.else
    .dbyt $0596, $20FA
.logicalorg $20FA

;; The instruction `XML $F0` in GPL. Its routine's address is the word at the start of the scratchpad.
GplReturn:
    .dbyt $0FF0
.endif

;; Runs a routine in GPL, for `blwp`. The word after the call is its address.
;; Also: GPLLNK (TIEA81)
GplLinkVector:
    .dbyt UtilityWs
    .dbyt GplLink

;; Runs a routine of the console's ROM, for `blwp`. The word after the call is its number in the tables of `XML`, times
;; $100, or the address, from $8001 on, of a routine's.
;; Also: XMLLNK (TIEA81)
XmlLinkVector:
    .dbyt UtilityWs
    .dbyt XmlLink

;; Looks at the keyboard, as the console does, for `blwp`.
;; Also: KSCAN (TIEA81)
KeyScanVector:
    .dbyt UtilityWs
    .dbyt KeyScan

;; Writes the high byte of R1 to the address in R0 in VDP RAM, for `blwp`.
;; Also: VSBW (TIEA81)
WriteByteVector:
    .dbyt UtilityWs
    .dbyt WriteByte

;; Writes R2 bytes from the address in R1 to the address in R0 in VDP RAM, for `blwp`.
;; Also: VMBW (TIEA81)
WriteManyVector:
    .dbyt UtilityWs
    .dbyt WriteMany

;; Reads the byte at the address in R0 in VDP RAM to the high byte of R1, for `blwp`.
;; Also: VSBR (TIEA81)
ReadByteVector:
    .dbyt UtilityWs
    .dbyt ReadByte

;; Reads R2 bytes from the address in R0 in VDP RAM to the address in R1, for `blwp`.
;; Also: VMBR (TIEA81)
ReadManyVector:
    .dbyt UtilityWs
    .dbyt ReadMany

;; Writes the low byte of R0 to the VDP register that the high byte has the number of, for `blwp`.
;; Also: VWTR (TIEA81)
WriteRegisterVector:
    .dbyt UtilityWs
    .dbyt WriteRegister

;; Calls a device or a subprogram of a card, for `blwp`. The word after the call is 8 for a device and 10 for a
;; subprogram, and <NameEnd> has the address of the name's length in VDP RAM.
;;
;; Out: equal = an error; R0 = its number, in the high byte.
;; Also: DSRLNK (TIEA81)
DeviceLinkVector:
    .dbyt DeviceWs
    .dbyt DeviceLink

;; Loads a file of object code, for `blwp`. <NameEnd> has the address of the length of the name in its PAB.
;;
;; Out: equal = an error; R0 = its number, in the high byte, but see <EndLoad> for Myarc's ROMs.
;; Also: LOADER (TIEA81)
LoaderVector:
    .dbyt LoaderWs
    .dbyt LoadObject

;; Runs a program by its name in the table of the names. A card's routine starts before
;; <LinkProgram::Start>, to turn the card off: two bytes in Myarc's, with R0 0, and four in CorComp's.
;; Entry: Start = without a card
;;
;; In: Float = the name, six characters with spaces.
;; Uses: R0, R1, R2, R12
;; Entry: Finish = returns to the caller of the card with no token for TI BASIC
;; Entry: Return = returns to the caller of the card
.proc LinkProgram
.if CORCOMP
    sbz  BANK
    sbz  CARD

    Start:
    mov  R11, R10
    bl   @PushReturn
.else
    ldcr R0, CARD_BITS

    Start:
    mov  R11, @LoaderReturn
.endif

    ; Not while a name is missing its definition.
    bl   @CheckNames
    jmp  Return

    Next:
    ; The utilities' own names are not looked at.
    ci   R1, UtilityNames
    jeq  Return
    mov  R1, R0
    li   R2, Float

    Compare:
    c    *R0+, *R2+
    jne  Before
.if CORCOMP
    c    *R0+, *R2+
    jne  Before
    c    *R0+, *R2+
    jne  Before
.else
    ci   R2, Float + 6
    jne  Compare
.endif
    mov  *R0, @LoaderEntry
    lwpi ProgramWs
    mov  @LoaderEntry, R0
    jeq  Return
.if CORCOMP
    mov  @RunningNumberRoutine, @NumberRoutine
    bl   *R0
    jmp  Finish

    Return:
    lwpi GplWs
    li   R12, CARD_CRU
    mov  @StoppedNumberRoutine, @NumberRoutine
    mov  @LoaderReturnPlace, R0
    dect @LoaderReturnPlace
    mov  *R0, R11
    b    *R11

    Finish:
.if CORCOMP == 1986
    szcb @BasicToken, @BasicToken
.else
    sb   @BasicToken, @BasicToken
.endif
    jmp  Return
.else
    bl   *R0
    lwpi GplWs

    Finish:
    szcb @BasicToken, @BasicToken

    Return:
    li   R12, CARD_CRU
    mov  @LoaderReturn, R11
    b    *R11
.endif

    Before:
    ai   R1, 8
    jmp  Next
.endproc

;; The routine of <XmlLinkVector>.
.proc XmlLink
    mov  *R14+, @GplWs+2
    lwpi GplWs

    ; A table of the console's ROM, and the place in it.
    mov  R11, @UtilityWs+22
    mov  R1, R2
    ci   R1, $8000
    jh   Go
    srl  R1, 12
    sla  R1, 1
    sla  R2, 4
    srl  R2, 11
    a    @ConsoleXmlTables(R1), R2
    mov  *R2, R2

    Go:
    bl   *R2
    lwpi UtilityWs
    mov  R11, @GplWs+22
    rtwp
.endproc

.if CORCOMP

GplLinkReturn:
    .dbyt GplLink::AfterRoutine

GplLinkGrom:
    .dbyt GROM_XML

;; The routine of <GplLinkVector>.
;;
;; The return address in GROM is that of an instruction `XML`, whose routine is the one that <XmlEntry> has: here
;; <GplLink::AfterRoutine>, from <GplLinkReturn>.
.proc GplLink
    mov  @ConsolePushGrom, @GplWs+8
    mov  *R14+, @GplWs+12
    mov  @XmlEntry, R9
    mov  @GplLinkReturn, @XmlEntry
    lwpi GplWs
    bl   *R4
    mov  @GplLinkGrom, @Pad + 2(R4)
    inct @GplStack - 1
    b    @ConsoleGpl

    AfterRoutine:
    mov  @ConsolePopGrom, R4
    bl   *R4
    lwpi UtilityWs
    mov  R9, @XmlEntry
    rtwp
.endproc
.else

;; The routine of <GplLinkVector>.
.proc GplLink
    ; Looks in the console's GROMs for the bytes of <GplReturn>.
    li   R1, $0300
    li   R2, GromWriteAddress
    movb R1, *R2
    swpb R1
    movb R1, *R2
    swpb R1

    Next:
    cb   @GromReadData, @GplReturn      ; $0F
    jne  NotFirst
    cb   @GromReadData, @GplReturn+1    ; $F0
    jeq  Found
    inc  R1

    NotFirst:
    inc  R1
    jmp  Next

    Found:
    ; Their address goes on the stack of GPL, so that the routine returns to them.
    li   R3, Pad
    li   R4, GplStack
    inct *R4
    movb *R4, R5
    srl  R5, 8
    a    R3, R5
    movb R1, *R5+
    swpb R1
    movb R1, *R5
    li   R6, Returned
    mov  R6, *R3
    movb *R14+, *R2
    movb *R14+, *R2
    lwpi GplWs
    b    @ConsoleInterpreter

    Returned:
    lwpi UtilityWs
    rtwp
.endproc
.endif

;; The routine of <KeyScanVector>.
.proc KeyScan
    lwpi GplWs
    mov  R11, @UtilityWs+22
    bl   @ConsoleScan
    lwpi UtilityWs
    mov  R11, @GplWs+22
    rtwp
.endproc

;; The routine of <WriteByteVector>.
.proc WriteByte
    bl   @SetWrite
    movb @2 * 1(R13), @VdpWriteData
    rtwp
.endproc

;; The routine of <WriteManyVector>.
.proc WriteMany
    bl   @SetWrite

    Next:
    movb *R1+, @VdpWriteData
    dec  R2
    jne  Next
    rtwp
.endproc

;; The routine of <ReadByteVector>.
.proc ReadByte
    bl   @SetWrite::SetRead
    movb @VdpReadData, @2 * 1(R13)
    rtwp
.endproc

;; The routine of <ReadManyVector>.
.proc ReadMany
    bl   @SetWrite::SetRead

    Next:
    movb @VdpReadData, *R1+
    dec  R2
    jne  Next
    rtwp
.endproc

;; The routine of <WriteRegisterVector>.
.proc WriteRegister
    mov  *R13, R1
    movb @R0_LOW(R13), @VdpWriteAddress
    ori  R1, $8000
.if CORCOMP == 1986
    mov  R1, @VdpWriteAddress
.else
    movb R1, @VdpWriteAddress
.endif
    rtwp
.endproc

;; Sets the VDP to the address in the caller's R0, to write or to read.
;;
;; Out: R1 = the caller's R1; R2 = the caller's R2.
;; Entry: SetRead = to read
.proc SetWrite
    li   R1, VDP_WRITE
    jmp  Set

    SetRead:
    clr  R1

    Set:
    mov  *R13, R2
    movb @UtilityWs+5, @VdpWriteAddress
    soc  R1, R2
    movb R2, @VdpWriteAddress
    mov  @2 * 1(R13), R1
    mov  @2 * 2(R13), R2
    b    *R11
.endproc

;; Makes a number of TI BASIC from an integer: the exponent of 100 and $40, and the digits of 100. For a
;; negative one the first word, the exponent and the first digit, is negated.
;;
;; In: Float = the integer; R11 = the return address.
;; Out: Float = the number.
;; Uses: R0, R1, R3, R4, R5, R6, R7, R8
.proc MakeNumber
.if CORCOMP
    li   R4, Float
.else

    ; The routine has no address of its own in it, so that it can also run in the ROM.
    li   R4, Float
    stwp R7
    li   R8, 100
.endif
    mov  *R4, R0
    mov  R4, R6
    clr  *R6+
    clr  *R6+
    mov  R0, R5
    jeq  Return
    abs  R0
    li   R3, $40
    clr  *R6+
    clr  *R6
    ci   R0, 100

    ; One digit, two or three.
    jl   One
    ci   R0, 10000
    jl   Two
    inc  R3
    mov  R0, R1
    clr  R0
.if CORCOMP
    div  @NumberBase, R0
    movb @GplWs+3, @3(R4)
.else
    div  R8, R0
    movb @3(R7), @3(R4)
.endif

    Two:
    inc  R3
    mov  R0, R1
    clr  R0
.if CORCOMP
    div  @NumberBase, R0
    movb @GplWs+3, @2(R4)
.else
    div  R8, R0
    movb @3(R7), @2(R4)
.endif

    One:
.if CORCOMP
    movb @GplWs+1, @1(R4)
    movb @GplWs+7, *R4
.else
    movb @1(R7), @1(R4)
    movb @7(R7), *R4
.endif

    ; R5 is negative now when the number wasn't. Only a negative one is negated.
    inv  R5
    jlt  Return
    neg  *R4

    Return:
    b    *R11
.endproc

;; The routine of <DeviceLinkVector>.
;; Entry: Fail = ends with the error in R1
.proc DeviceLink
    mov  *R14+, R5
    szcb @EqualBit, R15                 ; $20
    mov  @NameEnd, R0
    mov  R0, R9
    ai   R9, -8

    ; The name up to a period. One of more than seven characters is only refused after it is copied, and a long one
    ; writes over the workspaces after <DeviceNameText>.
    blwp @ReadByteVector
    movb R1, R3
    srl  R3, 8
    seto R4
    li   R2, DeviceNameText

    NextCharacter:
    inc  R0
    inc  R4
    c    R4, R3
    jeq  NameEnds
    blwp @ReadByteVector
    movb R1, *R2+
    cb   R1, @Period                    ; $2E
    jne  NextCharacter

    NameEnds:
    ; The name's length goes where the console's search puts it, and the address after the name.
    mov  R4, R4
    jeq  NoError
    ci   R4, 7
    jgt  NoError
    clr  @SearchCru
    mov  R4, @NameLength
    mov  R4, @DeviceNameLength
    inc  R4
    a    R4, @NameEnd
    mov  @NameEnd, @DeviceNameEnd

    ; Looks at the cards.
    lwpi GplWs
    clr  R1
    li   R12, $0F00

    NextCard:
    mov  R12, R12
    jeq  NoCard
    sbz  0

    NoCard:
    ai   R12, $0100
    clr  @SearchCru
    ci   R12, $2000
    jeq  NoDevice
    mov  R12, @SearchCru
    sbo  0
    li   R2, CARD_ROM
    cb   *R2, @CardMark                 ; $AA
    jne  NextCard
    a    @DeviceWs+10, R2
    jmp  Item

    NextItem:
    mov  @SearchItem, R2
    sbo  0

    Item:
    mov  *R2, R2
    jeq  NextCard
    mov  R2, @SearchItem
    inct R2
    mov  *R2+, R9
    movb @NameLength+1, R5
    jeq  Call
    cb   R5, *R2+
    jne  NextItem
    srl  R5, 8
    li   R6, DeviceNameText

    Compare:
    cb   *R6+, *R2+
    jne  NextItem
    dec  R5
    jne  Compare

    Call:
    ; The number of the item with this name, which a card's routine can look at.
    inc  R1
    mov  R1, @DeviceVersion
    mov  R9, @DeviceRoutine
    mov  R12, @DeviceCru
    bl   *R9

    ; A card that doesn't want the call returns here, and one that does two bytes on.
    jmp  NextItem

    ; The error is in the PAB.
    sbz  0
    lwpi DeviceWs
    mov  R9, R0
    blwp @ReadByteVector
    srl  R1, 13
    jne  Fail
    rtwp

    NoDevice:
    lwpi DeviceWs

    NoError:
    clr  R1

    Fail:
    swpb R1
    movb R1, *R13
    socb @EqualBit, R15                 ; $20
    rtwp
.endproc

;; Loads a file of object code. A card's routine starts before <LoadProgram::Start>, to turn the card off:
;; two bytes in Myarc's, with R0 0, and four in CorComp's.
;; Entry: Start = without a card
;;
;; In: NameEnd = the address of the name's length, in its PAB in VDP RAM.
.proc LoadProgram
.if CORCOMP
    sbz  BANK
    sbz  CARD

    Start:
    mov  R11, R10
    bl   @PushReturn
    lwpi ProgramWs
    blwp @LoaderVector
.else
    ldcr R0, CARD_BITS

    Start:
    mov  R11, @LoaderReturn
    lwpi ProgramWs
    blwp @LoaderVector
    lwpi GplWs
.endif
    jeq  Failed
    b    @LinkProgram::Finish

    Failed:
.if CORCOMP == 1986
    seto @BasicToken
.endif
    b    @LinkProgram::Return
.endproc

;; The routine of <LoaderVector>. A tag before each item in a record says what it is.
;;
;; Uses: R0, R1, R2, R3, R4, R5, R6, R7, R8, R9, R10, R12
;; Entry: Tag = the routines of the tags are at offsets from it, in <TagRoutines>
;; Entry: Next = the next item
.proc LoadObject
    clr  @LoaderEntry
    szcb @EqualBit, R15                 ; $20
    mov  @NameEnd, R0
    blwp @DeviceLinkVector
    .dbyt 8
    jeq  EndLoad::Failed

    ; The PAB is for reads now.
    ai   R0, -9
    li   R1, READ << 8
    blwp @WriteByteVector
    inc  R0
    mov  R0, @LoaderPab

    ; R5 is the program's start, R7 the next address, and R12 not 0 for a compressed file.
    mov  @FirstHigh, R7
    mov  R7, R5
    clr  R12
    bl   @ReadRecord

    ; The first byte of a compressed file.
    ci   R3, 1
    jne  LoadItems
    inc  R12
    clr  R3
    jmp  LoadItems::First

    Tag:
    ci   R3, 'F'                        ; 'F', the end of a record
    jne  LoadItems

    NextRecord:
    clr  R2

    Next:
    bl   @ReadRecord::NextByte

    ; A colon ends the file.
    ci   R3, ':'
    jne  Tag
    bl   @CloseObjectFile

    ; It runs by itself when it has an entry.
    mov  @LoaderEntry, R0
    jeq  Return
    bl   @CheckNames
    jmp  EndLoad::Failed

.if CORCOMP
    mov  @RunningNumberRoutine, @NumberRoutine
.endif

    ; The caller's R11 has the address to go back to.
    mov  R14, @2 * 11(R13)
    mov  @LoaderEntry, R14

    Return:
    rtwp
.endproc

.if .not CORCOMP

;; Closes the file.
;;
;; Uses: R0, R1, R10
.proc CloseObjectFile
    mov  R11, R10
    mov  @LoaderPab, R0
    dec  R0
    li   R1, CLOSE << 8
    blwp @WriteByteVector
    bl   @ReadRecord
    b    *R10
.endproc

.endif

;; Ends the load with an error.
;;
;; In: R0 = its number, in the high half. In Myarc's ROMs closing the file loses it: the caller gets the high byte of
;;   the buffer's address.
;; Entry: Failed = without closing the file
.proc EndLoad
.if CORCOMP
    mov  R0, R9
    bl   @CloseObjectFile
    mov  R9, R0

    Failed:
    movb R0, *R13

    ; The utilities have to be loaded again, and no program's name is left.
    clr  @LoaderMark
    li   R0, UtilityNames
    mov  R0, @LastLow
.else
    bl   @CloseObjectFile

    Failed:
    movb R0, *R13
.endif
    socb @EqualBit, R15                 ; $20
    rtwp
.endproc

;; Loads the items of a record.
;; Entry: First = with the tag's number in R3
;; Entry: Module, Entry, AbsoluteEntry, Checksum, Origin, AbsoluteOrigin, Data, AbsoluteData, Reference,
;; AbsoluteReference, Definition, AbsoluteDefinition = the routines of the tags
;; Entry: OutOfMemory = for no more memory
;; Entry: Fail = ends with the error in R0
.proc LoadItems
    bl   @GetDigit

    First:
    clr  R4
    movb @TagRoutines(R3), R4
    srl  R4, 7
    mov  R8, @LoaderChecksum
    bl   @GetItemNumber
    b    @LoadObject::Tag(R4)

    Module:
    ; Tag 0: the program's length, and its name. It goes to the high memory, or when it doesn't fit there to the low.
    inc  R0
    andi R0, ~1 & $FFFF
    mov  @FirstHigh, R4
    a    R0, R4
    joc  Low
    c    R4, @LastHigh
    jh   Low
    mov  @FirstHigh, R5
    mov  R4, @FirstHigh
    jmp  Fits

    Low:
    mov  @FirstLow, R4
    a    R0, R4
    c    R4, @LastLow
    jhe  OutOfMemory
    mov  @FirstLow, R5
    mov  R4, @FirstLow

    Fits:
    mov  R5, R7

    SkipName:
    ; The name's eight characters, which are not used. Tag I has only such a name.
    li   R9, 8

    NextCharacter:
    bl   @ReadRecord::NextByte
    dec  R9
    jne  NextCharacter

    ToNext:
    jmp  LoadObject::Next

    OutOfMemory:
    li   R0, MEMORY_FULL

    ToFail:
    jmp  EndLoad

    Entry:
    ; Tag 2, and 1 for an absolute address: where to start.
    a    R5, R0

    AbsoluteEntry:
    mov  R0, @LoaderEntry
    jmp  LoadObject::Next

    Checksum:
    ; Tag 7: with the bytes before it the sum is 0.
    a    R0, @LoaderChecksum
    jeq  LoadObject::Next
    li   R0, CHECKSUM_ERROR

    Fail:
    jmp  ToFail

    Origin:
    ; Tag A, and 9 for an absolute address: where the next words go.
    a    R5, R0

    AbsoluteOrigin:
    mov  R0, R7
    jmp  LoadObject::Next

    Data:
    ; Tag C, and B for a word that doesn't move with the program.
    a    R5, R0

    AbsoluteData:
    movb R0, *R7+
    movb @LoaderWs+1, *R7+
    jmp  LoadObject::Next

    Reference:
    ; Tag 3, and 4 for an absolute address: a name that the program uses, and the last place that needs it. Each place
    ; has the address of the one before.
    a    R5, R0

    AbsoluteReference:
    bl   @GetSymbol
    mov  R0, R0
    jeq  Drop

    NextName:
    ai   R6, -8
    c    R6, R4
    jh   CompareName

    ; There is no definition yet: a negative first word says so.
    neg  *R4

    Continue:
    jmp  LoadObject::Next

    CompareName:
    c    *R4, *R6
    jne  NextName
    c    @2(R4), @2(R6)
    jne  NextName
    c    @4(R4), @4(R6)
    jne  NextName

    ; Puts the address in all the places.
    mov  @6(R6), R3

    NextPlace:
    mov  *R0, R9
    mov  R3, *R0
    mov  R9, R0
    jne  NextPlace

    Drop:
    ; The name is no longer necessary in the table.
    ai   R4, 8
    mov  R4, @LastLow
    jmp  Continue

    Definition:
    ; Tag 5, and 6 for an absolute address: a name that the program defines.
    a    R5, R0

    AbsoluteDefinition:
    bl   @GetSymbol

    NextOther:
    ai   R6, -8

    Other:
    c    R6, R4
    jeq  Continue
    mov  *R6, R10
    jgt  Positive
    neg  R10

    Positive:
    c    *R4, R10
    jne  NextOther
    c    @2(R4), @2(R6)
    jne  NextOther
    c    @4(R4), @4(R6)
    jne  NextOther

    ; Another definition, or a place that has waited for this one.
    mov  *R6, R10
    jgt  Duplicate
    mov  @6(R6), R3

    NextUse:
    mov  *R3, R9
    mov  R0, *R3
    mov  R9, R3
    jne  NextUse

    ; Takes that entry out of the table: the ones before it move up.
    mov  R6, R9
    s    R4, R9
    mov  R6, R10
    ai   R10, 8
    mov  R6, R3

    Move:
    dect R3
    dect R10
    mov  *R3, *R10
    dect R9
    jne  Move
    ai   R4, 8
    mov  R4, @LastLow
    jmp  Other

    Duplicate:
    ; The caller's R1 has the address of the name.
    mov  R4, @2 * 1(R13)
    li   R0, DUPLICATE_NAME

    ToError:
.if CORCOMP
    b    @EndLoad
.else
    b    @Fail
.endif
.endproc

;; Ends for no more memory.
.proc NoRoom
    b    @LoadItems::OutOfMemory
.endproc

;; Reads a name to a new entry in the table of the names.
;;
;; In: R0 = its address.
;; Out: R4 = the entry; R6 = the table's end.
;; Uses: R3, R9, R10
.proc GetSymbol
    mov  R11, R10
    li   R9, 6
    mov  @LastLow, R6
    ai   R6, -8
    mov  R6, R4
    c    R6, @FirstLow
    jl   NoRoom
    mov  R6, @LastLow

    Next:
    bl   @ReadRecord::NextByte
    movb @LoaderWs+7, *R6+
    dec  R9
    jne  Next
    mov  R0, *R6
    li   R6, UtilityNamesEnd
    b    *R10
.endproc

;; Reads the number after a tag: two bytes of a compressed file, or four hexadecimal digits.
;;
;; Out: R0 = the number.
;; Uses: R3, R9, R10
.proc GetItemNumber
    mov  R11, R10
    clr  R0
    mov  R12, R12
    jeq  Digits
    bl   @ReadRecord::NextByte
    movb @LoaderWs+7, R0
    bl   @ReadRecord::NextByte
    a    R3, R0
    b    *R10

    Digits:
    li   R9, 4

    Next:
    bl   @ReadRecord::NextByte
    bl   @GetDigit
    sla  R0, 4
    a    R3, R0
    dec  R9
    jne  Next
    b    *R10
.endproc

;; Gives the value of a hexadecimal digit, or of a letter after F for a tag.
;;
;; In: R3 = the character.
;; Out: R3 = the value.
;; Entry: IllegalTag = ends for a tag that there isn't
.proc GetDigit
    ai   R3, -'0'
    ci   R3, 10
    jl   Return
    ai   R3, 10 - ('A' - '0')
.if CORCOMP == 1989
    ci   R3, $12
.else
    ; The last tag is $12. This lets seven more letters go on to the bytes after <TagRoutines>.
    ci   R3, $19
.endif
    jh   IllegalTag

    Return:
    b    *R11

    IllegalTag:
    li   R0, ILLEGAL_TAG
    jmp  LoadItems::ToError
.endproc

;; Calls the device of <DeviceLink>'s last call again, and gets the record.
;;
;; Out: R1 = the next byte's address; R2 = the bytes left; R3 = the byte; R8 = the sum.
;; Uses: R0
;; Entry: NextByte = gets the next byte, from the next record at the end of this one
.proc ReadRecord
    lwpi GplWs
    li   R0, DeviceCru
    mov  *R0+, R12
    mov  *R0+, R9
    mov  *R0+, @NameLength
    mov  *R0+, @NameEnd
    mov  *R0, R1
    sbo  0
    cb   @$4000, @CardMark              ; $AA
    jne  NoDevice
    bl   *R9
    jmp  NoDevice

    ; The status, the buffer's address and the length of the records, for R0, R1 and R2.
    sbz  0
    lwpi LoaderWs
    mov  @LoaderPab, R0
    li   R1, LoaderWs + 1
    li   R2, 4
    blwp @ReadManyVector
    sb   R0, R0
    srl  R0, 5
    jne  Failed
    srl  R2, 8
    mov  R1, R0
    li   R1, LoaderRecord
    blwp @ReadManyVector
    clr  R8

    NextByte:
    dec  R2
    jlt  ReadRecord
    movb *R1+, R3
    srl  R3, 8
    a    R3, R8
    b    *R11

    NoDevice:
    lwpi LoaderWs
    clr  R0

    Failed:
    swpb R0
    b    @EndLoad::Failed
.endproc

;; Looks for a name without a definition in the table of the names.
;;
;; Out: R1 = the table's start, and it returns two bytes on; or R0 = the error, and it returns to the caller's next
;;   word.
.proc CheckNames
    li   R1, UtilityNames + 8

    Next:
    ai   R1, -8
    mov  *R1, R0
    jlt  Missing
    c    @LastLow, R1
    jne  Next
    inct R11
    b    *R11

    Missing:
    li   R0, UNRESOLVED_NAME
    b    *R11
.endproc

.if CORCOMP

;; Closes the file.
;;
;; Uses: R0, R1, R10
.proc CloseObjectFile
    mov  R11, R10
    mov  @LoaderPab, R0
    dec  R0
    li   R1, CLOSE << 8
    blwp @WriteByteVector
    bl   @ReadRecord
    b    *R10
.endproc
.endif

;; The routines of the tags 0 to 9 and A to I: the distance from <LoadObject::Tag> in words. The check of a tag also
;; lets J to P through, whose bytes are after the table, except in CorComp's version of 1989.
TagRoutines:
    tagRoutine LoadItems::Module        ; tag 0
    tagRoutine LoadItems::AbsoluteEntry ; 1
    tagRoutine LoadItems::Entry         ; 2
    tagRoutine LoadItems::Reference     ; 3
    tagRoutine LoadItems::AbsoluteReference ; 4
    tagRoutine LoadItems::Definition    ; 5
    tagRoutine LoadItems::AbsoluteDefinition ; 6
    tagRoutine LoadItems::Checksum      ; 7
    tagRoutine LoadObject::Next         ; 8, a checksum to ignore
    tagRoutine LoadItems::AbsoluteOrigin ; 9
    tagRoutine LoadItems::Origin        ; A
    tagRoutine LoadItems::AbsoluteData  ; B
    tagRoutine LoadItems::Data          ; C
    tagRoutine GetDigit::IllegalTag     ; D
    tagRoutine GetDigit::IllegalTag     ; E
    tagRoutine LoadObject::NextRecord   ; F, the end of a record
    tagRoutine GetDigit::IllegalTag     ; G
    tagRoutine GetDigit::IllegalTag     ; H
    tagRoutine LoadItems::SkipName      ; I
    .byte 0

UtilitiesEnd:
.logicalorg
.if CORCOMP
.logicalorg * - $2000
.endif

;; The table of the utilities' names.
LoaderNames:
.if CORCOMP
.logicalorg
.else
    .dbyt $00C8, $3F38
.endif
.logicalorg $3F38

;; The names that every program can use, in the table that <LoadObject> adds a program's names to.
UtilityNames:
    utilityName "UTLTAB", LoaderEntry
    utilityName "PAD   ", Pad
    utilityName "GPLWS ", GplWs
    utilityName "SOUND ", SoundChip
    utilityName "VDPRD ", VdpReadData
    utilityName "VDPSTA", VdpStatus
    utilityName "VDPWD ", VdpWriteData
    utilityName "VDPWA ", VdpWriteAddress
    utilityName "SPCHRD", SpeechRead
    utilityName "SPCHWT", SpeechWrite
    utilityName "GRMRD ", GromReadData
    utilityName "GRMRA ", GromReadAddress
    utilityName "GRMWD ", GromWriteData
    utilityName "GRMWA ", GromWriteAddress
    utilityName "SCAN  ", ConsoleScan
    utilityName "XMLLNK", XmlLinkVector
    utilityName "KSCAN ", KeyScanVector
    utilityName "VSBW  ", WriteByteVector
    utilityName "VMBW  ", WriteManyVector
    utilityName "VSBR  ", ReadByteVector
    utilityName "VMBR  ", ReadManyVector
    utilityName "VWTR  ", WriteRegisterVector
    utilityName "DSRLNK", DeviceLinkVector
    utilityName "LOADER", LoaderVector
    utilityName "GPLLNK", GplLinkVector

.logicalorg
.if CORCOMP
.logicalorg * - $2000

LoaderNamesEnd:
.logicalorg
.else
    .dbyt 0
.endif
