; retrocore: style=strict
;; What an invokable module needs of Business BASIC and SOS, and the shape of its code file.
;;
;; `INVOKE` loads a module and `PERFORM` calls its procedures (<ProcedureRecord>), with the arguments on the stack: the
;; last argument's low byte is on top once a procedure has pulled its return address. The names of BASIC's memory are
;; its source's, and have the same addresses in Business BASIC 1.1 and 1.23. This file emits no bytes.

.cpu Mos6502

; ---------------------------------------------------------------------------------------------------------------------
; BASIC
; ---------------------------------------------------------------------------------------------------------------------

;; What kind of value an expression has, and which kind <ROUTINE_EVALUATE> is to accept.
;; Also: VALTYP (BB13)
ValueType = $07

;; <ValueType> for a string.
VALUE_TYPE_STRING = $FF

;; How a variable is looked up: 0 takes subscripts, and <WHOLE_ARRAY> takes a name alone as an array's.
;; Also: SUBFLG (BB13)
SubscriptMode = $0A

;; <SubscriptMode> for a name that is a whole array's: <ROUTINE_FIND_VARIABLE> then leaves <SourceStart> at the array's
;; entry.
WHOLE_ARRAY = $40

;; How far <ROUTINE_OPEN_GAP> or <ROUTINE_CLOSE_GAP> moves memory, with its X-byte at <MoveDistanceXByte>.
;; Also: DELTA (BB13)
MoveDistance = $15

;; A pointer, with its X-byte at <Pointer1XByte>.
;; Also: INDEX1 (BB13), INDEX (BB13)
Pointer1 = $35

;; The program's first line, with its X-byte at <ProgramStartXByte>; the byte before it is 0.
;; Also: TXTTAB (BB13)
ProgramStart = $39

;; The number of the line running; its high byte is $FF for a statement typed without a line number.
;; Also: CURLIN (BB13)
CurrentLine = $4B

;; Where the program stopped, for `CONT`, with an X-byte.
;; Also: OLDTXT (BB13)
StoppedText = $4F

;; Where `READ` takes its next value, with an X-byte.
;; Also: DATPTR (BB13)
DataPointer = $53

;; The variable a string is assigned to, with its X-byte at <AssignedVariableXByte>.
;; Also: FORPNT (BB13)
AssignedVariable = $57

;; The array's entry <ROUTINE_FIND_VARIABLE> found, with its X-byte at <SourceStartXByte>.
;; Also: LOWTR (BB13)
SourceStart = $67

;; Two bytes of BASIC's accumulator, which a procedure can use, but not between <ROUTINE_COPY_TEXT> and
;; <ROUTINE_ASSIGN_STRING>, or <ROUTINE_EVALUATE> and <ROUTINE_FREE_STRING>: the first of each leaves the address of a
;; string's descriptor there.
;; Also: FACMO (BB13)
FacMantissa3 = $6C

;; The text <ROUTINE_COPY_TEXT> copies, with its X-byte at <StringPointerXByte>.
;; Also: STRNG1 (BB13)
StringPointer = $7B

;; A byte of BASIC's that a procedure can use.
;; Also: TEMPFOR (BB13)
ForVariableType = $8A

;; Where `ON ERR` goes, with an X-byte.
;; Also: ERRTO (BB13)
OnErrorText = $8B

;; The statement the last error happened in, with an X-byte.
;; Also: ERRPOS (BB13)
ErrorText = $92

;; The text BASIC reads next, with its X-byte at <TextPointerXByte>.
;; Also: TXTPTR (BB13)
TextPointer = $BC

;; Calls the routine of BASIC's that <ModuleRoutineNumber> names, passing it A, X and Y and giving back what it leaves.
;; Also: DISPATCH (BB13)
ModuleCallJump = $E4

;; The number of the routine <ModuleCallJump> calls: a ROUTINE_ value.
;; Also: PASSAREG (BB13)
ModuleRoutineNumber = $E7

;; The addresses of the variables passed with `@`, two bytes each in the arguments' order, with their X-bytes from
;; <ReferencePointersXByte>.
;; Also: BANKPNT (BB13)
ReferencePointers = $E8

;; What an X-byte's address is above the first byte of its pointer.
;; Also: SYSPAG (BB13)
X_BYTE_OFFSET = $1601

;; The lowest high byte of a pointer with an X-byte.
;; Also: MINPG (BB13)
POINTER_PAGE_FIRST = 2

;; One past the highest high byte of a pointer with an X-byte.
;; Also: MAXPG (BB13)
POINTER_PAGE_LIMIT = $82

;; <MoveDistance>'s X-byte.
;; Also: DELTAB (BB13)
MoveDistanceXByte = MoveDistance+X_BYTE_OFFSET

;; <Pointer1>'s X-byte.
;; Also: INDEX1B (BB13), INDEXB (BB13)
Pointer1XByte = Pointer1+X_BYTE_OFFSET

;; <ProgramStart>'s X-byte.
;; Also: TXTTABB (BB13)
ProgramStartXByte = ProgramStart+X_BYTE_OFFSET

;; <AssignedVariable>'s X-byte.
;; Also: FORPNTB (BB13)
AssignedVariableXByte = AssignedVariable+X_BYTE_OFFSET

;; <SourceStart>'s X-byte.
;; Also: LOWTRB (BB13)
SourceStartXByte = SourceStart+X_BYTE_OFFSET

;; <FacMantissa3>'s X-byte, when the two bytes hold the address of a string's descriptor.
;; Also: FACMOB (BB13)
FacMantissa3XByte = FacMantissa3+X_BYTE_OFFSET

;; <StringPointer>'s X-byte.
;; Also: STRNG1B (BB13)
StringPointerXByte = StringPointer+X_BYTE_OFFSET

;; <TextPointer>'s X-byte.
;; Also: TXTPTRB (BB13)
TextPointerXByte = TextPointer+X_BYTE_OFFSET

;; The first X-byte of <ReferencePointers>; the next argument's is 2 bytes on.
;; Also: BANKPNTB (BB13)
ReferencePointersXByte = ReferencePointers+X_BYTE_OFFSET

;; The start of the memory SOS gave BASIC for programs, with its X-byte at <SegmentStartXByte>.
;; Also: RAMLOC (BB13)
SegmentStart = $1E07

;; <SegmentStart>'s X-byte.
;; Also: RAMLOCB (BB13)
SegmentStartXByte = $1E09

;; The control blocks of the files a program opens, <FILE_CONTROL_BLOCK_SIZE> bytes each from file 1's, with SOS's
;; reference number first in each.
;; Also: FCB (BB13)
FileControlBlocks = $1E6B

;; The size of a file's control block.
;; Also: FCBLEN (BB13)
FILE_CONTROL_BLOCK_SIZE = 14

;; Evaluates the expression <TextPointer> is at, which must be of <ValueType>'s kind, and passes it.
ROUTINE_EVALUATE = 0

;; Finds the variable whose name <TextPointer> is at, making it when it does not exist.
ROUTINE_FIND_VARIABLE = 1

;; Moves the memory from <SourceStart> to the end of the variables up by <MoveDistance>, and the pointers to the arrays
;; and variables with it.
ROUTINE_OPEN_GAP = 2

;; Moves the memory from <Pointer1> to the end of the variables down to <SourceStart>, and adds <MoveDistance>, which is
;; negative, to the pointers to the arrays and variables.
ROUTINE_CLOSE_GAP = 3

;; Finds the string whose descriptor <Pointer1> points to: A = its length, <Pointer1> = its text.
ROUTINE_FIND_STRING = 13

;; Ends the statement with error X, an ERROR_ value.
ROUTINE_REPORT_ERROR = 14

;; Ends the statement with the SOS error in A.
ROUTINE_REPORT_SOS_ERROR = 15

;; Frees the string <ROUTINE_EVALUATE> made, if it made one.
ROUTINE_FREE_STRING = 20

;; Opens the file whose name <TextPointer> is at, a string in quotes, and checks its type: A = <OPEN_READ> or
;; <OPEN_AS_ALLOWED>, X = the type; it leaves the file's reference number in A.
ROUTINE_OPEN_FILE = 22

;; Copies the Y characters at <StringPointer> into string space.
ROUTINE_COPY_TEXT = 33

;; Assigns the string <ROUTINE_COPY_TEXT> copied to the variable at <AssignedVariable>.
ROUTINE_ASSIGN_STRING = 34

;; <ROUTINE_OPEN_FILE>'s access: only to read.
OPEN_READ = 1

;; <ROUTINE_OPEN_FILE>'s access: what the file allows, making the file if there is none.
OPEN_AS_ALLOWED = 0

;; BASIC's OUT OF DATA error.
;; Also: ERROD (BB13)
ERROR_OUT_OF_DATA = 4

;; BASIC's ILLEGAL QUANTITY error.
;; Also: ERRFC (BB13)
ERROR_ILLEGAL_QUANTITY = 5

;; BASIC's BAD SUBSCRIPT error.
;; Also: ERRBS (BB13)
ERROR_BAD_SUBSCRIPT = 9

;; BASIC's error for a value of the wrong type.
;; Also: ERRTM (BB13)
ERROR_TYPE_MISMATCH = 16

; ---------------------------------------------------------------------------------------------------------------------
; The machine and SOS
; ---------------------------------------------------------------------------------------------------------------------

;; The pages of memory set aside for graphics from the start of the system bank's window, SOS's GRSIZE, which the
;; .GRAFIX driver checks its modes against.
GraphicsMemoryPages = $1907

;; Which bank of memory shows at $2000-$9FFF: the module's own while its code runs.
BankRegister = $FFEF

;; The bank's number in <BankRegister>.
BANK_NUMBER = $0F

;; The bit of an X-byte that turns extended addressing on; the bank's number goes with it.
X_BYTE_ON = $80

;; Where the bank's window starts. A pointer with an X-byte counts from the start of the bank, so it is this much less
;; than the CPU's address of the same byte.
WINDOW_START = $2000

;; SOS's call that sets the clock.
SOS_SET_TIME = $62

;; SOS's D_STATUS call: reads a device's status.
;; Also: SDSTAT (BB13)
SOS_DEVICE_STATUS = $82

;; SOS's D_CONTROL call: controls a device.
;; Also: SDCNT (BB13)
SOS_DEVICE_CONTROL = $83

;; SOS's GET_DEV_NUM call: a device's number, from its name.
;; Also: SDGDN (BB13)
SOS_GET_DEVICE_NUMBER = $84

;; SOS's call that tells a device's name and what it is, from its number.
SOS_DEVICE_INFORMATION = $85

;; SOS's VOLUME call: the name and free space of the volume in a device.
;; Also: SVLM (BB13)
SOS_VOLUME = $C5

;; SOS's NEWLINE call: makes reads from a file stop at a character, or not.
;; Also: SNWL (BB13)
SOS_NEWLINE = $C9

;; SOS's call that opens a file and gives its reference number.
;; Also: SOPN (BB13)
SOS_OPEN = $C8

;; SOS's READ call: reads from an open file.
;; Also: SRED (BB13)
SOS_READ = $CA

;; SOS's call that writes to an open file.
;; Also: SWRT (BB13)
SOS_WRITE = $CB

;; SOS's call that closes a file.
;; Also: SCLS (BB13)
SOS_CLOSE = $CC

;; SOS's SET_MARK call: moves to a place in a file.
;; Also: SSTM (BB13)
SOS_SET_MARK = $CE

;; SOS's error for a device that is not open, its XNOTOPEN.
SOS_ERROR_NOT_OPEN = $23

;; SOS's error for a drive that is not connected, its XNODRIVE.
SOS_ERROR_NO_DRIVE = $28

; ---------------------------------------------------------------------------------------------------------------------
; The module's code file
; ---------------------------------------------------------------------------------------------------------------------

;; Ends a procedure with its attribute table, which `INVOKE` uses to relocate it.
;;
;; The table grows down from its last word: two bytes of 0 for assembled code, a pointer to the procedure's start, then
;; four lists, each a count and a pointer for each word to relocate. It is left empty here and filled in as the file is
;; built, from the words that change when the module moves.
;; Parameters: words = how many words of the procedure hold an address in the module
.macro EndProcedure words
    .align 2

    ;; The procedure's attribute table, from its last list down.
    AttributeTable:
    .res 12 + 2 * words
.endmacro

;; One entry of the module's procedure dictionary, which runs from the last procedure down to the first: where the
;; procedure starts, as `INVOKE` leaves it.
;; Parameters: procedure = the procedure
.macro ProcedureEntry procedure
    .word procedure-WINDOW_START
.endmacro

;; Ends the procedure dictionary, and the module's code, with the segment's number and the count of procedures.
;; Parameters: count = the procedures
.macro EndDictionary count
    .byte 1, count
.endmacro

;; A linker record: a procedure `PERFORM` can call.
;; Parameters:
;;   name = its name, 8 characters with spaces at the end
;;   number = its number, from 1
;;   words = the words of its arguments: one for a variable's address or an integer
.macro ProcedureRecord name, number, words
    .assert .strlen(name) = 8, "A linker record's name has 8 characters."
    .byte name, $0B, 0
    .word number, words, 0
.endmacro

;; A linker record: a function `EXFN%.` can call, with no arguments.
;; Parameters:
;;   name = its name, 8 characters with spaces at the end
;;   number = its number, from 1
.macro FunctionRecord name, number
    .assert .strlen(name) = 8, "A linker record's name has 8 characters."
    .byte name, $0C, 0
    .word number, 0, 0
.endmacro
