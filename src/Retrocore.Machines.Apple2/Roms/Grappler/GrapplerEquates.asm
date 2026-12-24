; retrocore: style=strict
;; The Grappler+'s ports, variables and the codes it sends
;;
;; The variables are screen holes, where the Grappler+'s guide (GRAPUG), appendix C, puts them: the eight bytes at
;; the end of each 128 bytes of text page one that the screen does not show. Each slot has one byte in each group. The
;; firmware reaches slot n's as the group's address less $C0, indexed by X = $Cn.

; What MonitorEntries.asm does not have.

;; An access here takes the shared space $C800-$CFFF from every card.
ExpansionRomOff = $CFFF

;; The 80-column firmware's output entry, in the slot 3 page.
Columns80Out = $C307

;; Where the 80-column firmware keeps the cursor's column.
Columns80Cursor = $057B

;; What the 80-column firmware last left in <CursorColumn>: a program that moves the cursor changes only that one.
Columns80LastCursor = $047B

;; The 6502's stack page: the byte an RTS or a JSR left just below the stack pointer is at `StackPage,x` after a TSX.
StackPage = $0100

;; Which IIe it is, in the Monitor.
SecondModelId = $FBC0

;; <SecondModelId> in an original IIe, whose other character set has capitals in inverse where later ones have pictures.
SECOND_MODEL_ORIGINAL = $EA

;; <ModelId> in an enhanced or original IIe, a IIc and a IIgs, which have the soft switches from $C000 to $C01F.
MODEL_IIE = $06

;; The opcode of RTS.
OPCODE_RTS = $60

; The card's ports, indexed by Y = $n0. Any of them reads the status.

;; Write: a character to the printer.
PrinterData = $C080

;; Read: the printer's lines, STATUS_*, and in bits 6-4 the switches that choose its type, PRINTER_*.
PrinterStatus = $C080

;; Write: anything, to select the ROM's bank 2.
SelectBank2 = $C081

;; Status bits 3-0: busy, out of paper, selected, and the last character acknowledged.
STATUS_LINES = $0F

;; <STATUS_LINES> when the printer can take a character: selected and acknowledged.
STATUS_READY = $03

;; Status bits 6-4: the type of printer, times 16.
STATUS_PRINTER = $70

; The types of printer, as the switches give them.

;; Epson, and printers with its commands.
PRINTER_EPSON = 0

;; NEC 8023, C.Itoh 8510 and ProWriter.
PRINTER_CITOH = 1

;; Star Micronics.
PRINTER_STAR = 2

;; Anadex.
PRINTER_ANADEX = 3

;; Okidata with its `Step II` graphics.
PRINTER_OKIDATA = 4

;; Apple Dot Matrix Printer.
PRINTER_APPLE = 5

;; Okidata 84 without `Step II` graphics.
PRINTER_OKIDATA_84 = 6

;; None: a letter quality printer. The firmware passes everything on.
PRINTER_NONE = 7

;; Where <BackToBank1> is in the card's page, for bank 2, which is assembled by itself.
BANK_1_RETURN = $8D

; The variables, indexed by X = $Cn.

;; The columns left blank at the start of each line.
LeftMargin = $0478 - $C0

;; The column the printer is at, from the paper's left edge, or 255 from there on.
PrintColumn = $04F8 - $C0

;; The column where a line ends, or 0 for no end.
LineLength = $0578 - $C0

;; The lines printed on a page before six blank ones, or 0 for no pages.
PageLength = $05F8 - $C0

;; The column from which a space ends the line, or 0 for none.
RightMargin = $0678 - $C0

;; Where Pascal 1.0 and CP/M pass a character, which is why they have no <RightMargin>.
OldCharacter = RightMargin

;; The lines printed on this page.
PrintedLines = $06F8 - $C0

;; The character that starts a command, with bit 7 set.
CommandStart = $0778 - $C0

;; The text flags, FLAG_*, and in bits 3-0 what the next character is, NEXT_*.
TextFlags = $07F8 - $C0

;; Text flag: pass a character's bit 7 on.
FLAG_HIGH_BIT = $80

;; Text flag: show the output on the screen.
FLAG_SCREEN = $40

;; Text flag: add a line feed to each carriage return.
FLAG_ADD_FEED = $20

;; Text flag: pass the bell on.
FLAG_BELL = $10

;; Text flags bits 3-0: what the next character is.
NEXT_MASK = $0F

;; Text to print.
NEXT_TEXT = 0

;; Part of a command: a digit of its number, or its letter.
NEXT_COMMAND = 1

;; One of the options of a hi-res picture.
NEXT_OPTION = 2

;; The digit after a picture's `*`.
NEXT_DENSITY = 3

;; A character for the user's routine at $0300.
NEXT_USER = 4

;; A character for the user's routine in the language card.
NEXT_USER_CARD = 5

;; Anything, passed on as it is.
NEXT_TRANSPARENT = $0F

; Slot 0's screen holes, which any card may use during a call. A command's number and a picture's options stay in them
; from one character to the next.

;; Scratch: the column to space to.
WantedColumn = $0478

;; Who called, CALLER_*.
Caller = $04F8

;; A picture's other options, MORE_*.
MoreOptions = $0578

;; Scratch: the column the text is at, from the left margin.
TextColumn = $05F8

;; The character given, with its bit 7.
GivenCharacter = $0678

;; The number before a command's letter, and then a picture's options, OPTION_*.
CommandNumber = $0778

;; A picture's options, once its command's letter has come.
PictureOptions = CommandNumber

;; <Caller>: BASIC, which has the screen and its cursor.
CALLER_BASIC = $80

;; <Caller>: Pascal 1.0 or CP/M.
CALLER_OLD = $40

;; <Caller>: Pascal 1.1.
CALLER_PASCAL = 0

; <PictureOptions>.

;; `2`: page 2.
OPTION_PAGE_2 = $01

;; `S`: pages 1 and 2 side by side.
OPTION_BOTH = $02

;; `D`: double size.
OPTION_DOUBLE = $04

;; `E`: emphasized.
OPTION_EMPHASIZED = $08

;; `I`: inverse.
OPTION_INVERSE = $10

;; `R`: turned a quarter turn clockwise.
OPTION_ROTATED = $20

;; `M`: with the four lines of text below it.
OPTION_MIXED = $40

;; `L`: at the left margin.
OPTION_LEFT = $80

; <MoreOptions>. Bits 2-0 are the digit after `*`, 0 to 7, an Epson's density.

;; The text screen instead of the hi-res one.
MORE_TEXT = $40

;; `e`, and the 80-column screen: every other byte is from the auxiliary memory.
MORE_AUXILIARY = $80

;; An Epson's density, or 0 for the usual one.
MORE_DENSITY = $07

; Characters.

;; Control-I, with bit 7: what starts a command for BASIC.
BASIC_COMMAND = Ascii::HT | $80

;; Control-Y, with bit 7: what starts a command for Pascal and CP/M, where Control-I is a tab.
PASCAL_COMMAND = Ascii::EM | $80

;; The line feeds after a page's last line.
PAGE_GAP = 6
