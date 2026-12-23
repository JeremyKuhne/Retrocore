; retrocore: style=strict
;; The portable macros' routines on the TI-99/4A: the video chip's screen and the console's keyboard scan
;;
;; `rc/tms9900.inc` includes it inside <Rc> on a TI-99/4A target with the 32K memory expansion: the console's own RAM,
;; 256 bytes, has no room for them. The console's ROM gives a program no text screen to write on, so the first routine
;; that runs sets one up: 32 columns by 24 rows, black on cyan as TI BASIC's is, with the console's own characters,
;; whose lowercase letters are small capitals, copied from GROM. A program with a screen of its own does not use them.
;;
;; A key comes from <KeyboardScan>, as TI BASIC reads one: both cases, and ALPHA LOCK. A line is edited with the keys TI
;; BASIC names: FCTN-S, the left arrow, rubs out, FCTN-3 (ERASE) the whole line, and FCTN-4 (CLEAR) ends it empty. The
;; screen scrolls when the cursor passes its last row.
;;
;; Interrupts are off while a routine runs, as an interrupt's routine would move the video chip's address. A routine
;; also moves the address a program set for the video chip or the GROMs.

.if RC_RAM_KB < 32
.error "The SDK's portable macros on the TI-99/4A need its memoryExpansion option."
.endif

;; Where the video chip's RAM holds the names, a character code for each place on the screen, a row after another.
NAMES = $0000

;; Where it holds the sprites' attributes. The first is <NO_SPRITES>.
SPRITES = $0300

;; Where it holds the colors, a byte for each eight character codes: the characters' in the high half and the paper's
;; in the low.
COLORS = $0380

;; Where it holds the patterns, eight bytes for each character code.
PATTERNS = $0800

;; Added to an address in the video chip's RAM to write there, rather than read.
WRITE = $4000

;; Set for a value for one of the video chip's registers, whose number is the high byte's low bits.
REGISTER = $8000

;; The value of the video chip's register 1: 16K of RAM, the screen on, no interrupt, 8 by 8 sprites.
SCREEN_ON = $C0

;; A sprite's vertical position that ends the list of sprites.
NO_SPRITES = $D0

;; Black characters, 1, on cyan paper, 7, as TI BASIC's are.
BLACK_ON_CYAN = $17

;; Where the console's first GROM has the address, which differs in the 99/4QI's, of its characters, from the space to
;; `~`: seven bytes each, the rows under a blank one.
CONSOLE_CHARACTERS = $004E

;; The rows of each character at the address <CONSOLE_CHARACTERS> holds.
CHARACTER_ROWS = 7

;; The bytes of the screen's names.
SCREEN_SIZE = SCREEN_COLUMNS * SCREEN_ROWS

;; The code of the cursor's character, a block.
CURSOR = $1E

;; The rows of the cursor's character.
CURSOR_PATTERN = $7C

;; The keyboard unit that has <KeyboardScan> read the keyboard as TI BASIC does. The scan then makes it 0, which goes on
;; reading it so.
BASIC_KEYBOARD = 5

;; Where the console starts its subroutine stack, for <GplStackPointer>.
STACK_START = $7E

;; The word <KeyboardScan> pushes on the console's stack from <STACK_START>.
StackWord = Scratchpad + STACK_START + 2

;; FCTN-S, the left arrow, which rubs out the last character.
RUB_OUT = $08

;; FCTN-3, ERASE, which rubs out the whole line.
RUB_OUT_LINE = $07

;; FCTN-4, CLEAR, which ends the line empty.
CLEAR_KEY = $02

.section DATA
.align 2

;; 0 until a routine has set the screen up. It is a word, so that what a program puts after it starts at one.
IsOpen:
    .dbyt 0

.section BSS
.align 2

;; The routines' workspace.
Workspace:
    .res 32

;; What <GplWorkspace> held, while the keyboard scan uses it: a program may use it as its own.
SavedWorkspace:
    .res 32

;; What <StackWord> held.
SavedStackWord:
    .res 2

;; The cursor's place on the screen, from 0 at the top left.
Cursor:
    .res 2

;; A row of the screen, on its way up.
Row:
    .res SCREEN_COLUMNS

.section RODATA
.align 2

;; <WriteCharacter>'s workspace and address, for `BLWP`.
PutChar:
    .dbyt Workspace, WriteCharacter

;; <ReadKey>'s workspace and address, for `BLWP`.
GetKey:
    .dbyt Workspace, ReadKey

;; <ReadLine>'s workspace and address, for `BLWP`.
GetLine:
    .dbyt Workspace, ReadLine

;; <ClearScreen>'s workspace and address, for `BLWP`.
Clear:
    .dbyt Workspace, ClearScreen

; The video chip's registers, each its number and its value.
Registers:
    .dbyt REGISTER + $0000 ; Characters, not the bitmap.
    .dbyt REGISTER + $0100 + SCREEN_ON
    .dbyt REGISTER + $0200 + NAMES / $400
    .dbyt REGISTER + $0300 + COLORS / $40
    .dbyt REGISTER + $0400 + PATTERNS / $800
    .dbyt REGISTER + $0500 + SPRITES / $80
    .dbyt REGISTER + $0600 ; The sprites' patterns, which none use.
    .dbyt REGISTER + $0700 + BLACK_ON_CYAN ; The border, in the paper's color.
RegistersEnd:

.section CODE
.align 2

;; Writes the character in the program's R0 at the cursor, for `rc_putchar`.
.proc WriteCharacter
    limi 0
    bl   @Open
    movb *R13, R0
    bl   @Show
    rtwp
.endproc

;; Waits for a key and gives its character in the program's R0, for `rc_getkey`.
.proc ReadKey
    limi 0
    bl   @Open
    bl   @WaitForKey
    movb R0, *R13
    rtwp
.endproc

;; Reads a line the user edits on the screen into the program's buffer, then ends it with its 0 and starts a new
;; line, for `rc_getline`, whose buffer's address and room follow the call.
.proc ReadLine
    limi 0
    mov  *R14+, R6
    mov  *R14+, R7
    clr  R8
    bl   @Open

    ; R6 is the buffer, R7 the characters it has room for and R8 those it holds.
    NextKey:
    li   R0, CURSOR * $100
    bl   @ShowAtCursor
    bl   @WaitForKey
    mov  R0, R9
    li   R0, ' ' * $100
    bl   @ShowAtCursor
    mov  R9, R0
    srl  R9, 8
    ci   R9, RC_NEWLINE
    jeq  Ended
    ci   R9, CLEAR_KEY
    jeq  Broken
    ci   R9, RUB_OUT
    jeq  RubOut
    ci   R9, RUB_OUT_LINE
    jeq  RubOutLine
    ci   R9, ' '
    jl   NextKey
    ci   R9, '~'
    jh   NextKey
    c    R8, R7
    jhe  NextKey
    mov  R6, R1
    a    R8, R1
    movb R0, *R1
    inc  R8
    bl   @Show
    jmp  NextKey

    ; The left arrow takes back the last character, if there is one.
    RubOut:
    mov  R8, R8
    jeq  NextKey
    dec  R8
    bl   @Back
    jmp  NextKey

    ; ERASE takes back every character.
    RubOutLine:
    mov  R8, R8
    jeq  NextKey
    dec  R8
    bl   @Back
    jmp  RubOutLine

    ; CLEAR leaves an empty line.
    Broken:
    clr  R8

    Ended:
    a    R8, R6
    clr  R0
    movb R0, *R6
    bl   @NewLine
    mov  R8, *R13
    rtwp
.endproc

;; Clears the screen and puts the cursor at its top left, for `rc_cls`.
.proc ClearScreen
    limi 0
    bl   @Open
    bl   @Blank
    rtwp
.endproc

;; Stays, as a bare program has no system to go back to. It never comes back to the program.
.proc Exit
    jmp  Exit
.endproc

; Sets the screen up, the first time a routine runs. It uses R1 to R5, R10 and R12.
.proc Open
    mov  @IsOpen, R1
    jeq  First
    b    *R11

    First:
    mov  R11, R12
    li   R1, Registers
    NextRegister:
    mov  *R1+, R3
    bl   @SetVideoAddress
    ci   R1, RegistersEnd
    jne  NextRegister

    li   R3, SPRITES + WRITE
    li   R4, NO_SPRITES * $100
    li   R5, 1
    bl   @Fill
    li   R3, COLORS + WRITE
    li   R4, BLACK_ON_CYAN * $100
    li   R5, 32
    bl   @Fill
    li   R3, PATTERNS + CURSOR * 8 + WRITE
    li   R4, CURSOR_PATTERN * $100
    li   R5, 8
    bl   @Fill

    ; The console's characters, each a blank row and its seven.
    li   R3, CONSOLE_CHARACTERS
    movb R3, @GromWriteAddress
    swpb R3
    movb R3, @GromWriteAddress
    movb @GromReadData, R3
    swpb R3
    movb @GromReadData, R3
    swpb R3
    movb R3, @GromWriteAddress
    swpb R3
    movb R3, @GromWriteAddress
    li   R3, PATTERNS + ' ' * 8 + WRITE
    bl   @SetVideoAddress
    li   R4, '~' - ' ' + 1
    clr  R2
    NextCharacter:
    movb R2, @VdpWriteData
    li   R5, CHARACTER_ROWS
    NextRow:
    movb @GromReadData, @VdpWriteData
    dec  R5
    jne  NextRow
    dec  R4
    jne  NextCharacter

    bl   @Blank
    seto @IsOpen
    b    *R12
.endproc

; Fills the screen with spaces and puts the cursor at its top left. It uses R1, R3 to R5
; and R10.
.proc Blank
    mov  R11, R10
    li   R3, NAMES + WRITE
    li   R4, ' ' * $100
    li   R5, SCREEN_SIZE
    bl   @Fill
    clr  @Cursor
    b    *R10
.endproc

; Writes the character in R0's high byte at the cursor, which moves on; <RC_NEWLINE> ends the line, and no other control
; character, nor one past `~`, shows. It keeps R0 and R6 to R9.
.proc Show
    mov  R11, R10
    movb R0, R1
    srl  R1, 8
    ci   R1, RC_NEWLINE
    jeq  NewLine::Started
    ci   R1, ' '
    jl   Shown
    ci   R1, '~'
    jh   Shown
    bl   @ShowAtCursor
    inc  @Cursor
    b    @ScrollIfPast

    Shown:
    b    *R10
.endproc

; Moves the cursor to the start of the next line. It keeps R6 to R9.
.proc NewLine
    mov  R11, R10
    Started:
    mov  @Cursor, R1
    ai   R1, SCREEN_COLUMNS
    andi R1, $FFFF - (SCREEN_COLUMNS - 1)
    mov  R1, @Cursor
    b    @ScrollIfPast
.endproc

; Scrolls the screen up a row when the cursor is past its last, and returns through R10. It keeps R0 and R6 to R9.
.proc ScrollIfPast
    mov  @Cursor, R1
    ci   R1, SCREEN_SIZE
    jhe  Scroll
    b    *R10

    Scroll:
    ai   R1, -SCREEN_COLUMNS
    mov  R1, @Cursor
    li   R2, NAMES + SCREEN_COLUMNS

    ; Each row from the second goes to the one above it.
    NextRow:
    mov  R2, R3
    bl   @SetVideoAddress
    li   R4, Row
    li   R5, SCREEN_COLUMNS
    NextRead:
    movb @VdpReadData, *R4+
    dec  R5
    jne  NextRead
    mov  R2, R3
    ai   R3, WRITE - SCREEN_COLUMNS
    bl   @SetVideoAddress
    li   R4, Row
    li   R5, SCREEN_COLUMNS
    NextWrite:
    movb *R4+, @VdpWriteData
    dec  R5
    jne  NextWrite
    ai   R2, SCREEN_COLUMNS
    ci   R2, NAMES + SCREEN_SIZE
    jne  NextRow

    li   R3, NAMES + SCREEN_SIZE - SCREEN_COLUMNS + WRITE
    li   R4, ' ' * $100
    li   R5, SCREEN_COLUMNS
    bl   @Fill
    b    *R10
.endproc

; Moves the cursor back over a character, which it clears, unless the character has scrolled off the screen. It uses
; R0, R3, R5 and R10.
.proc Back
    mov  R11, R10
    mov  @Cursor, R3
    jeq  AtTop
    dec  @Cursor

    AtTop:
    li   R0, ' ' * $100
    bl   @ShowAtCursor
    b    *R10
.endproc

; Puts the character in R0's high byte at the cursor, which stays. It uses R3 and R5.
.proc ShowAtCursor
    mov  R11, R5
    mov  @Cursor, R3
    ai   R3, NAMES + WRITE
    bl   @SetVideoAddress
    movb R0, @VdpWriteData
    b    *R5
.endproc

; Writes the byte in R4's high half R5 times, from the address in R3, which is left as it was. It uses R1.
.proc Fill
    mov  R11, R1
    bl   @SetVideoAddress
    NextByte:
    movb R4, @VdpWriteData
    dec  R5
    jne  NextByte
    b    *R1
.endproc

; Gives the video chip the word in R3, its low byte first: an address, with <WRITE> to write there, or a register's
; number and its value, with <REGISTER>.
.proc SetVideoAddress
    swpb R3
    movb R3, @VdpWriteAddress
    swpb R3
    movb R3, @VdpWriteAddress
    b    *R11
.endproc

; Waits for a new key and gives its character in R0's high byte. It uses R1 to R3.
.proc WaitForKey
    li   R1, GplWorkspace
    li   R2, SavedWorkspace
    li   R3, 16
    NextSaved:
    mov  *R1+, *R2+
    dec  R3
    jne  NextSaved
    mov  @StackWord, @SavedStackWord
    li   R1, STACK_START * $100
    movb R1, @GplStackPointer
    li   R1, SCREEN_ON * $100
    movb R1, @VdpRegister1Copy

    Waiting:
    li   R1, BASIC_KEYBOARD * $100
    movb R1, @KeyboardUnit
    lwpi GplWorkspace
    li   R13, GromReadData
    li   R15, VdpWriteAddress
    bl   @KeyboardScan
    lwpi Workspace
    movb @GplStatus, R1
    andi R1, NEW_KEY * $100
    jeq  Waiting

    ; FCTN and CTRL give codes past ASCII with some keys.
    clr  R0
    movb @KeyCode, R0
    jlt  Waiting

    li   R1, SavedWorkspace
    li   R2, GplWorkspace
    li   R3, 16
    NextRestored:
    mov  *R1+, *R2+
    dec  R3
    jne  NextRestored
    mov  @SavedStackWord, @StackWord
    b    *R11
.endproc
