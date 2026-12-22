; retrocore: style=strict
; Values several files share, among them the console's codes and the memory segments' constants.
;
; Apple's file INITIAL also holds what CharacterReader.asm, ColdStart.asm, ConsoleStart.asm, ResetState.asm,
; StackAndMoves.asm, MemoryGaps.asm and StackRoom.asm have here, in that order: the versions before 1.23 have them in
; another. The cold start runs once: Apple's comments allowed everything from CharacterReaderTemplate to the end of
; ColdStart, in that order, to be reused as buffer space later; the rest must stay.

; ---------------------------------------------------------------------------------------------------------------------
; Values several files share
; ---------------------------------------------------------------------------------------------------------------------

;; The high byte of <CurrentLine> while a direct line runs: line numbers stop at 63999, so no program line has it.
DIRECT_LINE = $FF

;; The file number in <OutputFileNumber> that means the console.
CONSOLE_FILE = $FF

;; The X-byte of a pointer through bank pair 0; bank pair n's is this plus n, and an X-byte below it is not a
;; bank-pair pointer.
XBYTE_BANK_PAIR_0 = $80

;; The stack's page.
Stack = $0100

; ---------------------------------------------------------------------------------------------------------------------
; The console's codes
; ---------------------------------------------------------------------------------------------------------------------

;; The console: its parameter lists for SOS, its setup and sign-on, its codes, reading a key, and the events of
;; the any-key and `CONTROL-C` (attention) keys.
.scope Console

; The console's control codes, which BASIC writes to it as characters.

;; Sets the text mode to the byte after it.
SET_TEXT_MODE = $10

;; The text mode BASIC uses: 80 columns, black and white.
TEXT_MODE_80_COLUMNS = 2

;; Sets the console's text options to the byte after it.
SET_TEXT_OPTIONS = $15

;; The text options BASIC sets.
TEXT_OPTIONS = $0D

;; Resets the viewport to the whole screen.
RESET_VIEWPORT = 1

;; Clears the viewport and puts the cursor at its top left.
CLEAR_VIEWPORT = $1C

;; Turns the cursor off.
CURSOR_OFF = 6

;; Normal video.
NORMAL_VIDEO = $11

;; Inverse video.
INVERSE_VIDEO = $12

;; Moves the cursor to the column in the byte after it, counting from 0.
SET_COLUMN = $18

;; Moves the cursor to the line in the byte after it, counting from 0.
SET_LINE = $19

.endscope

; ---------------------------------------------------------------------------------------------------------------------
; Segments of memory
; ---------------------------------------------------------------------------------------------------------------------

;; The memory segments BASIC asks SOS for: its own, for the program and its data, which <Segments::Shrink> and
;; <Segments::Grow> change in size, and the invoked modules', and the parameter lists of those calls.
.scope Segments

;; The first page of the bank-switched window, $2000-$9FFF, through which SOS gives a segment's pages; BASIC's own
;; page numbers count from it.
WINDOW_PAGE = $20

;; The pages in a bank.
PAGES_PER_BANK = $80

;; The bit of an X-byte that turns extended addressing on, set over the bank's number.
X_BYTE_ON = $80

.endscope
