; retrocore: style=strict
;
; TI-99/4A TI Extended BASIC: the utilities that CALL INIT puts in the memory expansion
;
;; The utilities for programs in machine code, which `CALL INIT` copies from the cartridge's last GROM to $2000. A
;; program that `CALL LOAD` has loaded, and that `CALL LINK` runs, uses them by `blwp` with the vectors at the start: to
;; read and set the arguments of CALL LINK, to read and write VDP RAM, and to run routines of Extended BASIC's ROM. TI's
;; manual of Editor/Assembler describes them (TIEA81 sections 17 and 24), and has their names, which are the `Also:`
;; entries here.
;;
;; A CALL LINK leaves its arguments on the value stack in VDP RAM, eight bytes each. <CallCount> has how many they
;; are, <CallValues> the address of the entry before the program's name, which is before them, and the scratchpad's
;; first bytes their kinds: 0 for a number and 1 for a string that are expressions, 2 and 3 for a variable with a
;; number or a string, and 4 and 5 for an array. A variable's or an array's entry has the address of its symbol, and
;; in the second half that of its value; a string variable's has the place of the string's address, and in the second
;; half that address and the length.
;;
;; <Ti99ExtendedBasic.asm> includes this source.

.cpu tms9900

;; A jump to the next instruction, which gives the VDP or a GROM time between two accesses.
.macro nop
    jmp  *+2
.endmacro

.logicalorg $2000

; The scratchpad. The names are those of the GROMs' source with another beginning where that has the offset of the same
; place.
Pad = $8300
CallValues = Pad + $10
CallCount = Pad + $12
BasicStringSize = Pad + $0C
BasicNewString = Pad + $1C
BasicErrorNumber = Pad + $22
BasicOptionBase = Pad + $43

;; The value for a variable, and the name for CALL LINK.
;; Also: FAC (TIEA81)
PadFac = Pad + $4A

;; The workspace of the console's GPL interpreter, which Extended BASIC's ROM uses too.
;; Also: GPLWS (TIEA81)
GplWorkspace = $83E0

; The console's ROM.
;; Looks at the keyboard.
;; Also: SCAN (TIEA81)
ConsoleScan = $000E

;; Goes back to GPL with the condition bit set, by which <Ti99ExtendedBasic.asm> knows of an error.
ConsoleSetCondition = $00CE

; Extended BASIC's ROM.
;; The addresses of the routines for `XML $70` and on.
BasicRoutines = $6010

; Places in that table, which are what the word after a `blwp` with <XmlLinkVector> has.
MAKE_ROOM_WORD = 2 * (MAKE_ROOM - COLLECT_STRINGS)
GET_STRING_WORD = 2 * (GET_STRING_SPACE - COLLECT_STRINGS)
PUSH_VALUE_WORD = 2 * (PUSH_VALUE - COLLECT_STRINGS)
ASSIGN_VALUE_WORD = 2 * (ASSIGN_VALUE - COLLECT_STRINGS)

;; The table's size. A larger number is an address.
ROUTINES_SIZE = $40

; The video chip.
VdpReadData = $8800
VdpWriteData = $8C00
VdpWriteAddress = $8C02

;; The bit of an address to write to.
VDP_WRITE = $4000

;; The bit of a register's number.
VDP_REGISTER = $8000

;; A number's size.
NUMBER_SIZE = 8

;; The end of the low memory, and of the table of the programs' names.
NameTableEnd = $4000

;; What `XML LINKED_PROGRAM` runs for CALL LINK.
LinkRoutine:
    .dbyt LinkProgram

;; The first free address of the low memory, where CALL LOAD puts a program.
FirstFree:
    .dbyt UtilitiesEnd

;; Where the table of the programs' names starts, which grows down from the end of the low memory. An entry has six
;; characters and the address.
NameTable:
    .dbyt NameTableEnd

;; Says that CALL INIT has put the utilities here.
UtilityMark:
    .dbyt $AA55

;; Gives a number to a variable that CALL LINK has as an argument, for `blwp`.
;; In: R0 = an array's element, or 0; R1 = the argument's number; PadFac = the number
;; Also: NUMASG (TIEA81)
AssignNumberVector:
    .dbyt UtilityWorkspace
    .dbyt AssignNumber

;; Reads an argument that is a number, for `blwp`.
;; In: R0 = an array's element, or 0; R1 = the argument's number
;; Out: PadFac = the number
;; Also: NUMREF (TIEA81)
ReadNumberVector:
    .dbyt UtilityWorkspace
    .dbyt ReadNumber

;; Gives a string to a variable that is an argument, for `blwp`.
;; In: R0 = an array's element, or 0; R1 = the argument's number; R2 = the address of the string's length and characters
;; Also: STRASG (TIEA81)
AssignStringVector:
    .dbyt UtilityWorkspace
    .dbyt AssignString

;; Reads an argument that is a string, for `blwp`.
;; In: R0 = an array's element, or 0; R1 = the argument's number; R2 = where the string goes: its first byte is the most
;;   characters that fit, and becomes the length
;; Also: STRREF (TIEA81)
ReadStringVector:
    .dbyt UtilityWorkspace
    .dbyt ReadString

;; Runs a routine of Extended BASIC's ROM or of the console's, for `blwp`. The word after the call is its place in the
;; table of <Ti99ExtendedBasicRom.asm>, up to $40, or else its address.
;; Also: XMLLNK (TIEA81)
XmlLinkVector:
    .dbyt UtilityWorkspace
    .dbyt XmlLink

;; Looks at the keyboard, as the console does, for `blwp`.
;; Also: KSCAN (TIEA81)
KeyScanVector:
    .dbyt UtilityWorkspace
    .dbyt KeyScan

;; Writes the high byte of R1 to the address in R0 in VDP RAM, for `blwp`.
;; Also: VSBW (TIEA81)
WriteByteVector:
    .dbyt UtilityWorkspace
    .dbyt WriteByte

;; Writes R2 bytes from the address in R1 to the address in R0 in VDP RAM, for `blwp`.
;; Also: VMBW (TIEA81)
WriteManyVector:
    .dbyt UtilityWorkspace
    .dbyt WriteMany

;; Reads the byte at the address in R0 in VDP RAM to the high byte of R1, for `blwp`.
;; Also: VSBR (TIEA81)
ReadByteVector:
    .dbyt UtilityWorkspace
    .dbyt ReadByte

;; Reads R2 bytes from the address in R0 in VDP RAM to the address in R1, for `blwp`.
;; Also: VMBR (TIEA81)
ReadManyVector:
    .dbyt UtilityWorkspace
    .dbyt ReadMany

;; Writes the low byte of R0 to the VDP register that the high byte has the number of, for `blwp`.
;; Also: VWTR (TIEA81)
WriteRegisterVector:
    .dbyt UtilityWorkspace
    .dbyt WriteRegister

;; Ends the program with an error of Extended BASIC, for `blwp`.
;; In: R0 = the error's number in the high byte
;; Also: ERR (TIEA81)
ErrorVector:
    .dbyt UtilityWorkspace
    .dbyt ReportError

;; The utilities' workspace. The strings' routines run in the GPL interpreter's instead, as the ROM's do, and use words
;; of this one as variables.
UtilityWorkspace:
    .res 32, 0

;; The kind of a string's value, and a byte that fills the word.
StringKind:
    .byte TYPE_STRING, ' '

;; Runs the program with the name in <PadFac>, for CALL LINK.
;; In: PadFac = the name, six characters with spaces; R11 = the return address
;; Uses: R0, R1, R2
.proc LinkProgram
    mov  @NameTable, R1

    Next:
    ci   R1, NameTableEnd
    jeq  NotFound

    ; Six characters are compared.
    mov  R1, R0
    li   R2, $834A
    c    *R0+, *R2+
    jne  Before
    c    *R0+, *R2+
    jne  Before
    c    *R0+, *R2+
    jne  Before

    ; The program returns to GPL by R11.
    mov  *R0+, R0
    b    *R0

    Before:
    ai   R1, 8
    jmp  Next
.endproc

;; Ends the program with SUBPROGRAM NOT FOUND, in the GPL interpreter's workspace.
;; Entry: Stop = with the error whose number is in R0's high byte
.proc NotFound
    li   R0, ERROR_SUBPROGRAM * $100

    Stop:
    mov  R0, @BasicErrorNumber

    ToGpl:
    lwpi GplWorkspace
    b    @ConsoleSetCondition
.endproc

;; The routine of <ErrorVector>.
.proc ReportError
    mov  *R13, @BasicErrorNumber
    jmp  NotFound::ToGpl
.endproc

;; The routine of <AssignNumberVector>. The number goes to the expansion memory, where the variables' numbers are.
.proc AssignNumber
    mov  *R13, R0
    mov  @2(R13), R1
    bl   @FindArgument

    ; The argument's kind: 2 for a variable with a number, and 4 for an array of these.
    mov  R1, R3
    dec  R3
    ai   R3, Pad
    movb *R3, R3
    jeq  BadLinkArgument
    srl  R3, 8
    dect R3
    jne  Array
    mov  R0, R0
    jne  BadLinkArgument
    mov  R5, R3
    inct R3
    bl   @ReadVdpByte
    jne  Mismatch
    inct R3
    bl   @ReadVdpWord

    Assign:
    li   R4, PadFac

    ;; Copies a number from the address in R4 to the one in R1.
    CopyNumber:
    li   R2, NUMBER_SIZE

    NextByte:
    movb *R4+, *R1+
    dec  R2
    jgt  NextByte
    rtwp

    Array:
    bl   @FindNumberElement
    jmp  Assign
.endproc

;; Finds an argument's value on the value stack.
;; In: R1 = its number
;; Out: R1 = the number; R5 = the address of the value in VDP RAM
.proc FindArgument
    mov  R1, R1
    jeq  BadLinkArgument

    ; It has to be one of those that CALL LINK has.
    sla  R1, 8
    cb   @CallCount, R1
    jlt  BadLinkArgument
    srl  R1, 8
    mov  R1, R5
    sla  R5, 3
    ai   R5, NUMBER_SIZE
    a    @CallValues, R5
    b    *R11
.endproc

;; Finds an array's number.
;; In: R0 = the element; R3 = 2 for the kind of an array; R5 = the address of the value
;; Out: R1 = the number's address in the expansion memory
;; Uses: R0, R3, R4, R6, R7, R8, R9, R10
.proc FindNumberElement
    mov  R11, R9
    dect R3
    jne  Mismatch

    ; The value has the symbol's address, whose first byte is negative for strings.
    mov  R5, R3
    bl   @ReadVdpWord
    mov  R1, R3
    bl   @ReadVdpByte
    jlt  Mismatch
    bl   @CheckElement
    bl   @ReadVdpWord

    ; The array's own address is after its sizes, and a number has eight bytes.
    s    R4, R0
    sla  R0, 3
    a    R0, R1
    b    *R9
.endproc

;; Checks an array's element against the array's sizes.
;; In: R0 = the element; R1 = the symbol's first byte, with how many subscripts it has; R5 = the address of the value
;; Out: R3 = the address in VDP RAM after the sizes; R4 = the first subscript, 0 or 1
;; Uses: R1, R6, R7, R8, R10
.proc CheckElement
    mov  R11, R10
    sla  R1, 5
    srl  R1, 13
    mov  R1, R8

    ; With OPTION BASE 1 there is no element 0.
    movb @BasicOptionBase, R4
    srl  R4, 8
    jeq  BaseKnown
    dec  R0
    jlt  BadElement
    inc  R0

    BaseKnown:
    ; The product of the sizes is the count of elements. A size in the symbol is the last subscript.
    li   R6, 1
    mov  R5, R3
    ai   R3, 4
    bl   @ReadVdpWord
    mov  R1, R3
    dect R3

    NextSize:
    inct R3
    bl   @ReadVdpWord
    inc  R1
    s    R4, R1
    mpy  R1, R6
    mov  R6, R6
    jne  BadElement
    mov  R7, R6
    dec  R8
    jgt  NextSize

    ; The last element's number.
    dec  R6
    a    R4, R6
    c    R0, R6
    jgt  BadElement
    inct R3
    b    *R10
.endproc

;; Ends the program: a string where a number has to be, or the other way round.
.proc Mismatch
    li   R0, ERROR_MISMATCH * $100
    b    @NotFound::Stop
.endproc

;; Ends the program for an argument that isn't there or is of the wrong kind.
.proc BadLinkArgument
    li   R0, ERROR_ARGUMENT * $100
    b    @NotFound::Stop
.endproc

;; Ends the program for an element that the array doesn't have.
.proc BadElement
    li   R0, ERROR_SUBSCRIPT * $100
    b    @NotFound::Stop
.endproc

;; The routine of <ReadNumberVector>.
.proc ReadNumber
    mov  *R13, R0
    mov  @2(R13), R1
    bl   @FindArgument

    ; The kind is 0 for an expression, whose value is on the stack itself.
    mov  R1, R3
    dec  R3
    ai   R3, Pad
    movb *R3, R3
    srl  R3, 8
    jne  NotExpression
    mov  R0, R0
    jne  ToBadArgument
    li   R2, NUMBER_SIZE
    li   R4, PadFac
    mov  R5, R3

    NextWord:
    bl   @ReadVdpWord
    mov  R1, *R4+
    inct R3
    dect R2
    jgt  NextWord
    rtwp

    NotExpression:
    dect R3
    jne  Array
    mov  R0, R0
    jne  ToBadArgument
    mov  R5, R3
    inct R3
    bl   @ReadVdpByte
    jne  ToMismatch
    inct R3
    bl   @ReadVdpWord

    Copy:
    mov  R1, R4
    li   R1, PadFac
    b    @AssignNumber::CopyNumber

    Array:
    bl   @FindNumberElement
    jmp  Copy

    ToMismatch:
    b    @Mismatch

    ToBadArgument:
    b    @BadLinkArgument
.endproc

;; The routine of <AssignStringVector>. It runs in the GPL interpreter's workspace, because the ROM's routines do.
;; Entry: Finish = returns to the program; Stop = ends the program with the error in R0
.proc AssignString
    ; The three registers of the program: the element, the argument and the string's address.
    mov  *R13, @UtilityWorkspace
    mov  @2(R13), @GplWorkspace + 2
    mov  @4(R13), @UtilityWorkspace + 12
    lwpi GplWorkspace
    mov  R11, @UtilityWorkspace + 8
    mov  @UtilityWorkspace + 12, R0
    bl   @FindArgument
    mov  R1, R3
    dec  R3
    ai   R3, Pad
    movb *R3, R3
    srl  R3, 8

    ; The kind: 1 is an expression, which can't get a value. 3 is a variable with a string, and 5 an array.
    dec  R3
    jeq  WrongArgument
    dect R3
    jne  AssignStringElement
    mov  @UtilityWorkspace, R10
    jne  WrongArgument
    mov  R5, R3
    inct R3
    bl   @ReadVdpByte
    cb   R1, @StringKind                ; $65

    ; The variable's value on the stack goes to <PadFac>, for the ROM.
    jne  NotString
    li   R6, NUMBER_SIZE
    li   R4, PadFac
    mov  R5, R3

    NextWord:
    bl   @ReadVdpWord
    mov  R1, *R4+
    inct R3
    dect R6
    jgt  NextWord
    bl   @PutNewString

    ; The argument has the new string from now on: its address, and its length.
    ai   R5, 4
    mov  R5, R4
    mov  R6, R1
    bl   @WriteVdpWord
    inct R4
    movb *R0, R1
    srl  R1, 8
    bl   @WriteVdpWord

    Finish:
    mov  @UtilityWorkspace + 8, R11
    mov  @UtilityWorkspace + 6, @BasicStringSize
    lwpi UtilityWorkspace
    rtwp

    NotString:
    li   R0, ERROR_MISMATCH * $100

    Stop:
    mov  @UtilityWorkspace + 8, R11
    b    @NotFound::Stop

    WrongArgument:
    li   R0, ERROR_ARGUMENT * $100
    b    @Stop
.endproc

;; Finds an array's string.
;; In: R3 = 2 for the kind of an array; R5 = the address of the value; UtilityWorkspace = the element
;; Out: R1 = the string's address in VDP RAM, or 0; R3 = the address of the word with that address; R4 = the first
;;   subscript
;; Uses: R0, R2, R6, R7, R8, R10
.proc FindStringElement
    mov  R11, R2
    dect R3
    jne  AssignString::NotString
    mov  R5, R3
    bl   @ReadVdpWord
    mov  R1, R3
    bl   @ReadVdpByte
    jlt  IsString
    b    @AssignString::NotString

    IsString:
    mov  @UtilityWorkspace, R0
    bl   @CheckElement

    ; The array has the strings' addresses, one word each, after its sizes.
    s    R4, R0
    sla  R0, 1
    a    R0, R3
    bl   @ReadVdpWord
    b    *R2
.endproc

;; <AssignString> for an array's string.
.proc AssignStringElement
    bl   @FindStringElement

    ; The element's value for the ROM: where its address is, the kind, and the string's address and length.
    li   R6, PadFac
    mov  R3, *R6+
    movb @StringKind, *R6+              ; $65
    movb R4, *R6+
    mov  R1, *R6+
    mov  R1, R3
    jne  HasString
    clr  *R6
    jmp  Assign

    HasString:
    dec  R3
    bl   @ReadVdpByte
    srl  R1, 8
    mov  R1, *R6

    Assign:
    mov  @UtilityWorkspace + 12, R0
    bl   @PutNewString
    b    @AssignString::Finish
.endproc

;; Makes a string of BASIC in VDP RAM, and gives it to the variable whose value is in <PadFac>.
;; The seventh word of <UtilityWorkspace> has the address of the string's length and characters.
;; In: PadFac = the variable's value
;; Out: R0 = that address; R6 = what the ROM's `AssignValue` leaves, the string's address
;; Uses: R1, R2, R3, R4, R7, R8, R9, R10, R12
.proc PutNewString
    mov  R11, @UtilityWorkspace + 2
    mov  R5, @UtilityWorkspace + 4
    mov  @BasicRoutines + PUSH_VALUE_WORD, R11
    bl   *R11
    mov  @UtilityWorkspace + 12, R0
    mov  @UtilityWorkspace + 4, R5

    ; Room for the string. <Finish> gives the scratchpad's word back.
    movb *R0, R6
    srl  R6, 8
    mov  @BasicStringSize, @UtilityWorkspace + 6
    mov  R6, @BasicStringSize
    mov  R6, @PadFac + 6
    mov  @BasicRoutines + GET_STRING_WORD, R11
    bl   *R11
    mov  @UtilityWorkspace + 12, R0

    ; The value of the new string, which belongs to no variable yet.
    li   R6, PadFac
    li   R4, TEMPORARY_STRING
    mov  R4, *R6+
    movb @StringKind, *R6+              ; $65
    movb R4, *R6+
    mov  @BasicNewString, *R6
    mov  @BasicStringSize, R2
    jeq  Copied

    ; The characters.
    mov  *R6, R4
    mov  R0, R3
    inc  R3

    NextByte:
    movb *R3+, R1
    bl   @WriteVdpByte
    inc  R4
    dec  R2
    jgt  NextByte

    Copied:
    mov  @BasicRoutines + ASSIGN_VALUE_WORD, R11
    bl   *R11
    mov  @UtilityWorkspace + 12, R0
    mov  @UtilityWorkspace + 4, R5
    mov  @UtilityWorkspace + 2, R11
    b    *R11
.endproc

;; The routine of <ReadStringVector>.
;; Entry: Copy = copies the string at R1 in VDP RAM, or none for 0, to R0
.proc ReadString
    mov  *R13, R0
    mov  @2(R13), R1
    bl   @FindArgument

    ; The kind: 1 is an expression, 3 a variable and 5 an array. All have the string's address in the value but the
    ; last.
    mov  R1, R3
    dec  R3
    ai   R3, Pad
    movb *R3, R3
    srl  R3, 8
    dec  R3
    jeq  OnStack
    dect R3
    jne  Array

    OnStack:
    mov  R0, R0
    jne  ToBadArgument
    mov  @4(R13), R0
    mov  R5, R3
    inct R3
    bl   @ReadVdpByte
    cb   R1, @StringKind                ; $65
    jne  ToMismatch
    inct R3
    bl   @ReadVdpWord

    Copy:
    mov  R1, R1
    jeq  PutLength

    ; The length is before the characters, and has to fit.
    mov  R1, R6
    dec  R1
    mov  R1, R3
    bl   @ReadVdpByte
    cb   *R0, R1
    jl   Truncated

    PutLength:
    movb R1, *R0+
    jeq  Return
    mov  R6, R3
    srl  R1, 8
    mov  R1, R5

    NextByte:
    bl   @ReadVdpByte
    movb R1, *R0+
    inc  R3
    dec  R5
    jgt  NextByte

    Return:
    rtwp

    Array:
    bl   @FindStringElement
    mov  @4(R13), R0
    jmp  Copy

    ToMismatch:
    b    @Mismatch

    ToBadArgument:
    b    @BadLinkArgument

    Truncated:
    li   R0, ERROR_TRUNCATED * $100
    b    @NotFound::Stop
.endproc

;; Reads a word in VDP RAM.
;; In: R3 = the address
;; Out: R1 = the word
.proc ReadVdpWord
    swpb R3
    movb R3, @VdpWriteAddress
    swpb R3
    movb R3, @VdpWriteAddress
    nop
    movb @VdpReadData, R1
    swpb R1
    movb @VdpReadData, R1
    swpb R1
    b    *R11
.endproc

;; Writes a word to VDP RAM.
;; In: R1 = the word; R4 = the address
;; Out: R4 = the address with the bit for writing
.proc WriteVdpWord
    swpb R4
    movb R4, @VdpWriteAddress
    swpb R4
    ori  R4, VDP_WRITE
    movb R4, @VdpWriteAddress
    nop
    movb R1, @VdpWriteData
    swpb R1
    movb R1, @VdpWriteData
    swpb R1
    b    *R11
.endproc

;; Reads a byte in VDP RAM, and compares it with 0.
;; In: R3 = the address
;; Out: R1 = the byte, in the high byte
.proc ReadVdpByte
    swpb R3
    movb R3, @VdpWriteAddress
    swpb R3
    movb R3, @VdpWriteAddress
    nop
    movb @VdpReadData, R1
    b    *R11
.endproc

;; Writes a byte to VDP RAM.
;; In: R1 = the byte, in the high byte; R4 = the address
;; Out: R4 = the address with the bit for writing
.proc WriteVdpByte
    swpb R4
    movb R4, @VdpWriteAddress
    swpb R4
    ori  R4, VDP_WRITE
    movb R4, @VdpWriteAddress
    nop
    movb R1, @VdpWriteData
    b    *R11
.endproc

;; The routine of <XmlLinkVector>.
.proc XmlLink
    mov  *R14+, @GplWorkspace + 2
    lwpi GplWorkspace
    mov  R11, @UtilityWorkspace + 22
    mov  R1, R2
    ci   R1, ROUTINES_SIZE
    jh   Go
    mov  @BasicRoutines(R1), R2

    ; The routine that makes room has the place to go to without room after its call. So the routine that it calls is
    ; called here instead, with that place.
    ci   R1, MAKE_ROOM_WORD
    jne  Go
    mov  @2(R2), R2
    bl   *R2
    .dbyt NoRoom
    jmp  Return

    Go:
    bl   *R2

    Return:
    lwpi UtilityWorkspace
    mov  R11, @GplWorkspace + 22
    rtwp
.endproc

;; Ends the program when the memory is full.
.proc NoRoom
    li   R0, ERROR_MEMORY_FULL * $100
    b    @NotFound::Stop
.endproc

;; The routine of <KeyScanVector>.
.proc KeyScan
    lwpi GplWorkspace
    mov  R11, @UtilityWorkspace + 22
    bl   @ConsoleScan
    lwpi UtilityWorkspace
    mov  R11, @GplWorkspace + 22
    rtwp
.endproc

;; The routine of <WriteByteVector>.
.proc WriteByte
    bl   @SetWrite
    movb @2(R13), @VdpWriteData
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
    movb @VdpReadData, @2(R13)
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
    movb @1(R13), @VdpWriteAddress
    ori  R1, VDP_REGISTER
    movb R1, @VdpWriteAddress
    rtwp
.endproc

;; Sets the VDP to the address in the caller's R0, to write or to read.
;; Out: R1 = the caller's R1; R2 = the caller's R2
;; Entry: SetRead = to read
.proc SetWrite
    li   R1, VDP_WRITE
    jmp  Set

    SetRead:
    clr  R1

    Set:
    mov  *R13, R2
    movb @UtilityWorkspace + 5, @VdpWriteAddress
    soc  R1, R2
    movb R2, @VdpWriteAddress
    mov  @2(R13), R1
    mov  @4(R13), R2
    b    *R11
.endproc

    .res 10, 0

UtilitiesEnd:

.logicalorg

.cpu GPL
