; retrocore: style=strict

;; The variables and buffers of 128 BASIC's editor, in page 7, which is at $C000 while the editor is at work.
;;
;; The page also has the second screen, and the end of the RAM disk's directory's page is unlike it in page 4.

; The place in the text.

;; Where <ReadLineCharacter> is in the line: in its low four bits the rows that it reads, one of the `FROM_` numbers, and in
;; <BEFORE_CURSOR> whether the cursor is still to come.
ReadingFrom = $EC00
;; The column that it reads.
ReadingColumn = $EC01
;; The row that it reads.
ReadingRow = $EC02
;; A copy of the three, from the start of the line.
ReadingStart = $EC03

;; The characters of the line before the cursor.
CharactersToCursor = $EC06

;; The line that was entered last, or 0.
LastEnteredLine = $EC08

;; The menu's item that is marked, from 0.
MenuItem = $EC0C

;; The editor's flags, from <LINE_FULL> to <ROWS_FIXED>.
EditorFlags = $EC0D
;; Bit 0 of <EditorFlags>. The line has no room for another character.
LINE_FULL = 0
;; Bit 1 of <EditorFlags>. A menu is on the screen.
MENU_SHOWN = 1
;; Bit 3 of <EditorFlags>. The line has been changed since it was entered.
LINE_CHANGED = 3
;; Bit 4 of <EditorFlags>. The keypad gives digits, as in the calculator.
DIGITS_WANTED = 4
;; Bit 5 of <EditorFlags>. The calculator is at work: a program isn't listed after a line.
CALCULATING = 5
;; Bit 6 of <EditorFlags>. The lower screen is edited.
EDIT_LOWER = 6
;; Bit 7 of <EditorFlags>. The cursor doesn't make new rows as it moves.
ROWS_FIXED = 7

;; What is at work, one of the `_MODE` numbers.
EditorMode = $EC0E

;; The colors that BASIC has while the editor prints, and the editor has while BASIC does: <PermanentColors> and
;; <PermanentMask>.
OtherPermanentColors = $EC0F
;; The same for <TemporaryColors> and <TemporaryMask>.
OtherTemporaryColors = $EC11
;; The same for <PrintFlags>.
OtherPrintFlags = $EC13

;; The number of the screen's last row: 20, or 1 for the lower screen.
LastRow = $EC15
;; The rows on the screen, each a <TextRow>.
ScreenRows = $EC16

;; Flags for listing, from <LINE_REACHED> to <NOTHING_SHOWN>.
ListingFlags = $EEF5
;; Bit 0 of <ListingFlags>. The line to list is on the screen.
LINE_REACHED = 0
;; Bit 1 of <ListingFlags>. The listing looks for a line.
LOOKING_FOR_LINE = 1
;; Bit 2 of <ListingFlags>. The rows change, but the screen isn't printed.
NOTHING_SHOWN = 2

;; What was under the menu, as <ExchangeMenuArea> saves it: <ScreenFlags>, 20 bytes from <PlotPosition> on, and the
;; screen's dots and colors.
UnderMenu = $EEF6

;; The menu's routines: a table for <FindKeyRoutine>.
MenuRoutines = $F6EA
;; The menu's text, after its count of lines.
MenuText = $F6EC

;; The cursor's row, and the numbers after it.
CursorRow = $F6EE
;; Its column.
CursorColumn = $F6EF
;; The column that the cursor keeps to as it goes up and down.
PreferredColumn = $F6F0
;; The row at which the screen scrolls down, as the cursor goes up.
ScrollDownRow = $F6F1
;; The row at which the screen scrolls up, as the cursor goes down.
ScrollUpRow = $F6F2
;; The last row that a line is read from.
LastReadRow = $F6F3

;; Whether <DeleteCharacter> is at the row that the cursor is in, in bit 0.
DeletingFlags = $F6F4
;; Bit 0 of <DeletingFlags>.
AT_CURSOR = 0

; The rows below the screen.

;; How many rows there are in <RowsBelow>.
RowsBelowCount = $F6F5
;; The rows below the screen, for the rest of a line that is longer than what fits. Each is a <TextRow>.
RowsBelow = $F6F8
;; The number of the line that ends above the bottom of <RowsBelow>.
LineBelow = $F9D7

; The rows above the screen.

;; How many rows there are in <RowsAbove>.
RowsAboveCount = $F9DB
;; Where the next row goes in it.
RowsAboveNext = $F9DC
;; The rows above the screen, of the line that the screen starts in. Each is a <TextRow>.
RowsAbove = $F9DE
;; The number of the line at the top of the screen.
LineAbove = $FC9A

; A line on its way from the program to the rows.

;; Whether a space goes before the next word.
SpaceBeforeWord = $FC9E
;; Where <GetListedCharacter> is in the program's line, or 0 for its end.
ListedPlace = $FC9F
;; Where it is in <WordBuffer>, or 0 for not in it.
WordPlace = $FCA1
;; A number or a word that is being listed.
WordBuffer = $FCA3
;; The copy of <CopyWord> and what is after it. They read the words of the other ROM.
CopyWordInRam = $FCAE
;; <CopyWord::HaveWord> in the copy.
CopyTextInRam = $FCFD
;; <FindWord> in the copy.
FindWordInRam = $FD2E
;; <FindWord::NextWord> in the copy.
FindOtherWordInRam = $FD3B
;; What <MakeRows> starts with: whether the row is the line's first, in <ROW_IN_LINE>, and how far the others go in.
RowFlags = $FD6A
;; Bit 0 of <RowFlags>. The row isn't the first of its line.
ROW_IN_LINE = 0
;; The columns that the rows of a line go in by, but the first.
RowIndent = $FD6B

;; The part of the screen that is edited, an <EditWindow>.
EditorWindow = $FD6C

; A line on its way from the rows to the program.

;; The letters of what may be a word.
LetterBuffer = $FD74
;; Where the next letter goes. It is also the buffer's end.
LetterNext = $FD7D
;; Where the word starts in the buffer, or 0.
LetterStart = $FD7F
;; Where <EnterRows> is in the line: a `STATE_` number.
EnterState = $FD81
;; Where the next byte goes in <EditLine>.
EnterPlace = $FD82
;; Whether there was a word or a space before, in <AFTER_WORD> and <SPACE_WAITS>.
SpaceFlags = $FD84
;; How many characters have been read.
CharactersRead = $FD85
;; How many bytes have been written.
BytesWritten = $FD87
;; A `<` or a `>` that waits for the character after it, or 0.
WaitingSign = $FD89
;; Whether the bytes only are counted, up to an error.
CountOnly = $FD8A
;; The stack pointer at the start.
EnterStack = $FD8B

; The old editor's.

;; Where the rows of <PrintOldRows> are.
OldRows = $FF24
;; A copy of <SwapForDots>, <CopyDots> and the rest of <PrintOldRows>.
OldDotsInRam = $FF28
