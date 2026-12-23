; retrocore: style=strict
;; The ports, the codes and the memory of IMSAI's Self-Contained System, for Scs1.asm.

; The terminal, on the SIO 2's channel A.

;; The port of the terminal's characters, both ways.
;; Also: TTI (SCS76), TTO (SCS76)
TERMINAL_DATA = 2

;; The port of the 8251's status, and of its mode and commands.
;; Also: TTS (SCS76)
TERMINAL_STATUS = 3

;; The bit of <TERMINAL_STATUS> that says that the 8251 can take a character.
;; Also: TTYTR (SCS76)
READY_TO_SEND = $01

;; The bit of <TERMINAL_STATUS> that says that a character waits.
;; Also: TTYDA (SCS76)
CHARACTER_WAITS = $02

;; The port of the front panel's PROGRAMMED OUTPUT lights, which light for a 0 bit.
;; Also: SWCH (SCS76)
FRONT_PANEL = $FF

; Characters.

;; The character that ends a line, typed or in a file.
;; Also: ASCR (SCS76)
RETURN = 13

;; Moves the paper a line up.
LINE_FEED = 10

;; Control-X, which gives up the line being typed, or a listing.
CANCEL = 'X' - $40

;; The key that takes back a character. Sent to a teletype it does nothing, for the time a character takes.
RUBOUT = 127

;; What is typed on the paper for a character taken back.
BACK_ARROW = '_'

;; What a character's bit 7 is taken off with: a teletype's parity.
CHARACTER_MASK = $7F

;; What ends the numbers of <Commands::Enter>.
;; Also: EEND (SCS76)
END_OF_DATA = '/'

; The marks in a file. None is a length: a line's is 6 at least.

;; Ends a file, and the line in <InputLine>.
END_OF_FILE = 1

;; Stands for the Return before the place where a line is put in, while the file is moved.
MOVE_LIMIT = 2

; The 8080's instructions that a break point uses.

;; <Vectors::Break>'s RST 1.
RESTART_1 = $CF

;; JMP.
JUMP = $C3

; Sizes.

;; The digits of a line number, the most of a hexadecimal parameter, and the letters of a command.
NUMBER_LENGTH = 4

;; The characters of a file's name.
;; Also: NMLEN (SCS76)
FILE_NAME_LENGTH = 5

;; The files at a time.
;; Also: MAXFIL (SCS76)
FILE_COUNT = 6

;; The break points at a time.
;; Also: NBR (SCS76)
BREAK_POINT_COUNT = 8

;; The characters of a label that tell it from others.
;; Also: LLAB (SCS76)
LABEL_LENGTH = 5

;; The room for a word of the line.
WORD_LENGTH = 12

;; The most characters of a word that <Operands::ReadWord> takes. The zero after them ends it.
LONGEST_WORD = WORD_LENGTH - 1

;; The room for a line typed: its characters, a Return and <END_OF_FILE>.
LINE_LENGTH = 83

;; The bytes that <Commands::MovePage> moves, as an 8-bit count.
PAGE_LENGTH = <$100

; Layouts.

;; The registers at a break point, where the manual says to look for them.
;; Members:
;;   FLAGS_AND_A = the flags, then A
;;   BC = C, then B
;;   DE = E, then D
;;   SP = the stack pointer
;;   HL = L, then H
;;   PC = where the break point was
.struct Registers
    FLAGS_AND_A .word
    BC .word
    DE .word
    SP .word
    HL .word
    PC .word
.endstruct

;; A break point.
;; Members:
;;   ADDRESS = where it is, the high byte first, or 0 for none
;;   INSTRUCTION = the byte that <RESTART_1> replaced there
.struct BreakPoint
    ADDRESS .dbyt
    INSTRUCTION .byte
.endstruct

;; A file.
;; Members:
;;   NAME = its name, with spaces after it
;;   START = its first byte, or 0 for no file
;;   END = the address of its <END_OF_FILE>
;;   HIGHEST_LINE = its highest line number, as digits
.struct File
    NAME .res FILE_NAME_LENGTH
    START .word
    END .word
    HIGHEST_LINE .res NUMBER_LENGTH
.endstruct

;; The bytes of a <File>.
;; Also: FELEN (SCS76)
FILE_SIZE = .sizeof(File)

;; A label in <Labels>.
;; Members:
;;   NAME = its first characters, with zeros after them
;;   VALUE = its value, the high byte first
.struct Label
    NAME .res LABEL_LENGTH
    VALUE .dbyt
.endstruct

; The memory, above the program's 4 KB.

;; The registers at the last break point.
;; Also: HOLD (SCS76)
SavedRegisters = $1000

;; The break points, <BREAK_POINT_COUNT> of <BreakPoint>.
;; Also: BRT (SCS76)
BreakPoints = SavedRegisters + .sizeof(Registers)

;; The current file, the first of the directory's <FILE_COUNT>.
;; Also: FILE0 (SCS76)
CurrentFile = BreakPoints + (BREAK_POINT_COUNT * .sizeof(BreakPoint))

;; The current file's first byte.
;; Also: BOFP (SCS76)
FileStart = CurrentFile + File::START

;; The address of the current file's <END_OF_FILE>.
;; Also: EOFP (SCS76)
FileEnd = CurrentFile + File::END

;; The current file's highest line number.
;; Also: MAXL (SCS76)
HighestLine = CurrentFile + File::HIGHEST_LINE

;; The other files.
;; Also: FILTB (SCS76)
OtherFiles = CurrentFile + FILE_SIZE

;; Where a line goes into the file.
;; Also: INSP (SCS76)
InsertAddress = OtherFiles + ((FILE_COUNT - 1) * FILE_SIZE)

;; The first line to delete.
;; Also: DELP (SCS76)
DeleteAddress = InsertAddress

;; The assembler's next line in the file.
;; Also: APNT (SCS76)
NextLine = InsertAddress

;; Two digits to show.
;; Also: HCON (SCS76)
Digits = InsertAddress + 2

;; The address of the text to look for in a table, or of the last digit of the line number to look for in the file.
;; Also: ADDS (SCS76)
SoughtText = Digits

;; The name of the file the command gives, or 0 in its first byte without one.
;; Also: FBUF (SCS76)
FileName = SoughtText + 2

;; A place in the directory without a file, when <HasFreePlace> says there is one.
;; Also: FREAD (SCS76)
FreePlace = FileName + FILE_NAME_LENGTH

;; Not 0 when the directory has room for a file.
;; Also: FEF (SCS76)
HasFreePlace = FreePlace + 2

;; The files left to show.
;; Also: FOCNT (SCS76)
FilesLeft = HasFreePlace

;; The word that <Operands::ReadWord> read, with zeros after it.
;; Also: ABUF (SCS76)
Word = HasFreePlace + 1

;; The command's first parameter as it was typed, with zeros before it to make <NUMBER_LENGTH> digits. Its first byte is
;; 0 without one.
FirstText = Word

;; The second parameter, as <FirstText>.
SecondText = FirstText + NUMBER_LENGTH

;; The first parameter's value in hexadecimal, or without one the value it had.
;; Also: BBUF (SCS76)
FirstValue = Word + WORD_LENGTH

;; The second parameter's value, or 0.
SecondValue = FirstValue + 2

;; Where the assembler puts its next byte.
ObjectAddress = SecondValue

;; 0 when the assembler is to show only the lines with errors.
;; Also: AERR (SCS76), SCNT (SCS76)
ShowsAllLines = SecondValue + 2

;; A byte that nothing uses.
;; Also: DCNT (SCS76)
Unused = ShowsAllLines + 1

;; The address of the last label's value in <Labels>, for the ORG and EQU that follow it.
;; Also: TABA (SCS76)
LabelValue = Unused + 1

;; Where the program being assembled goes on.
;; Also: ASPC (SCS76)
Location = LabelValue + 2

;; 0 in the assembler's first pass and 1 in its second.
;; Also: PASI (SCS76)
Pass = Location + 2

;; The length of a table's texts, for <Commands::FindInTable>.
;; Also: NCHR (SCS76)
TextLength = Pass + 1

;; The next character of the line.
;; Also: PNTR (SCS76)
LinePointer = TextLength + 1

;; How many labels <Labels> has.
;; Also: NOLA (SCS76)
LabelCount = LinePointer + 2

;; Not 0 when the operand's next term is to be subtracted.
;; Also: SIGN (SCS76)
Subtracts = LabelCount + 1

;; The operand's value so far.
;; Also: OPRD (SCS76)
OperandValue = Subtracts + 1

;; Where the operand's reading is: <OPERAND_STARTS>, <AFTER_SIGN>, or 0 after a term.
;; Also: OPRI (SCS76)
OperandState = OperandValue + 2

;; The operand has had nothing yet, so it may start with a sign.
OPERAND_STARTS = 1

;; A sign was read, so a term must follow.
AFTER_SIGN = 2

;; The instruction being assembled.
;; Also: TEMP (SCS76)
Opcode = OperandState + 1

;; Where the last digit went in <ListedLine>, or at first the space before the bytes' digits.
;; Also: OIND (SCS76)
ListedDigit = Opcode + 1

;; The stack.
;; Also: AREA (SCS76)
Stack = ListedDigit + 2

;; The bytes of the stack.
STACK_SIZE = 18

;; Where the stack starts, going down.
STACK_TOP = Stack + STACK_SIZE

;; The start of a line of the assembler's listing: an error's letter, a space, the address and the bytes. The file's
;; line, with its number, follows on from it into <InputLine>.
;; Also: OBUF (SCS76)
ListedLine = STACK_TOP

;; The address in <ListedLine>.
ListedAddress = ListedLine + 2

;; The line typed, or the assembler's line after its number and a space.
;; Also: IBUF (SCS76)
InputLine = ListedLine + 21

;; Where the assembler puts a line, so that the text after its number and a space is at <InputLine>.
NumberedLine = InputLine - NUMBER_LENGTH - 1

;; The bytes the line typed takes in a file: this one, its characters and its Return.
InputLength = InputLine - 1

;; The assembler's labels, <LabelCount> of <Label>.
;; Also: SYMT (SCS76)
Labels = InputLine + LINE_LENGTH
