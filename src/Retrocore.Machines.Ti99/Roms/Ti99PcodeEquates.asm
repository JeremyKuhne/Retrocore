; retrocore: style=strict

; The names of the P-Code card's operating system: SofTech's enumerations, records and global variables, and each
; unit's procedure and segment numbers. The p-machine counts in words, so in the records here a unit of size is a
; word, and a variable's offset is a word number too, from 1. A field's description starts with its type and its name
; in SofTech's guide [PSYSIA83], if it has one there.

;; The results of input and output, in <Syscom>'s IO_RESULT.
.enum IoResult
    NO_ERROR = 0          ;; No error.
    BAD_BLOCK = 1         ;; An error in a block's data.
    BAD_UNIT = 2          ;; No such unit number.
    BAD_REQUEST = 3       ;; The unit can't do it.
    TIMEOUT = 4           ;; The device didn't answer in time.
    LOST_VOLUME = 5       ;; The volume isn't there any more.
    LOST_FILE = 6         ;; The file isn't in the directory any more.
    BAD_NAME = 7          ;; Not a file's name.
    NO_ROOM = 8           ;; No room on the volume.
    NO_VOLUME = 9         ;; No volume of the name.
    NO_FILE = 10          ;; No file of the name.
    DUPLICATE_FILE = 11   ;; Another file has the name.
    ALREADY_OPEN = 12     ;; The file is already open.
    NOT_OPEN = 13         ;; The file isn't open.
    BAD_FORMAT = 14       ;; Not a number, or a width below 0.
    PAST_END = 15         ;; Reading past the end of the file.
    WRITE_PROTECTED = 16  ;; The disk is write-protected.
    BAD_BLOCK_NUMBER = 17 ;; A block outside the file.
    BAD_BUFFER = 18       ;; An odd address for a block.
.endenum

;; The execution errors, and the faults, for <Kernel::EXEC_ERROR>.
.enum ExecutionError
    SYSTEM_ERROR = 0     ;; The system's own.
    VALUE_RANGE = 1      ;; A value out of its range.
    NO_PROCEDURE = 2     ;; A procedure that isn't in its segment.
    EXIT_UNCALLED = 3    ;; EXIT from a procedure that wasn't called.
    STACK_OVERFLOW = 4   ;; No room in the memory.
    INTEGER_OVERFLOW = 5 ;; A long integer that doesn't fit.
    DIVIDE_BY_ZERO = 6   ;; A division by 0.
    NIL_POINTER = 7      ;; A reference through NIL.
    USER_BREAK = 8       ;; The break key.
    SYSTEM_IO = 9        ;; Input or output of the system failed.
    USER_IO = 10         ;; Input or output of the program failed.
    UNIMPLEMENTED = 11   ;; A p-code that doesn't exist.
    FLOATING_POINT = 12  ;; An error with reals.
    STRING_OVERFLOW = 13 ;; A string that is too long.
    HALT = 14            ;; The program's HALT.
    BAD_HEAP_USE = 15    ;; A wrong DISPOSE or RELEASE.
    BREAKPOINT = 16      ;; A breakpoint.
    REAL_SIZE = 17       ;; Reals of another size.
    SET_TOO_LARGE = 18   ;; A set that is too large.
    SEGMENT_FAULT = 128  ;; A segment isn't in the memory.
    STACK_FAULT = 129    ;; The stack has no room.
    HEAP_FAULT = 130     ;; The heap has no room.
.endenum

;; What closing a file does with it.
.enum Closing
    NORMAL = 0 ;; A new file is lost, and an old one stays.
    LOCK = 1   ;; The file is kept.
    PURGE = 2  ;; The file is removed.
    CRUNCH = 3 ;; The file is kept up to the current place.
.endenum

;; The kinds of files in a directory.
.enum FileKind
    UNTYPED = 0     ;; None, or the volume's own entry.
    BAD_BLOCKS = 1  ;; An area with bad blocks.
    CODE = 2        ;; Code.
    TEXT = 3        ;; Text.
    INFORMATION = 4 ;; Information for a debugger.
    DATA = 5        ;; Data.
    GRAPHICS = 6    ;; A picture.
    PHOTO = 7       ;; A picture of the screen.
    SECURE = 8      ;; A secured volume's own entry.
.endenum

;; What a file's window holds.
.enum FileState
    STANDARD = 0        ;; A standard file: the window holds the next element.
    NEEDS_CHARACTER = 1 ;; An interactive file: the next character isn't read yet.
    HAS_CHARACTER = 2   ;; An interactive file: the window holds the next character.
.endenum

;; The kinds of segments in a segment dictionary.
.enum SegmentKind
    NONE = 0         ;; No segment.
    PROGRAM = 1      ;; A program's.
    UNIT = 2         ;; A unit's.
    SUBSIDIARY = 3   ;; A procedure's or function's, of a program or unit.
    MACHINE_CODE = 4 ;; An assembled one, for the linker.
.endenum

;; The p-machine's registers for <LPR> and <SPR>: words of the task's <Tib>, or below 0 its own.
.enum Register
    READY_QUEUE = -3 ;; The first task that is ready.
    ENVIRONMENT = -2 ;; The current segment's environment vector.
    TASK = -1        ;; The current task.
    PRIORITY = 1     ;; The task's priority.
    STACK_LOW = 2    ;; The lowest address of the stack.
    STACK_HIGH = 3   ;; The address after the stack.
    STACK = 4        ;; SP.
    MARK = 5         ;; MP.
    REC = 8          ;; The current segment's E_Rec.
.endenum

;; What the system does next, from <GetCommand::RUN_COMMANDS> to the kernel's loop.
.enum State
    BOOTED = 0          ;; The system was just started.
    REINITIALIZE = 1    ;; Initialize the system again.
    LEAVE = 2           ;; End the system.
    NO_PROGRAM = 3      ;; There is no program to run again.
    RUN = 5             ;; Run the program.
    COMPILE = 6         ;; Run the compiler or the assembler.
    COMPILE_AND_RUN = 7 ;; Run the compiler, then the program.
    LINK_AND_RUN = 8    ;; Run the linker, then the program.
    DEBUG = 9           ;; Run the debugger.
    RUN_TAPE = 10       ;; Run a program from the tape, which comes to the pool's room in VDP RAM.
.endenum

;; The system's programs in <KernelData::SystemFiles>.
.enum SystemFile
    ASSEMBLER = 0 ;; The assembler.
    COMPILER = 1  ;; The compiler.
    EDITOR = 2    ;; The editor.
    FILER = 3     ;; The filer.
    LINKER = 4    ;; The linker.
.endenum

;; What a key does: its command.
.enum Key
    BACKSPACE = 0 ;; Back one character, and rub it out.
    DC1 = 1       ;; The key DC1.
    EOF = 2       ;; The end of a file.
    ETX = 3       ;; Accept.
    ESCAPE = 4    ;; Escape.
    DELETE = 5    ;; Rub out the line.
    UP = 6        ;; Up.
    DOWN = 7      ;; Down.
    LEFT = 8      ;; Left.
    RIGHT = 9     ;; Right.
    NONE = 10     ;; Not a command.
.endenum

;; What the screen can do, by a character.
.enum ScreenCommand
    HOME = 0         ;; Cursor to the upper left.
    ERASE_SCREEN = 1 ;; Erase to the end of the screen.
    ERASE_LINE = 2   ;; Erase to the end of the line.
    CLEAR_LINE = 3   ;; Clear the line.
    CLEAR_SCREEN = 4 ;; Clear the screen.
    UP = 5           ;; Cursor up.
    DOWN = 6         ;; Cursor down.
    LEFT = 7         ;; Cursor left.
    RIGHT = 8        ;; Cursor right.
.endenum

;; The files that can be redirected, for <CommandIoCode>.
.enum Redirection
    DEFAULTS = 0 ;; The original ones.
    SYSTEM = 1   ;; For the system: I= and O=.
    PROGRAM = 2  ;; For one program: PI= and PO=.
.endenum

;; How the system is used.
.enum UserKind
    NORMAL = 0       ;; As usual.
    QUIZ = 1         ;; For one program only: the system ends after it.
    BOOKER = 2       ;; For course material.
    PSYSTEM_QUIZ = 3 ;; For tests.
.endenum

;; The characters that the system names.
.enum Character
    NUL = 0          ;; NUL.
    BELL = 7         ;; The bell.
    BACKSPACE = 8    ;; Back a column.
    TAB = 9          ;; A tabulator.
    LINE_FEED = 10   ;; A new line.
    FORM_FEED = 12   ;; A new page.
    RETURN = 13      ;; The end of a line.
    BLANKS = 16      ;; DLE: the next character less 32 is a number of blanks.
    GOTO_XY = 30     ;; The place for the cursor follows.
    QUOTE = 39       ;; A quotation mark.
    DELETE = 127     ;; DEL.
    TOP_BIT = 128    ;; What only a character of 8 bits has.
.endenum

;; A semaphore.
.struct Semaphore
    COUNT .res 1 ;; INTEGER: How many tasks may go on.
    TASKS .res 1 ;; ^<Tib>: The tasks that wait.
.endstruct

;; What a parameter by value is copied from.
.struct SourcePointer
    REC .res 1   ;; ^<Erec>: The segment of a constant, or NIL.
    PLACE .res 1 ;; WORD: Its place there, or the variable's address.
.endstruct

;; A segment information block, SIB.
.struct Sib
    BASE .res 1       ;; WORD: The segment's address in the memory expansion, or NIL.
    VIDEO_BASE .res 1 ;; WORD: Its address in the pool in VDP RAM, or 0.
    ACTIVITY .res 1   ;; INTEGER: How much it was used lately.
    LINKS .res 1      ;; INTEGER: Link_Count: how many E_Recs use it.
    ;; INTEGER: Residency: 0 for one that may leave the memory, -1 for one that stays where it is, or how often it is
    ;; locked.
    RESIDENCY .res 1
    NAME .res 4       ;; 4 WORDS: Seg_Name.
    LENGTH .res 1     ;; INTEGER: Seg_Leng: in words.
    BLOCK .res 1      ;; INTEGER: Seg_Addr: the first block on the volume.
    VOLUME .res 1     ;; ^<SegmentVolume>: Vol_Info: the volume.
    DATA_SIZE .res 1  ;; INTEGER: Data_Size: the words of its global data.
    PREVIOUS .res 1   ;; ^<Sib>: Prev_SIB: the one before it in the pool.
    NEXT .res 1       ;; ^<Sib>: Next_SIB: the one after it.
    SORT .res 1       ;; ^<Sib>: Next_Sort: the next one by its use, while the kernel makes room.
    MACHINE .res 1    ;; INTEGER: M_Type: not 0 for one with machine code.
.endstruct

;; Where a <Sib> is in the pool.
.struct PoolLinks
    PREVIOUS .res 1 ;; ^<Sib>: The one before it.
    NEXT .res 1     ;; ^<Sib>: The one after it.
    SORT .res 1     ;; ^<Sib>: <Sib::SORT>.
.endstruct

;; The volume that a segment is on.
.struct SegmentVolume
    UNIT .res 1 ;; INTEGER: Its unit.
    NAME .res 4 ;; STRING[7]: Its name.
.endstruct

;; An environment record, E_Rec: a segment as part of a program.
.struct Erec
    DATA .res 1   ;; WORD: Env_Data: the address of its global data.
    VECTOR .res 1 ;; ^<Evect>: Env_Vect: the segments that it uses.
    SIB .res 1    ;; ^<Sib>: Env_SIB.
    LINKS .res 1  ;; INTEGER: Link_Count: how many vectors have it.
    NEXT .res 1   ;; ^<Erec>: Next_Rec: the next unit. A program's subsidiary segment's ends before <Erec::LINKS>.
.endstruct

;; An environment vector, E_Vect. One more word follows the records: the number of the reference to '***', or 0.
.struct Evect
    COUNT .res 1 ;; INTEGER: How many segments.
    RECS .res 1  ;; ARRAY[1] OF ^<Erec>: An E_Rec for each, from segment 1 on.
.endstruct

;; A task information block, TIB.
.struct Tib
    NEXT .res 1       ;; ^<Tib>: Wait_Q: the next task in the queue.
    PRIORITY .res 1   ;; <PriorityWord>: Prior: in the low byte.
    STACK_LOW .res 1  ;; WORD: SP_Low: the lowest address of the stack.
    STACK_HIGH .res 1 ;; WORD: SP_Upr: the address after the stack.
    STACK .res 1      ;; WORD: SP.
    MARK .res 1       ;; ^<Mscw>: MP.
    RESERVED .res 1   ;; WORD: Not used.
    IPC .res 1        ;; INTEGER: IPC: from the segment's start.
    REC .res 1        ;; ^<Erec>: Env.
    RESULT .res 1     ;; WORD: TIBIO_Result and Proc_Num, a byte each.
    SEMAPHORE .res 1  ;; WORD: Hang_Ptr: what it waits for.
    MACHINE .res 1    ;; WORD: M_Depend: not used.
    IS_MAIN .res 1    ;; BOOLEAN: Main_Task.
    STARTER .res 1    ;; ^<Mscw>: Start_MSCW: the record of the procedure that started it.
.endstruct

;; A task's priority.
.struct PriorityWord
    BITS .res 1 ;; <PriorityWordBits>.
.endstruct

;; A task's priority: its bits.
.scope PriorityWordBits

;; INTEGER: From 0 to 255.
LEVEL_BIT = 0

;; How many bits <LEVEL_BIT> starts.
LEVEL_WIDTH = 8

.endscope

;; An activation record, MSCW.
.struct Mscw
    STATIC_LINK .res 1  ;; ^<Mscw>: Static_Link: that of the procedure around it.
    DYNAMIC_LINK .res 1 ;; ^<Mscw>: Dynamic_Link: that of its caller.
    IPC .res 1          ;; INTEGER: Msip: where to go on in the caller.
    REC .res 1          ;; ^<Erec>: Msenv: the caller's segment.
    PROCEDURE .res 1    ;; INTEGER: Msproc: the caller's procedure, negative to end that one too.
.endstruct

;; What a fault is about.
.struct FaultMessage
    TASK .res 1  ;; ^<Tib>: Fault_TIB.
    REC .res 1   ;; ^<Erec>: Fault_E_Rec: the segment.
    WORDS .res 1 ;; INTEGER: Fault_Words: how much room is needed.
    TYPE .res 1  ;; <ExecutionError>: Fault_Type.
.endstruct

;; Fault_Sem: how a fault gets to the fault handler.
.struct FaultSemaphore
    REAL .res 2          ;; <Semaphore>: Real_Sem: one fault at a time.
    MESSAGE_READY .res 2 ;; <Semaphore>: Message_Sem: there is a message.
    MESSAGE .res 4       ;; <FaultMessage>: `Message`.
.endstruct

;; SYSCOM: what the system and the interpreter share.
.struct Syscom
    IO_RESULT .res 1      ;; <IoResult>: The result of the last input or output.
    ERROR .res 1          ;; <ExecutionError>: The last execution error.
    SYSTEM_UNIT .res 1    ;; INTEGER: The unit that the system is on.
    UNUSED .res 1         ;; WORD: Not used.
    DIRECTORY .res 1      ;; ^<Directory>: GDirP: the last directory that was read, or NIL.
    FAULT .res 8          ;; <FaultSemaphore>: Fault_Sem.
    VIDEO_POOL .res 1     ;; ^<Sib>: The first segment of the pool in VDP RAM.
    HAS_VIDEO_POOL .res 1 ;; BOOLEAN: There is a pool in VDP RAM.
    RESERVED .res 9       ;; 9 WORDS: Not used.
    STAMP .res 3          ;; 3 WORDS: From SYSTEM.MISCINFO, which has it at the same place.
    CLOCK_LOW .res 1      ;; WORD: The clock, the lower word.
    CLOCK_HIGH .res 1     ;; WORD: The upper word.
    MISCELLANEOUS .res 1  ;; <MiscellaneousFlags>: What the machine has.
    TERMINAL .res 1       ;; INTEGER: The kind of terminal.
    SCREEN .res 6         ;; <ScreenControl>: The characters that control the screen.
    KEYS .res 12          ;; <KeyControl>: The size of the screen, and the keys.
.endstruct

;; What the machine has, in SYSTEM.MISCINFO.
.struct MiscellaneousFlags
    BITS .res 1 ;; <MiscellaneousFlagsBits>.
.endstruct

;; What the machine has, in SYSTEM.MISCINFO: its bits.
.scope MiscellaneousFlagsBits

;; BOOLEAN: A clock.
HAS_CLOCK_BIT = 0

;; How many bits <HAS_CLOCK_BIT> starts.
HAS_CLOCK_WIDTH = 1

;; BOOLEAN: A Terak 8510A.
HAS_8510A_BIT = 1

;; How many bits <HAS_8510A_BIT> starts.
HAS_8510A_WIDTH = 1

;; BOOLEAN: Small letters.
HAS_LOWER_CASE_BIT = 2

;; How many bits <HAS_LOWER_CASE_BIT> starts.
HAS_LOWER_CASE_WIDTH = 1

;; BOOLEAN: A cursor that can go to any place.
HAS_CURSOR_BIT = 3

;; How many bits <HAS_CURSOR_BIT> starts.
HAS_CURSOR_WIDTH = 1

;; BOOLEAN: A slow terminal: short prompts.
IS_SLOW_BIT = 4

;; How many bits <IS_SLOW_BIT> starts.
IS_SLOW_WIDTH = 1

;; BOOLEAN: A terminal without control characters.
IS_STUPID_BIT = 5

;; How many bits <IS_STUPID_BIT> starts.
IS_STUPID_WIDTH = 1

;; BOOLEAN: The break key does nothing.
NO_BREAK_BIT = 6

;; How many bits <NO_BREAK_BIT> starts.
NO_BREAK_WIDTH = 1

;; <UserKind>: How the system is used.
USER_KIND_BIT = 7

;; How many bits <USER_KIND_BIT> starts.
USER_KIND_WIDTH = 2

.endscope

;; The characters that control the screen, in SYSTEM.MISCINFO. Each word has two, the low byte first here.
.struct ScreenControl
    WORD0 .res 1    ;; <ScreenWord0>: The lead-in and `HOME`.
    WORD1 .res 1    ;; <ScreenWord1>: ERASE_SCREEN and ERASE_LINE.
    WORD2 .res 1    ;; <ScreenWord2>: RIGHT and UP.
    WORD3 .res 1    ;; <ScreenWord3>: LEFT and the fill.
    WORD4 .res 1    ;; <ScreenWord4>: `CLEAR_LINE` and `CLEAR_SCREEN`.
    PREFIXED .res 1 ;; ARRAY[16] OF BOOLEAN: Which of them come after the lead-in.
.endstruct

;; A word of a <ScreenControl>.
.struct ScreenWord0
    BITS .res 1 ;; <ScreenWord0Bits>.
.endstruct

;; A word of a <ScreenControl>: its bits.
.scope ScreenWord0Bits

;; CHAR: The character before some of the others.
LEAD_IN_BIT = 0

;; How many bits <LEAD_IN_BIT> starts.
LEAD_IN_WIDTH = 8

;; CHAR: `HOME`.
HOME_BIT = 8

;; How many bits <HOME_BIT> starts.
HOME_WIDTH = 8

.endscope

;; A word of a <ScreenControl>.
.struct ScreenWord1
    BITS .res 1 ;; <ScreenWord1Bits>.
.endstruct

;; A word of a <ScreenControl>: its bits.
.scope ScreenWord1Bits

;; CHAR: ERASE_SCREEN.
ERASE_SCREEN_BIT = 0

;; How many bits <ERASE_SCREEN_BIT> starts.
ERASE_SCREEN_WIDTH = 8

;; CHAR: ERASE_LINE.
ERASE_LINE_BIT = 8

;; How many bits <ERASE_LINE_BIT> starts.
ERASE_LINE_WIDTH = 8

.endscope

;; A word of a <ScreenControl>.
.struct ScreenWord2
    BITS .res 1 ;; <ScreenWord2Bits>.
.endstruct

;; A word of a <ScreenControl>: its bits.
.scope ScreenWord2Bits

;; CHAR: RIGHT.
RIGHT_BIT = 0

;; How many bits <RIGHT_BIT> starts.
RIGHT_WIDTH = 8

;; CHAR: UP.
UP_BIT = 8

;; How many bits <UP_BIT> starts.
UP_WIDTH = 8

.endscope

;; A word of a <ScreenControl>.
.struct ScreenWord3
    BITS .res 1 ;; <ScreenWord3Bits>.
.endstruct

;; A word of a <ScreenControl>: its bits.
.scope ScreenWord3Bits

;; CHAR: LEFT.
LEFT_BIT = 0

;; How many bits <LEFT_BIT> starts.
LEFT_WIDTH = 8

;; INTEGER: How many NULs to send after a command that takes long.
FILL_COUNT_BIT = 8

;; How many bits <FILL_COUNT_BIT> starts.
FILL_COUNT_WIDTH = 8

.endscope

;; A word of a <ScreenControl>.
.struct ScreenWord4
    BITS .res 1 ;; <ScreenWord4Bits>.
.endstruct

;; A word of a <ScreenControl>: its bits.
.scope ScreenWord4Bits

;; CHAR: `CLEAR_LINE`.
CLEAR_LINE_BIT = 0

;; How many bits <CLEAR_LINE_BIT> starts.
CLEAR_LINE_WIDTH = 8

;; CHAR: `CLEAR_SCREEN`.
CLEAR_SCREEN_BIT = 8

;; How many bits <CLEAR_SCREEN_BIT> starts.
CLEAR_SCREEN_WIDTH = 8

.endscope

;; The size of the screen and the keys, in SYSTEM.MISCINFO.
.struct KeyControl
    HEIGHT .res 1   ;; INTEGER: The rows.
    WIDTH .res 1    ;; INTEGER: The columns.
    WORD2 .res 1    ;; <KeyWord2>: UP and DOWN.
    WORD3 .res 1    ;; <KeyWord3>: LEFT and RIGHT.
    WORD4 .res 1    ;; <KeyWord4>: The end of a file and FLUSH.
    WORD5 .res 1    ;; <KeyWord5>: BREAK and STOP.
    WORD6 .res 1    ;; <KeyWord6>: BACKSPACE and the character for a bad one.
    WORD7 .res 1    ;; <KeyWord7>: DELETE and ESCAPE.
    WORD8 .res 1    ;; <KeyWord8>: The lead-in and ETX.
    WORD9 .res 1    ;; WORD: The mask for characters and the alpha lock key.
    PREFIXED .res 1 ;; ARRAY[16] OF BOOLEAN: Which of them come after the lead-in.
    UNUSED .res 1   ;; WORD: Not used.
.endstruct

;; A word of a <KeyControl>.
.struct KeyWord2
    BITS .res 1 ;; <KeyWord2Bits>.
.endstruct

;; A word of a <KeyControl>: its bits.
.scope KeyWord2Bits

;; CHAR: UP.
UP_BIT = 0

;; How many bits <UP_BIT> starts.
UP_WIDTH = 8

;; CHAR: DOWN.
DOWN_BIT = 8

;; How many bits <DOWN_BIT> starts.
DOWN_WIDTH = 8

.endscope

;; A word of a <KeyControl>.
.struct KeyWord3
    BITS .res 1 ;; <KeyWord3Bits>.
.endstruct

;; A word of a <KeyControl>: its bits.
.scope KeyWord3Bits

;; CHAR: LEFT.
LEFT_BIT = 0

;; How many bits <LEFT_BIT> starts.
LEFT_WIDTH = 8

;; CHAR: RIGHT.
RIGHT_BIT = 8

;; How many bits <RIGHT_BIT> starts.
RIGHT_WIDTH = 8

.endscope

;; A word of a <KeyControl>.
.struct KeyWord4
    BITS .res 1 ;; <KeyWord4Bits>.
.endstruct

;; A word of a <KeyControl>: its bits.
.scope KeyWord4Bits

;; CHAR: EOF.
END_OF_FILE_BIT = 0

;; How many bits <END_OF_FILE_BIT> starts.
END_OF_FILE_WIDTH = 8

;; CHAR: Throws output away.
FLUSH_BIT = 8

;; How many bits <FLUSH_BIT> starts.
FLUSH_WIDTH = 8

.endscope

;; A word of a <KeyControl>.
.struct KeyWord5
    BITS .res 1 ;; <KeyWord5Bits>.
.endstruct

;; A word of a <KeyControl>: its bits.
.scope KeyWord5Bits

;; CHAR: Ends the program.
BREAK_BIT = 0

;; How many bits <BREAK_BIT> starts.
BREAK_WIDTH = 8

;; CHAR: Stops output for a while.
STOP_BIT = 8

;; How many bits <STOP_BIT> starts.
STOP_WIDTH = 8

.endscope

;; A word of a <KeyControl>.
.struct KeyWord6
    BITS .res 1 ;; <KeyWord6Bits>.
.endstruct

;; A word of a <KeyControl>: its bits.
.scope KeyWord6Bits

;; CHAR: `BACKSPACE`.
BACKSPACE_BIT = 0

;; How many bits <BACKSPACE_BIT> starts.
BACKSPACE_WIDTH = 8

;; CHAR: Shown for a character that can't be.
BAD_CHARACTER_BIT = 8

;; How many bits <BAD_CHARACTER_BIT> starts.
BAD_CHARACTER_WIDTH = 8

.endscope

;; A word of a <KeyControl>.
.struct KeyWord7
    BITS .res 1 ;; <KeyWord7Bits>.
.endstruct

;; A word of a <KeyControl>: its bits.
.scope KeyWord7Bits

;; CHAR: DELETE.
DELETE_BIT = 0

;; How many bits <DELETE_BIT> starts.
DELETE_WIDTH = 8

;; CHAR: ESCAPE.
ESCAPE_BIT = 8

;; How many bits <ESCAPE_BIT> starts.
ESCAPE_WIDTH = 8

.endscope

;; A word of a <KeyControl>.
.struct KeyWord8
    BITS .res 1 ;; <KeyWord8Bits>.
.endstruct

;; A word of a <KeyControl>: its bits.
.scope KeyWord8Bits

;; CHAR: The character before some of the others.
LEAD_IN_BIT = 0

;; How many bits <LEAD_IN_BIT> starts.
LEAD_IN_WIDTH = 8

;; CHAR: ETX.
ETX_BIT = 8

;; How many bits <ETX_BIT> starts.
ETX_WIDTH = 8

.endscope

;; A date.
.struct Date
    BITS .res 1 ;; <DateBits>.
.endstruct

;; A date: its bits.
.scope DateBits

;; INTEGER: From 1, or 0 for no date.
MONTH_BIT = 0

;; How many bits <MONTH_BIT> starts.
MONTH_WIDTH = 4

;; INTEGER: From 1.
DAY_BIT = 4

;; How many bits <DAY_BIT> starts.
DAY_WIDTH = 5

;; INTEGER: From 0 to 99, or 100 for a file that isn't finished.
YEAR_BIT = 9

;; How many bits <YEAR_BIT> starts.
YEAR_WIDTH = 7

.endscope

;; A directory entry's kind.
.struct KindWord
    BITS .res 1 ;; <KindWordBits>.
.endstruct

;; A directory entry's kind: its bits.
.scope KindWordBits

;; <FileKind>: The kind.
KIND_BIT = 0

;; How many bits <KIND_BIT> starts.
KIND_WIDTH = 4

;; INTEGER: Not used.
FILLER_BIT = 4

;; How many bits <FILLER_BIT> starts.
FILLER_WIDTH = 12

.endscope

;; A file in a directory.
.struct DirectoryEntry
    FIRST_BLOCK .res 1 ;; INTEGER: dfirstblk: its first block.
    END_BLOCK .res 1   ;; INTEGER: dlastblk: the block after its last one.
    KIND_WORD .res 1   ;; <KindWord>: dfkind.
    TITLE .res 8       ;; STRING[15]: dtid: its name.
    LAST_BYTE .res 1   ;; INTEGER: dlastbyte: the bytes in its last block.
    DATE .res 1        ;; <Date>: daccess: when it was changed.
.endstruct

;; A directory's own entry, the first one.
.struct VolumeEntry
    FIRST_BLOCK .res 1 ;; INTEGER: dfirstblk: 0.
    END_BLOCK .res 1   ;; INTEGER: dlastblk: the block after the directory, 6 or 10.
    KIND_WORD .res 1   ;; <KindWord>: dfkind.
    VOLUME .res 4      ;; STRING[7]: dvid: the volume's name.
    BLOCKS .res 1      ;; INTEGER: deovblk: the volume's size.
    FILES .res 1       ;; INTEGER: dnumfiles.
    LOAD_TIME .res 1   ;; INTEGER: dloadtime: when the directory was read, or written.
    DATE .res 1        ;; <Date>: dlastboot: the date of the day.
    .res 2
.endstruct

;; A file information block, FIB. Files without a buffer end after IS_BUFFERED.
.struct FileInformation
    WINDOW .res 1         ;; WORD: FWindow: the address of the current element.
    AT_LINE_END .res 1    ;; BOOLEAN: FEOLN.
    AT_END .res 1         ;; BOOLEAN: FEOF.
    STATE .res 1          ;; <FileState>: FState.
    RECORD_SIZE .res 1    ;; INTEGER: FRecSize: an element's bytes, or 0 for a file of blocks.
    LOCK .res 2           ;; <Semaphore>: FLock.
    IS_OPEN .res 1        ;; BOOLEAN: FIsOpen.
    IS_BLOCKED .res 1     ;; BOOLEAN: FIsBlkd: it is on a volume with a directory.
    UNIT .res 1           ;; INTEGER: FUnit.
    VOLUME .res 4         ;; STRING[7]: FVID.
    LAST_BLOCK .res 1     ;; INTEGER: FMaxBlk: the last block with data, from 1.
    NEXT_BLOCK .res 1     ;; INTEGER: FNxtBlk: the block after the one in the buffer.
    REPEAT_COUNT .res 1   ;; INTEGER: FReptCnt: the blanks still to come.
    IS_CHANGED .res 1     ;; BOOLEAN: FModified.
    HEADER .res 13        ;; <DirectoryEntry>: FHeader.
    IS_BUFFERED .res 1    ;; BOOLEAN: FSoftBuf.
    LAST_BYTE .res 1      ;; INTEGER: FMaxByte: the bytes with data in the last block.
    NEXT_BYTE .res 1      ;; INTEGER: FNxtByte: the place in the buffer.
    BUFFER_CHANGED .res 1 ;; BOOLEAN: FBufChngd.
    BUFFER .res 257       ;; 257 WORDS: FBuffer.
.endstruct

;; A mark on the heap, HMR, and the free places above it. A free place has the first two words only.
.struct HeapMark
    NEXT .res 1     ;; ^<HeapMark>: Avail_List: the next free place, or NIL.
    WORDS .res 1    ;; INTEGER: NWords: how large it is, or 0 for a mark.
    PREVIOUS .res 1 ;; ^<HeapMark>: Prev_Mark: the mark below it, or NIL.
    LAST .res 1     ;; ^<HeapMark>: Last_Avail: the last free place.
.endstruct

;; HeapInfo.
.struct HeapState
    LOCK .res 2 ;; <Semaphore>: Lock.
    TOP .res 1  ;; WORD: HeapTop: the address after what is in use.
    MARK .res 1 ;; ^<HeapMark>: TopMark: the last mark.
.endstruct

;; Task_Info.
.struct TaskState
    DONE .res 2  ;; <Semaphore>: Task_Done: a task has ended.
    LOCK .res 2  ;; <Semaphore>: Lock.
    COUNT .res 1 ;; INTEGER: N_Tasks: the tasks that were started and haven't ended.
.endstruct

;; What the system knows about a unit.
.struct UnitEntry
    NAME .res 4       ;; STRING[7]: Its volume, or its own name.
    IS_BLOCKED .res 1 ;; BOOLEAN: It has a directory.
    BLOCKS .res 1     ;; INTEGER: Its size.
.endstruct

;; The work file, and what the compiler found.
.struct WorkState
    CODE_FILE .res 1    ;; ^<FileInformation>: The code.
    TEXT_FILE .res 1    ;; ^<FileInformation>: The text.
    ERROR_NUMBER .res 1 ;; INTEGER: The compiler's error, or 0.
    ERROR_BLOCK .res 1  ;; INTEGER: The block where it is.
    ERROR_SYMBOL .res 1 ;; INTEGER: The place in it.
    IS_STUPID .res 1    ;; BOOLEAN: See <MiscellaneousFlagsBits::IS_STUPID_BIT>.
    IS_SLOW .res 1      ;; BOOLEAN: See <MiscellaneousFlagsBits::IS_SLOW_BIT>.
    ESCAPE .res 1       ;; CHAR: The escape key.
    HAS_CODE .res 1     ;; BOOLEAN: There is a work file of code.
    HAS_TEXT .res 1     ;; BOOLEAN: There is a work file of text.
    CODE_VOLUME .res 4  ;; STRING[7]: The code's volume.
    TEXT_VOLUME .res 4  ;; STRING[7]: The text's.
    WORK_VOLUME .res 4  ;; STRING[7]: The work file's.
    CODE_NAME .res 8    ;; STRING[15]: The code's name.
    TEXT_NAME .res 8    ;; STRING[15]: The text's.
    WORK_NAME .res 8    ;; STRING[15]: The work file's.
.endstruct

;; The start of a segment.
.struct Segment
    DICTIONARY .res 1  ;; INTEGER: The place of the procedure dictionary.
    RELOCATION .res 1  ;; INTEGER: That of the relocation lists' end, or 0.
    NAME .res 4        ;; 4 WORDS: Its name.
    BYTE_ORDER .res 1  ;; INTEGER: 1 in the order that it was written in.
    CONSTANTS .res 1   ;; INTEGER: The place of its constants, or 0.
    REAL_SIZE .res 1   ;; INTEGER: The words of a real.
    PART_NUMBER .res 2 ;; 2 WORDS: For SofTech.
.endstruct

;; What a segment dictionary says about a segment.
.struct CodeInformation
    BITS .res 1 ;; <CodeInformationBits>.
.endstruct

;; What a segment dictionary says about a segment: its bits.
.scope CodeInformationBits

;; <SegmentKind>: Seg_Type.
KIND_BIT = 0

;; How many bits <KIND_BIT> starts.
KIND_WIDTH = 3

;; BOOLEAN: Has_Link_Info.
NEEDS_LINKER_BIT = 8

;; How many bits <NEEDS_LINKER_BIT> starts.
NEEDS_LINKER_WIDTH = 1

;; BOOLEAN: Relocatable.
IS_RELOCATABLE_BIT = 9

;; How many bits <IS_RELOCATABLE_BIT> starts.
IS_RELOCATABLE_WIDTH = 1

.endscope

;; A segment's number and machine.
.struct SegmentNumber
    BITS .res 1 ;; <SegmentNumberBits>.
.endstruct

;; A segment's number and machine: its bits.
.scope SegmentNumberBits

;; INTEGER: Seg_Num.
NUMBER_BIT = 0

;; How many bits <NUMBER_BIT> starts.
NUMBER_WIDTH = 8

;; INTEGER: M_Type.
MACHINE_BIT = 8

;; How many bits <MACHINE_BIT> starts.
MACHINE_WIDTH = 4

;; INTEGER: Major_Version: of the p-machine.
VERSION_BIT = 13

;; How many bits <VERSION_BIT> starts.
VERSION_WIDTH = 3

.endscope

;; Where a segment is in its file.
.struct DiskPlace
    BLOCK .res 1  ;; INTEGER: Code_Addr.
    LENGTH .res 1 ;; INTEGER: Code_Leng: in words.
.endstruct

;; What a segment belongs to. A subsidiary segment has the program's name there instead.
.struct Family
    DATA_SIZE .res 1  ;; INTEGER: Data_Size: the words of global data.
    REFERENCES .res 1 ;; INTEGER: Seg_Refs: the words of its list of references.
    COUNT .res 1      ;; INTEGER: Max_Seg_Num: the segments in its environment.
    TEXT_SIZE .res 1  ;; INTEGER: Text_Size: of the interface's text.
.endstruct

;; A block of a segment dictionary, with 16 segments.
.struct SegmentDictionary
    PLACES .res 32      ;; ARRAY[16] OF <DiskPlace>: Disk_Info.
    NAMES .res 64       ;; ARRAY[16] OF 4 WORDS: Seg_Name.
    INFORMATION .res 16 ;; ARRAY[16] OF <CodeInformation>: Seg_Misc.
    TEXTS .res 16       ;; ARRAY[16] OF INTEGER: Seg_Text: the blocks of the interfaces.
    NUMBERS .res 16     ;; ARRAY[16] OF <SegmentNumber>: Seg_Info.
    FAMILIES .res 64    ;; ARRAY[16] OF <Family>: Seg_Famly.
    NEXT .res 1         ;; INTEGER: Next_Dict: the block of the next one, or 0.
    UNUSED .res 7       ;; 7 WORDS: Not used.
    COPYRIGHT .res 39   ;; STRING[77]: Copy_Note.
    BYTE_ORDER .res 1   ;; INTEGER: Dict_Byte_Sex: 1 in the order that it was written in.
.endstruct

;; A directory.
.struct Directory
    ENTRIES .res 1014 ;; ARRAY[78] OF <DirectoryEntry>: Its files, from 1 on. 0 is its own entry, a <VolumeEntry>.
.endstruct

;; A file with units for a program.
.struct LibraryEntry
    NEXT .res 1       ;; INTEGER: The block of its next dictionary, for <GetCommandCode::ReadDictionary>.
    NAME .res 41      ;; STRING[80]: Its name.
    IS_MISSING .res 1 ;; BOOLEAN: It could not be opened.
.endstruct

;; What a <DictionaryBuffer> holds.
.struct BufferPlace
    LIBRARY .res 1     ;; INTEGER: The library: 0 is the program's own file.
    NUMBER .res 1      ;; INTEGER: Which of its dictionaries, from 0.
    FIRST_BLOCK .res 1 ;; INTEGER: The first block of the file.
    UNIT .res 1        ;; INTEGER: The unit that it is on.
    VOLUME .res 4      ;; STRING[7]: The volume.
.endstruct

;; A segment dictionary in the memory.
.struct DictionaryBuffer
    DICTIONARY .res 256 ;; <SegmentDictionary>: The dictionary.
    PLACE .res 8        ;; <BufferPlace>: Where it is from.
.endstruct

;; What a dictionary has about one segment.
.struct SegmentEntry
    BLOCK .res 1       ;; INTEGER: <DiskPlace::BLOCK>.
    LENGTH .res 1      ;; INTEGER: <DiskPlace::LENGTH>.
    NAME .res 4        ;; 4 WORDS: Its name.
    INFORMATION .res 1 ;; <CodeInformation>: Its kind.
    TEXT .res 1        ;; INTEGER: The block of its interface.
    NUMBER .res 1      ;; <SegmentNumber>: Its number.
    FAMILY .res 4      ;; <Family>: What it belongs to.
    PLACE .res 8       ;; <BufferPlace>: Where the dictionary is from.
.endstruct

;; What a unit's list of references has about a segment that it uses.
.struct SegmentReference
    NAME .res 4   ;; 4 WORDS: The segment's name. *** stands for the unit's place in the chain of initializations.
    NUMBER .res 1 ;; ARRAY[2] OF byte: Its number in the environment, in the first byte: 0 ends the list.
.endstruct

;; A line of the menu.
.struct MenuEntry
    TITLE .res 8        ;; STRING[15]: The program's file on unit 15, or '' after the last one.
    DESCRIPTION .res 13 ;; STRING[25]: What the menu shows.
.endstruct

;; A part of the screen, and the cursor there.
.struct Window
    ROW .res 1         ;; INTEGER: The cursor's row, from 0.
    COLUMN .res 1      ;; INTEGER: Its column, from 0.
    LAST_COLUMN .res 1 ;; INTEGER: The last column.
    LAST_ROW .res 1    ;; INTEGER: The last row.
    LEFT .res 1        ;; INTEGER: The screen's column of its column 0.
    TOP .res 1         ;; INTEGER: The screen's row of its row 0.
.endstruct

;; The characters for the screen's commands, by <ScreenCommand>.
.struct ScreenTable
    LEAD_IN .res 1    ;; CHAR: The character before some of them.
    PREFIXED .res 1   ;; ARRAY[16] OF BOOLEAN: Which of them come after it.
    CHARACTERS .res 5 ;; ARRAY[9] OF CHAR: The characters, or NUL.
.endstruct

;; The characters of the keys, by <Key>.
.struct KeyTable
    LEAD_IN .res 1    ;; CHAR: The character before some of them.
    PREFIXED .res 1   ;; ARRAY[16] OF BOOLEAN: Which of them come after it.
    CHARACTERS .res 6 ;; ARRAY[11] OF CHAR: The characters, or NUL.
.endstruct

;; The screen's size.
.struct ScreenSize
    BITS .res 1 ;; <ScreenSizeBits>.
.endstruct

;; The screen's size: its bits.
.scope ScreenSizeBits

;; INTEGER: The last column.
LAST_COLUMN_BIT = 0

;; How many bits <LAST_COLUMN_BIT> starts.
LAST_COLUMN_WIDTH = 8

;; INTEGER: The last row.
LAST_ROW_BIT = 8

;; How many bits <LAST_ROW_BIT> starts.
LAST_ROW_WIDTH = 8

.endscope

;; What the screen has.
.struct FeatureFlags
    BITS .res 1 ;; <FeatureFlagsBits>.
.endstruct

;; What the screen has: its bits.
.scope FeatureFlagsBits

;; BOOLEAN: 0 here, and nothing uses it.
FLAG0_BIT = 0

;; How many bits <FLAG0_BIT> starts.
FLAG0_WIDTH = 1

;; BOOLEAN: 1 here, and nothing uses it.
FLAG1_BIT = 1

;; How many bits <FLAG1_BIT> starts.
FLAG1_WIDTH = 1

;; BOOLEAN: Small letters.
HAS_LOWER_CASE_BIT = 2

;; How many bits <HAS_LOWER_CASE_BIT> starts.
HAS_LOWER_CASE_WIDTH = 1

;; BOOLEAN: A cursor that can go to any place.
HAS_CURSOR_BIT = 3

;; How many bits <HAS_CURSOR_BIT> starts.
HAS_CURSOR_WIDTH = 1

;; BOOLEAN: A slow terminal.
IS_SLOW_BIT = 4

;; How many bits <IS_SLOW_BIT> starts.
IS_SLOW_WIDTH = 1

;; BOOLEAN: 1 here, and nothing uses it.
FLAG5_BIT = 5

;; How many bits <FLAG5_BIT> starts.
FLAG5_WIDTH = 1

.endscope

;; What the screen has.
.struct ScreenFeatures
    SIZE .res 1  ;; <ScreenSize>: Its size.
    FLAGS .res 1 ;; <FeatureFlags>: What it has.
.endstruct

;; What the programs can ask about the screen.
.struct ScreenInformation
    VERSION .res 41 ;; STRING[80]: Not set here.
    DATE .res 1     ;; <Date>: The date.
    SPECIAL .res 16 ;; SET OF CHAR: The characters that do something on the screen or as keys.
    FEATURES .res 2 ;; <ScreenFeatures>: What the screen has.
.endstruct

;; A text in a chain. It takes only the words that it needs.
.struct TextLink
    NEXT .res 1   ;; ^<TextLink>: The next one, or NIL.
    WORDS .res 1  ;; INTEGER: Its words on the heap.
    TEXT .res 128 ;; STRING[255]: The text.
.endstruct

;; A real, for its parts.
.struct RealWord
    FIRST .res 1 ;; INTEGER: The exponent and the first digit.
    .res 3
.endstruct

;; A real, for its parts: the bits of its first word.
.scope RealWordBits

;; INTEGER: The power of 100, plus 64.
EXPONENT_BIT = 8

;; How many bits <EXPONENT_BIT> starts.
EXPONENT_WIDTH = 8

.endscope

;; The global variables of <KernelCode>.
.scope KernelData

;; ^<Syscom>: SYSCOM.
Shared = 1

;; ARRAY[6] OF ^<FileInformation>: The standard files: 0 is the input, 1 the output, 2 the keyboard without an echo.
Files = 2

;; <WorkState>: The work file, and what the compiler found.
Work = 8

;; ^<HeapMark>: EmptyHeap: the mark under a program's part of the heap, or NIL.
ProgramHeap = 54

;; ^<Tib>: The task that runs the programs.
MainTask = 55

;; ^<FileInformation>: SYSTEM.SWAPDISK, open while a compiler runs so that it finds its room.
SwapFile = 56

;; ^<FileInformation>: The file SYSTERM: the keyboard without an echo.
KeyboardFile = 57

;; ^<FileInformation>: The system's output: the console's, or a file that it is redirected to.
OutputFile = 58

;; ^<FileInformation>: The console's input.
InputFile = 59

;; STRING[7]: The volume of a file's name without one.
PrefixVolume = 60

;; STRING[7]: The volume that the system was started from, * in a file's name.
SystemVolume = 64

;; <Date>: The date.
Today = 68

;; <State>: What to do after a command.
NextState = 69

;; <HeapState>: The heap.
Heap = 70

;; <TaskState>: The tasks that a program started.
Tasks = 74

;; ARRAY[5] OF INTEGER: 1, 10, 100, 1000 and 10000.
PowersOfTen = 79

;; STRING[11]: As many NULs as the screen needs after a command that takes long.
Fill = 84

;; SET OF CHAR: The set of the digits.
Digits = 90

;; STRING[80]: The kernel's message while there is no room for one on the stack.
Message = 94

;; ARRAY[33] OF <UnitEntry>: The units.
Units = 135

;; ARRAY[5] OF STRING[23]: The names of the system's programs.
SystemFiles = 333

;; 9 WORDS: Not used.
Reserved = 393

;; ^<Sib>: PoolHead: the segment at the pool's lower end.
FirstInPool = 402

;; ^<Erec>: The units in use, through <Erec::NEXT>: the program's first, then the system's.
UnitRecs = 403

;; ^<Evect>: The kernel's environment.
SystemVector = 404

;; ^<Evect>: The program's environment, or NIL.
ProgramVector = 405

;; <Semaphore>: One change to a directory at a time.
DirectoryLock = 406

;; BOOLEAN: A program ends by an error: its files close without waiting.
IsStopping = 408

;; ^<Sib>: Perm_SIB: GOTOXY's, which always stays in the pool.
LockedSegment = 409

;; BOOLEAN: The directory in the memory has the bytes of its words in the other order on the disk.
IsSwapped = 410

;; BOOLEAN: The debugger is there. Nothing sets it here.
HasDebugger = 411

;; ^<HeapMark>: PermList: the places on the heap that a program's end leaves.
PermanentPlaces = 412

;; SET OF INTEGER: The units whose disk may have changed, so that their volume has to be checked.
ChangedUnits = 413

;; BOOLEAN: The system waits for a command. The monitor doesn't write M down then.
IsPrompting = 416

;; STRING[23]: The text with the names of the program's libraries.
UserLibrary = 417

;; ^<Erec>: The first of the system's own units in <KernelData::UnitRecs>.
SystemRecs = 429

;; WORD: The code pool's lower end.
PoolBase = 430

;; BOOLEAN: There was no room for a segment, the stack or the heap.
NoRoom = 431

;; <Semaphore>: A task of the kernel runs.
TaskStarted = 432

;; <Semaphore>: Starts RunIdle. Its <Tib> is there first.
IdleTask = 434

;; <Semaphore>: Starts HandleFaults. Its <Tib> is there first.
FaultTask = 436

;; INTEGER: The number of USERPROG in the kernel's environment, which is a program's place.
ProgramSegment = 438

;; BOOLEAN: The system asks for the fault itself, not the interpreter.
IsHeapFault = 439

;; BOOLEAN: REALOPS is in the memory, for the program's reals.
UsesReals = 440

;; 2 WORDS: '99/4' once the system has started. After H(alt it is 'NOGO'.
Signature = 441

;; INTEGER: The first block of SYSTEM.CHARAC while a disk's is read, or from the start on if it is the card's, or 0.
CharacterBlock = 443

;; BOOLEAN: There is a menu, XDISK.MENU on unit 15.
HasMenu = 444

;; WORD: The pool's lower end in VDP RAM before a program came from the tape.
PoolStart = 445

;; ^<Tib>: The same as <KernelData::MainTask>.
FirstTask = 446

.endscope

;; The global variables of <ScreenOpsCode>.
.scope ScreenOpsData

;; ARRAY[256] OF <Key>: The command of each character as a key, four bits each.
KeysOf = 1

;; STRING[11]: As many NULs as the screen needs after a command that takes long.
Fill = 65

;; STRING[5]: The characters that rub one out: back, a blank and back, if there is no command for it.
BackAndErase = 71

;; <ScreenTable>: The screen's commands.
Commands = 74

;; <KeyTable>: The keys.
Keys = 81

;; ARRAY[2] OF CHAR: A DLE and the number of blanks plus 32.
Blanks = 89

;; <Window>: The part of the screen in use.
Now = 90

;; <Window>: The whole screen.
Whole = 96

;; <ScreenInformation>: What the programs can ask.
Information = 102

.endscope

;; The global variables of <SmallCommandCode>.
.scope SmallCommandData

;; ^<FileInformation>: What the user types goes there, while the monitor is on.
MonitorFile = 1

;; ^<FileInformation>: The console's output.
UsualOutput = 2

;; ^<FileInformation>: NIL: the console's input.
UsualInput = 3

;; ^<FileInformation>: The file of I=, or NIL.
SystemInput = 4

;; ^<FileInformation>: The file of PI=, or NIL.
ProgramInput = 5

;; ^<TextLink>: The texts of I=, or NIL.
SystemText = 6

;; ^<TextLink>: The texts of PI=, or NIL.
ProgramText = 7

;; ^<TextLink>: The commands to execute, from CHAIN, or NIL.
ChainedTexts = 8

.endscope

;; The global variables of <CommandIoCode>.
.scope CommandIoData

;; BOOLEAN: What the user types goes to the monitor's file.
IsMonitoring = 1

;; BOOLEAN: There is such a file.
IsMonitorOpen = 2

;; BOOLEAN: An output is redirected.
IsOutputChanged = 3

;; BOOLEAN: An input is redirected.
IsInputChanged = 4

;; BOOLEAN: There is a command to execute.
HasChained = 5

;; <Semaphore>: One change at a time.
Lock = 6

;; ARRAY[3] OF ARRAY[2] OF ^^<FileInformation>: The variables with the input and output files, for each <Redirection>.
Places = 8

.endscope

;; The procedures of <KernelCode>. Those that have no link are the interpreter's.
.enum Kernel
    RUN = 1              ;; <KernelCode::Run>.
    EXEC_ERROR = 2       ;; <KernelCode::ExecError>.
    READ_SEGMENT = 3     ;; <KernelCode::ReadSegment>.
    RELOCSEG = 4         ;; Relocates a segment's machine code.
    ABOVE = 5            ;; <KernelCode::Above>.
    WORDS_BETWEEN = 6    ;; <KernelCode::WordsBetween>.
    IS_BELOW = 7         ;; <KernelCode::IsBelow>.
    IS_ABOVE = 8         ;; <KernelCode::IsAbove>.
    IS_NOT_BELOW = 9     ;; <KernelCode::IsNotBelow>.
    WRITE_LINE = 10      ;; <KernelCode::WriteLine>.
    WRITE_NUMBER = 11    ;; <KernelCode::WriteNumber>.
    WRITE_TEXT = 12      ;; <KernelCode::WriteText>.
    CHECK_VOLUME = 13    ;; <KernelCode::CheckVolume>.
    MOVESEG = 14         ;; Not on this card: moves a segment into the memory.
    MOVELEFT = 15        ;; Copies bytes, the first one first.
    MOVERIGHT = 16       ;; Copies bytes, the last one first.
    EXIT = 17            ;; <KernelCode::Exit>.
    UNITREAD = 18        ;; Reads from a unit.
    UNITWRITE = 19       ;; Writes to a unit.
    TIME = 20            ;; Reads the clock.
    FILLCHAR = 21        ;; Fills bytes.
    SCAN = 22            ;; Looks for a character.
    IOCHECK = 23         ;; Reports an execution error for an error of input or output.
    LOADSEG = 24         ;; Gets a segment into the pool.
    POOLROOM = 25        ;; How much room the pool has.
    LEAVE = 26           ;; Ends the system.
    RESETIO = 27         ;; Sets the sound and video chips as at the start.
    ATTACH = 29          ;; Ties a semaphore to an event. It does nothing here.
    IORESULT = 30        ;; The result of the last input or output.
    UNITBUSY = 31        ;; Whether a unit is still at work: never here.
    POWEROFTEN = 32      ;; A power of ten.
    UNITWAIT = 33        ;; Waits for a unit. It does nothing here.
    UNITCLEAR = 34       ;; Clears a unit.
    HALT = 35            ;; Ends the program.
    UNITSTATUS = 36      ;; The state of a unit.
    IDSEARCH = 37        ;; Finds a Pascal word, for the compiler.
    TREESEARCH = 38      ;; Finds a name in a tree, for the compiler.
    HANDLE_FAULTS = 39   ;; <KernelCode::HandleFaults>.
    RUN_IDLE = 40        ;; <KernelCode::RunIdle>.
    LOAD_SEGMENT = 41    ;; <KernelCode::LoadSegment>.
    MOVE_SEGMENTS = 42   ;; <KernelCode::MoveSegments>.
    RUN_PROGRAMS = 43    ;; <KernelCode::RunPrograms>.
    ASK_TO_CONTINUE = 44 ;; <KernelCode::AskToContinue>.
    LOAD_CHARACTERS = 45 ;; <KernelCode::LoadCharacters>.
    REMOVE_SEGMENTS = 46 ;; <KernelCode::RemoveSegments>.
    INSERT_IN_LIST = 47  ;; <KernelCode::InsertInList>.
    LINK_SEGMENT = 48    ;; <KernelCode::LinkSegment>.
    SWAP_SEGMENT = 49    ;; <KernelCode::SwapSegment>.
    SWAP_WORD = 50       ;; <KernelCode::SwapWord>.
    ASK_FOR_VOLUME = 51  ;; <KernelCode::AskForVolume>.
    CHECK_SEGMENT = 52   ;; <KernelCode::CheckSegment>.
    ASK_TO_RESTART = 53  ;; <KernelCode::AskToRestart>.
    START_TASK = 54      ;; <KernelCode::StartTask>.
.endenum

;; The procedures of <PrintErrorsCode>.
.enum PrintErrors
    PRINT_ERROR = 1 ;; <PrintErrorsCode::PrintError>.
.endenum

;; The procedures of <InitializationCode>.
.enum Initialization
    INITIALIZE = 1      ;; <InitializationCode::Initialize>.
    FIND_CHARACTERS = 2 ;; <InitializationCode::FindCharacters>.
    READ_SETTINGS = 3   ;; <InitializationCode::ReadSettings>.
    FIND_UNITS = 4      ;; <InitializationCode::FindUnits>.
    NAME_UNIT = 5       ;; <InitializationCode::NameUnit>.
    UNLOCK_FILES = 6    ;; <InitializationCode::UnlockFiles>.
    MAKE_FILES = 7      ;; <InitializationCode::MakeFiles>.
    CLEAR_WORK = 8      ;; <InitializationCode::ClearWork>.
    FIND_WORK_FILE = 9  ;; <InitializationCode::FindWorkFile>.
    OPEN_CONSOLE = 10   ;; <InitializationCode::OpenConsole>.
.endenum

;; The procedures of <GetCommandCode>.
.enum GetCommand
    RUN_COMMANDS = 1     ;; <GetCommandCode::RunCommands>.
    RUN_WORK_FILE = 2    ;; <GetCommandCode::RunWorkFile>.
    FIND_PROGRAM = 3     ;; <GetCommandCode::FindProgram>.
    LEAVE = 4            ;; <GetCommandCode::Leave>.
    TO_CAPITALS = 5      ;; <GetCommandCode::ToCapitals>.
    LOAD_PROGRAM = 6     ;; <GetCommandCode::LoadProgram>.
    FAIL = 7             ;; <GetCommandCode::Fail>.
    FREE_PROGRAM = 8     ;; <GetCommandCode::FreeProgram>.
    CLEAN_POOL = 9       ;; <GetCommandCode::CleanPool>.
    CLEAR_BUFFERS = 10   ;; <GetCommandCode::ClearBuffers>.
    READ_LIBRARIES = 11  ;; <GetCommandCode::ReadLibraries>.
    READ_DICTIONARY = 12 ;; <GetCommandCode::ReadDictionary>.
    SWAP_DICTIONARY = 13 ;; <GetCommandCode::SwapDictionary>.
    SWAP_BYTES = 14      ;; <GetCommandCode::SwapBytes>.
    GET_SEGMENT = 15     ;; <GetCommandCode::GetSegment>.
    IS_NOT_BUFFERED = 16 ;; <GetCommandCode::IsNotBuffered>.
    BUILD_UNIT = 17      ;; <GetCommandCode::BuildUnit>.
    ADD_SEGMENT = 18     ;; <GetCommandCode::AddSegment>.
    ADD_REFERENCES = 19  ;; <GetCommandCode::AddReferences>.
    CHAIN_UNITS = 20     ;; <GetCommandCode::ChainUnits>.
    COMPILE = 21         ;; <GetCommandCode::Compile>.
    END_COMPILE = 22     ;; <GetCommandCode::EndCompile>.
    EXECUTE = 23         ;; <GetCommandCode::Execute>.
    EXECUTE_TAPE = 24    ;; <GetCommandCode::ExecuteTape>.
    MONITOR = 25         ;; <GetCommandCode::Monitor>.
    RESET_CONSOLE = 26   ;; <GetCommandCode::ResetConsole>.
    RUN_MENU = 27        ;; <GetCommandCode::RunMenu>.
    SHOW_MENU = 28       ;; <GetCommandCode::ShowMenu>.
.endenum

;; The procedures of <FileOpsCode>.
.enum FileOps
    MAIN = 1             ;; <FileOpsCode::Main>.
    OPEN = 2             ;; <FileOpsCode::Open>.
    CLOSE = 3            ;; <FileOpsCode::Close>.
    PREPARE = 4          ;; <FileOpsCode::Prepare>.
    SEEK = 5             ;; <FileOpsCode::Seek>.
    REWIND = 6           ;; <FileOpsCode::Rewind>.
    RESTART = 7          ;; <FileOpsCode::Restart>.
    FIND_VOLUME = 8      ;; <FileOpsCode::FindVolume>.
    SCAN_NAME = 9        ;; <FileOpsCode::ScanName>.
    WRITE_DIRECTORY = 10 ;; <FileOpsCode::WriteDirectory>.
    FIND_FILE = 11       ;; <FileOpsCode::FindFile>.
    REMOVE_ENTRY = 12    ;; <FileOpsCode::RemoveEntry>.
    INSERT_ENTRY = 13    ;; <FileOpsCode::InsertEntry>.
    MAKE_FILE = 14       ;; <FileOpsCode::MakeFile>.
    READ_DIRECTORY = 15  ;; <FileOpsCode::ReadDirectory>.
    SWAP_DIRECTORY = 16  ;; <FileOpsCode::SwapDirectory>.
    SWAP_WORD = 17       ;; <FileOpsCode::SwapWord>.
    COMPARE_ROOM = 18    ;; <FileOpsCode::CompareRoom>.
.endenum

;; The procedures of <PascalIoCode>.
.enum PascalIo
    MAIN = 1              ;; <PascalIoCode::Main>.
    GET_ELEMENT = 2       ;; <PascalIoCode::GetElement>.
    GET = 3               ;; <PascalIoCode::Get>.
    PUT = 4               ;; <PascalIoCode::Put>.
    IS_AT_END = 5         ;; <PascalIoCode::IsAtEnd>.
    IS_AT_LINE_END = 6    ;; <PascalIoCode::IsAtLineEnd>.
    READ_INTEGER = 7      ;; <PascalIoCode::ReadInteger>.
    WRITE_INTEGER = 8     ;; <PascalIoCode::WriteInteger>.
    READ_CHARACTER = 9    ;; <PascalIoCode::ReadCharacter>.
    READ_STRING = 10      ;; <PascalIoCode::ReadString>.
    WRITE_STRING = 11     ;; <PascalIoCode::WriteString>.
    WRITE_CHARACTERS = 12 ;; <PascalIoCode::WriteCharacters>.
    READ_LINE = 13        ;; <PascalIoCode::ReadLine>.
    WRITE_LINE = 14       ;; <PascalIoCode::WriteLine>.
    CANNOT_EXTEND = 15    ;; <PascalIoCode::CannotExtend>.
    WRITE_BLANKS = 16     ;; <PascalIoCode::WriteBlanks>.
    READ_UNIT = 17        ;; <PascalIoCode::ReadUnit>.
.endenum

;; The procedures of <ExtraIoCode>.
.enum ExtraIo
    MAIN = 1            ;; <ExtraIoCode::Main>.
    TRANSFER_BLOCKS = 2 ;; <ExtraIoCode::TransferBlocks>.
    WRITE_CHARACTER = 3 ;; <ExtraIoCode::WriteCharacter>.
    TRANSFER = 4        ;; <ExtraIoCode::Transfer>.
.endenum

;; The procedures of <SoftOpsCode>.
.enum SoftOps
    MAIN = 1           ;; <SoftOpsCode::Main>.
    READ_BUFFERED = 2  ;; <SoftOpsCode::ReadBuffered>.
    WRITE_BUFFERED = 3 ;; <SoftOpsCode::WriteBuffered>.
    TAKE_BLANKS = 4    ;; <SoftOpsCode::TakeBlanks>.
.endenum

;; The procedures of <HeapOpsCode>.
.enum HeapOps
    MAIN = 1     ;; <HeapOpsCode::Main>.
    MARK = 2     ;; <HeapOpsCode::Mark>.
    RELEASE = 3  ;; <HeapOpsCode::Release>.
    NEW = 4      ;; <HeapOpsCode::New>.
    ALLOCATE = 5 ;; <HeapOpsCode::Allocate>.
.endenum

;; The procedures of <ExtraHeapCode>.
.enum ExtraHeap
    MAIN = 1            ;; <ExtraHeapCode::Main>.
    DISPOSE = 2         ;; <ExtraHeapCode::Dispose>.
    NEW_WORDS = 3       ;; <ExtraHeapCode::NewWords>.
    LOCK_SEGMENTS = 4   ;; <ExtraHeapCode::LockSegments>.
    LARGEST_ROOM = 5    ;; <ExtraHeapCode::LargestRoom>.
    ROOM_WITH = 6       ;; <ExtraHeapCode::RoomWith>.
    UNLOCK_SEGMENTS = 7 ;; <ExtraHeapCode::UnlockSegments>.
    FREE = 8            ;; <ExtraHeapCode::Free>.
    NEXT_NAME = 9       ;; <ExtraHeapCode::NextName>.
.endenum

;; The procedures of <PermHeapCode>.
.enum PermHeap
    MAIN = 1    ;; <PermHeapCode::Main>.
    NEW = 2     ;; <PermHeapCode::New>.
    DISPOSE = 3 ;; <PermHeapCode::Dispose>.
    KEEP = 4    ;; <PermHeapCode::Keep>.
.endenum

;; The procedures of <ScreenOpsCode>.
.enum ScreenOps
    MAIN = 1                 ;; <ScreenOpsCode::Main>.
    EXCHANGE_INFORMATION = 2 ;; <ScreenOpsCode::ExchangeInformation>.
    EXCHANGE_WINDOW = 3      ;; <ScreenOpsCode::ExchangeWindow>.
    ERASE_LINE = 4           ;; <ScreenOpsCode::EraseLine>.
    GO_LEFT = 5              ;; <ScreenOpsCode::GoLeft>.
    GO_RIGHT = 6             ;; <ScreenOpsCode::GoRight>.
    GO_UP = 7                ;; <ScreenOpsCode::GoUp>.
    GO_DOWN = 8              ;; <ScreenOpsCode::GoDown>.
    GET_CHARACTER = 9        ;; <ScreenOpsCode::GetCharacter>.
    CLEAR_SCREEN = 10        ;; <ScreenOpsCode::ClearScreen>.
    CLEAR_LINE = 11          ;; <ScreenOpsCode::ClearLine>.
    GO_HOME = 12             ;; <ScreenOpsCode::GoHome>.
    ERASE_SCREEN = 13        ;; <ScreenOpsCode::EraseScreen>.
    MOVE_TO = 14             ;; <ScreenOpsCode::MoveTo>.
    DELETE_LINE = 15         ;; <ScreenOpsCode::DeleteLine>.
    COLUMN_NOW = 16          ;; <ScreenOpsCode::ColumnNow>.
    ROW_NOW = 17             ;; <ScreenOpsCode::RowNow>.
    HAS_COMMAND = 18         ;; <ScreenOpsCode::HasCommand>.
    HAS_KEY = 19             ;; <ScreenOpsCode::HasKey>.
    KEY_OF = 20              ;; <ScreenOpsCode::KeyOf>.
    ASK = 21                 ;; <ScreenOpsCode::Ask>.
    CHECK_CHARACTER = 22     ;; <ScreenOpsCode::CheckCharacter>.
    WAIT_FOR_SPACE = 23      ;; <ScreenOpsCode::WaitForSpace>.
    SET_UP = 24              ;; <ScreenOpsCode::SetUp>.
    LIMIT = 25               ;; <ScreenOpsCode::Limit>.
    SEND_COMMAND = 26        ;; <ScreenOpsCode::SendCommand>.
    HAS_TO_WRITE = 27        ;; <ScreenOpsCode::HasToWrite>.
    CAN_MOVE = 28            ;; <ScreenOpsCode::CanMove>.
    WRITE_PART = 29          ;; <ScreenOpsCode::WritePart>.
    NEXT_PLACE = 30          ;; <ScreenOpsCode::NextPlace>.
.endenum

;; The procedures of <ScreenStartCode>.
.enum ScreenStart
    MAIN = 1         ;; <ScreenStartCode::Main>.
    NOTE_COMMAND = 2 ;; <ScreenStartCode::NoteCommand>.
    SET_COMMAND = 3  ;; <ScreenStartCode::SetCommand>.
    TAKE_COMMAND = 4 ;; <ScreenStartCode::TakeCommand>.
    NOTE_KEY = 5     ;; <ScreenStartCode::NoteKey>.
    SET_KEY = 6      ;; <ScreenStartCode::SetKey>.
    TAKE_KEY = 7     ;; <ScreenStartCode::TakeKey>.
.endenum

;; The procedures of <ConcurrencyCode>.
.enum Concurrency
    MAIN = 1           ;; <ConcurrencyCode::Main>.
    WAIT_FOR_TASKS = 2 ;; <ConcurrencyCode::WaitForTasks>.
    START_PROCESS = 3  ;; <ConcurrencyCode::StartProcess>.
    END_PROCESS = 4    ;; <ConcurrencyCode::EndProcess>.
.endenum

;; The procedures of <OsUtilitiesCode>.
.enum OsUtilities
    MAIN = 1         ;; <OsUtilitiesCode::Main>.
    TO_INTEGER = 2   ;; <OsUtilitiesCode::ToInteger>.
    FROM_INTEGER = 3 ;; <OsUtilitiesCode::FromInteger>.
    READ_INTEGER = 4 ;; <OsUtilitiesCode::ReadInteger>.
.endenum

;; The procedures of <UserProgramCode>.
.enum UserProgram
    MAIN = 1              ;; <UserProgramCode::Main>.
    START = 2             ;; <UserProgramCode::Start>.
    PREPARE_TASK = 3      ;; <UserProgramCode::PrepareTask>.
    BUILD_SYSTEM = 4      ;; <UserProgramCode::BuildSystem>.
    READ_DICTIONARIES = 5 ;; <UserProgramCode::ReadDictionaries>.
    PREPARE_HEAP = 6      ;; <UserProgramCode::PrepareHeap>.
    PREPARE_POOL = 7      ;; <UserProgramCode::PreparePool>.
    PREPARE_TASKS = 8     ;; <UserProgramCode::PrepareTasks>.
.endenum

;; The procedures of <StringOpsCode>.
.enum StringOps
    MAIN = 1        ;; <StringOpsCode::Main>.
    CONCATENATE = 2 ;; <StringOpsCode::Concatenate>.
    INSERT = 3      ;; <StringOpsCode::Insert>.
    COPY = 4        ;; <StringOpsCode::Copy>.
    DELETE = 5      ;; <StringOpsCode::Delete>.
    FIND = 6        ;; <StringOpsCode::Find>.
.endenum

;; The procedures of <GotoXyCode>.
.enum GotoXy
    MAIN = 1  ;; <GotoXyCode::Main>.
    GO_TO = 2 ;; <GotoXyCode::GoTo>.
.endenum

;; The procedures of <SmallCommandCode>.
.enum SmallCommand
    MAIN = 1              ;; <SmallCommandCode::Main>.
    MONITOR_CHARACTER = 2 ;; <SmallCommandCode::MonitorCharacter>.
    READ_REDIRECTED = 3   ;; <SmallCommandCode::ReadRedirected>.
    SET_FLAGS = 4         ;; <SmallCommandCode::SetFlags>.
    DROP_TEXT = 5         ;; <SmallCommandCode::DropText>.
    TAKE_CHARACTER = 6    ;; <SmallCommandCode::TakeCharacter>.
    TAKE_FROM = 7         ;; <SmallCommandCode::TakeFrom>.
.endenum

;; The procedures of <CommandIoCode>.
.enum CommandIo
    MAIN = 1             ;; <CommandIoCode::Main>.
    REDIRECT = 2         ;; <CommandIoCode::Redirect>.
    END_REDIRECTIONS = 3 ;; <CommandIoCode::EndRedirections>.
    CHAIN = 4            ;; <CommandIoCode::Chain>.
    SET_UP = 5           ;; <CommandIoCode::SetUp>.
    OPEN_MONITOR = 6     ;; <CommandIoCode::OpenMonitor>.
    CLOSE_MONITOR = 7    ;; <CommandIoCode::CloseMonitor>.
    NEXT_CHAINED = 8     ;; <CommandIoCode::NextChained>.
    ADD_TEXT = 9         ;; <CommandIoCode::AddText>.
    SET_FILE = 10        ;; <CommandIoCode::SetFile>.
    RESET_FILE = 11      ;; <CommandIoCode::ResetFile>.
    FAIL = 12            ;; <CommandIoCode::Fail>.
    CHARACTER_AT = 13    ;; <CommandIoCode::CharacterAt>.
    HAS_MORE = 14        ;; <CommandIoCode::HasMore>.
    CHARACTER_NOW = 15   ;; <CommandIoCode::CharacterNow>.
    TAKE_TEXT = 16       ;; <CommandIoCode::TakeText>.
    APPLY_FILE = 17      ;; <CommandIoCode::ApplyFile>.
    APPLY_NAME = 18      ;; <CommandIoCode::ApplyName>.
.endenum

;; The procedures of <RealOpsCode>.
.enum RealOps
    MAIN = 1              ;; <RealOpsCode::Main>.
    SINE = 2              ;; <RealOpsCode::Sine>.
    COSINE = 3            ;; <RealOpsCode::Cosine>.
    DECIMAL_LOGARITHM = 4 ;; <RealOpsCode::DecimalLogarithm>.
    NATURAL_LOGARITHM = 5 ;; <RealOpsCode::NaturalLogarithm>.
    ARC_TANGENT = 6       ;; <RealOpsCode::ArcTangent>.
    EXPONENTIAL = 7       ;; <RealOpsCode::Exponential>.
    SQUARE_ROOT = 8       ;; <RealOpsCode::SquareRoot>.
    READ_REAL = 9         ;; <RealOpsCode::ReadReal>.
    WRITE_REAL = 10       ;; <RealOpsCode::WriteReal>.
    TO_REAL = 11          ;; <RealOpsCode::ToReal>.
    READ_TEXT = 12        ;; <RealOpsCode::ReadText>.
    FROM_REAL = 13        ;; <RealOpsCode::FromReal>.
    CONVERT_REALS = 14    ;; <RealOpsCode::ConvertReals>.
    SINE_OR_COSINE = 15   ;; <RealOpsCode::SineOrCosine>.
    ANGLE_OF = 16         ;; <RealOpsCode::AngleOf>.
    TO_DIGITS = 17        ;; <RealOpsCode::ToDigits>.
    FINISH = 18           ;; <RealOpsCode::Finish>.
.endenum

;; The procedures of <LongOpsCode>.
.enum LongOps
    MAIN = 1       ;; <LongOpsCode::Main>.
    DECOPS = 2     ;; <LongOpsCode::DECOPS>.
    READ_LONG = 3  ;; <LongOpsCode::ReadLong>.
    WRITE_LONG = 4 ;; <LongOpsCode::WriteLong>.
.endenum

;; The segment numbers in <KernelCode>, <PrintErrorsCode>, <InitializationCode>, <GetCommandCode>, <UserProgramCode>.
.enum KernelSegments
    KERNEL = 1     ;; <KernelCode>.
    SCREENOP = 2   ;; <ScreenOpsCode>.
    FILEOPS = 3    ;; <FileOpsCode>.
    DEBUGGER = 4   ;; The debugger, which isn't in the GROMs.
    COMMANDI = 5   ;; <CommandIoCode>.
    REALOPS = 6    ;; <RealOpsCode>.
    PRINTERR = 7   ;; <PrintErrorsCode>.
    INITIALI = 8   ;; <InitializationCode>.
    GETCMD = 9     ;; <GetCommandCode>.
    USERPROG = 10  ;; <UserProgramCode>.
    STRINGOP = 11  ;; <StringOpsCode>.
    HEAPOPS = 12   ;; <HeapOpsCode>.
    PASCALIO = 13  ;; <PascalIoCode>.
    EXTRAIO = 14   ;; <ExtraIoCode>.
    EXTRAHEA = 15  ;; <ExtraHeapCode>.
    CONCURRE = 16  ;; <ConcurrencyCode>.
    NEXT_UNIT = 17 ;; The next unit, whose initialization a unit calls in the middle of its own.
.endenum

;; The segment numbers in <FileOpsCode>.
.enum FileOpsSegments
    KERNEL = 1    ;; <KernelCode>.
    FILEOPS = 2   ;; <FileOpsCode>.
    OSUTIL = 3    ;; <OsUtilitiesCode>.
    SCREENOP = 4  ;; <ScreenOpsCode>.
    EXTRAIO = 5   ;; <ExtraIoCode>.
    PASCALIO = 6  ;; <PascalIoCode>.
    STRINGOP = 7  ;; <StringOpsCode>.
    HEAPOPS = 8   ;; <HeapOpsCode>.
    EXTRAHEA = 9  ;; <ExtraHeapCode>.
.endenum

;; The segment numbers in <PascalIoCode>.
.enum PascalIoSegments
    KERNEL = 1    ;; <KernelCode>.
    PASCALIO = 2  ;; <PascalIoCode>.
    FILEOPS = 3   ;; <FileOpsCode>.
    SOFTOPS = 4   ;; <SoftOpsCode>.
    SCREENOP = 5  ;; <ScreenOpsCode>.
    OSUTIL = 6    ;; <OsUtilitiesCode>.
    EXTRAIO = 7   ;; <ExtraIoCode>.
    SMALLCOM = 8  ;; <SmallCommandCode>.
    COMMANDI = 9  ;; <CommandIoCode>.
.endenum

;; The segment numbers in <ExtraIoCode>.
.enum ExtraIoSegments
    KERNEL = 1    ;; <KernelCode>.
    EXTRAIO = 2   ;; <ExtraIoCode>.
    SOFTOPS = 3   ;; <SoftOpsCode>.
    PASCALIO = 4  ;; <PascalIoCode>.
.endenum

;; The segment numbers in <SoftOpsCode>.
.enum SoftOpsSegments
    KERNEL = 1    ;; <KernelCode>.
    SOFTOPS = 2   ;; <SoftOpsCode>.
    SCREENOP = 3  ;; <ScreenOpsCode>.
    EXTRAIO = 4   ;; <ExtraIoCode>.
    PASCALIO = 5  ;; <PascalIoCode>.
.endenum

;; The segment numbers in <HeapOpsCode>.
.enum HeapOpsSegments
    KERNEL = 1    ;; <KernelCode>.
    HEAPOPS = 2   ;; <HeapOpsCode>.
    EXTRAHEA = 3  ;; <ExtraHeapCode>.
    PERMHEAP = 4  ;; <PermHeapCode>.
.endenum

;; The segment numbers in <ExtraHeapCode>.
.enum ExtraHeapSegments
    KERNEL = 1    ;; <KernelCode>.
    EXTRAHEA = 2  ;; <ExtraHeapCode>.
    HEAPOPS = 3   ;; <HeapOpsCode>.
.endenum

;; The segment numbers in <PermHeapCode>.
.enum PermHeapSegments
    KERNEL = 1    ;; <KernelCode>.
    PERMHEAP = 2  ;; <PermHeapCode>.
    HEAPOPS = 3   ;; <HeapOpsCode>.
    EXTRAHEA = 4  ;; <ExtraHeapCode>.
.endenum

;; The segment numbers in <ScreenOpsCode>, <ScreenStartCode>.
.enum ScreenOpsSegments
    KERNEL = 1    ;; <KernelCode>.
    SCREENOP = 2  ;; <ScreenOpsCode>.
    SEGSCINI = 3  ;; <ScreenStartCode>.
    STRINGOP = 4  ;; <StringOpsCode>.
    EXTRAIO = 5   ;; <ExtraIoCode>.
    PASCALIO = 6  ;; <PascalIoCode>.
    GOTOXY = 7    ;; <GotoXyCode>.
.endenum

;; The segment numbers in <ConcurrencyCode>.
.enum ConcurrencySegments
    KERNEL = 1    ;; <KernelCode>.
    CONCURRE = 2  ;; <ConcurrencyCode>.
    HEAPOPS = 3   ;; <HeapOpsCode>.
    EXTRAHEA = 4  ;; <ExtraHeapCode>.
.endenum

;; The segment numbers in <OsUtilitiesCode>.
.enum OsUtilitiesSegments
    KERNEL = 1    ;; <KernelCode>.
    OSUTIL = 2    ;; <OsUtilitiesCode>.
    SCREENOP = 3  ;; <ScreenOpsCode>.
    EXTRAIO = 4   ;; <ExtraIoCode>.
    PASCALIO = 5  ;; <PascalIoCode>.
.endenum

;; The segment numbers in <StringOpsCode>.
.enum StringOpsSegments
    KERNEL = 1    ;; <KernelCode>.
    STRINGOP = 2  ;; <StringOpsCode>.
.endenum

;; The segment numbers in <GotoXyCode>.
.enum GotoXySegments
    KERNEL = 1  ;; <KernelCode>.
    GOTOXY = 2  ;; <GotoXyCode>.
.endenum

;; The segment numbers in <SmallCommandCode>.
.enum SmallCommandSegments
    KERNEL = 1    ;; <KernelCode>.
    SMALLCOM = 2  ;; <SmallCommandCode>.
    COMMANDI = 3  ;; <CommandIoCode>.
    EXTRAIO = 4   ;; <ExtraIoCode>.
    PASCALIO = 5  ;; <PascalIoCode>.
    PERMHEAP = 6  ;; <PermHeapCode>.
.endenum

;; The segment numbers in <CommandIoCode>.
.enum CommandIoSegments
    KERNEL = 1    ;; <KernelCode>.
    COMMANDI = 2  ;; <CommandIoCode>.
    PERMHEAP = 3  ;; <PermHeapCode>.
    FILEOPS = 4   ;; <FileOpsCode>.
    EXTRAIO = 5   ;; <ExtraIoCode>.
    PASCALIO = 6  ;; <PascalIoCode>.
    SMALLCOM = 7  ;; <SmallCommandCode>.
    STRINGOP = 8  ;; <StringOpsCode>.
.endenum

;; The segment numbers in <RealOpsCode>.
.enum RealOpsSegments
    KERNEL = 1    ;; <KernelCode>.
    REALOPS = 2   ;; <RealOpsCode>.
    EXTRAIO = 3   ;; <ExtraIoCode>.
    PASCALIO = 4  ;; <PascalIoCode>.
    SCREENOP = 5  ;; <ScreenOpsCode>.
.endenum

;; The segment numbers in <LongOpsCode>.
.enum LongOpsSegments
    KERNEL = 1     ;; <KernelCode>.
    LONGOPS = 2    ;; <LongOpsCode>.
    EXTRAIO = 3    ;; <ExtraIoCode>.
    PASCALIO = 4   ;; <PascalIoCode>.
    OSUTIL = 5     ;; <OsUtilitiesCode>.
    NEXT_UNIT = 6  ;; The next unit, whose initialization a unit calls in the middle of its own.
.endenum

;; What <LongOpsCode::DECOPS> does [PSYSIA83]. The operands are on the stack, and the result replaces them.
.enum LongOperation
    ADJUST = 0              ;; Gives a long integer a number of words, and takes its length away.
    ADD = 2                 ;; Adds two.
    SUBTRACT = 4            ;; Subtracts the upper one from the lower one.
    NEGATE = 6              ;; Changes the sign.
    MULTIPLY = 8            ;; Multiplies two.
    DIVIDE = 10             ;; Divides the lower one by the upper one.
    TO_STRING = 12          ;; Makes a string.
    FROM_LOWER_INTEGER = 14 ;; Makes a long integer of the integer under one.
    COMPARE = 16            ;; Compares two: a <LongComparison> is above them.
    FROM_INTEGER = 18       ;; Makes a long integer of an integer.
    TO_INTEGER = 20         ;; Makes an integer.
.endenum

;; What <LongOperation::COMPARE> asks: how the lower one is to the upper one.
.enum LongComparison
    LESS = 8         ;; Less.
    LESS_OR_EQUAL    ;; Less or equal.
    GREATER_OR_EQUAL ;; Greater or equal.
    GREATER          ;; Greater.
    NOT_EQUAL        ;; Not equal.
    EQUAL            ;; Equal.
.endenum

;; The words of a product and a quotient in <LongOpsCode>.
RESULT_WORDS = 15

;; The words up to which a sum's carry may go in a multiplication.
PRODUCT_WORDS = 10

;; The digits that a long integer's text may have.
DIGITS = 52

;; A word's bits.
WORD_BITS = 16

;; The carry in the TMS 9900's status register.
STATUS_CARRY = $1000

;; What the machine code uses of the interpreter, whose source is Ti99PcodeInterpreter.asm.
.scope Interpreter

;; Where the address of the routine for an execution error is, whose number follows the call.
ExecutionErrorEntry = $401A

.endscope
