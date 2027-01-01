; rom: $C000-$FFFF sha256=942b8038a8b88f4914bd624ce107835058ddaa7c85ce9d431c667e5813ff4ffb
; data: $C000-$C00B
; data: $C0CF-$C0DE
; data: $C42E-$C470
; data: $C8E4-$C8FB
; data: $CA21-$CA28
; data: $CA57-$CB55
; data: $CB65-$CFFF
; data: $D134-$D28A
; data: $D3A8-$D3AC
; data: $D3FB-$D3FE
; data: $D572-$D583
; data: $D65B-$D68E
; data: $D6BC-$D72F
; data: $D792-$D7FF
; data: $DE4D-$DE94
; data: $DF66-$DFF5
; data: $DFFE-$E40B
; data: $E40F-$E41B
; data: $E41F-$E42B
; data: $E42F-$E43B
; data: $E43F-$E44B
; data: $E44F-$E44F
; data: $E48F-$E49A
; data: $E49E-$E4BF
; data: $E72D-$E738
; data: $E7D4-$E7DD
; data: $E851-$E85C
; data: $E957-$E958
; data: $ECA9-$ECAE
; data: $EDF9-$EEBB
; data: $EF65-$EF6A
; data: $FB04-$FC18
; data: $FCD6-$FCD7
; data: $FE8D-$FE98
; data: $FE9F-$FEA2
; data: $FFD7-$FFFF
; runs: $D000-$D7FF at $5000
; label: $D000 SELF_TEST_MEMORY_ENTRY
; label: $D006 SELF_TEST_BEGIN
; label: $D009 SELF_TEST_MENU
; label: $D040 SELF_TEST_MENU_SETTLE
; label: $D046 SELF_TEST_MENU_TOP
; label: $D056 SELF_TEST_MENU_WAIT
; label: $D072 SELF_TEST_RUN_ALL
; label: $D07A SELF_TEST_RUN_MEMORY
; label: $D07D SELF_TEST_RUN_AUDIO
; label: $D080 SELF_TEST_RUN_KEYBOARD
; label: $D083 SELF_TEST_SET_UP
; label: $D09B SELF_TEST_SHOW_LIST
; label: $D0CD SELF_TEST_MENU_DLI
; label: $D0D0 SELF_TEST_MENU_LINE
; label: $D0E6 SELF_TEST_MENU_COLOUR
; label: $D0F7 SELF_TEST_MENU_FRAME
; label: $D111 SELF_TEST_MENU_RELEASE
; label: $D11C SELF_TEST_MENU_NEXT
; label: $D12A SELF_TEST_MENU_IDLE
; label: $D134 SELF_TEST_MENU_LIST
; label: $D15B SELF_TEST_MENU_TITLE
; label: $D16B SELF_TEST_MENU_CHOICES
; label: $D1AB SELF_TEST_MENU_HELP
; label: $D1CB SELF_TEST_MEMORY_LIST
; label: $D1E7 SELF_TEST_HELP_LIST
; label: $D1EF SELF_TEST_HELP
; label: $D20F SELF_TEST_KEYBOARD_LIST
; label: $D22B SELF_TEST_AUDIO_LIST
; label: $D26B SELF_TEST_AUDIO_TITLE
; label: $D28B SELF_TEST_MEMORY
; label: $D2A3 SELF_TEST_MEMORY_PASS
; label: $D2BC SELF_TEST_MEMORY_ROM_1_BAD
; label: $D2BE SELF_TEST_MEMORY_ROM_1_SHOW
; label: $D2C1 SELF_TEST_MEMORY_ROM_2
; label: $D2DA SELF_TEST_MEMORY_ROM_2_BAD
; label: $D2DC SELF_TEST_MEMORY_ROM_2_SHOW
; label: $D2DF SELF_TEST_MEMORY_RAM
; label: $D2F5 SELF_TEST_MEMORY_BLOCK
; label: $D31B SELF_TEST_MEMORY_GOOD
; label: $D320 SELF_TEST_MEMORY_NEXT
; label: $D32A SELF_TEST_MEMORY_LEFT
; label: $D330 SELF_TEST_MEMORY_ADVANCE
; label: $D35E SELF_TEST_MEMORY_BANK
; label: $D38A SELF_TEST_MEMORY_BANK_GOOD
; label: $D38C SELF_TEST_MEMORY_SHOW_BANK
; label: $D39B SELF_TEST_MEMORY_PASSED
; label: $D3A2 SELF_TEST_MEMORY_DONE
; label: $D3A8 SELF_TEST_BANK_BITS
; label: $D3AC SELF_TEST_OVERFLOW
; label: $D3AD SELF_TEST_TEST_BLOCKS
; label: $D3AF SELF_TEST_TEST_BLOCK
; label: $D3B1 SELF_TEST_TEST_SKIPPED
; label: $D3BF SELF_TEST_TEST_PAGE
; label: $D3C2 SELF_TEST_TEST_PATTERN
; label: $D3C4 SELF_TEST_TEST_WRITE
; label: $D3C9 SELF_TEST_TEST_STORE
; label: $D3D3 SELF_TEST_TEST_READ
; label: $D3D8 SELF_TEST_TEST_COMPARE
; label: $D3E4 SELF_TEST_TEST_SKIP
; label: $D3F0 SELF_TEST_TEST_NEXT_PAGE
; label: $D3F6 SELF_TEST_TEST_NEXT
; label: $D3FA SELF_TEST_TEST_DONE
; label: $D3FB SELF_TEST_SKIPPED_BLOCKS
; label: $D3FF SELF_TEST_FILL_ROM_1
; label: $D40A SELF_TEST_FILL_ROM_2
; label: $D415 SELF_TEST_SET_MARK
; label: $D42C SELF_TEST_WAIT_SECOND
; label: $D430 SELF_TEST_WAIT_LONG
; label: $D432 SELF_TEST_WAIT
; label: $D434 SELF_TEST_WAIT_LINE
; label: $D43E SELF_TEST_DLI
; label: $D45C SELF_TEST_DLI_CONSOLE
; label: $D46B SELF_TEST_DLI_START
; label: $D46D SELF_TEST_DLI_SHOW_START
; label: $D47B SELF_TEST_DLI_SELECT
; label: $D47D SELF_TEST_DLI_SHOW_SELECT
; label: $D48B SELF_TEST_DLI_OPTION
; label: $D48D SELF_TEST_DLI_SHOW_OPTION
; label: $D4A2 SELF_TEST_DLI_QUIET
; label: $D4A4 SELF_TEST_DLI_VOLUME
; label: $D4A7 SELF_TEST_DLI_DONE
; label: $D4A9 SELF_TEST_KEYBOARD
; label: $D4BB SELF_TEST_KEYBOARD_REDRAW
; label: $D4DC SELF_TEST_KEYBOARD_WAIT
; label: $D4E7 SELF_TEST_KEYBOARD_SHOW
; label: $D4F6 SELF_TEST_KEYBOARD_SHIFT
; label: $D506 SELF_TEST_KEYBOARD_KEY
; label: $D525 SELF_TEST_KEYBOARD_FIND
; label: $D52E SELF_TEST_KEYBOARD_SOUND
; label: $D545 SELF_TEST_KEYBOARD_HELD
; label: $D548 SELF_TEST_KEYBOARD_RELEASE
; label: $D555 SELF_TEST_KEYBOARD_SPACE
; label: $D55C SELF_TEST_KEYBOARD_TAB
; label: $D566 SELF_TEST_KEYBOARD_RETURN
; label: $D572 SELF_TEST_AUTOMATIC_KEYS
; label: $D584 SELF_TEST_KEY_TONE
; label: $D58F SELF_TEST_SILENCE
; label: $D59E SELF_TEST_AUDIO
; label: $D5A3 SELF_TEST_AUDIO_AGAIN
; label: $D5A7 SELF_TEST_AUDIO_VOICE
; label: $D5C4 SELF_TEST_AUDIO_STAFF
; label: $D5E0 SELF_TEST_AUDIO_CLEF
; label: $D607 SELF_TEST_AUDIO_STEP
; label: $D636 SELF_TEST_AUDIO_NEXT_STEP
; label: $D652 SELF_TEST_AUDIO_NEXT
; label: $D655 SELF_TEST_AUDIO_DONE
; label: $D65B SELF_TEST_STEP_NOTES
; label: $D668 SELF_TEST_STEP_SHAPES
; label: $D675 SELF_TEST_STEP_LOW
; label: $D682 SELF_TEST_STEP_HIGH
; label: $D68F SELF_TEST_DRAW_SHAPE
; label: $D69E SELF_TEST_DRAW_SHAPE_ROW
; label: $D6B0 SELF_TEST_DRAW_SHAPE_REPEAT
; label: $D6BC SELF_TEST_NOTE_LENGTHS
; label: $D6C2 SELF_TEST_NOTE_UP
; label: $D6C2 SELF_TEST_SHAPES
; label: $D6C8 SELF_TEST_TAIL
; label: $D6CE SELF_TEST_CLEF_SHAPES
; label: $D70A SELF_TEST_HEAD
; label: $D710 SELF_TEST_STEM_DOWN
; label: $D716 SELF_TEST_FLAT
; label: $D71C SELF_TEST_CLEF_POSITIONS
; label: $D730 SELF_TEST_FILL
; label: $D747 SELF_TEST_FILL_LOOP
; label: $D750 SELF_TEST_FILL_TEST
; label: $D75F SELF_TEST_DRAW_TEXT
; label: $D76C SELF_TEST_DRAW_TEXT_LOOP
; label: $D779 SELF_TEST_SET_COLOURS
; label: $D792 SELF_TEST_COLOUR_0
; label: $D796 SELF_TEST_COLOUR_1
; label: $D79A SELF_TEST_COLOUR_2
; label: $D79E SELF_TEST_COLOUR_4
; label: $D7A2 SELF_TEST_KEY_NAMES
; label: $D7E2 SELF_TEST_RANGES
; label: $D7E2 SELF_TEST_SCREEN_RANGE
; label: $D7E6 SELF_TEST_ROM_1_RANGE
; label: $D7EA SELF_TEST_ROM_2_RANGE
; label: $D7EE SELF_TEST_RULE_RANGE
; equate: AUDC1
; equate: AUDC2
; equate: AUDC3
; equate: AUDC4
; equate: AUDCTL
; equate: AUDF1
; equate: AUDF2
; equate: AUDF3
; equate: AUDF4
; equate: CHACTL
; equate: CHBASE
; equate: COLPF0
; equate: COLPF1
; equate: COLPF2
; equate: COLPM0
; equate: CONSOL
; equate: DLISTH
; equate: DLISTL
; equate: DMACTL
; equate: HPOSP0
; equate: IRQEN
; equate: IRQST
; equate: KBCODE
; equate: NMIEN
; equate: NMIRES
; equate: NMIST
; equate: PACTL
; equate: PAL
; equate: PARALLEL_DEVICE_INIT
; equate: PARALLEL_ID
; equate: PARALLEL_ID_2
; equate: PARALLEL_INTERRUPT
; equate: PARALLEL_SIO
; equate: PARALLEL_VECTORS
; equate: PBCTL
; equate: PDVREG
; equate: PENH
; equate: PENV
; equate: PORTA
; equate: PORTB
; equate: POT0
; equate: POTGO
; equate: PRIOR
; equate: SERIN
; equate: SEROUT
; equate: SETVBV_REV_A
; equate: SKCTL
; equate: SKREST
; equate: SKSTAT
; equate: TRIG0
; equate: TRIG1
; equate: TRIG3
; equate: VCOUNT
; equate: VSCROL
; equate: WSYNC
; location: ADRESS, APPMHI, ATACHR, ATRACT
; location: BASICF, BFENHI, BFENLO, BITMSK
; location: BLIM, BOOTAD, BOOTQ, BOTSCR
; location: BPTR, BRKKEY, BRKKY, BUFADR
; location: BUFCNT, BUFRFL, BUFRHI, BUFRLO
; location: BUFSTR, CART, CARTAD, CARTCK
; location: CARTCS, CARTFG, CASBUF, CASFLG
; location: CASINI, CASSBT, CAUX1, CAUX2
; location: CBAUDH, CBAUDL, CCOMND, CDEVIC
; location: CDTMA1, CDTMA2, CDTMF3, CDTMV1
; location: CDTMV3, CH, CH1, CHACT
; location: CHAR, CHBAS, CHKSNT, CHKSUM
; location: CHLINK, CHSALT, CIOCHR, CIX
; location: CKEY, COLAC, COLCRS, COLDST
; location: COLINC, COLOR0, COLOR1, COLOR2
; location: COLOR4, COLRSH, COUNTR, CRETRY
; location: CRITIC, CRSINH, DAUX1, DAUX2
; location: DBSECT, DBUFHI, DBUFLO, DBYTHI
; location: DBYTLO, DCOMND, DDEVIC, DELTAC
; location: DELTAR, DERRF, DFLAGS, DIGRT
; location: DINDEX, DMASAV, DMASK, DOSINI
; location: DOSVEC, DRETRY, DRKMSK, DSCTLN
; location: DSKTIM, DSPFLG, DSTAT, DSTATS
; location: DTIMLO, DUNIT, DVSTAT, EEXP
; location: ENDPT, ERRFLG, ESCFLG, ESIGN
; location: FCHRFLG, FEOF, FILDAT, FILFLG
; location: FINE, FKDEF, FLPTR, FPTR2
; location: FR0, FR1, FR2, FRE
; location: FREQ, FRX, FTYPE, GBYTEA
; location: GINTLK, GPRIOR, HATABS, HELPFG
; location: HIBYTE, HIUSED, HNDLOD, HOLD1
; location: HOLD3, HOLD4, HOLDCH, ICAX1
; location: ICAX1Z, ICAX2Z, ICAX3, ICAX4
; location: ICBAH, ICBAHZ, ICBAL, ICBALZ
; location: ICBLH, ICBLHZ, ICBLL, ICBLLZ
; location: ICCOM, ICCOMT, ICCOMZ, ICDNO
; location: ICDNOZ, ICHID, ICHIDZ, ICIDNO
; location: ICPTH, ICPTHZ, ICPTL, ICPTLZ
; location: ICSPRZ, ICSTAZ, INBUFF, INSDAT
; location: INTEMP, INVFLG, KEYDEF, KEYDEL
; location: KEYDIS, KEYREP, KRPDEL, LBPR2
; location: LBUFF, LCOUNT, LMARGN, LNFLG
; location: LOADAD, LOGCOL, LOGMAP, LPENH
; location: LPENV, LTEMP, MEMLO, MEMTOP
; location: NEWADR, NEWCOL, NEWROW, NGFLAG
; location: NOCKSM, NOCLIK, NSIGN, OLDADR
; location: OLDCHR, OLDCOL, OLDROW, PADDL0
; location: PADDL4, PALNTS, PBPNT, PBUFSZ
; location: PCOLR0, PDIMSK, PDVMSK, POKMSK
; location: PPTMPA, PPTMPX, PRNBUF, PTIMOT
; location: PTRIG0, PTRIG1, PTRIG4, PTRIG5
; location: PUPBT1, PUPBT2, PUPBT3, RAMLO
; location: RAMSIZ, RAMTOP, RECLEN, RECVDN
; location: RELADR, RMARGN, ROWAC, ROWCRS
; location: ROWINC, RTCLOK, RUNADR, SAVADR
; location: SAVIO, SAVMSC, SCRFLG, SDLSTH
; location: SDLSTL, SDMCTL, SHFAMT, SHFLOK
; location: SHPDVS, SOUNDR, SRTIMR, SSFLAG
; location: SSKCTL, STACKP, STATUS, STICK0
; location: STICK1, STICK2, STICK3, STRIG0
; location: STRIG1, STRIG2, STRIG3, SUBTMP
; location: SUPERF, SWPFLG, TABMAP, TEMP
; location: TEMP1, TEMP2, TEMP3, TIMER1
; location: TIMER2, TIMFLG, TINDEX, TMPCHR
; location: TMPROW, TOADR, TRAMSZ, TSTAT
; location: TXTCOL, TXTMSC, TXTROW, VBREAK
; location: VDSLST, VIMIRQ, VINTER, VPIRQ
; location: VPRCED, VSERIN, VSFLAG, VVBLKD
; location: VVBLKI, WARMST, WMODE, XMTDON
; location: ZCHAIN, ZLOADA, ZTEMP1, ZTEMP3
; location: ZTEMP4
;; The names of the Atari XL's and XE's OS, $C000-$FFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

XL = 1
.include "../OsEquates.asm"

;; the offset of a handler's OPEN routine's address, less 1, in its vector table
HANDLER_OPEN = 0

;; DRETRY's start: the whole command is tried twice
SIO_DEVICE_RETRIES = 1

;; the bit set in the byte commands' codes ($06-$07, $0A-$0B), clear in records'
CIO_BINARY = 2

;; what POKEY adds to a 1.79 MHz channel's divider
SIO_POKEY_OFFSET = 7

;; the input's changes timed for the baud rate: ten bits
SIO_BAUD_EDGES = 10

;; the divider's change for each line pair the ten bits take
SIO_DIVIDER_STEP = 11

;; CRETRY's start: the command frame is sent up to 14 times
SIO_COMMAND_RETRIES = 13

;; the first device-specific command: every command from here up calls SPECIAL
CIO_FIRST_SPECIAL = 14

;; the VCOUNT at which the vertical blank counts RTCLOK up
SIO_VBLANK_LINE = 124

;; no character: the key, or its combination with SHIFT or CTRL, is ignored
KEYDEF_NONE = 128

;; CTRL+3, which ends the input with an end-of-file status
KEYDEF_END_OF_FILE = 133

;; CTRL+F3, which turns the keys' click off and on (NOCLIK)
KEYDEF_CLICK = 137

;; F1, whose character is in FKDEF's table, with F2-F4 after it
KEYDEF_F1 = 138

;; the cursor's move to the top left, with three more after it
KEYDEF_SUPER = 142

;; the menu's frames without a choice (2 bytes)
SELF_TEST_IDLE = $80

;; $FF while every test runs in turn, with keys that press themselves
SELF_TEST_ALL = $82

;; ANTIC's jump to the start of the screen's display list (3 bytes)
SELF_TEST_LIST_JUMP = $83

;; the menu's choice, a bit for each line, in both nibbles so that ROL moves it
SELF_TEST_CHOICE = $86

;; the menu's lines still to colour, lowest bit first, then a 1 for the end
SELF_TEST_LINES = $87

;; nonzero while SELECT stays held
SELF_TEST_SELECT_HELD = $88

;; nonzero when the interrupt shows the console keys, in the keyboard test
SELF_TEST_KEYS_SHOWN = $8A

;; the sum of the bytes so far (2 bytes)
CHECKSUM_SUM = $8B

;; which half of its byte a block's mark is: $C0, or $0C; $FF for a bank's
SELF_TEST_NIBBLE = $8D

;; the block's or bank's mark's offset in <SELF_TEST_RAM_BAR>
SELF_TEST_MARK = $8E

;; the first page of the 1K block under test; revision 3, the blocks left
SELF_TEST_BLOCK = $8F

;; the page under test (2 bytes)
SELF_TEST_POINTER = $90

;; the pages of the block left to test
SELF_TEST_PAGES = $92

;; the byte the test expects next
SELF_TEST_PATTERN = $93

;; the next of <SELF_TEST_AUTOMATIC_KEYS>
SELF_TEST_KEY = $94

;; where the search for a key's name on the screen starts (2 bytes)
SELF_TEST_KEY_POINTER = $95

;; the voice playing, times 2
SELF_TEST_VOICE = $97

;; the note playing, 0 to 5
SELF_TEST_NOTE = $98

;; the offset in <SELF_TEST_CLEF_POSITIONS> of the clef's next piece
SELF_TEST_CLEF_PLACE = $99

;; the offset in <SELF_TEST_SHAPES> of the clef's next piece
SELF_TEST_CLEF_SHAPE = $9A

;; where a shape's next row goes (2 bytes)
SELF_TEST_DOTS = $9B

;; how many times to draw a shape's row
SELF_TEST_REPEATS = $9D

;; the next byte to add (2 bytes)
CHECKSUM_POINTER = $9E

;; the next byte to fill (2 bytes); also a text's characters left
SELF_TEST_FILL_POINTER = $9E

;; the address after the range's last byte (2 bytes)
CHECKSUM_END = $A0

;; the byte to stop filling at (2 bytes)
SELF_TEST_FILL_END = $A0

;; counts for the flash of the menu's choice, which bit 5 turns on
SELF_TEST_FLASH = $A2

;; a shape's rows left
SELF_TEST_ROWS = $A3

;; the lights' bits in PORTB, swapped for each block
SELF_TEST_LIGHTS = $A4

;; the bits `SELF_TEST_SET_LIGHTS` stores
SELF_TEST_LIGHTS_NEW = $A5

;; the shape the audio-visual test draws, in `SELF_TEST_STEP_NOTES`; revision 3
SELF_TEST_STEP = $A6

;; the bank under test, in `SELF_TEST_BANK_BITS`; revision 3
SELF_TEST_BANK = $A9

;; with X = S after the NMI handler's pushes, the interrupted code's P is here,X
VBLANK_STACKED_P = $0104

;; the IRQ handler's jump vector, and its place for A while it tests for BRK
IRQ_JUMP = $028C

;; the record's control byte
CASSETTE_CONTROL = $03FF

;; $0400, where each boot sector or cassette record's data is read
BOOT_BUFFER = $0400

;; the record's data bytes
CASSETTE_DATA = $0400

;; where the first block holds the booted program's DOSINI
BOOT_DOSINI = $0404

;; a partial record's last byte, its count of data bytes
CASSETTE_COUNT = $047F

;; MEMLO's start-up value, the bottom of free memory before a boot moves it
RESET_MEMLO = $0700

;; the RAM test's first byte: the machine has at least 16K
MEMORY_TEST_START = $2800

;; the screen of every test, its first line of text
SELF_TEST_SCREEN = $3000

;; the voice's number, after "VOICE #"
SELF_TEST_DIGIT = $300B

;; the first half of the ROM's bar (4 bytes)
SELF_TEST_ROM_1_BAR = $3020

;; where the search for a pressed key's name starts
SELF_TEST_KEY_SEARCH = $3021

;; the second half's (4 bytes)
SELF_TEST_ROM_2_BAR = $3024

;; S, which the interrupt shows for START
SELF_TEST_START_NAME = $3025

;; S, for SELECT
SELF_TEST_SELECT_NAME = $3028

;; O, for OPTION
SELF_TEST_OPTION_NAME = $302B

;; the RAM's marks, half a byte for each 1K
SELF_TEST_RAM_BAR = $3038

;; TAB's two arrows
SELF_TEST_TAB_NAME = $3052

;; RETURN's two letters
SELF_TEST_RETURN_NAME = $306D

;; the first of the staff's five lines
SELF_TEST_STAFF = $3150

;; where the bank shows
SELF_TEST_BANK_WINDOW = $4000

;; The memory test's start, where a power-up that finds bad ROM or RAM comes.
;; See: <COLD_START>
SELF_TEST_MEMORY_ENTRY = $5000

SELF_TEST_BEGIN = $5006

;; the self-test's start, SLFTSV's target
SELF_TEST_START = $5006

SELF_TEST_MENU = $5009

SELF_TEST_MENU_SETTLE = $5040

SELF_TEST_MENU_TOP = $5046

SELF_TEST_MENU_WAIT = $5056

SELF_TEST_RUN_ALL = $5072

SELF_TEST_RUN_MEMORY = $507A

SELF_TEST_RUN_AUDIO = $507D

SELF_TEST_RUN_KEYBOARD = $5080

;; Sets up what every screen shares: the menu's first choice, the narrow screen, the interrupts, and the jump that ends
;; each display list.
;; Uses: A
;; Keeps: X, Y
SELF_TEST_SET_UP = $5083

;; Clears the screen and shows a display list, with the tests' interrupt.
;; In: X, Y = the display list, low byte and high byte; A = nonzero to show the console keys
;; Uses: A, X, Y
;; See: <SELF_TEST_DLI>
SELF_TEST_SHOW_LIST = $509B

;; The menu's display list interrupt, before each of its four lines: colours the line, flashing the choice.
;;
;; When all four are done, at the next frame's first line, it reads SELECT, which moves the choice down a line, and
;; counts the frame towards running all the tests; then it goes on to colour the line.
SELF_TEST_MENU_DLI = $50CD

SELF_TEST_MENU_LINE = $50D0

SELF_TEST_MENU_COLOUR = $50E6

SELF_TEST_MENU_FRAME = $50F7

SELF_TEST_MENU_RELEASE = $5111

SELF_TEST_MENU_NEXT = $511C

SELF_TEST_MENU_IDLE = $512A

;; The menu's display list. A line in colour 2 comes above and below the choices, whose four interrupts colour them.
;; See: <SELF_TEST_MENU_DLI>
SELF_TEST_MENU_LIST = $5134

;; The menu's title.
SELF_TEST_MENU_TITLE = $515B

;; The menu's choices, in the order of SELF_TEST_CHOICE's bits.
SELF_TEST_MENU_CHOICES = $516B

;; The menu's line of help.
SELF_TEST_MENU_HELP = $51AB

;; The memory test's display list: the title, "ROM" and its bars, "RAM" and four rows of its blocks, the last always
;; empty but in revision 3, which has the extra memory's there.
SELF_TEST_MEMORY_LIST = $51CB

;; The end of every test's display list: the tests' interrupt, the line of help, and the jump through zero page to the
;; list's start.
;; See: <SELF_TEST_DLI>
SELF_TEST_HELP_LIST = $51E7

;; The tests' line of help.
SELF_TEST_HELP = $51EF

;; The keyboard test's display list: the title, then the console keys and, except in revision 3, the function keys, and
;; five rows of keys.
SELF_TEST_KEYBOARD_LIST = $520F

;; The audio-visual test's display list: the title, 43 rows of dots for the staff, and the voice's number.
SELF_TEST_AUDIO_LIST = $522B

;; The audio-visual test's title.
SELF_TEST_AUDIO_TITLE = $526B

;; The memory test: checks the ROM's two halves against their checksums and tests the RAM 1K at a time, showing each
;; good or bad in its colour, for ever, or on to the audio-visual test when all the tests run.
;;
;; Each page of a block is filled with each of 256 patterns of rising bytes and read back; revision 3's test is in
;; SelfTestBanks.asm. The blocks that hold zero page and the stack, the screen and the self-test's own ROM only wait and
;; pass. A block once bad isn't tested again.
SELF_TEST_MEMORY = $528B

SELF_TEST_MEMORY_PASS = $52A3

SELF_TEST_MEMORY_ROM_1_BAD = $52BC

SELF_TEST_MEMORY_ROM_1_SHOW = $52BE

SELF_TEST_MEMORY_ROM_2 = $52C1

SELF_TEST_MEMORY_ROM_2_BAD = $52DA

SELF_TEST_MEMORY_ROM_2_SHOW = $52DC

SELF_TEST_MEMORY_RAM = $52DF

SELF_TEST_MEMORY_BLOCK = $52F5

SELF_TEST_MEMORY_GOOD = $531B

SELF_TEST_MEMORY_NEXT = $5320

SELF_TEST_MEMORY_LEFT = $532A

SELF_TEST_MEMORY_ADVANCE = $5330

SELF_TEST_MEMORY_BANK = $535E

SELF_TEST_MEMORY_BANK_GOOD = $538A

SELF_TEST_MEMORY_SHOW_BANK = $538C

SELF_TEST_MEMORY_PASSED = $539B

SELF_TEST_MEMORY_DONE = $53A2

;; What <SELF_TEST_MEMORY_RAM> puts in PORTB for each bank. The bank's number is in bits 2 and 3, but these are one bit
;; too low, so it tests banks 0 and 1 twice each and never 2 or 3.
SELF_TEST_BANK_BITS = $53A8

;; A byte with bit 6 set, for a BIT to set the overflow flag, which no instruction does by itself.
SELF_TEST_OVERFLOW = $53AC

;; Tests blocks of 1K of the RAM: fills each page with rising bytes and reads it back, then with their complements. The
;; blocks that hold zero page and the stack, the screen and the self-test's own ROM only wait and pass.
;; In: A = the blocks to test, SELF_TEST_POINTER = the first
;; Out: zero = set when they are good, SELF_TEST_POINTER = after them, or at the first bad page
;; Uses: A, X, Y, SELF_TEST_BLOCK, SELF_TEST_PAGES
SELF_TEST_TEST_BLOCKS = $53AD

SELF_TEST_TEST_BLOCK = $53AF

SELF_TEST_TEST_SKIPPED = $53B1

SELF_TEST_TEST_PAGE = $53BF

SELF_TEST_TEST_PATTERN = $53C2

SELF_TEST_TEST_WRITE = $53C4

SELF_TEST_TEST_STORE = $53C9

SELF_TEST_TEST_READ = $53D3

SELF_TEST_TEST_COMPARE = $53D8

SELF_TEST_TEST_SKIP = $53E4

SELF_TEST_TEST_NEXT_PAGE = $53F0

SELF_TEST_TEST_NEXT = $53F6

SELF_TEST_TEST_DONE = $53FA

;; The first pages of the blocks the memory test leaves alone: zero page and the stack's, the self-test's ROM's two, and
;; the screen's.
SELF_TEST_SKIPPED_BLOCKS = $53FB

;; Fills the bar of the ROM's first half with a mark.
;; In: A = the mark
;; Uses: A, X, Y
SELF_TEST_FILL_ROM_1 = $53FF

;; Fills the bar of the ROM's second half with a mark.
;; In: A = the mark
;; Uses: A, X, Y
SELF_TEST_FILL_ROM_2 = $540A

;; Sets the mark of the block under test.
;; In: A = the mark, in both halves
;; Uses: A, X
SELF_TEST_SET_MARK = $5415

;; Waits about a second.
;; Uses: X, Y
SELF_TEST_WAIT_SECOND = $542C

;; Waits about 2.4 seconds.
;; Uses: X, Y
SELF_TEST_WAIT_LONG = $5430

;; Waits 255 scan lines, X times.
;; In: X = the count
;; Uses: X, Y
SELF_TEST_WAIT = $5432

SELF_TEST_WAIT_LINE = $5434

;; The tests' display list interrupt, above the line of help: colours it, goes back to the menu when HELP was pressed,
;; and in the keyboard test shows START, SELECT and OPTION in inverse video while they are up, with a tone while one is
;; held.
SELF_TEST_DLI = $543E

SELF_TEST_DLI_CONSOLE = $545C

SELF_TEST_DLI_START = $546B

SELF_TEST_DLI_SHOW_START = $546D

SELF_TEST_DLI_SELECT = $547B

SELF_TEST_DLI_SHOW_SELECT = $547D

SELF_TEST_DLI_OPTION = $548B

SELF_TEST_DLI_SHOW_OPTION = $548D

SELF_TEST_DLI_QUIET = $54A2

SELF_TEST_DLI_VOLUME = $54A4

SELF_TEST_DLI_DONE = $54A7

;; The keyboard test: turns each key's name over, between normal and inverse video, while it is held, with a
;; tone, for ever.
;;
;; When all the tests run it presses the keys of <SELF_TEST_AUTOMATIC_KEYS> itself, then goes on to the memory test.
SELF_TEST_KEYBOARD = $54A9

SELF_TEST_KEYBOARD_REDRAW = $54BB

SELF_TEST_KEYBOARD_WAIT = $54DC

SELF_TEST_KEYBOARD_SHOW = $54E7

SELF_TEST_KEYBOARD_SHIFT = $54F6

SELF_TEST_KEYBOARD_KEY = $5506

SELF_TEST_KEYBOARD_FIND = $5525

SELF_TEST_KEYBOARD_SOUND = $552E

SELF_TEST_KEYBOARD_HELD = $5545

SELF_TEST_KEYBOARD_RELEASE = $5548

SELF_TEST_KEYBOARD_SPACE = $5555

SELF_TEST_KEYBOARD_TAB = $555C

SELF_TEST_KEYBOARD_RETURN = $5566

;; The key codes the keyboard test presses by itself: "Copyright 1983 Atari" (1985 in revision 3), without the spaces,
;; or on the 1200XL and 600XL "Michael Colburn".
SELF_TEST_AUTOMATIC_KEYS = $5572

;; Starts a pressed key's tone, on channel 1.
;; Uses: A
SELF_TEST_KEY_TONE = $5584

;; Turns all four channels off.
;; Uses: A
SELF_TEST_SILENCE = $558F

;; The audio-visual test: draws a staff with a clef, then plays six notes, drawing each as it sounds, on each of the
;; four voices in turn, for ever, or once when all the tests run.
;;
;; The notes are G, F, B flat, C, F and D; the fourth and fifth are half as long as the others.
SELF_TEST_AUDIO = $559E

SELF_TEST_AUDIO_AGAIN = $55A3

SELF_TEST_AUDIO_VOICE = $55A7

SELF_TEST_AUDIO_STAFF = $55C4

SELF_TEST_AUDIO_CLEF = $55E0

SELF_TEST_AUDIO_STEP = $5607

SELF_TEST_AUDIO_NEXT_STEP = $5636

SELF_TEST_AUDIO_NEXT = $5652

SELF_TEST_AUDIO_DONE = $5655

;; The notes the audio-visual test plays, a step for each shape it draws: the note's divider, to play when the shape is
;; drawn, or 0 to go on to the next shape.
;; See: <SELF_TEST_STEP_SHAPES>, <SELF_TEST_STEP_LOW>, <SELF_TEST_STEP_HIGH>
SELF_TEST_STEP_NOTES = $565B

;; The shape each of <SELF_TEST_STEP_NOTES>'s steps draws.
SELF_TEST_STEP_SHAPES = $5668

;; Where each step's shape goes, the address's low byte.
SELF_TEST_STEP_LOW = $5675

;; Where each step's shape goes, the address's high byte.
SELF_TEST_STEP_HIGH = $5682

;; Draws a shape over what is on the screen: its first byte sixteen times, down the screen, then its other five below.
;;
;; The first byte is a note's stem or the clef's upright, or a blank to leave the rows as they are.
;; In: A = the shape's offset in <SELF_TEST_SHAPES>, X, Y = where it goes, low byte and high byte
;; Uses: A, X, Y
SELF_TEST_DRAW_SHAPE = $568F

SELF_TEST_DRAW_SHAPE_ROW = $569E

SELF_TEST_DRAW_SHAPE_REPEAT = $56B0

;; The six notes' lengths, for <SELF_TEST_WAIT>.
SELF_TEST_NOTE_LENGTHS = $56BC

SELF_TEST_NOTE_UP = $56C2

;; The shapes, six bytes each, for <SELF_TEST_DRAW_SHAPE>. This first one is a note with its stem up.
SELF_TEST_SHAPES = $56C2

;; The tail of a note half as long, at the foot of its stem.
SELF_TEST_TAIL = $56C8

;; The clef, in ten pieces, which <SELF_TEST_CLEF_POSITIONS> places.
SELF_TEST_CLEF_SHAPES = $56CE

;; The head of a note with its stem down.
SELF_TEST_HEAD = $570A

;; The stem of a note, down from its head.
SELF_TEST_STEM_DOWN = $5710

;; The flat sign.
SELF_TEST_FLAT = $5716

;; Where each of the clef's pieces goes on the screen.
SELF_TEST_CLEF_POSITIONS = $571C

;; Fills a range of the screen with a byte.
;; In: A = the byte, X = the range's offset in <SELF_TEST_RANGES>
;; Out: Y = 0
;; Keeps: A, X
SELF_TEST_FILL = $5730

SELF_TEST_FILL_LOOP = $5747

SELF_TEST_FILL_TEST = $5750

;; Draws a text at its place on the screen.
;; In: X = the text's number
;; Uses: A, X, Y
;; See: <SELF_TEST_TEXT_OFFSETS>
SELF_TEST_DRAW_TEXT = $575F

SELF_TEST_DRAW_TEXT_LOOP = $576C

;; Sets a screen's colours.
;; In: X = the screen: 0 the menu, 1 the memory test, 2 the audio-visual test, 3 the keyboard test
;; Uses: A
;; Keeps: X, Y
SELF_TEST_SET_COLOURS = $5779

;; COLOR0 for each of <SELF_TEST_SET_COLOURS>'s screens.
SELF_TEST_COLOUR_0 = $5792

;; COLOR1 for each screen.
SELF_TEST_COLOUR_1 = $5796

;; COLOR2 for each screen.
SELF_TEST_COLOUR_2 = $579A

;; COLOR4, the background, for each screen.
SELF_TEST_COLOUR_4 = $579E

;; Each key's name on the screen, by its key code, 0 for a code no key gives. RETURN's, TAB's and HELP's are never
;; looked up, nor is BACK S's, but as DELETE in revision 3.
SELF_TEST_KEY_NAMES = $57A2

;; The ranges <SELF_TEST_FILL> fills, each a first byte and the byte after the last. This first is the screen.
SELF_TEST_RANGES = $57E2

SELF_TEST_SCREEN_RANGE = $57E2

;; The bar of the ROM's first half.
SELF_TEST_ROM_1_RANGE = $57E6

;; The bar of the ROM's second half.
SELF_TEST_ROM_2_RANGE = $57EA

;; The line above and below the menu's choices.
SELF_TEST_RULE_RANGE = $57EE

;; the first of the 256 bytes <CHECKSUM_CARTRIDGE> adds up
CHECKSUM_CARTRIDGE_FIRST = $BFF0

;; The checksum of the ROM's first half, which <CHECKSUM_ROM_1> compares: the 16-bit sum of the bytes of $C002-$CFFF,
;; the self-test and the floating point package.
ROM_1_CHECKSUM = $C000

;; The first half's identity: the date (day, month and year, in BCD), an option byte, the part number (two letters and
;; six BCD digits) and the revision, the build's VERSION.
;; See: <ROM_2_IDENTITY>
ROM_1_IDENTITY = $C002

;; Sets up the interrupt hardware: enables the vertical blank NMI (and no display list interrupts), and notes whether a
;; cartridge is in, for the vertical blank to watch.
;;
;; INTINV jumps here, at power-up and SYSTEM RESET. <CLEAR_HARDWARE> has set up the PIA already, but for the 1200XL,
;; which does it here.
;; Out: GINTLK = TRIG3, 1 with a cartridge in
;; Uses: A
;; Keeps: X, Y
;; See: <INTINV>, <SYSTEM_VBLANK>
INIT_INTERRUPTS = $C00C

;; The 6502's NMI handler: a display list interrupt goes to VDSLST with nothing pushed; the vertical blank goes to
;; VVBLKI with A, X and Y pushed and decimal mode clear.
;;
;; The XL's RESET key pulls the 6502's reset line, so there is no third cause as on the 400 and 800.
;; Calls: VDSLST, VVBLKI
;; See: <CPU_VECTORS>
NMI_HANDLER = $C018

NMI_HANDLER_VBLANK = $C020

;; The 6502's IRQ handler: clears decimal mode and jumps through VIMIRQ, normally to <IRQ_HANDLER>.
;; Calls: VIMIRQ
;; See: <CPU_VECTORS>
IRQ_ENTRY = $C02C

;; The OS's IRQ handler, VIMIRQ's default: finds one pending interrupt, clears it, and jumps through its vector.
;;
;; Serial input ready comes first, as the most urgent. Then, except on the 1200XL, a device on the parallel bus that
;; PDIMSK allows, to VPIRQ, which is entered with X pushed after A, so its handler pulls both. Then the other POKEY
;; interrupts in <IRQ_SOURCE_BITS> from serial output needed down to BREAK, where serial output finished counts only
;; while POKMSK enables it; a POKEY interrupt is cleared by writing IRQEN with its bit clear, then POKMSK again. Then
;; the PIA's CA1 (the serial bus's proceed line, to VPRCED) and CB1 (its interrupt line, to VINTER), each cleared by
;; reading its port. Last, a BRK goes to VBREAK. Each other vector is entered with the interrupted A on the stack, so
;; its handler ends PLA, RTI; with nothing found, the handler returns at once. One interrupt is handled each time, so
;; several pending ones each raise the IRQ again.
;; Calls: VSERIN, VPIRQ (except on the 1200XL), VSEROR, VSEROC, VTIMR1, VTIMR2, VTIMR4, VKEYBD, BRKKY, VPRCED, VINTER,
;; VBREAK
;; See: <IRQ_ENTRY>, <IRQ_SOURCE_BITS>, <IRQ_SOURCE_VECTORS>
IRQ_HANDLER = $C030

IRQ_HANDLER_SCAN = $C045

IRQ_HANDLER_POKEY = $C052

IRQ_HANDLER_LOOP = $C054

IRQ_HANDLER_TEST = $C05F

IRQ_HANDLER_NEXT = $C064

IRQ_HANDLER_FOUND = $C06A

IRQ_HANDLER_DISPATCH = $C07D

;; The BREAK key's handler: notes the key in BRKKEY and clears the start/stop flag, the cursor's inhibit flag and
;; attract mode.
;;
;; It is BRKKY's default, which <IRQ_HANDLER> jumps through, leaving the interrupted A on the stack for this to pull.
;; Out: BRKKEY = 0
;; Uses: SSFLAG, CRSINH, ATRACT
;; See: <IRQ_HANDLER>
BREAK_KEY_HANDLER = $C092

IRQ_HANDLER_PIA = $C0A0

IRQ_HANDLER_PORT_B = $C0AD

IRQ_HANDLER_BRK = $C0B8

IRQ_HANDLER_RETURN = $C0C9

;; Returns from an IRQ, pulling the A that the IRQ handler pushed: the default of VPRCED, VINTER, VBREAK, VTIMR1,
;; VTIMR2 and VTIMR4.
IGNORE_IRQ = $C0CD

;; Returns from an NMI at once: VDSLST's default.
IGNORE_NMI = $C0CE

;; The POKEY interrupts the IRQ handler scans, by IRQST bit, from the last entry down; <IRQ_SOURCE_VECTORS> holds
;; each one's vector.
;;
;; The scan starts at entry 6, since <IRQ_HANDLER> tests serial input ready first, so entry 7 is never read.
;; See: <IRQ_HANDLER>, <IRQ_SOURCE_VECTORS>
IRQ_SOURCE_BITS = $C0CF

;; The page-two vector of each interrupt in <IRQ_SOURCE_BITS>, as an offset from VDSLST.
;;
;; BREAK goes through BRKKY, which points at <BREAK_KEY_HANDLER>.
;; See: <IRQ_HANDLER>, <IRQ_SOURCE_BITS>
IRQ_SOURCE_VECTORS = $C0D7

;; Stops the machine, once a cartridge has gone in or come out with the power on: only RESET or the power gets out. The
;; 1200XL and 600XL wait instead, about a fifth of a second with the vertical blank off, and start the machine again
;; themselves.
;; See: <SYSTEM_VBLANK>, <WARM_START>
CARTRIDGE_CHANGED = $C0DF

;; The OS's vertical blank, VVBLKI's default, which SYSVBV jumps to: counts the clock, runs attract mode and the
;; timers, copies the shadow registers to the hardware and back, repeats keys, and reads the controllers.
;;
;; Stage 1 always runs: RTCLOK counts up, ATRACT counts up each 256 frames, DRKMSK and COLRSH follow attract mode,
;; and system timer 1 counts down, calling through CDTMA1 at zero. Stage 2 is skipped, straight to <EXIT_VBLANK>,
;; during a critical section (CRITIC nonzero) or when the interrupted code had IRQs masked. It reads the light pen,
;; writes the display list, DMA, priority, colour (with attract mode), character set and character control shadows
;; to the hardware, counts system timer 2 (calling through CDTMA2) and timers 3-5 (clearing their
;; flags), counts down the keyboard's debounce, auto-repeats a held key into CH, and reads the joysticks, the paddles
;; and their triggers into their shadows. It ends through VVBLKD, whose default is <EXIT_VBLANK>.
;;
;; IRQs stay masked until the colours are about to be copied. A cartridge that has gone in or come out since the
;; start-up, by TRIG3 and GINTLK, stops it at <CARTRIDGE_CHANGED>. A fine scroll in progress moves on a scan line.
;; <NMI_HANDLER> enters with A, X and Y pushed, which <EXIT_VBLANK> pulls.
;; Calls: CDTMA1, CDTMA2, VVBLKD
;; See: <SYSVBV>, <XITVBV>, <SET_VBLANK_VECTOR>
SYSTEM_VBLANK = $C0E2

SYSTEM_VBLANK_ATTRACT = $C0EE

SYSTEM_VBLANK_DIM = $C0FC

SYSTEM_VBLANK_CRITICAL = $C114

SYSTEM_VBLANK_SKIP = $C120

SYSTEM_VBLANK_STAGE_2 = $C123

SYSTEM_VBLANK_COPY_COLOURS = $C162

SYSTEM_VBLANK_COLOURS = $C167

SYSTEM_VBLANK_TIMERS = $C18B

SYSTEM_VBLANK_TIMER_LOOP = $C18D

SYSTEM_VBLANK_TIMER_NEXT = $C19D

SYSTEM_VBLANK_REPEAT = $C1B0

SYSTEM_VBLANK_STOP_REPEAT = $C1EE

SYSTEM_VBLANK_STICKS = $C1F3

SYSTEM_VBLANK_PADDLE_LOOP = $C21F

SYSTEM_VBLANK_TRIGGER_LOOP = $C232

;; Calls system timer 1's routine, through CDTMA1, when the timer reaches zero.
;; See: <SYSTEM_VBLANK>
CALL_TIMER_1 = $C24F

;; Calls system timer 2's routine, through CDTMA2, when the timer reaches zero.
;; See: <SYSTEM_VBLANK>
CALL_TIMER_2 = $C252

;; Counts a system timer down by one, unless it is already zero.
;; In: X = the timer's offset from CDTMV1 (0, 2, 4, 6 or 8)
;; Out: A = 0 when the timer reached zero on this call, $FF otherwise, zero = set when it reached zero
;; Uses: Y
;; Keeps: X
;; See: <SYSTEM_VBLANK>
COUNT_DOWN_TIMER = $C255

COUNT_DOWN_TIMER_LOW = $C262

COUNT_DOWN_TIMER_RUNNING = $C26F

;; Sets a system timer or a vertical blank vector, which SETVBV jumps to, so that no vertical blank sees half of it.
;;
;; It waits for the end of a scan line with WSYNC, then a few cycles more, past the point in the next line where ANTIC
;; raises the vertical blank's NMI, before storing both bytes. Item n's word is at VIMIRQ + 2n. The
;; NMIs stay on, so no vertical blank or display list interrupt is lost.
;; In: A = the item: 1-5 for CDTMV1-CDTMV5, 6 for VVBLKI, 7 for VVBLKD, X = the value's high byte, Y = its low byte
;; Out: X = A times two
;; Uses: A, INTEMP
;; Keeps: Y
;; See: <SETVBV>, <SYSTEM_VBLANK>
SET_VBLANK_VECTOR = $C272

SET_VBLANK_VECTOR_DELAY = $C27C

;; Ends the vertical blank, which XITVBV jumps to and VVBLKD's default: pulls the Y, X and A that the NMI handler
;; pushed and returns from the interrupt.
;; See: <XITVBV>, <SYSTEM_VBLANK>
EXIT_VBLANK = $C28A

;; The warm start, WARMSV, which the RESET key reaches: starts the OS again, keeping the program in memory.
;;
;; It becomes a cold start when a cartridge has come, gone or changed since the start-up, or when the last start-up
;; didn't finish (COLDST). Otherwise WARMST = $FF tells the start-up, which <COLD_START_FLAG> shares, to keep the memory
;; and what was booted.
;; See: <COLD_START>, <WARMSV>, <CHECKSUM_CARTRIDGE>
WARM_START = $C290

WARM_START_CHECK = $C2A1

;; The 6502's reset, from the power and the RESET key: a warm start when PUPBT1-PUPBT3 are as the last start-up left
;; them, otherwise a cold start.
;; See: <CPU_VECTORS>, <WARM_START>, <COLD_START>
RESET = $C2AA

RESET_DELAY = $C2AD

;; The cold start, COLDSV, as when the power comes on: tests and clears the memory, checks the ROM, and starts
;; everything afresh.
;;
;; The start-up tests and sizes the RAM; clears it and checks the ROM, or on a warm start clears only the OS's
;; variables; notes the state of BASIC, except on the 1200XL; sets the margins, the auto-repeat, the vectors, HATABS and
;; the OS's parts; goes to the self-test's memory test when the ROM or RAM is bad, on the 1200XL only with jumper J1;
;; and starts the cartridge or BASIC, boots the cassette or the disk, and runs what it found: the cartridge or BASIC
;; through CARTCS, or DOSVEC.
;;
;; The 1200XL's ROM test always fails at a power-up: PBCTL is still 0, as <CLEAR_HARDWARE> leaves it there, so PORTB is
;; the direction register and the self-test's ROM, which the first checksum covers, doesn't come in. Without J1 nothing
;; shows it.
;; See: <WARM_START>, <COLDSV>, <TEST_MEMORY>, <INIT_OS>, <DISK_BOOT>, <CASSETTE_BOOT>
COLD_START = $C2C8

COLD_START_FLAG = $C2CA

COLD_START_CLEAR_RAM = $C2E4

COLD_START_CLEAR_ZEROS = $C2EE

COLD_START_CLEAR_NEXT = $C2F8

COLD_START_ROM_BAD = $C31D

COLD_START_ROM_TESTED = $C31F

COLD_START_WARM_CLEAR = $C32E

COLD_START_WARM_CLEAR_PAGES = $C33C

COLD_START_WARM_CLEAR_NEXT = $C346

COLD_START_WARM_CLEAR_ZERO_PAGE = $C34B

COLD_START_SET_UP = $C350

COLD_START_BASIC_FLAG = $C35A

COLD_START_NTSC = $C383

COLD_START_KEY_TIMES = $C389

COLD_START_VECTORS = $C393

COLD_START_HANDLERS = $C39E

COLD_START_CARTRIDGE = $C3C4

COLD_START_LEFT_CART = $C3C8

COLD_START_OPEN_EDITOR = $C3DC

COLD_START_DELAY = $C3FA

COLD_START_DISK_BOOT = $C40D

COLD_START_FINISHED = $C413

COLD_START_DOS = $C426

INIT_LEFT_CART = $C429

;; The handler table that start-up copies to <HATABS>: the printer, the cassette, the screen editor, the display
;; and the keyboard.
;;
;; HATABS is cleared first, so the zero after these entries ends the table until DOS adds its own.
;; See: <COLD_START>, <HATABS>
DEFAULT_HANDLERS = $C42E

;; The message a failed boot prints.
BOOT_ERROR_MESSAGE = $C43D

;; The screen editor's name, for the start-up's open of IOCB 0.
EDITOR_NAME = $C448

;; The defaults of page two's interrupt vectors and system timers, VDSLST-VVBLKD, which the start-up code copies there.
;;
;; The handlers that do nothing return at once: the display list interrupt's with an RTI, the IRQ sources' with a PLA
;; and an RTI, since the IRQ handler pushed A before dispatching. The timers start stopped, at zero.
;; See: <VDSLST>, <VVBLKD>
DEFAULT_INTERRUPT_VECTORS = $C44B

;; Starts a diagnostic cartridge, or clears the hardware and turns the built-in BASIC on or off, neither on the 1200XL,
;; and finds the size of the RAM.
;;
;; At power-up BASIC goes on unless OPTION is held; on a warm start it stays as BASICF has it. The test looks at one
;; byte in every page from $2800 up, stopping at the first that doesn't hold what is written to it, and puts each byte
;; back, so a warm start loses nothing.
;; Out: TRAMSZ = the top of RAM, in pages
;; Uses: A, X, Y, RAMLO
;; See: <COLD_START>, <CLEAR_HARDWARE>
TEST_MEMORY = $C471

TEST_MEMORY_BASIC = $C484

TEST_MEMORY_OPTION = $C49A

TEST_MEMORY_BASIC_ON = $C4A1

TEST_MEMORY_SIZE = $C4A9

TEST_MEMORY_LOOP = $C4B2

TEST_MEMORY_DONE = $C4C8

;; Tells whether the cartridge's end is as it was, so that a warm start does not run a cartridge it has not started.
;; Out: CARTCK = the sum of $BFF0-$C0EF, whose first 16 bytes are the cartridge's; zero = set if CARTCK was that
;;   already
;; Uses: A, X
CHECKSUM_CARTRIDGE = $C4C9

CHECKSUM_CARTRIDGE_LOOP = $C4CD

;; Clears the custom chips' registers and sets up the PIA and POKEY; on the 1200XL <INIT_INTERRUPTS> sets up the PIA.
;;
;; Every register of GTIA, POKEY and ANTIC gets 0, and so does every address in the PIA's page but $D301, PORTB, whose
;; bits hold the memory map. Port A becomes an input for the joysticks, and port B an output, with every bit 1. The
;; cassette's motor is off and the serial bus's command line high. On the 1200XL the PIA gets 0 throughout, which makes
;; both ports inputs.
;; Uses: A, X
;; Keeps: Y
CLEAR_HARDWARE = $C4DA

CLEAR_HARDWARE_LOOP = $C4E0

CLEAR_HARDWARE_NEXT = $C4F0

;; Sets the OS's variables, starts the handlers, CIO, SIO, the interrupts and, except on the 1200XL, the parallel bus's
;; devices, and notes START held for a cassette boot.
;;
;; BRKKEY becomes $FF (BREAK not pressed), BRKKY points at the BREAK key's handler, RAMSIZ and MEMTOP at the top of RAM,
;; and MEMLO at $0700. Each handler starts through the JMP at the end of its table of vectors: the screen editor, the
;; display, the keyboard, the printer and the cassette.
;; Out: CKEY = 1 when START is held, otherwise 0
;; Uses: A, X, Y
;; See: <COLD_START>, <CIOINV>, <SIOINV>, <INTINV>, <DISKIV>, `PARALLEL_INIT`
INIT_OS = $C535

INIT_OS_DONE = $C58A

;; Boots the disk at power-up, or calls the disk-booted program's initialization after SYSTEM RESET.
;;
;; When drive 1 answers a status command, the boot reads sector 1 into $0400 and goes on in <BOOT_LOAD>. An error
;; reading sector 1, or from the initialization, prints "BOOT ERROR" and starts again from sector 1; one reading a
;; later sector prints it and reads that sector again, for as long as it fails. After SYSTEM RESET, it calls DOSINI
;; if a disk boot succeeded.
;; Uses: A, X, Y
;; See: <BOOT_LOAD>, <BOOTQ>, <DOSINI>
DISK_BOOT = $C58B

DISK_BOOT_COLD = $C598

DISK_BOOT_START = $C5A7

;; Loads a boot from the disk or the cassette, block by block, and starts it.
;;
;; The first block's header gives the boot's flags (DFLAGS), its number of blocks (DBSECT), where it loads (BOOTAD)
;; and its initialization (DOSINI). Each 128-byte block is copied from $0400 to its place; a cassette boot then reads
;; the end of the file. The boot's code at BOOTAD+6 is called, and returns carry set on failure; then DOSINI is
;; called, and BOOTQ gets bit 0.
;;
;; On a disk, a failed read is tried again and a failed initialization restarts the boot. On the cassette, a
;; failure prints "BOOT ERROR" and returns (printing it twice when a block after the first fails).
;; Out: BOOTQ = incremented on success
;; Uses: A, X, Y, RAMLO
;; See: <DISK_BOOT>, <CASSETTE_BOOT>, <DFLAGS>, <DBSECT>, <BOOTAD>, <DOSINI>
BOOT_LOAD = $C5BB

BOOT_LOAD_FAILED = $C5C0

DISK_BOOT_DONE = $C5C8

BOOT_LOAD_HEADER = $C5C9

BOOT_LOAD_HEADER_LOOP = $C5CB

BOOT_LOAD_BLOCK = $C5E8

BOOT_LOAD_COPY = $C5EA

BOOT_LOAD_NEXT = $C607

BOOT_LOAD_LAST = $C616

BOOT_LOAD_INIT = $C61E

;; Calls the boot's own code, 6 bytes into what it loaded, which returns carry set when the boot failed.
;; Out: carry = set when the boot failed
;; Uses: RAMLO
;; See: <BOOTAD>
CALL_BOOT_INIT = $C629

;; Calls the disk-booted program's initialization through DOSINI.
;; See: <DOSINI>
CALL_DOSINI = $C63B

;; Prints "BOOT ERROR" on the screen editor.
;; Out: Y = the status
;; Uses: A, X
;; See: <SHOW_MESSAGE>
SHOW_BOOT_ERROR = $C63E

;; Prints a message, ending with an end of line, through IOCB 0, the screen editor.
;; In: X = the message's address, low byte, Y = its high byte
;; Out: Y = the status, negative = an error
;; Uses: A, X
;; See: <CIOV>
SHOW_MESSAGE = $C642

;; Reads a boot's next block into $0400: a cassette record when CASSBT is set, and otherwise sector DAUX1 from
;; drive 1.
;; Out: Y = the status, negative = an error
;; Uses: A, X
;; See: <RBLOKV>, <DSKINV>
READ_BOOT_BLOCK = $C659

READ_BOOT_BLOCK_DISK = $C661

;; Boots the cassette at power-up when START was held, or calls the cassette-booted program's initialization after
;; SYSTEM RESET.
;;
;; The boot opens the cassette for reading with short gaps between records and loads through <BOOT_LOAD>. Then,
;; whether or not it succeeded, BOOTQ's bit 0 moves to bit 1 and DOSINI is copied to CASINI; a failure leaves BOOTQ 0.
;; Uses: A, X, Y
;; See: <BOOT_LOAD>, <CKEY>, <CASINI>, <BOOTQ>
CASSETTE_BOOT = $C66E

CASSETTE_BOOT_COLD = $C67B

CASSETTE_BOOT_DONE = $C69F

CASSETTE_BOOT_EXIT = $C69F

;; Calls the cassette-booted program's initialization through CASINI.
;; See: <CASINI>
CALL_CASINI = $C6A0

;; Initializes the disk handler, through DISKIV: sets the format timeout, DSKTIM, to 160 seconds, and the sector's size,
;; DSCTLN, to 128 bytes.
;; Out: A = 0
;; Keeps: X, Y
;; See: <DISK_HANDLER>
DISK_INIT = $C6A3

;; Runs a disk command, through DSKINV: completes the device control block for the drive and calls SIO.
;;
;; The caller sets DUNIT, DCOMND, the buffer (DBUFLO/DBUFHI) and the sector (DAUX1/DAUX2). The writes,
;; with verify ('W') and without ('P'), send DSCTLN bytes, and every other command but a status ('S') receives as
;; many. A status reads 4 bytes into DVSTAT, whatever the buffer, and keeps the drive's format timeout from it in
;; DSKTIM. A format ('!') waits DSKTIM seconds, and afterwards DBYTLO/DBYTHI count the bytes of the list of bad sectors
;; at the start of the buffer, the words before the $FFFF that ends it. Every other command waits 7 seconds.
;; In: DUNIT = the drive (1-4), DCOMND = the command, DBUFLO/DBUFHI = the buffer, DAUX1/DAUX2 = the sector
;; Out: Y = the status, also in DSTATS, negative = set on an error
;; Uses: A, X, DDEVIC, DTIMLO, DBYTLO/DBYTHI, BUFADR, DVSTAT, DBUFLO/DBUFHI, DSKTIM
;; Errors: Y = SIO's status: TIMOUT, DNACK, DERROR, FRMERR, OVRRUN, CHKERR or BRKABT
;; See: <DISK_INIT>, <DSKINV>, <SIOV>
DISK_HANDLER = $C6B3

DISK_HANDLER_TIMEOUT = $C6C4

DISK_HANDLER_SEND = $C6D4

DISK_HANDLER_DIRECTION = $C6D6

DISK_HANDLER_SIZE = $C6EA

DISK_HANDLER_CALL = $C6F0

DISK_HANDLER_STATUS = $C6FF

DISK_HANDLER_FORMAT = $C710

DISK_HANDLER_NEXT = $C71C

DISK_HANDLER_LOW = $C71E

DISK_HANDLER_DONE = $C736

;; Points BUFADR at the device control block's buffer.
;; Out: BUFADR = DBUFLO/DBUFHI
;; Uses: A
;; Keeps: X, Y
DISK_POINT_BUFFER = $C73A

;; Loads a relocatable file through GBYTEA, a routine that returns the next byte in A, or carry set at the end.
;; In: LOADAD = where to load it, ZLOADA = where its zero-page variables go, GBYTEA = the byte routine
;; Out: Y = SUCCES, RUNADR = where it runs, or 0 for nowhere; HIUSED = the address after its highest byte,
;;   ZHIUSE = the one after its highest in zero page
;; Uses: A, X, LCOUNT, RECLEN, HIBYTE, RELADR, NEWADR, LTEMP
;; Errors: Y = LOAD_ENDED_EARLY, Y = LOAD_NO_ROOM
LOAD_RELOCATABLE = $C745

LOAD_RELOCATABLE_CLEAR = $C747

LOAD_RELOCATABLE_RECORD = $C74F

LOAD_RELOCATABLE_BYTE = $C77D

LOAD_RELOCATABLE_DONE = $C794

LOAD_END_RECORD = $C795

LOAD_END_RUN = $C7C0

LOAD_END_SUCCESS = $C7C6

LOAD_END_DONE = $C7C8

LOAD_END_NO_RUN = $C7C9

;; Gets the file's next byte, through GBYTEA.
;; Out: A = the byte, carry = set at the end of the file
LOAD_GET_BYTE = $C7CF

;; Runs the record type's routine for the byte in A, through RUNADR, which holds the run address only at the end.
LOAD_CALL_ROUTINE = $C7D2

;; Takes a byte of a text record: its address first, low byte then high, then the bytes to store.
;;
;; With the address in, it relocates it into NEWADR, notes the address after the record's last byte in HIUSED or ZHIUSE
;; when it is the highest yet, and gives up when that address, outside zero page, reaches
;; MEMTOP.
;; In: A = the byte, LCOUNT = its number in the record, HIBYTE = the record's type
;; Uses: A, X, Y, LTEMP
;; Errors: Y = LOAD_NO_ROOM, returning to <LOAD_RELOCATABLE>'s caller
LOAD_TEXT = $C7D5

LOAD_TEXT_HIGH = $C7E6

LOAD_TEXT_RELOCATE = $C7F9

LOAD_TEXT_END = $C80C

LOAD_TEXT_HIGHEST = $C821

LOAD_TEXT_NEW_HIGHEST = $C830

LOAD_TEXT_CHECK_ROOM = $C839

LOAD_TEXT_NO_ROOM = $C84C

LOAD_TEXT_DONE = $C850

LOAD_TEXT_STORE = $C851

;; Relocates a word: adds LOADAD to the word at an offset in the last text record.
;; In: A = the offset
;; Uses: A, Y, LTEMP
LOAD_WORD_FIXUP = $C86D

LOAD_WORD_FIXUP_HIGH = $C88A

;; Relocates a low byte: adds the low byte of LOADAD, or of ZLOADA for types $04 and $05, to the byte at an offset in
;; the last text record.
;; In: A = the offset, HIBYTE = the record's type
;; Uses: A, X, Y, LTEMP
LOAD_LOW_FIXUP = $C892

LOAD_LOW_FIXUP_ADD = $C89D

;; Relocates a high byte, from a pair of bytes: the high byte's offset in the last text record, then the low byte that
;; goes with it, which may carry when LOADAD is added.
;; In: A = the byte, LCOUNT = its number in the record, HIBYTE = the high byte, between the pair's two
;; Uses: A, Y, LTEMP, HIBYTE
LOAD_HIGH_FIXUP = $C8B5

LOAD_HIGH_FIXUP_DONE = $C8D1

LOAD_HIGH_FIXUP_LOW = $C8D2

;; The routines for the bytes of each type of record, $00 to $0B; the loader handles $0B itself before it looks here.
;; See: <LOAD_RELOCATABLE>
LOAD_ROUTINES = $C8E4

;; Runs the self-test: puts its ROM at $5000 and starts it. RESET leaves it by a cold start.
;; See: <PUPDIV>, <SELF_TEST_START>
SELF_TEST = $C8FC

;; Starts each device on the parallel bus: selects it, looks for its ROM's marks and calls its initialization, which
;; sets its bit in PDVMSK, and in PDIMSK when it interrupts.
;; Out: PDVREG = SHPDVS = 0
;; Uses: A, X, Y
;; See: <INIT_OS>
PARALLEL_INIT = $C90C

PARALLEL_INIT_LOOP = $C911

PARALLEL_INIT_NEXT = $C928

;; SIO, for SIOV: offers the call to each device on the parallel bus, and does it on the serial bus when none takes it.
;; In: DDEVIC..DAUX2 = the device control block
;; Out: Y = the status, as in DSTATS; negative = set for an error
;; Uses: A, X, CRITIC, SHPDVS
;; Keeps: DUNIT
;; See: <SIOV>, <SIO_MAIN>
PARALLEL_SIO_ENTRY = $C933

PARALLEL_SIO_LOOP = $C943

PARALLEL_SIO_SERIAL = $C95B

PARALLEL_SIO_DONE = $C95E

;; The parallel bus's interrupt handler, VPIRQ's default: selects the device whose bit is set, calls its interrupt
;; routine, and selects again the one that was in use.
;;
;; <IRQ_HANDLER> jumps here with A and X pushed.
;; In: A = the interrupting devices' bits
;; Calls: PARALLEL_INTERRUPT
;; See: <VPIRQ>, <IRQ_HANDLER>
PARALLEL_IRQ = $C96E

PARALLEL_IRQ_FIND = $C970

PARALLEL_IRQ_FOUND = $C976

;; The parallel handler's OPEN.
;; See: <PARALLEL_HANDLER>
PARALLEL_OPEN = $C991

;; The parallel handler's CLOSE.
;; See: <PARALLEL_HANDLER>
PARALLEL_CLOSE = $C996

;; The parallel handler's GET BYTE.
;; See: <PARALLEL_HANDLER>
PARALLEL_GET = $C99B

;; The parallel handler's PUT BYTE.
;; See: <PARALLEL_HANDLER>
PARALLEL_PUT = $C9A0

;; The parallel handler's STATUS.
;; See: <PARALLEL_HANDLER>
PARALLEL_STATUS = $C9A5

;; The parallel handler's SPECIAL.
;; See: <PARALLEL_HANDLER>
PARALLEL_SPECIAL = $C9AA

;; Selects the next device in PDVMSK, from the lowest bit up, or none when there are no more.
;; In: X = the number after the device to look at first
;; Out: X = the device's number, 7 for the lowest bit; zero = set when there are no more
;; Uses: A
;; Keeps: Y
PARALLEL_SELECT_NEXT = $C9AF

PARALLEL_SELECT_TEST = $C9BB

;; Calls the selected device's CIO routine, by pushing its address, less 1, and returning to it.
;; In: Y = the offset of its address's high byte, PPTMPA = the byte for it, PPTMPX = the IOCB's offset
;; Out: what the routine returns: carry = set when it took the call, A = the byte, Y = the status
PARALLEL_CALL = $C9CA

;; Offers a CIO call to each device on the parallel bus in turn, until one takes it.
;; In: Y = the offset of the routine's address's high byte in a device's table, A = the byte for a PUT BYTE, X = the
;;   IOCB's offset
;; Out: Y = the status, A = the byte for a GET BYTE
;; Uses: X, PPTMPA, PPTMPX, CRITIC (kept)
;; Errors: Y = NONDEV when no device takes it
PARALLEL_HANDLER = $C9DC

PARALLEL_HANDLER_LOOP = $C9ED

PARALLEL_HANDLER_NONE = $CA03

PARALLEL_HANDLER_DONE = $CA05

PARALLEL_HANDLER_NEXT = $CA1B

;; The bit in PDVREG of each device, by its number in <PARALLEL_SELECT_NEXT>.
PARALLEL_MASKS = $CA21

;; Loads the handler that a type 4 poll found at OPEN, puts it on the chain, and opens the device with it.
;;
;; CIO comes here on an open IOCB's first use, when HNDLOD allows loading: <CIO_POLL_DEVICE> left the handler's serial
;; bus address in ICAX4 and the device's letter in ICAX3.
;; In: ICIDNO = the IOCB's offset, ICHIDZ..ICAX2Z = the IOCB
;; Out: Y = the status, as an OPEN's
;; Errors: Y = NONDEV when it doesn't load or start, or isn't then in HATABS
;; See: <CIO_POLL_DEVICE>, <HANDLER_LOAD>, <HANDLER_ADD>
LOAD_OPEN_HANDLER = $CA29

LOAD_OPEN_HANDLER_FAILED = $CA54

;; The offsets of the texts in <SELF_TEST_TEXT>, by number. The lengths and places are in <SELF_TEST_TEXT_LENGTHS> and
;; <SELF_TEST_TEXT_POSITIONS>.
SELF_TEST_TEXT_OFFSETS = $CA57

SELF_TEST_MEMORY_TEXT = $CA61

;; The self-test's texts. The names of the space bar, SHIFT, CTRL and, except in revision 3, BACK S are drawn in inverse
;; video, and again in normal video from the short texts after the keyboard's while the key is held.
;; See: <SELF_TEST_TEXT_OFFSETS>
SELF_TEST_TEXT = $CA61

SELF_TEST_RAM_TEXT = $CA74

SELF_TEST_KEYBOARD_TEXT = $CA77

SELF_TEST_KEYS_TEXT = $CA86

SELF_TEST_SPACE_BAR_TEXT = $CB2E

SELF_TEST_SHIFT_TEXT = $CB41

SELF_TEST_RIGHT_SHIFT_TEXT = $CB45

SELF_TEST_BACK_SPACE_TEXT = $CB47

SELF_TEST_CONTROL_TEXT = $CB48

SELF_TEST_VOICE_TEXT = $CB4B

SELF_TEST_TEXT_END = $CB52

;; Adds up a handler's header, its first 18 bytes, for the checksum that the header keeps at $0F.
;; In: ZCHAIN = the handler
;; Out: A = the ones' complement of the sum with its last carry, 0 when the header is good; the zero flag as A
;; Uses: Y
;; Keeps: X
;; See: <HANDLER_FIND>, <HANDLER_RESERVE>
HANDLER_CHECKSUM = $CB56

HANDLER_CHECKSUM_LOOP = $CB5B

;; The international character set. Each GLYPH's comment gives its ATASCII code.
INTERNATIONAL_CHARACTER_SET = $CC00

;; Reads a number from text, the OS User's Manual's ASCII to floating point conversion.
;;
;; Spaces before the number are skipped. The number is an optional sign, digits with at most one decimal point,
;; and an optional exponent: E, an optional sign and one or two digits. AFP stops at the first character that can't
;; continue the number. Only the first nine significant digits count; later ones are dropped, not rounded. An E that
;; no exponent follows isn't part of the number.
;;
;; The manual doesn't say so, but CIX isn't restored when the text doesn't start a number: it's left past the characters
;; tried. And when the exponent comes to zero once the dropped digits are counted (as in 1E0), CIX is left on the E,
;; though the number is right.
;; In: INBUFF = the text, CIX = the index in it of the number's first character, or of spaces before it
;; Out: FR0 = the number, CIX = the index of the first character after the number, carry = clear
;; Errors: carry = set if the text after the spaces doesn't start a number, or the number is too large
;; Uses: A, X, Y, FRE, FRX, EEXP, NSIGN, ESIGN, FCHRFLG, DIGRT
;; See: <FASC>, <IFP>
AFP = $D800

;; the first of the two bytes that mark a device's ROM, $80
PARALLEL_ID = $D803

;; a JMP to the device's SIO routine, which returns carry set when it took the call
PARALLEL_SIO = $D805

;; a JMP to the device's interrupt routine
PARALLEL_INTERRUPT = $D808

;; the second of the bytes that mark a device's ROM, $91
PARALLEL_ID_2 = $D80B

;; the device's CIO routines, addresses less 1, as a handler's table
PARALLEL_VECTORS = $D80D

AFP_NEXT_CHARACTER = $D818

;; a JMP to the device's initialization
PARALLEL_DEVICE_INIT = $D819

AFP_FIRST_CHARACTER = $D81C

AFP_EXTRA_DIGIT = $D837

AFP_EXTRA_DONE = $D83E

AFP_NOT_NUMBER = $D841

AFP_NOT_DIGIT = $D842

AFP_SIGN = $D856

AFP_POINT = $D85A

AFP_EXPONENT = $D863

AFP_EXPONENT_DIGITS = $D86C

AFP_EXPONENT_SIGN = $D88E

AFP_ADD_EXPONENT = $D89B

AFP_EXPONENT_SIGN_CHARACTER = $D8A3

AFP_EXPONENT_AFTER_SIGN = $D8AD

AFP_NO_EXPONENT = $D8B2

AFP_END = $D8B6

AFP_HALVE_EXPONENT = $D8C3

AFP_SET_EXPONENT = $D8CE

AFP_POSITIVE = $D8E4

AFP_DONE = $D8E5

;; Writes FR0 as text in LBUFF, the OS User's Manual's floating point to ASCII conversion.
;;
;; Numbers from 0.01 up to below 10^10 are written plainly (123.45, 0.05); others in E notation with a sign and two
;; exponent digits (1.5E+12, 2.5E-05). Trailing zeros after the point, and the point when nothing follows it, are
;; left out, except that E notation keeps a point and a zero after a single digit that was the first byte's tens
;; digit, at an odd power of ten (2.0E-05, but 1E-06). A negative number starts with a minus sign, and zero is a
;; single 0. The text can start just before LBUFF, at LBPR1 or LBPR2.
;; In: FR0 = the number
;; Out: INBUFF = the text's first character, its last character having bit 7 set (no end of line follows)
;; Uses: A, X, Y, CIX, EEXP, ZTEMP4, LBPR1, LBPR2, LBUFF
;; Keeps: FR0
;; See: <AFP>
FASC = $D8E6

FASC_FRACTION = $D914

FASC_ZERO = $D91A

FASC_E_NOTATION = $D920

FASC_NEXT_POWER = $D94C

FASC_WRITE_EXPONENT = $D94F

FASC_PLUS = $D969

FASC_EXPONENT_SIGN = $D96B

FASC_TENS = $D972

FASC_UNITS = $D97A

FASC_SKIP_ZERO = $D988

FASC_SIGN = $D99C

FASC_DONE = $D9A9

;; Turns an unsigned 16-bit integer into a number, the OS User's Manual's integer to floating point conversion.
;;
;; The integer's bits are shifted, high bit first, into a BCD integer in FR0+1..FR0+3 that doubles at each bit.
;; In: FR0/FR0+1 = the integer, 0-65535
;; Out: FR0 = the number, carry = clear
;; Uses: A, X, Y, FRE, ZTEMP4
;; See: <FPI>, <AFP>
IFP = $D9AA

IFP_BIT = $D9B8

IFP_DOUBLE = $D9BE

;; Rounds a number to an unsigned 16-bit integer, the OS User's Manual's floating point to integer conversion.
;;
;; The digits before the point are gathered one by one into ZTEMP4, high byte first, and the first digit after them
;; rounds. Two cases differ from the manual: 65535.5 up to below 65536 gives 0 without an error, since the
;; rounding's carry is lost; and a number below 0.01 rounds by its first digit, so 0.005 gives 1.
;; In: FR0 = the number
;; Out: FR0/FR0+1 = the integer, carry = clear
;; Errors: carry = set if the number is negative or 65536 or more
;; Uses: A, X, Y, FR0, FRX, ZTEMP1, ZTEMP3, ZTEMP4
;; See: <IFP>, <FASC>
FPI = $D9D2

FPI_DIGIT = $D9EA

FPI_ROUND = $DA24

FPI_RESULT = $DA38

FPI_ERROR = $DA42

;; Clears FR0, making it zero.
;;
;; It loads FR0's address and falls into <ZF1>.
;; Out: FR0 = 0, A = 0, X = FR0+6, Y = 0, zero = set
;; Keeps: carry
;; See: <ZF1>
ZFR0 = $DA44

;; Clears the floating point number at X in zero page, making it zero.
;; In: X = the number's address in zero page
;; Out: the six bytes at X = 0, A = 0, X = past the number, Y = 0, zero = set
;; Keeps: carry
;; See: <ZFR0>, <FP_CLEAR_BYTES>
ZF1 = $DA46

;; Clears a run of bytes in zero page.
;; In: X = the first byte's address, Y = how many bytes (1-256, 0 for 256)
;; Out: the bytes = 0, A = 0, X = past the last byte, Y = 0, zero = set
;; Keeps: carry
FP_CLEAR_BYTES = $DA48

FP_CLEAR_BYTES_LOOP = $DA4A

;; Points INBUFF at LBUFF, where FASC writes its text.
;; Out: INBUFF = LBUFF
;; Uses: A
;; Keeps: X, Y
FP_SET_INBUFF_LBUFF = $DA51

;; Doubles the 16-bit number in ZTEMP4, stored high byte first, for FPI.
;; In: ZTEMP4 = the high byte, ZTEMP4+1 = the low byte
;; Out: ZTEMP4 = doubled, carry = set when it overflowed
;; Keeps: A, X, Y
FP_DOUBLE_ZTEMP4 = $DA5A

;; Subtracts FR1 from FR0.
;;
;; It turns FR1's sign over and falls into <FADD>.
;; In: FR0 = the number to subtract from, FR1 = the number to subtract
;; Out: FR0 = FR0 - FR1, carry = clear when the result is in range
;; Errors: carry = set when the result is out of range (1E98 or more)
;; Uses: A, X, Y, FR1, FRE, ZTEMP3, ZTEMP4
;; See: <FADD>
FSUB = $DA60

;; Adds FR1 to FR0.
;;
;; The larger number goes to FR0 (the two swap when FR1's exponent is larger), and FR1's mantissa shifts right by
;; the difference in exponents to line its digits up; when they differ by five or more, FR1 is too small to matter
;; and FR0 is the result. Numbers of the same sign then add, a carry out shifting the sum a byte right; numbers of
;; different signs subtract, a borrow meaning FR1 was larger, so the difference is negated and its sign turned over.
;; <FP_NORMALIZE> then normalizes the result and checks its range. The digits shifted out of FR1 are dropped, not
;; rounded.
;; In: FR0, FR1 = the numbers to add
;; Out: FR0 = FR0 + FR1, carry = clear when the result is in range
;; Errors: carry = set when the result is out of range (1E98 or more)
;; Uses: A, X, Y, FR1 (shifted, or swapped with FR0), FRE, ZTEMP3, ZTEMP4
;; See: <FSUB>
FADD = $DA66

FADD_SWAP = $DA77

FADD_ALIGN = $DA85

FADD_ALIGNED = $DA8E

FADD_ADD = $DA98

FADD_NORMALIZE = $DAA4

FADD_CARRY = $DAA7

FADD_SUBTRACT = $DAB3

FADD_SUBTRACT_LOOP = $DAB6

FADD_NEGATE = $DAC5

FADD_NEGATE_LOOP = $DACE

;; Multiplies FR0 by FR1.
;;
;; The product builds up in the twelve bytes of FR0 and FRE, with FR0's mantissa in FRE: for each of its five bytes,
;; from the last, FR1 is added as many times as the byte's low digit and ten times FR1 (in FR2) as many times as its
;; high digit, then the twelve bytes shift a byte right, dropping the byte just used. <FP_NORMALIZE_FRE> then
;; normalizes the product, dropping the digits beyond ten.
;;
;; An exponent that does not fit in seven bits is an error even when the product is tiny, so a product below about
;; 1E-130 gives carry set rather than zero; one between that and 1E-98 becomes zero.
;; In: FR0, FR1 = the numbers to multiply
;; Out: FR0 = FR0 * FR1, carry = clear when the result is in range
;; Errors: carry = set when the result is out of range
;; Uses: A, X, Y, FR1 (its exponent byte cleared; on overflow only its sign bit), FR2, FRE, FRX, EEXP, NSIGN, ZTEMP1,
;;   ZTEMP4
;; See: <FDIV>
FMUL = $DADB

FMUL_BYTE = $DAF1

FMUL_LOW_DIGIT = $DAF7

FMUL_HIGH = $DB01

FMUL_HIGH_DIGIT = $DB09

FMUL_NEXT_BYTE = $DB13

FMUL_DONE = $DB1A

FMUL_ZERO = $DB21

FMUL_OK = $DB24

FMUL_ERROR = $DB26

;; Divides FR0 by FR1.
;;
;; The dividend's mantissa goes to FRE and the quotient builds up in FR0, a byte at a time in FR0+5: ten times the
;; divisor (in FR2) is subtracted from FRE until it borrows, counting the high digit, then the divisor itself,
;; counting the low digit, each borrow added back. FR0 and FRE then shift a byte left together for the next byte.
;; After six bytes <FP_NORMALIZE_FRE> normalizes the quotient, dropping the digits beyond ten.
;;
;; As in <FMUL>, an exponent that does not fit in seven bits is an error even when the quotient is tiny.
;; In: FR0 = the dividend, FR1 = the divisor
;; Out: FR0 = FR0 / FR1, carry = clear when the result is in range
;; Errors: carry = set when FR1 is zero or the result is out of range
;; Uses: A, X, Y, FR1 (its exponent byte cleared; on overflow only its sign bit), FR2, FRE, FRX, EEXP, NSIGN, ZTEMP1,
;;   ZTEMP4
;; See: <FMUL>
FDIV = $DB28

FDIV_NEXT_BYTE = $DB43

FDIV_SHIFT = $DB45

FDIV_HIGH_DIGIT = $DB4E

FDIV_SUBTRACT_FR2 = $DB52

FDIV_LOW = $DB65

FDIV_LOW_DIGIT = $DB70

FDIV_SUBTRACT_FR1 = $DB74

FDIV_BYTE_DONE = $DB87

;; Reads AFP's next character from INBUFF at CIX, as a digit's value when it is one.
;; In: INBUFF = the text, CIX = the character's index
;; Out: A = the digit's value (carry clear) or the character (carry set), CIX = Y = past the character
;; Entry: FP_READ_CHARACTER_ADVANCE = only advances CIX, to Y + 1
;; Keeps: X
FP_READ_CHARACTER = $DB94

FP_READ_CHARACTER_ADVANCE = $DB9D

;; Skips the spaces in INBUFF at CIX.
;; In: INBUFF = the text, CIX = where to start
;; Out: Y, CIX = the first character that is not a space
;; Uses: A
;; Keeps: X
FP_SKIP_SPACES = $DBA1

FP_SKIP_SPACES_LOOP = $DBA5

FP_SKIP_SPACES_DONE = $DBAC

;; Tells whether the character in INBUFF at CIX is a digit.
;; In: INBUFF = the text, CIX = the character's index
;; Out: carry = clear for a digit, A = the digit's value (when a digit), Y = CIX
;; Keeps: X
FP_TEST_DIGIT = $DBAF

;; Tells whether the text in INBUFF at CIX starts a number, for AFP.
;;
;; A number starts with a digit, a point and a digit, or a sign followed by either. When it does, CIX is put back;
;; when it doesn't, CIX is left past the characters looked at.
;; In: INBUFF = the text, CIX = where it starts
;; Out: carry = clear when a number starts there, CIX = unchanged when it does
;; Uses: A, Y
;; Keeps: X
FP_CHECK_NUMBER = $DBBB

FP_CHECK_NUMBER_NO = $DBCF

FP_CHECK_NUMBER_NOT_DIGIT = $DBD0

FP_CHECK_NUMBER_SIGN = $DBD2

FP_CHECK_NUMBER_POINT = $DBDB

FP_CHECK_NUMBER_YES = $DBE2

;; Shifts FR2's mantissa a digit left, for FR1 times ten in <FP_MUL_DIV_SETUP>.
;; In: FR2 = the number
;; Out: FR2+1..FR2+5 = shifted, a 0 coming in last, FRX = the digit shifted out in its low four bits
;; Uses: X, Y
;; Keeps: A
FP_SHIFT_FR2_DIGIT = $DBE7

;; Shifts FR0's mantissa a digit left.
;; In: FR0 = the number
;; Out: FR0+1..FR0+5 = shifted, a 0 coming in last, FRX = the digit shifted out in its low four bits
;; Entry: FP_SHIFT_DIGIT = shifts the five bytes at X
;; Uses: X, Y
;; Keeps: A
FP_SHIFT_FR0_DIGIT = $DBEB

FP_SHIFT_DIGIT = $DBED

FP_SHIFT_DIGIT_LOOP = $DBEF

;; Normalizes FR0 and checks its range: every operation's result passes through here.
;;
;; It clears FRE's first byte and joins <FP_NORMALIZE_FRE>. FADD's results come here, with no digits beyond FR0.
;; In: FR0 = the result
;; Out: FR0 = normalized, or 0, carry = clear when in range
;; Errors: carry = set when FR0 is 1E98 or more
;; Entry: FP_NORMALIZE_FRE = normalizes FR0 with FRE's first byte as its next two digits
;; Uses: A, X, Y, FRE
FP_NORMALIZE = $DC00

FP_NORMALIZE_FRE = $DC04

FP_NORMALIZE_BYTE = $DC0A

FP_NORMALIZE_SHIFT = $DC10

FP_NORMALIZE_RANGE = $DC28

FP_NORMALIZE_SMALL = $DC31

FP_NORMALIZE_OK = $DC38

;; Shifts FR0's mantissa right by whole bytes, raising its exponent to match.
;; In: A = how many bytes (1-255)
;; Out: FR0 = shifted, zeros coming in first, the bytes shifted out dropped
;; Uses: A, X, Y, ZTEMP3, ZTEMP4
;; See: <FP_SHIFT_FR1_RIGHT>
FP_SHIFT_FR0_RIGHT = $DC3A

;; Shifts FR1's mantissa right by whole bytes, raising its exponent to match, to line it up with FR0's in FADD.
;; In: A = how many bytes (1-255)
;; Out: FR1 = shifted, zeros coming in first, the bytes shifted out dropped
;; Entry: FP_SHIFT_RIGHT = shifts the number at X in zero page
;; Uses: A, X, Y, ZTEMP3, ZTEMP4
FP_SHIFT_FR1_RIGHT = $DC3E

FP_SHIFT_RIGHT = $DC40

FP_SHIFT_RIGHT_LOOP = $DC46

FP_SHIFT_RIGHT_BYTE = $DC48

;; Shifts the twelve bytes of FR0 and FRE a byte right, for FMUL and FDIV.
;; In: FR0, FRE = the product or quotient
;; Out: FR0..FRE+5 = shifted, FR0 = 0, the last byte of FRE dropped
;; Uses: A, X
;; Keeps: Y
FP_SHIFT_PRODUCT_RIGHT = $DC62

FP_SHIFT_PRODUCT_RIGHT_LOOP = $DC64

;; Writes FR0's ten digits to LBUFF as text, with a decimal point among them, for FASC.
;;
;; The digits are left unchanged: FASC trims and marks them afterwards. Once the point is written, ZTEMP4 counts on
;; down from the point's character code, so it is never written again.
;; In: FR0 = the number, A = how many mantissa bytes (digit pairs) come before the point (0-5)
;; Out: LBUFF = the ten digits and the point, Y = 11, X = 5
;; Uses: A, ZTEMP4
;; See: <FP_FIND_LAST_DIGIT>
FP_WRITE_DIGITS = $DC70

FP_WRITE_DIGITS_LOOP = $DC76

;; Writes the decimal point to LBUFF at Y when its time has come, for <FP_WRITE_DIGITS>.
;; In: ZTEMP4 = 0 when the point is due, Y = where to write it
;; Out: A = ZTEMP4, or the point when written, Y = past it when written
;; Keeps: X
FP_WRITE_POINT = $DC93

FP_WRITE_POINT_DONE = $DC9C

;; Writes a digit to LBUFF at Y as its character.
;; In: A = the digit (0-9), Y = where to write it
;; Out: Y = past it, A = the character
;; Keeps: X
FP_WRITE_DIGIT = $DC9D

;; Writes a character to LBUFF at Y.
;; In: A = the character, Y = where to write it
;; Out: Y = past it
;; Keeps: A, X
FP_WRITE_CHARACTER = $DC9F

;; Finds the last character of FASC's number in LBUFF, ignoring trailing zeros and a point with nothing after it.
;;
;; It looks back from index 10, the last of <FP_WRITE_DIGITS>' eleven characters. A point found first means every
;; digit after it was a zero, and the digit before it is the last.
;; In: LBUFF = the digits and point <FP_WRITE_DIGITS> wrote
;; Out: X = the last character's index, A = that character
;; Keeps: Y
FP_FIND_LAST_DIGIT = $DCA4

FP_FIND_LAST_DIGIT_LOOP = $DCA6

FP_FIND_LAST_DIGIT_POINT = $DCB4

FP_FIND_LAST_DIGIT_DONE = $DCB8

;; Takes FR0's first digit off, shifting the rest up a digit, for FPI to read the integer part a digit at a time.
;; In: FR0 = the number
;; Out: A = the digit taken, FR0+1..FR0+5 = shifted a digit left
;; Uses: X, Y, FRX
;; See: <FP_SHIFT_FR0_DIGIT>
FP_TAKE_FR0_DIGIT = $DCB9

;; Moves INBUFF back a byte, for FASC to put a character before its text.
;; In: INBUFF = the pointer
;; Out: INBUFF = one less
;; Uses: A
;; Keeps: X, Y
FP_DECREMENT_INBUFF = $DCC1

;; Works out the sign of FMUL's or FDIV's result and strips FR1's.
;; In: FR0, FR1 = the operands
;; Out: NSIGN = the result's sign in bit 7, FR1 = without its sign, A = FR0's exponent without its sign
;; Keeps: X, Y
FP_MUL_DIV_SIGN = $DCCF

;; Sets FMUL and FDIV up: the result's exponent, the operands' mantissas, and FR1 times ten.
;;
;; The mantissas become twelve-digit numbers in six bytes, their exponent bytes cleared, for the six-byte BCD
;; additions and subtractions: FR0's goes to FRE, FR1's stays, and ten times it goes to FR2.
;; In: A = the result's exponent without its sign, NSIGN = its sign, FR0, FR1 = the operands
;; Out: EEXP = the result's exponent byte, FRE = FR0's mantissa, FR1 = its mantissa, FR2 = ten times FR1,
;;   FR0 = 0, ZTEMP1 = 5
;; Uses: A, X, Y, FRX
FP_MUL_DIV_SETUP = $DCE0

;; Adds FR1 to FR0 as six-byte BCD numbers, for FMUL.
;; In: FR0, FR1 = the numbers
;; Out: FR0 = FR0 + FR1
;; Uses: A, X, Y, ZTEMP4
FP_ADD_FR1_TO_FR0 = $DD01

;; Adds FR2 to FR0 as six-byte BCD numbers, for FMUL.
;; In: FR0, FR2 = the numbers
;; Out: FR0 = FR0 + FR2
;; Uses: A, X, Y, ZTEMP4
FP_ADD_FR2_TO_FR0 = $DD05

;; Adds FR1 to FRE as six-byte BCD numbers, for FDIV.
;; In: FRE, FR1 = the numbers
;; Out: FRE = FRE + FR1
;; Entry: FP_ADD_FR1 = adds FR1 to the six bytes ending at X
;; Uses: A, X, Y, ZTEMP4
FP_ADD_FR1_TO_FRE = $DD09

FP_ADD_FR1 = $DD0B

;; Adds FR2 to FRE as six-byte BCD numbers, for FDIV.
;;
;; The addition runs in decimal mode, from the last byte to the first, and drops a carry out of the first.
;; In: FRE, FR2 = the numbers
;; Out: FRE = FRE + FR2
;; Entry: FP_ADD_FR2 = adds FR2 to the six bytes ending at X, FP_ADD_NUMBERS = adds the six bytes ending at Y to
;;   the six bytes ending at X
;; Uses: A, X, Y, ZTEMP4
FP_ADD_FR2_TO_FRE = $DD0F

FP_ADD_FR2 = $DD11

FP_ADD_NUMBERS = $DD13

FP_ADD_NUMBERS_LOOP = $DD19

;; Copies FR1 to FR2.
;; Out: FR2 = FR1, Y = $FF
;; Uses: A
;; Keeps: X
FP_COPY_FR1_TO_FR2 = $DD28

FP_COPY_FR1_TO_FR2_LOOP = $DD2A

;; Copies FR0 to FRE.
;; Out: FRE = FR0, Y = $FF
;; Uses: A
;; Keeps: X
FP_COPY_FR0_TO_FRE = $DD34

FP_COPY_FR0_TO_FRE_LOOP = $DD36

;; Evaluates a polynomial in FR0, from a table of coefficients highest power first.
;;
;; Works by Horner's rule, P(Z) = (...(A(n)*Z + A(n-1))*Z + ... + A(1))*Z + A(0), keeping Z in PLYARG and counting
;; the coefficients in ESIGN. It also uses whatever <FMUL> and <FADD> use. The manual's calling sequence; with one
;; coefficient it returns carry as it found it, and A = 0 counts as 256 coefficients.
;; In: FR0 = Z, X = the table's address, low byte, Y = its high byte, A = the number of coefficients
;; Out: FR0 = the polynomial's value, carry = set on overflow
;; Uses: A, X, Y, FR1, ESIGN, FPTR2, FLPTR, PLYARG
;; Errors: carry = set when a multiply or add is out of range
;; See: <FLD0R>, <FMUL>, <FADD>, <EXP_COEFFICIENTS>, <LOG_COEFFICIENTS>, <ATN_COEFFICIENTS>
PLYEVL = $DD40

PLYEVL_LOOP = $DD5B

PLYEVL_ADD = $DD6F

PLYEVL_DONE = $DD88

;; Loads FR0 from the floating point number at X/Y.
;; In: X = the number's address, low byte, Y = its high byte
;; Out: FR0 = the number, FLPTR = its address, Y = $FF, negative = set
;; Uses: A
;; Keeps: X, carry
;; Entry: FLD0P = takes the address from FLPTR
;; See: <FLD1R>, <FST0R>
FLD0R = $DD89

;; Loads FR0 from the floating point number FLPTR points to.
;; In: FLPTR = the number's address
;; Out: FR0 = the number, Y = $FF, negative = set
;; Uses: A
;; Keeps: X, carry
;; See: <FLD0R>
FLD0P = $DD8D

FLD0P_LOOP = $DD8F

;; Loads FR1 from the floating point number at X/Y.
;; In: X = the number's address, low byte, Y = its high byte
;; Out: FR1 = the number, FLPTR = its address, Y = $FF, negative = set
;; Uses: A
;; Keeps: X, carry
;; Entry: FLD1P = takes the address from FLPTR
;; See: <FLD0R>, <FMOVE>
FLD1R = $DD98

;; Loads FR1 from the floating point number FLPTR points to.
;; In: FLPTR = the number's address
;; Out: FR1 = the number, Y = $FF, negative = set
;; Uses: A
;; Keeps: X, carry
;; See: <FLD1R>
FLD1P = $DD9C

FLD1P_LOOP = $DD9E

;; Stores FR0 at X/Y.
;; In: FR0 = the number, X = where it goes, low byte, Y = the high byte
;; Out: FLPTR = the address, Y = $FF, negative = set
;; Uses: A
;; Keeps: X, carry
;; Entry: FST0P = takes the address from FLPTR
;; See: <FLD0R>
FST0R = $DDA7

;; Stores FR0 where FLPTR points.
;; In: FR0 = the number, FLPTR = where it goes
;; Out: Y = $FF, negative = set
;; Uses: A
;; Keeps: X, carry
;; See: <FST0R>
FST0P = $DDAB

FST0P_LOOP = $DDAD

;; Copies FR0 to FR1.
;; In: FR0 = the number
;; Out: FR1 = the number, X = $FF, negative = set
;; Uses: A
;; Keeps: Y, carry, FR0
;; See: <FLD1R>
FMOVE = $DDB6

FMOVE_LOOP = $DDB8

;; Raises e to the power in FR0.
;;
;; Multiplies by log10(e) and goes on into <EXP10>, as e^X = 10^(X * log10(e)).
;; In: FR0 = the power, X
;; Out: FR0 = e^X, carry = set on overflow
;; Uses: A, X, Y, FR1, DIGRT, FCHRFLG, ESIGN, FPTR2, FLPTR, PLYARG, FPSCR
;; Errors: carry = set when the result is out of range
;; See: <EXP10>, <LOG>
EXP = $DDC0

;; Raises 10 to the power in FR0.
;;
;; Splits |X| into an integer I, which <FPI> rounds to the nearest, and a fraction F = |X| - I (from -0.5 to 0.5),
;; or takes I = 0 and F = |X| when |X| is below 1. 10^F is the square of <EXP_COEFFICIENTS>' polynomial, which
;; approximates 10^(F/2); 10^I is a number made with I/2 as its power of 100 and a mantissa of 1 or 10. A negative X
;; then takes the reciprocal. It also uses whatever the arithmetic routines use.
;;
;; A result too large for the format, from X about 98 up, is reported as an overflow, and so is X from about -128
;; down, whose power of 100 overflows. A result too small, from X about -99 to -127, comes back as 0 without an
;; error, since the reciprocal is taken last; but from about -126 to -126.5 and -127 to -127.5, where 10^F * 10^I
;; overflows unchecked, it comes back as a wrong number below 1 (-126.2 gives 0.631). FPI's failure isn't checked
;; either: from 65536 up, a negative X can come back as a wrong, tiny number without an error (-65536 and -100000 do).
;; In: FR0 = the power, X
;; Out: FR0 = 10^X, carry = set on overflow
;; Uses: A, X, Y, FR1, DIGRT, FCHRFLG, ESIGN, FPTR2, FLPTR, PLYARG, FPSCR
;; Errors: carry = set when the result is out of range
;; See: <EXP>, <LOG10>
EXP10 = $DDCC

EXP10_FRACTION = $DE03

EXP10_MANTISSA = $DE20

EXP10_CLEAR = $DE26

EXP10_SIGN = $DE39

EXP10_DONE = $DE4A

EXP10_OVERFLOW = $DE4B

;; The coefficients of 10^(F/2) for F from -0.5 to 1, highest power first, for <EXP10>, which squares the result.
;; See: <EXP10>, <PLYEVL>
EXP_COEFFICIENTS = $DE4D

;; log10(e), 0.4342944819, which turns a power of e into a power of 10 and a common logarithm into a natural one.
;; See: <EXP>, <LOG>
FP_LOG10_E = $DE89

;; 1.0, which <EXP10> divides to take a reciprocal.
;; See: <EXP10>
FP_ONE = $DE8F

;; Gives (x - c) / (x + c), for x in FR0 and the constant c at X/Y.
;;
;; <LOG> uses it with sqrt(10). Atari BASIC's ATN uses it with the last of <ATN_COEFFICIENTS>, 0.9999999999, for
;; about (x - 1) / (x + 1), which brings an arctangent's argument below 1, to go with <FP_PI_OVER_4>. The add's and
;; subtract's errors are not checked.
;; In: FR0 = x, X = c's address, low byte, Y = its high byte
;; Out: FR0 = (x - c) / (x + c), carry = set when the divide is out of range
;; Uses: A, X, Y, FR1, FPTR2, FLPTR, PLYARG, FPSCR
;; See: <LOG>
FP_DIFFERENCE_OVER_SUM = $DE95

;; Takes the natural logarithm of FR0.
;;
;; Takes the common logarithm, as <LOG10> describes, and divides it by log10(e).
;; In: FR0 = the number
;; Out: FR0 = its natural logarithm, carry = set for a negative number, and on the XL for 0
;; Uses: A, X, Y, FR1, DIGRT, FCHRFLG, ESIGN, FPTR2, FLPTR, PLYARG, FPSCR
;; Errors: carry = set for a negative number, and on the XL for 0
;; See: <LOG10>, <EXP>
LOG = $DECD

;; Takes the common (base 10) logarithm of FR0.
;;
;; Divides the number Z by 10^Y, the largest power of 10 not above it, leaving F from 1 to 10. With t = (F - sqrt(10))
;; / (F + sqrt(10)), log10(F) = 0.5 + t * P(t^2), where P is <LOG_COEFFICIENTS>' polynomial, and log10(Z) = Y +
;; log10(F). It also uses whatever the arithmetic routines use.
;;
;; As the manual says, zero is no error: it gives about -129.5. In the XL's OS it is an error. Unlike the manual, the
;; code never reports an overflow; it returns carry clear for any number it takes, whatever the arithmetic reported.
;; In: FR0 = the number
;; Out: FR0 = its common logarithm, carry = set for a negative number, and on the XL for 0
;; Uses: A, X, Y, FR1, DIGRT, FCHRFLG, ESIGN, FPTR2, FLPTR, PLYARG, FPSCR
;; Errors: carry = set for a negative number, and on the XL for 0
;; See: <LOG>, <EXP10>
LOG10 = $DED1

LOG_COMMON = $DED3

LOG_FAILED = $DEDE

LOG_SCALE = $DEE0

LOG_ODD_POWER = $DEEF

LOG_POWER_MANTISSA = $DEF3

LOG_CLEAR = $DEF9

LOG_POWER = $DF46

LOG_ADD_POWER = $DF53

LOG_DONE = $DF64

;; sqrt(10), 3.16227766, the middle of <LOG10>'s range of F, 1 to 10.
;; See: <LOG10>
FP_SQRT10 = $DF66

;; 0.5, log10(sqrt(10)), which <LOG10> adds to its polynomial's value.
;; See: <LOG10>
FP_HALF = $DF6C

;; The coefficients of P, where log10(F) = 0.5 + t * P(t^2) and t = (F - sqrt(10)) / (F + sqrt(10)), for F from 1 to
;; 10, highest power first.
;; See: <LOG10>, <PLYEVL>
LOG_COEFFICIENTS = $DF72

;; The coefficients of P, where atan(x) = x * P(x^2) for x from -1 to 1, highest power first.
;;
;; The package never reads them; Atari BASIC reads them by address for its ATN. The last is 0.9999999999, as in
;; <EXP_COEFFICIENTS>, and BASIC also uses it as the c of <FP_DIFFERENCE_OVER_SUM>, so an argument beyond 1 is
;; brought below it with (x - c) / (x + c), adding <FP_PI_OVER_4>.
;; See: <PLYEVL>, <FP_PI_OVER_4>, <FP_DIFFERENCE_OVER_SUM>
ATN_COEFFICIENTS = $DFAE

;; pi/4, 0.7853981634, atan(1), for an arctangent of an argument beyond 1; the package never reads it.
;; See: <ATN_COEFFICIENTS>
FP_PI_OVER_4 = $DFF0

;; The start of the logarithm of a positive number, moved here to make room for the test for 0.
;; See: <LOG_COMMON>
LOG_POSITIVE = $DFF6

;; The character set, whose page the editor's open stores in CHBAS. Each GLYPH's comment gives its ATASCII code.
DISPLAY_CHARACTER_SET = $E000

;; The screen editor's (E:) vector table, which HATABS lists for E:.
;;
;; Its GET BYTE reads a logical line from the keyboard, echoing it; its PUT BYTE writes through the display; and its
;; SPECIAL does nothing, so CIO returns FNCNOT for it. Its CLOSE turns fine scrolling off, but not in the 1200XL's
;; revision 10. The start-up code calls the initialization through EDITRV+HANDLER_INIT, as it does every handler's.
;; See: <HATABS>, <EDITOR_INIT>
EDITRV = $E400

;; The display handler's (S:) vector table, which HATABS lists for S:.
;;
;; OPEN sets up a graphics mode from ICAX1 and ICAX2, GET BYTE and PUT BYTE read and plot at the cursor, and SPECIAL
;; runs DRAWTO ($11) and FILL ($12). It shares the screen editor's initialization and CLOSE.
;; See: <HATABS>, <SCREEN_SPECIAL>
SCRENV = $E410

;; The keyboard handler's (K:) vector table, which HATABS lists for K:.
;;
;; Only GET BYTE does anything: OPEN, CLOSE and STATUS share the screen editor's routine, which returns the display
;; handler's status, and PUT BYTE and SPECIAL return at once, so CIO reports FNCNOT for them.
;; See: <HATABS>, <KEYBOARD_GET>
KEYBDV = $E420

;; The printer handler's (P:) vector table, which HATABS lists for P:.
;;
;; GET BYTE and SPECIAL return at once, so CIO reports FNCNOT for them.
;; See: <HATABS>, <PRINTER_INIT>
PRINTV = $E430

;; The cassette handler's (C:) vector table, which HATABS lists for C:.
;;
;; SPECIAL returns at once, so CIO reports FNCNOT for it.
;; See: <HATABS>, <CASSETTE_INIT>
CASETV = $E440

;; Initializes the disk handler (an OS-internal vector).
;; See: <DISK_INIT>
DISKIV = $E450

;; Reads or writes a disk sector, or gets a drive's status, as the device control block says.
;; See: <DISK_HANDLER>, <DDEVIC>
DSKINV = $E453

;; CIO's entry: carries out the command in the IOCB that X selects.
;; See: <CIO_MAIN>
CIOV = $E456

;; SIO's entry: carries out the serial bus operation the device control block describes, or a parallel device's, except
;; on the 1200XL.
;; See: `PARALLEL_SIO_ENTRY`, <SIO_MAIN>, <DDEVIC>
SIOV = $E459

;; Sets a system timer, or the vertical blank vectors, so that no vertical blank sees half of the value.
;; See: <SET_VBLANK_VECTOR>
SETVBV = $E45C

;; The vertical blank's first stage, which VVBLKI points to by default; a program's own VVBLKI routine jumps here when
;; it is done.
;; See: <SYSTEM_VBLANK>, <VVBLKI>
SYSVBV = $E45F

;; The vertical blank's exit, which VVBLKD points to by default; a program's own VVBLKD routine jumps here when it is
;; done.
;; See: <EXIT_VBLANK>, <VVBLKD>
XITVBV = $E462

;; Initializes SIO (an OS-internal vector).
;; See: <SIO_INIT>
SIOINV = $E465

;; Enables POKEY's serial output interrupts to send (an OS-internal vector).
;; See: <SIO_SEND_ENABLE>
SENDEV = $E468

;; Turns on the vertical blank's NMI and notes whether a cartridge is in (an OS-internal vector).
;; See: <INIT_INTERRUPTS>
INTINV = $E46B

;; Initializes CIO, marking every IOCB closed (an OS-internal vector).
;; See: <CIO_INIT>
CIOINV = $E46E

;; What the machine does with nothing to run: the self-test, or the 1200XL's logo, where the 400 and 800 had the
;; blackboard mode.
;; See: <POWER_UP_DISPLAY>, <DOSVEC>
BLKBDV = $E471

;; The warm start, as SYSTEM RESET does.
;; See: <WARM_START>
WARMSV = $E474

;; The cold start, as at power-up, which programs jump to to start the machine again.
;; See: <COLD_START>
COLDSV = $E477

;; Reads a block from the cassette (an OS-internal vector).
;; See: <CASSETTE_READ_BLOCK>
RBLOKV = $E47A

;; Opens the cassette for reading (an OS-internal vector), as the cassette boot does.
;; See: <CASSETTE_OPEN_READ>
CSOPIV = $E47D

;; Starts what the machine shows with nothing to run, the self-test, or on the 1200XL its logo. DOSVEC points at the
;; routine itself.
;; See: <POWER_UP_DISPLAY>
PUPDIV = $E480

;; Starts the self-test, with its ROM already at $5000, as `SELF_TEST` or the 1200XL's `SHOW_LOGO` leaves it.
;; See: <SELF_TEST_START>
SLFTSV = $E483

;; Adds a device's letter and its handler's table to HATABS.
;; See: <HANDLER_NAME_ENTER>
PENTV = $E486

;; Takes a loaded handler off the chain.
;; See: <HANDLER_REMOVE>
PHUNLV = $E489

;; Puts a loaded handler on the chain, and starts it.
;; See: <HANDLER_ADD_AT>
PHINIV = $E48C

;; The parallel bus's generic CIO handler's vector table, for a device's initialization to list in HATABS.
;; See: <PARALLEL_HANDLER>
GPDVV = $E48F

;; The JMP of the generic handler's table, to the parallel bus's initialization, which the start-up calls here.
;; See: <PARALLEL_INIT>
PARALLEL_INIT_ENTRY = $E49B

;; The lengths of the texts in <SELF_TEST_TEXT>, by number.
SELF_TEST_TEXT_LENGTHS = $E49E

;; The places of the texts in <SELF_TEST_TEXT>, by number, from the top of the screen.
SELF_TEST_TEXT_POSITIONS = $E4A8

;; Initializes CIO: marks all eight IOCBs closed, with their put-byte vectors at <CIO_PUT_NOT_OPEN>.
;; Uses: A, X
;; See: <CIOINV>
CIO_INIT = $E4C1

CIO_INIT_LOOP = $E4C3

;; A closed IOCB's put-byte routine, which ICPTL/ICPTH point to (less 1): it fails with NOTOPN.
;; Out: Y = NOTOPN
CIO_PUT_NOT_OPEN = $E4DC

;; Carries out the command in an IOCB: CIOV's routine.
;;
;; It copies the IOCB to the zero-page IOCB, dispatches on the command through <CIO_COMMAND_OFFSETS>, and copies the
;; zero-page IOCB back, with the buffer address as it was and the buffer length set to the number of bytes moved.
;; Commands below COPN fail with NVALID, and those from <CIO_FIRST_SPECIAL> up go to the handler's SPECIAL routine.
;; GET and PUT with a buffer length of 0 move the single byte in A.
;; In: A = the byte for a single-byte PUT, X = the IOCB's number times 16, ICCOM,X.. = the IOCB
;; Out: A = the byte from a single-byte GET, Y = the status, negative = set on error
;; Uses: ICHIDZ..ICAX2Z, ICCOMT, ICSPRZ, ICIDNO, CIOCHR
;; Keeps: X
;; Errors: Y = BADIOC for an invalid IOCB number, NVALID, PRVOPN, NONDEV, NOTOPN, WRONLY, RDONLY, TRNRCD, or the
;;   handler's status
;; See: <CIOV>, <ICHID>, <HATABS>
CIO_MAIN = $E4DF

CIO_BAD_IOCB = $E4EC

CIO_MAIN_COPY = $E4F1

CIO_MAIN_COPY_LOOP = $E4F3

CIO_NO_DEVICE = $E510

CIO_MAIN_FAILED = $E512

CIO_LOAD_HANDLER = $E515

CIO_MAIN_COMMAND = $E51A

CIO_MAIN_DISPATCH = $E529

;; Opens the IOCB: finds the device named in the buffer, calls its handler's OPEN, and sets the put-byte vector.
;;
;; The IOCB counts as open even when the handler's OPEN fails, so it must still be closed.
;; In: ICBALZ/ICBAHZ = the device's name, such as "D1:FILE", ICAX1Z/ICAX2Z = the handler's open options
;; Errors: Y = PRVOPN when the IOCB is already open, NONDEV when HATABS has no such device and none answers
;;   the poll, or the handler's status
;; Entry: CIO_OPEN_FAIL = returns the status in Y, for the other commands' checks too
CIO_OPEN = $E53F

CIO_OPEN_FAIL = $E547

CIO_OPEN_DEVICE = $E54A

;; Opens the device in ICHIDZ, with its handler's OPEN, and keeps its PUT BYTE's address in the IOCB.
;;
;; <LOAD_OPEN_HANDLER> comes here too, with the handler it has just loaded.
CIO_OPEN_HANDLER = $E55C

CIO_OPEN_POLL = $E576

;; Closes the IOCB, calling its handler's CLOSE when it is open, and points its put-byte vector at
;; <CIO_PUT_NOT_OPEN>.
;;
;; Closing a closed IOCB succeeds.
;; Errors: Y = the handler's status
CIO_CLOSE = $E57C

CIO_CLOSE_MARK = $E588

;; Carries out STATUS or a device-specific command through the handler's STATUS or SPECIAL routine.
;;
;; On a closed IOCB it finds the device from the name in the buffer, as OPEN does, and leaves the IOCB closed.
;; Errors: Y = NONDEV when a closed IOCB names no device in HATABS, or the handler's status
CIO_STATUS = $E597

CIO_STATUS_CALL = $E5A2

;; Gets a record or bytes into the buffer, or a single byte into A when the buffer length is 0.
;;
;; A record (a get command with <CIO_BINARY> clear, $04-$05) ends with its <EOL>, which is stored. When the
;; buffer fills first, the rest of the record is read and dropped, the status is TRNRCD, and the buffer's last byte
;; becomes an <EOL>, as it does when the rest ends with an error.
;; In: ICBALZ/ICBAHZ = the buffer, ICBLLZ/ICBLHZ = its length
;; Out: CIOCHR = the last byte read
;; Errors: Y = WRONLY when the IOCB isn't open for reading, NOTOPN, TRNRCD, or the handler's status
CIO_GET = $E5B2

CIO_GET_FAIL = $E5BA

CIO_GET_OPEN = $E5BD

CIO_GET_LOOP = $E5D0

CIO_GET_NEXT = $E5F0

CIO_GET_DISCARD = $E5FB

CIO_GET_DONE = $E60C

CIO_GET_COUNT = $E618

;; Puts a record or bytes from the buffer, or the single byte in CIOCHR when the buffer length is 0.
;;
;; A record ends at its first <EOL>; when the buffer holds none, an EOL is put after it. So a single-byte put
;; record of anything but an EOL puts the byte and then an EOL.
;; In: ICBALZ/ICBAHZ = the buffer, ICBLLZ/ICBLHZ = its length, CIOCHR = the single byte
;; Errors: Y = RDONLY when the IOCB isn't open for writing, NOTOPN, or the handler's status
CIO_PUT = $E61E

CIO_PUT_FAIL = $E626

CIO_PUT_OPEN = $E629

CIO_PUT_LOOP = $E63A

CIO_PUT_BYTE = $E640

CIO_PUT_NEXT = $E659

CIO_PUT_DONE = $E66A

;; Returns from CIOV with the status in Y, copying the zero-page IOCB back to the IOCB.
;;
;; The IOCB keeps its own buffer address, which CIO advanced only in the zero-page copy.
;; In: Y = the status, ICIDNO = the IOCB
;; Out: A = CIOCHR, X = ICIDNO, Y = the status, negative = set on error
;; Entry: CIO_RETURN = returns the status already in ICSTAZ
CIO_RETURN_STATUS = $E670

CIO_RETURN = $E672

CIO_RETURN_LOOP = $E683

;; Finds the address, less 1, of the handler's routine for the command in ICCOMT.
;; In: ICHIDZ = the handler's offset in HATABS, ICCOMT = the command, $03-$0E
;; Out: ICSPRZ = the routine's address, less 1, carry = set when the IOCB isn't open
;; Uses: A, X, Y
;; Errors: Y = NOTOPN
CIO_FIND_ROUTINE = $E695

CIO_FIND_ROUTINE_1 = $E69F

CIO_FIND_ROUTINE_DONE = $E6BA

;; Counts the zero-page IOCB's buffer length down.
;; Out: zero = set when it reaches 0
;; Uses: A
CIO_COUNT_DOWN = $E6BB

CIO_COUNT_DOWN_LOW = $E6C1

;; Moves the zero-page IOCB's buffer address back a byte.
;; Uses: A
CIO_PREVIOUS_ADDRESS = $E6C8

CIO_PREVIOUS_ADDRESS_LOW = $E6CE

;; Advances the zero-page IOCB's buffer address by one.
;; Keeps: A, X, Y
CIO_NEXT_ADDRESS = $E6D1

CIO_NEXT_ADDRESS_DONE = $E6D7

;; Sets the zero-page IOCB's buffer length to the number of bytes moved: the IOCB's length less what is left.
;; Out: X = ICIDNO
;; Uses: A
CIO_SET_COUNT = $E6D8

;; Calls the handler's routine that ICSPRZ points to (less 1), and keeps the status it returns.
;;
;; The routine starts with Y = FNCNOT, so one that only returns reports the function as not implemented.
;; In: A = the byte for the handler, ICSPRZ = the routine's address, less 1
;; Out: A = the handler's byte, X = ICIDNO (on the handler's entry), Y = the status, negative = set on error
;; See: <HANDLER_OPEN>
CIO_CALL_HANDLER = $E6EA

;; Jumps to the routine ICSPRZ points to (less 1), by pushing it and returning, with X = ICIDNO.
;; In: A = the byte for the handler, ICSPRZ = the routine's address, less 1
;; Keeps: A, Y
CIO_JUMP_TO_ROUTINE = $E6F4

;; Finds the device named at the buffer in HATABS, and its device number.
;;
;; A digit from 1 to 9 after the letter is the number; anything else is number 1.
;; Out: ICHIDZ = the offset in HATABS, ICDNOZ = the device's number, carry = clear
;; Uses: A, X, Y
;; Errors: Y = NONDEV, carry = set when HATABS doesn't have it
CIO_FIND_DEVICE = $E6FF

CIO_FIND_DEVICE_DEFAULT = $E70C

CIO_FIND_DEVICE_UNIT = $E70E

CIO_FIND_NAME = $E716

CIO_FIND_DEVICE_LOOP = $E71A

CIO_FIND_DEVICE_NONE = $E724

CIO_FIND_DEVICE_FOUND = $E728

CIO_FIND_DEVICE_DONE = $E72C

;; The offset in a handler's vector table of the routine for each command, from COPN to <CIO_FIRST_SPECIAL>.
;;
;; The commands' codes are indexed from COPN, so the code reads it at CIO_COMMAND_OFFSETS - COPN. The undocumented
;; codes $04, $06, $08 and $0A act as $05, $07, $09 and $0B.
;; See: <HANDLER_OPEN>, <CIO_MAIN>, <CIO_FIND_ROUTINE>
CIO_COMMAND_OFFSETS = $E72D

;; Starts the peripherals' handlers: at power-up, those the peripherals load in answer to the poll; on a warm start,
;; those on the chain, up to the first with a bad checksum.
;; Uses: A, X, Y, ZCHAIN, MEMLO, DDEVIC..DAUX2, TEMP1, TEMP2, TEMP3
;; See: <COLD_START>, <HANDLER_ADD>
HANDLER_INITIALIZE = $E739

HANDLER_WARM_LOOP = $E745

HANDLER_COLD = $E762

HANDLER_POLL = $E76E

HANDLER_INITIALIZE_DONE = $E776

HANDLER_POLL_ANSWERED = $E777

HANDLER_POLL_REJECT = $E799

HANDLER_POLL_SEND = $E79B

HANDLER_POLL_LOAD = $E7A2

;; Sends a poll on the serial bus.
;; In: A, Y = the auxiliary bytes: 0 and 0 for the type 3 poll, and a device's letter and number for the type 4
;; Out: Y = the status, negative when no peripheral answers; DVSTAT = the size, the bus ID and the revision
;; Uses: A, X
;; See: <SIOV>
HANDLER_SEND_POLL = $E7BE

HANDLER_SEND_POLL_LOOP = $E7C1

;; The device control block for a poll, DDEVIC to DBYTHI.
HANDLER_POLL_DCB = $E7D4

;; Loads a peripheral's handler from the serial bus, in blocks of 128 bytes.
;; In: A = the bus ID to load it from, DVSTAT+2 = where it goes (2 bytes), made even
;; Out: Y = the status, RUNADR = where it runs, as <LOAD_RELOCATABLE> returns
;; Uses: A, X, TEMP1, TEMP2, TEMP3, CASBUF
;; See: <LOAD_RELOCATABLE>, <HANDLER_GET_BYTE>
HANDLER_LOAD = $E7DE

HANDLER_LOAD_ADDRESS = $E7F8

;; The loader's byte routine: gets the next byte of a peripheral's handler, reading a block when the buffer is empty.
;; Out: A = the byte, carry = set when the block can't be read
;; Uses: X, Y, TEMP1, TEMP3
;; See: <GBYTEA>
HANDLER_GET_BYTE = $E816

HANDLER_GET_BYTE_BUFFERED = $E81F

HANDLER_GET_BYTE_BLOCK = $E827

;; Reads a handler's next block into CASBUF.
;; In: TEMP1 = the block's number, TEMP2 = the bus ID
;; Out: Y = the status, negative = an error, TEMP1 = the next block's number
;; Uses: A, X
HANDLER_READ_BLOCK = $E833

HANDLER_READ_BLOCK_LOOP = $E835

;; The device control block to read a handler's block, DDEVIC to DAUX2.
HANDLER_READ_DCB = $E851

;; Finds the handler on the chain that links to an address.
;; In: A = the address's high byte, Y = its low byte; both 0 to find the last
;; Out: ZCHAIN = the handler before it, or HANDLER_CHAIN; A, X = the address again; carry = clear
;; Uses: A, X, Y, TEMP1, TEMP2
;; Errors: carry = set when it isn't on the chain, or a handler's checksum is bad
HANDLER_FIND = $E85D

HANDLER_FIND_LOOP = $E86B

HANDLER_FIND_LINK = $E87F

HANDLER_FIND_FAILED = $E887

HANDLER_FIND_NEXT = $E889

;; Starts a handler already on the chain again, on a warm start, and adds its size to MEMLO.
;;
;; When the handler's start fails, <HANDLER_REMOVE> gets the address in DVSTAT+2, which a warm start doesn't set.
;; In: ZCHAIN = the handler
;; Out: carry = set when it failed
;; See: <HANDLER_ADD>
HANDLER_WARM_START = $E894

;; PHINIV: puts a handler that a program has loaded on the chain, and starts it.
;; In: A = the handler's address's high byte, Y = its low byte, carry = set to add its size to MEMLO
;; Out: carry = set when it failed; it is off the chain again only if <HANDLER_REMOVE> allows it
;; See: <PHINIV>
HANDLER_ADD_AT = $E898

;; Puts a handler at the end of the chain, starts it, and gives its header its checksum.
;; In: DVSTAT+2 = the handler (2 bytes), carry = set to add its size to MEMLO, or clear to zero its size
;; Out: carry = set when the chain is bad or the handler's initialization failed, after which it is off
;;   the chain again only if <HANDLER_REMOVE> allows it
;; Uses: A, X, Y, ZCHAIN, MEMLO, TEMP1, TEMP2
;; Entry: HANDLER_START = starts the handler at ZCHAIN, with the carry pushed as this has it
HANDLER_ADD = $E89E

HANDLER_START = $E8C0

HANDLER_START_FAILED = $E8CE

HANDLER_STARTED = $E8D1

;; Adds a handler's size to MEMLO, and gives its header its checksum.
;; In: ZCHAIN = the handler
;; Out: carry = clear
;; Uses: A, Y
HANDLER_RESERVE = $E8DD

;; Calls a handler's initialization, the JMP in its table.
;; In: ZCHAIN = the handler
;; Out: carry = set when it failed
;; Uses: A, X, Y, TEMP1
HANDLER_CALL_INIT = $E900

;; <SET_VBLANK_VECTOR>'s address in rev. A
SETVBV_REV_A = $E912

;; PHUNLV: takes a handler off the chain.
;;
;; Except during a cold start, only a handler whose size is 0 can go, as the memory of the others is below MEMLO.
;; In: A = the handler's address's high byte, Y = its low byte
;; Out: carry = set when it isn't on the chain, can't go or has a bad checksum
;; Uses: A, X, Y, ZCHAIN, TEMP1, TEMP2
;; See: <PHUNLV>
HANDLER_REMOVE = $E915

HANDLER_REMOVE_UNLINK = $E939

HANDLER_REMOVE_REFUSED = $E953

HANDLER_REMOVE_FAILED = $E955

;; <SIO_MAIN>'s address in rev. B
SIO_REV_B = $E959

;; SIOINV: initializes SIO, at power-up and SYSTEM RESET: stops the cassette motor, releases the command line, sets
;; POKEY's serial port idle with the keyboard scanning, and makes serial I/O noisy.
;; Out: SOUNDR = 3, SSKCTL = 3
;; Uses: A
;; Keeps: X, Y
;; See: <SIOINV>, <SIO_MAIN>
SIO_INIT = $E95C

;; SIOV: runs the command in the device control block (DDEVIC-DAUX2) on its serial bus device, or on the cassette.
;;
;; The command frame goes out with the command line asserted, and is sent again, up to <SIO_COMMAND_RETRIES> more
;; times, until the device acknowledges it. For a write (DSTATS bit 7) the data frame from DBUFLO/DBUFHI, DBYTLO/DBYTHI
;; long, follows, and must be acknowledged too. Then the device has DTIMLO seconds to answer COMPLETE or ERROR, and
;; for a read (DSTATS bit 6) to send the data frame. A failure tries the whole command once more
;; (<SIO_DEVICE_RETRIES>). The cassette goes to <SIO_CASSETTE> instead. Interrupts run throughout, with CRITIC set
;; to keep the vertical blank short; BREAK ends the command at once through <SIO_BREAK>.
;; In: DDEVIC..DAUX2 = the command, DSTATS = $80 to send data, $40 to receive it, 0 for neither
;; Out: Y = the status, DSTATS = the status, negative = set on an error
;; Uses: A, X, CDEVIC..TEMP, CRETRY, DRETRY, ERRFLG, TSTAT, STATUS, CASFLG
;; Errors: DSTATS = TIMOUT, DNACK, DERROR, FRMERR, OVRRUN, CHKERR or BRKABT
;; Entry:
;;   SIO_MAIN_DONE = stops the serial interrupts and the noise and returns STATUS, for the cassette and BREAK
;; See: <SIOV>, <SIO_CASSETTE>, <SIO_SEND_AND_WAIT>, <SIO_RECEIVE_FRAME>
SIO_MAIN = $E971

SIO_MAIN_BUS = $E983

SIO_MAIN_RETRY_COMMAND = $E98D

SIO_MAIN_SEND_COMMAND = $E992

SIO_MAIN_COMMAND_FAILED = $E9D9

SIO_MAIN_ACKNOWLEDGED = $E9E1

SIO_MAIN_AWAIT_COMPLETE = $E9F3

SIO_MAIN_RECEIVE_DATA = $EA0C

SIO_MAIN_CHECK_ERROR = $EA12

SIO_MAIN_CHECK_STATUS = $EA1C

SIO_MAIN_RETRY = $EA22

SIO_MAIN_DONE = $EA2A

;; Receives the device's one-byte answer to a frame or a command into TEMP, and judges it.
;;
;; ACK and COMPLETE are success. ERROR sets STATUS to DERROR and anything else to DNACK; those, and a bad byte, set
;; ERRFLG. A timeout leaves ERRFLG clear.
;; In: CDTMV1 = the time allowed, running
;; Out: Y = $FF when a byte came, 0 when it timed out, STATUS = the status, TSTAT = the status
;; Uses: A, X, ERRFLG, TEMP
;; See: <SIO_AWAIT_RESPONSE>, <SIO_RECEIVE_FRAME>
SIO_GET_RESPONSE = $EA37

SIO_GET_RESPONSE_NAK = $EA6F

SIO_GET_RESPONSE_FAILED = $EA73

SIO_GET_RESPONSE_TIMED_OUT = $EA80

SIO_GET_RESPONSE_DONE = $EA82

;; Sends the frame from BUFRLO/BUFRHI to BFENLO/BFENHI, then its checksum, and waits until the last bit is out.
;;
;; It sends the first byte; <SIO_OUTPUT_NEEDED> and <SIO_OUTPUT_FINISHED> send the rest and set XMTDON. There is no
;; timeout, but BREAK ends the command through <SIO_BREAK>.
;; In: BUFRLO/BUFRHI = the frame, BFENLO/BFENHI = its end
;; Out: STATUS = SUCCES
;; Uses: A, X, Y, CHKSUM, CHKSNT, XMTDON
;; See: <SIO_SEND_ENABLE>, <SIO_OUTPUT_NEEDED>, <SIO_OUTPUT_FINISHED>
SIO_SEND_FRAME = $EA88

SIO_SEND_FRAME_WAIT = $EA9E

SIO_SEND_FRAME_CHECK = $EAA5

;; The serial output needed interrupt's handler (VSEROR): sends the frame's next byte, adding it to the checksum, then
;; the checksum, then enables the output finished interrupt.
;;
;; The IRQ handler has pushed A, which the routine pulls before its RTI.
;; Keeps: X, Y
;; See: <VSEROR>, <SIO_SEND_FRAME>, <SIO_OUTPUT_FINISHED>
SIO_OUTPUT_NEEDED = $EAAD

SIO_OUTPUT_NEEDED_CHECK_END = $EAB5

SIO_OUTPUT_NEEDED_FINISH = $EACE

SIO_OUTPUT_NEEDED_RETURN = $EAD7

SIO_OUTPUT_NEEDED_NEXT_BYTE = $EADB

;; The serial output finished interrupt's handler (VSEROC): once the checksum has gone, sets XMTDON and disables the
;; interrupt.
;;
;; The IRQ handler has pushed A, which the routine pulls before its RTI.
;; Keeps: X, Y
;; See: <VSEROC>, <SIO_SEND_FRAME>
SIO_OUTPUT_FINISHED = $EAEC

SIO_OUTPUT_FINISHED_RETURN = $EAFB

;; Receives a frame into BUFRLO/BUFRHI to BFENLO/BFENHI, and its checksum unless NOCKSM is set, and releases the
;; command line.
;;
;; <SIO_INPUT_READY> takes the bytes and sets RECVDN. For the cassette, the checksum goes on from the speed bytes
;; <SIO_MEASURE_BAUD> stored.
;; In: BUFRLO/BUFRHI = the buffer, BFENLO/BFENHI = its end, CDTMV1 = the time allowed, running
;; Out: STATUS = the status
;; Uses: A, X, Y, CHKSUM, BUFRFL, RECVDN
;; Errors: STATUS = TIMOUT, FRMERR, OVRRUN or CHKERR
;; See: <SIO_RECEIVE_ENABLE>, <SIO_INPUT_READY>, <SIO_TIMED_OUT>
SIO_RECEIVE_FRAME = $EAFD

SIO_RECEIVE_FRAME_START = $EB06

SIO_RECEIVE_FRAME_WAIT = $EB16

SIO_RECEIVE_FRAME_CHECK = $EB1D

;; Reports a timeout.
;; Out: STATUS = TIMOUT
;; Uses: A
;; Keeps: X, Y
SIO_TIMED_OUT = $EB27

;; The serial input ready interrupt's handler (VSERIN): stores the byte received and adds it to the checksum, or, when
;; the frame is in, compares it with the checksum; records frame errors and overruns.
;;
;; Once the last byte is in it sets RECVDN; without a checksum (NOCKSM) at once, clearing NOCKSM, and otherwise when
;; the checksum byte arrives, setting BUFRFL until then.
;;
;; The IRQ handler has pushed A, which the routine pulls before its RTI.
;; Keeps: X, Y
;; Errors: STATUS = FRMERR, OVRRUN or CHKERR
;; See: <VSERIN>, <SIO_RECEIVE_FRAME>
SIO_INPUT_READY = $EB2C

SIO_INPUT_READY_OVERRUN = $EB3A

SIO_INPUT_READY_CHECK_FULL = $EB42

SIO_INPUT_READY_RECEIVED = $EB51

SIO_INPUT_READY_RETURN = $EB55

SIO_INPUT_READY_STORE = $EB59

SIO_INPUT_READY_CHECK_END = $EB6D

SIO_INPUT_READY_FULL = $EB81

;; Points SIO's buffer at the device control block's: BUFRLO/BUFRHI at DBUFLO/DBUFHI, BFENLO/BFENHI DBYTLO/DBYTHI
;; bytes on.
;; Out: BUFRLO/BUFRHI, BFENLO/BFENHI
;; Uses: A
;; Keeps: X, Y
SIO_SET_BUFFER = $EB87

;; Reads or writes one cassette record, for <SIO_MAIN>.
;;
;; A write starts the motor with the mark tone playing, waits out the leader, and sends the record at 600 baud. A read
;; starts the motor, skips the leader's time, measures the record's baud rate and receives it, within DTIMLO seconds.
;; DAUX2 bit 7 asks for short gaps: shorter leaders, and the motor left running afterward.
;; In: DSTATS = bit 7 set to write, DAUX2 = bit 7 set for short gaps, DBUFLO..DBYTHI = the record
;; Out: Y = the status, DSTATS = the status, negative = set on an error
;; See: <SIO_MAIN>, <SIO_MEASURE_BAUD>
SIO_CASSETTE = $EB9D

SIO_CASSETTE_WRITE_LEADER = $EBBC

SIO_CASSETTE_WRITE_WAIT = $EBC6

SIO_CASSETTE_READ = $EBD4

SIO_CASSETTE_READ_LEADER = $EBE6

SIO_CASSETTE_READ_WAIT = $EBF0

SIO_CASSETTE_DONE = $EC04

SIO_CASSETTE_EXIT = $EC0E

;; System timer 1's routine while SIO waits (CDTMA1): clears TIMFLG, which ends the wait as a timeout.
;; Out: TIMFLG = 0
;; Uses: A
;; Keeps: X, Y
;; See: <SIO_START_TIMER>
SIO_TIMEOUT = $EC11

;; SENDEV: sets POKEY up to send: the serial mode, the cassette's two tones when DDEVIC is the cassette, the serial
;; output needed interrupt, and the noise.
;; Uses: A, X, Y, SSKCTL, POKMSK
;; See: <SENDEV>, <SIO_ENABLE_INTERRUPTS>, <SIO_SEND_FRAME>
SIO_SEND_ENABLE = $EC17

SIO_SEND_ENABLE_SET = $EC31

;; Sets POKEY up to receive: the serial mode, its error bits cleared, the serial input ready interrupt, and the noise.
;; Uses: A, X, Y, SSKCTL, POKMSK
;; See: <SIO_ENABLE_INTERRUPTS>, <SIO_RECEIVE_FRAME>
SIO_RECEIVE_ENABLE = $EC40

;; Enables the serial interrupts given, and sets the sound channels to play the traffic while SOUNDR is nonzero:
;; channel 4 always, and channels 1 and 2 (the tones) for the cassette; channel 3 stays silent.
;; In: A = POKMSK's new value
;; Uses: A, X, Y, POKMSK
SIO_ENABLE_INTERRUPTS = $EC56

SIO_ENABLE_INTERRUPTS_LOOP = $EC6A

SIO_ENABLE_INTERRUPTS_DONE = $EC83

;; Disables the serial interrupts and silences the four sound channels.
;; Uses: A, X, POKMSK
;; Keeps: Y
SIO_STOP = $EC84

SIO_STOP_LOOP = $EC92

;; Converts the device's timeout, DTIMLO in seconds, to vertical blanks for <SIO_START_TIMER>: DTIMLO times 64.
;; Out: X = the high byte, Y = the low byte
;; Uses: A
SIO_DEVICE_TIMEOUT = $EC9A

;; Sends a frame after a short pause and waits for the device's answer.
;; In: BUFRLO/BUFRHI = the frame, BFENLO/BFENHI = its end
;; Out: Y = $FF when a byte came, 0 when it timed out, A = Y, zero = set when it timed out, TEMP = the answer
;; Uses: X, STATUS, TSTAT, ERRFLG
;; See: <SIO_SEND_FRAME>, <SIO_GET_RESPONSE>
SIO_SEND_AND_WAIT = $ECAF

SIO_SEND_AND_WAIT_DELAY = $ECB1

SIO_SEND_AND_WAIT_DELAY_INNER = $ECB3

;; Waits for the device's one-byte answer, with a timeout.
;; In: X = the time allowed in vertical blanks, high byte, Y = its low byte
;; Out: Y = $FF when a byte came, 0 when it timed out, A = Y, zero = set when it timed out, TEMP = the answer
;; Uses: X, STATUS, TSTAT, ERRFLG
;; See: <SIO_GET_RESPONSE>
SIO_AWAIT_RESPONSE = $ECC0

;; Turns the speed bytes' timing into POKEY's divider for the tape's baud rate.
;;
;; TIMER1 and TIMER2 hold VCOUNT and RTCLOK's low byte at the start and the end of <SIO_BAUD_EDGES> changes of the
;; input. Their difference in line pairs, from 88 up, indexes <SIO_BAUD_TABLE> in steps of eight, and the remainder
;; interpolates, adding <SIO_DIVIDER_STEP> for each; the result is less <SIO_POKEY_OFFSET>.
;; In: A = VCOUNT at the end, Y = RTCLOK+2 at the end, TIMER1 = the start
;; Out: CBAUDL/CBAUDH = the divider
;; Uses: A, X, Y, TIMER1, TIMER2, TEMP1
;; See: <SIO_MEASURE_BAUD>, <SIO_ADJUST_LINE>
SIO_COMPUTE_BAUD = $ECC8

SIO_COMPUTE_BAUD_FRAMES = $ECF7

SIO_COMPUTE_BAUD_INTERPOLATE = $ED11

SIO_COMPUTE_BAUD_ADD = $ED1F

;; Counts a VCOUNT from where the vertical blank counts RTCLOK up, so that line pairs and RTCLOK's frames line up.
;; In: A = VCOUNT
;; Out: A = the line pairs since <SIO_VBLANK_LINE>, 0 to the frame's less 1
;; Uses: X
;; Keeps: Y
SIO_ADJUST_LINE = $ED2E

SIO_ADJUST_LINE_BEFORE = $ED36

;; Measures the cassette's baud rate from the start of a record, sets POKEY to it, and starts the record's buffer
;; and checksum with the two speed bytes it has used.
;;
;; With interrupts disabled, it waits for the input to go to 0 (the first $55's start bit), times
;; <SIO_BAUD_EDGES> changes of the input with VCOUNT and RTCLOK, computes CBAUDL/CBAUDH through
;; <SIO_COMPUTE_BAUD>, and then lets nine more changes pass, to the second $55's stop bit. It stores $55 twice in
;; the buffer and $AA in CHKSUM, and resets the serial port for the record's third byte.
;; In: BUFRLO/BUFRHI = the record's buffer, CDTMV1 = the time allowed, running
;; Out: CBAUDL/CBAUDH = the divider, BUFRLO/BUFRHI = 2 bytes on, CHKSUM = $AA, STATUS = TIMOUT on a timeout
;; Uses: A, X, Y, TIMER1, TIMER2, TEMP1, TEMP3, SAVIO
;; See: <SIO_CASSETTE>, <SIO_COMPUTE_BAUD>
SIO_MEASURE_BAUD = $ED3D

SIO_MEASURE_BAUD_START = $ED44

SIO_MEASURE_BAUD_LEVEL = $ED4C

SIO_MEASURE_BAUD_EDGE = $ED68

SIO_MEASURE_BAUD_TIMED_OUT = $ED71

SIO_MEASURE_BAUD_CHECK_EDGE = $ED75

SIO_MEASURE_BAUD_DONE = $ED96

;; Ends the command when BREAK has been pressed: silences POKEY, stops the motor, releases the command line and returns
;; BRKABT from <SIO_MAIN> with the stack as it was there.
;; Out: STATUS = BRKABT, BRKKEY = $FF
;; See: <SIO_MAIN>
SIO_BREAK = $EDC7

;; Starts system timer 1 for SIO's timeout: TIMFLG is set now, and <SIO_TIMEOUT> clears it when the time is up.
;; In: X = the time in vertical blanks, high byte, Y = its low byte
;; Out: TIMFLG = 1
;; Uses: A, X, CDTMA1, CDTMV1
;; Keeps: Y
;; See: <SIO_TIMEOUT>, <SETVBV>
SIO_START_TIMER = $EDE2

;; The dividers for the tape's baud rate, by the line pairs ten bits take: 88, 96, ... 176, about 11.4 a line pair.
;; See: <SIO_COMPUTE_BAUD>
SIO_BAUD_TABLE = $EDF9

;; The tone written before a record with normal gaps, in vertical blanks (3 seconds).
SIO_WRITE_LEADERS = $EE11

;; The tape skipped before reading a record with normal gaps, in vertical blanks (2 seconds).
SIO_READ_LEADERS = $EE13

;; The tone written before a record with short gaps, in vertical blanks.
SIO_WRITE_SHORT_LEADERS = $EE15

;; The tape skipped before reading a record with short gaps, in vertical blanks.
SIO_READ_SHORT_LEADERS = $EE17

;; The line pairs in a frame, as VCOUNT counts them.
SIO_FRAME_LINE_PAIRS = $EE19

;; The line pairs from the vertical blank, where RTCLOK counts up, to the frame's end.
;; See: <SIO_VBLANK_LINE>
SIO_BAUD_ADJUST = $EE1B

;; The screen memory each display mode takes, in 40-byte units, which the screen's open reserves below RAMTOP.
;;
;; GRAPHICS 0 takes its 24 lines. Each other mode takes its rows of pixels or characters and 160 bytes more for a split
;; screen's text window, whether or not it is split; GRAPHICS 8-11 and 15 also reserve 16 bytes more, so that the 4K
;; boundary the screen crosses falls between two lines.
;; See: <MODE_LINE_SHIFTS>, <MODE_ROWS>
MODE_MEMORY_SIZES = $EE1D

;; The number of mode lines in each display mode's display list after the first one, which loads the screen's
;; address, for a full screen and then (from offset MODE_COUNT) for a split screen.
;;
;; GRAPHICS 8-11 and 15 load the address again at the 4K boundary, after 93 more lines; their counts are the lines after
;; that. A split screen's four text lines follow these.
;; See: <MODE_ANTIC_CODES>
MODE_LINE_COUNTS = $EE2D

;; ANTIC's mode for each display mode, the instruction its display list repeats.
;;
;; GRAPHICS 9-11 are ANTIC's mode $F, with GTIA's modes selected in PRIOR (GPRIOR).
MODE_ANTIC_CODES = $EE4D

;; Nonzero for the display modes whose display list ends at the top of a fresh page, below the screen's, so that
;; the longer list doesn't cross a 1K boundary, which ANTIC can't follow.
MODE_LIST_PAGES = $EE5D

;; How many times to double 5 for each display mode's bytes per line: 3 for 40, 2 for 20 and 1 for 10.
;; See: <SCREEN_LOCATE>
MODE_LINE_SHIFTS = $EE6D

;; The number of columns in each display mode, the low byte for GRAPHICS 8's 320.
;; See: <SCREEN_CHECK_CURSOR>, <SCREEN_ADVANCE>
MODE_COLUMNS = $EE7D

;; The number of rows in each display mode, for a full screen.
;; See: <SCREEN_CHECK_CURSOR>, <SCREEN_NEW_LINE>
MODE_ROWS = $EE8D

;; How far to shift a column right for its byte in the line in each display mode: 0 for one character or pixel a
;; byte, 1 for two pixels, 2 for four and 3 for eight.
;;
;; GRAPHICS 15's is the first byte of <PIXEL_MASKS>, which that table doesn't use.
;; See: <SCREEN_LOCATE>, <PIXEL_MASKS>
MODE_PIXEL_SHIFTS = $EE9D

;; The masks of a pixel in its byte, indexed by 2 to the power of the mode's pixel shift, plus the pixel's place in
;; the byte from the left.
;;
;; Its first entry is GRAPHICS 15's pixel shift; then one pixel a byte, two, four and eight. The eight one-bit masks are
;; also <BIT_MASKS>.
;; See: <SCREEN_LOCATE>, <MODE_PIXEL_SHIFTS>, <PIXEL_COLUMN_MASKS>
PIXEL_MASKS = $EEAC

;; The masks of each bit of a byte, from bit 7 down to bit 0: the last eight <PIXEL_MASKS>, for eight pixels a
;; byte, and the masks of TABMAP's and LOGMAP's bits.
;; See: <SCREEN_MAP_POSITION>
BIT_MASKS = $EEB4

;; PENTV: adds a device's letter and its handler's table to HATABS.
;; In: X = the letter, A = the table's address's high byte, Y = its low byte
;; Out: carry = clear when it was added, with A as it was and Y = the letter
;; Uses: X, Y
;; Errors: carry = set with X = the offset of the address in the entry that has the letter already; carry = set,
;;   Y = HANDLER_NAME_NO_ROOM when the table is full
;; See: <PENTV>, <HATABS>
HANDLER_NAME_ENTER = $EEBC

HANDLER_NAME_FIND = $EEC2

HANDLER_NAME_FREE = $EED3

HANDLER_NAME_EXISTS = $EEE5

HANDLER_NAME_STORE = $EEEB

;; Asks the serial bus, with the type 4 poll, for a device that HATABS doesn't have, and opens the IOCB for it when one
;; answers, until its handler is loaded.
;;
;; The IOCB gets CIO_POLLED for its handler, <CIO_PUT_LOAD_HANDLER> for its PUT BYTE, the letter in ICAX3 and the bus ID
;; to load the handler from in ICAX4.
;; In: ICBALZ/ICBAHZ = the device's name, ICDNOZ = the device's number, ICIDNO = the IOCB's offset
;; Out: Y = SUCCES
;; Uses: A, X, DVSTAT
;; Errors: Y = NONDEV when nothing answers
;; See: <HANDLER_SEND_POLL>, <LOAD_OPEN_HANDLER>
CIO_POLL_DEVICE = $EEF9

CIO_POLL_DEVICE_ANSWERED = $EF07

;; The PUT BYTE of an IOCB whose handler isn't loaded, for programs that call it through ICPTL and ICPTH: loads and
;; opens the handler, then goes on to the handler's own PUT BYTE.
;; In: A = the byte, X = the IOCB's offset
;; Out: Y = the status
;; Uses: X, ICIDNO, ICHIDZ..ICAX2Z
;; Errors: Y = BADIOC for a bad offset, Y = NONDEV when HNDLOD doesn't allow it or it doesn't load, or its OPEN's
;;   status
;; See: <LOAD_OPEN_HANDLER>
CIO_PUT_LOAD_HANDLER = $EF26

CIO_PUT_LOAD_HANDLER_FAILED = $EF38

CIO_PUT_LOAD_HANDLER_BAD_IOCB = $EF3D

CIO_PUT_LOAD_HANDLER_LOAD = $EF41

CIO_PUT_LOAD_HANDLER_COPY = $EF46

;; Initializes the display, editor and keyboard handlers, at power-up and SYSTEM RESET: no key waiting, RAMTOP from
;; RAMSIZ, caps lock on, and the ROM's keyboard and function key definitions.
;;
;; All three handlers' tables have this as their initialization.
;; Out: CH = KEY_NONE, RAMTOP, SHFLOK = KEY_SHIFT, KEYDEF, FKDEF
;; Uses: A
;; Keeps: X, Y
;; See: <EDITRV>, <SCRENV>, <KEYBDV>
EDITOR_INIT = $EF6E

;; The display handler's (S:) open: sets up the display mode ICAX2 asks for, with a text window and a cleared screen
;; as ICAX1 asks.
;;
;; Mode 0 opens as the screen editor does (<EDITOR_OPEN>), full and cleared whatever ICAX1 says; but the 1200XL's
;; revision 10, which has no CHSALT or DERRF, does as ICAX1 says there too once a program sets `DISPLAY_SPLIT_TEXT`. The
;; open sets the character set, the colours and the tab stops, then allocates the screen memory down from RAMTOP and
;; builds the display list below it, backwards, ending at the top of a page in modes 7-11, 14 and 15 so that it doesn't
;; cross a 1K boundary. Modes 8-11 and 15 take a second LMS at the 4K boundary their screen crosses, and modes 9-11 set
;; GTIA's mode in GPRIOR. A split screen's window is four text lines at RAMTOP-$A0, which TXTMSC holds; the graphics'
;; screen starts at SAVMSC. MEMTOP ends just below the display list. Unless ICAX1 says not to, the screen is cleared and
;; the window's cursor homed. On an error the screen editor is opened again in mode 0.
;; In: ICAX1Z = the open mode (OSPLIT for a text window, OCLEAR not to clear), ICAX2Z = the display mode
;; Out: Y = the status, A = ATACHR (Y again on an error), DSTAT = SUCCES
;; Errors: Y = SCRMEM when the screen would reach APPMHI
;; Uses: X, DINDEX, CHBAS, CHACT, SDMCTL, POKMSK, IRQEN, TINDEX, SWPFLG, CRSINH, TABMAP, COLOR0..COLOR4, TXTMSC,
;;   GPRIOR, SAVMSC, BOTSCR, SDLSTL, SDLSTH, MEMTOP, TXTROW, TXTCOL, HOLD1, ADRESS, SAVADR, TOADR, CHSALT,
;;   SUBTMP, NMIEN, VDSLST, DERRF
;; See: <EDITOR_OPEN>, <DISPLAY_SHOW_CURSOR>
DISPLAY_OPEN = $EF8E

;; The screen editor's (E:) open, and the display handler's for mode 0: a full text screen, cleared.
;;
;; <SCREEN_EDITOR_CHECK> calls it to put mode 0 back when the editor is used on a full graphics screen.
;; It changes what <DISPLAY_OPEN> lists.
;; In: ICAX1Z = the open mode
;; Out: Y = the status, A = ATACHR (Y again on an error), DSTAT = SUCCES
;; See: <DISPLAY_OPEN>
EDITOR_OPEN = $EF94

EDITOR_OPEN_MODE = $EF9C

EDITOR_OPEN_CHARACTERS = $EFA7

EDITOR_OPEN_NMIS = $EFDC

EDITOR_OPEN_TABS = $EFEF

EDITOR_OPEN_COLOURS = $EFF7

EDITOR_OPEN_VALID = $F010

EDITOR_OPEN_ALLOCATE = $F019

EDITOR_OPEN_BOUNDARY = $F03E

EDITOR_OPEN_PRIORITY = $F04C

EDITOR_OPEN_WAIT = $F057

EDITOR_OPEN_LIST = $F06C

EDITOR_OPEN_SPLIT = $F08D

EDITOR_OPEN_WINDOW = $F0A2

EDITOR_OPEN_LINES = $F0C6

EDITOR_OPEN_LOWER = $F0DB

EDITOR_OPEN_BOUNDARY_LMS = $F0F1

EDITOR_OPEN_UPPER = $F107

EDITOR_OPEN_TOP = $F10F

EDITOR_OPEN_ERROR = $F154

EDITOR_OPEN_CLEAR = $F164

EDITOR_OPEN_ENABLE = $F175

;; The display handler's (S:) get: reads the character or pixel at the cursor and moves the cursor on.
;;
;; <EDITOR_GET> reads a logical line's characters from the screen with it.
;; Out: A = the ATASCII character or the pixel's colour, Y = the status, DSTAT = SUCCES
;; Errors: Y = CRSROR when the cursor is outside the screen, BRKABT for BREAK
;; Uses: X, ATACHR, CHAR, COLCRS, ROWCRS, LOGCOL
DISPLAY_GET = $F180

;; Reads the data at the cursor: a character's internal code, or a pixel's colour.
;; Out: A = CHAR = the data, zero = it is 0
;; Uses: X, Y, ADRESS, SHFAMT
DISPLAY_READ = $F18F

DISPLAY_READ_SHIFT = $F197

DISPLAY_READ_DONE = $F19E

;; The display handler's (S:) put: writes a character or a pixel at the cursor and moves the cursor on.
;;
;; Of the control codes, only clear screen and EOL are obeyed; the rest are shown.
;; In: A = the ATASCII character, or the colour
;; Out: Y = the status, A = ATACHR, DSTAT = SUCCES
;; Errors: Y = CRSROR when the cursor is outside the screen, BRKABT for BREAK
;; Uses: X, ATACHR, CHAR, COLCRS, ROWCRS, LOGCOL, OLDROW, OLDCOL
DISPLAY_PUT = $F1A4

DISPLAY_PUT_CHARACTER = $F1B1

;; Shows the character in ATACHR at the cursor and moves the cursor on, or starts a new line for EOL.
;;
;; <EDITOR_PUT_CHARACTER> joins here for a character it doesn't obey; on the 1200XL it calls <DISPLAY_PUT_CHARACTER>,
;; just above.
;; In: ATACHR = the character
;; Out: Y = the status, A = ATACHR, DSTAT = SUCCES
;; Uses: X, CHAR, COLCRS, ROWCRS, LOGCOL, OLDROW, OLDCOL
DISPLAY_SHOW = $F1B4

DISPLAY_SHOW_CHARACTER = $F1C1

;; Writes the character or colour in ATACHR at the cursor, after waiting while CTRL+1 has stopped the screen.
;;
;; The cursor's position is kept in OLDROW and OLDCOL, where DRAWTO starts. The character goes from ATASCII to the
;; internal code; a colour's bits pass through, the rest being masked off.
;; In: ATACHR = the character or colour
;; Uses: A, X, Y, CHAR, OLDROW, OLDCOL, TMPCHR
;; See: <ATASCII_TO_INTERNAL>
DISPLAY_PLOT = $F1CA

DISPLAY_PLOT_CURSOR = $F1D1

;; Writes a character's internal code, or a colour, at the cursor.
;; In: A = the data
;; Out: CHAR = the data
;; Uses: A, X, Y, ADRESS, SHFAMT, TMPCHR
DISPLAY_WRITE = $F1E9

DISPLAY_WRITE_SHIFT = $F1F2

DISPLAY_WRITE_MERGE = $F1FA

;; Keeps the data under the cursor in OLDCHR and, in mode 0 unless CRSINH hides it, shows the cursor by inverting
;; it; then returns the status.
;; Out: Y = the status, A = ATACHR, DSTAT = SUCCES
;; Uses: X, OLDCHR, CHAR
DISPLAY_SHOW_CURSOR = $F20B

;; Returns the display handler's status and resets it: the end of each handler call, and the close of K:.
;; E: and S: close with <EDITOR_CLOSE>.
;; Out: Y = the status, A = ATACHR, DSTAT = SUCCES
;; Keeps: X
DISPLAY_RETURN = $F21E

;; What the machine does with nothing to run, where PUPDIV and DOSVEC lead: the self-test, or the 1200XL's logo.
;; See: <PUPDIV>, <SELF_TEST_START>
POWER_UP_DISPLAY = $F223

DISPLAY_RETURN_STATUS = $F226

;; Only returns: the SPECIAL of E: and K:, and K:'s PUT BYTE.
DISPLAY_IGNORE = $F22D

;; The close of E: and S:. It ends fine scrolling, by opening the editor again without it; the 1200XL's revision 10 only
;; puts VDSLST back, with FINE and the interrupt still on.
;; Out: Y = the status, A = ATACHR, DSTAT = SUCCES, as <DISPLAY_RETURN> returns
EDITOR_CLOSE = $F22E

;; The screen editor's (E:) get: returns the next character of a logical line, reading the line from the screen once
;; RETURN has been pressed.
;;
;; When no line is waiting, it echoes the keys typed and obeys their control codes, sounding the bell as the logical
;; line nears its end, until RETURN. It then measures the logical line from BUFSTR, where the input began or the
;; cursor moves put it, to its last character that isn't blank, and returns it a character a call, then an EOL,
;; after which the cursor goes to the next line. With a forced read open, <KEYBOARD_GET> answers RETURN at once, so
;; the line already on the screen is read. BREAK and CTRL+3 end the line with their status.
;; Out: A = the character, Y = the status, DSTAT = SUCCES
;; Errors: Y = BRKABT for BREAK, EOFERR for CTRL+3, CRSROR when the cursor is outside the screen
;; Uses: X, ATACHR, BUFCNT, BUFSTR, ROWCRS, COLCRS, LOGCOL, OLDCHR, SWPFLG
;; See: <EDITOR_PUT_CHARACTER>, <SCREEN_MEASURE_LINE>
EDITOR_GET = $F24A

EDITOR_GET_KEY = $F25C

EDITOR_GET_NEXT = $F277

EDITOR_GET_LINE = $F27A

EDITOR_GET_BUFFERED = $F288

EDITOR_GET_SKIP = $F28C

EDITOR_GET_END = $F29D

;; Jumps to the routine at ADRESS, so that a JSR here calls it.
;; In: ADRESS = the routine
EDITOR_CALL_ADRESS = $F2AD

;; The screen editor's (E:) put: obeys a control code, or shows any other character, in the text window.
;; In: A = the ATASCII character
;; Out: Y = the status, A = ATACHR, DSTAT = SUCCES
;; Errors: Y = CRSROR when the cursor is outside the screen, BRKABT for BREAK
;; Uses: X, ATACHR, ESCFLG, ROWCRS, COLCRS, LOGCOL, OLDCHR, SWPFLG
;; See: <EDITOR_PUT_CHARACTER>
EDITOR_PUT = $F2B0

;; Obeys the control code in ATACHR or shows the character, with the text window's variables swapped in, and swaps
;; them out again.
;;
;; A control code is shown instead when DSPFLG is set or it follows ESC; either way ESCFLG is cleared. Its routine
;; comes from the control code table, <CONTROL_CODES>.
;; In: ATACHR = the character
;; Out: Y = the status, A = ATACHR, DSTAT = SUCCES
;; Uses: X, ESCFLG, ADRESS, ROWCRS, COLCRS, LOGCOL, OLDCHR, SWPFLG
EDITOR_PUT_CHARACTER = $F2BE

EDITOR_PUT_SHOW = $F2C6

EDITOR_PUT_CONTROL = $F2CF

EDITOR_PUT_CALL = $F2E5

KEYBOARD_GET_AGAIN = $F2F8

;; The keyboard handler's (K:) get: waits for a key and returns its ATASCII character.
;;
;; The keys that type nothing (the Atari key, CAPS, CTRL+F3 and the unused codes) take effect and are discarded, and
;; the next key is waited for. With caps lock on, an unshifted letter is looked up again as SHIFT or CTRL with it.
;; Characters other than the control codes are inverted while inverse video is on. A forced read (ICAX1Z bit 0)
;; returns EOL at once, without a key, which is how the screen editor reads the screen without waiting for RETURN.
;; In: ICAX1Z = the open mode
;; Out: A = ATACHR = the character, Y = the status, DSTAT = SUCCES, SUPERF = nonzero for a function key's cursor move
;; Errors: Y = BRKABT, A = EOL for BREAK; Y = EOFERR, A = EOL for CTRL+3
;; Uses: X, CH, HOLDCH, INVFLG, SHFLOK, NOCLIK, BRKKEY
;; See: <KEYBOARD_IRQ>, <KEYBOARD_DEFINITIONS>, <FUNCTION_KEY_DEFINITIONS>
KEYBOARD_GET = $F2FD

KEYBOARD_GET_WAIT = $F302

KEYBOARD_GET_CLICK = $F31B

KEYBOARD_GET_LOOKUP = $F323

KEYBOARD_GET_TRANSLATED = $F32A

KEYBOARD_GET_SPECIAL = $F333

KEYBOARD_GET_LOWER = $F345

KEYBOARD_GET_UPPER = $F355

KEYBOARD_GET_UPPER_CASE = $F359

KEYBOARD_GET_CONTROL = $F360

KEYBOARD_GET_EOF = $F36C

KEYBOARD_GET_ERROR = $F372

KEYBOARD_GET_RETURN = $F376

KEYBOARD_GET_CLICK_KEY = $F37B

KEYBOARD_GET_DISCARD = $F38C

KEYBOARD_GET_FUNCTION = $F38F

KEYBOARD_GET_FUNCTION_KEY = $F39F

KEYBOARD_GET_CURSOR = $F3A5

KEYBOARD_GET_CHARACTER = $F3B4

KEYBOARD_GET_INVERSE = $F3CF

KEYBOARD_GET_STORE = $F3DA

KEYBOARD_GET_DONE = $F3DD

;; ESC ($1B): shows the next character, rather than obeying it.
;; Out: ESCFLG = $80
;; Uses: A
;; Keeps: X, Y
EDIT_ESCAPE = $F3E0

;; Cursor up ($1C): moves the cursor up a row, from the top row to the bottom one.
;;
;; The column stays. The cursor's logical line is found again, and BUFSTR pointed at its start.
;; Out: ROWCRS, LOGCOL, BUFSTR
;; Uses: A, X, BITMSK, HOLD1
;; See: <SCREEN_SET_BUFSTR>
EDIT_CURSOR_UP = $F3E6

EDIT_CURSOR_UP_ROW = $F3EE

EDIT_CURSOR_UP_DONE = $F3F0

;; Cursor down ($1D): moves the cursor down a row, from the bottom row to the top one.
;;
;; The column stays. The cursor's logical line is found again, and BUFSTR pointed at its start.
;; Out: ROWCRS, LOGCOL, BUFSTR
;; Uses: A, X, BITMSK, HOLD1
;; See: <SCREEN_SET_BUFSTR>
EDIT_CURSOR_DOWN = $F3F3

;; Cursor left ($1E): moves the cursor left a column, from the left margin to the right margin of the same row.
;; Out: COLCRS, LOGCOL
;; Uses: A, X, BITMSK, HOLD1
;; See: <SCREEN_FIND_LOGCOL>
EDIT_CURSOR_LEFT = $F400

EDIT_RIGHT_EDGE = $F40A

EDIT_CURSOR_LEFT_COLUMN = $F40C

EDIT_CURSOR_LEFT_DONE = $F40E

;; Cursor right ($1F): moves the cursor right a column, from the right margin to the left margin of the same row.
;; Out: COLCRS, LOGCOL
;; Uses: A, X, BITMSK, HOLD1
;; See: <SCREEN_FIND_LOGCOL>
EDIT_CURSOR_RIGHT = $F411

EDIT_LEFT_EDGE = $F41B

;; Clear screen ($7D): clears the screen, makes every row a logical line of its own, and homes the cursor.
;;
;; The screen's open uses it too. It clears from SAVMSC to RAMTOP and no further.
;; Out: A = 0, the cursor at the top left (see <HOME_CURSOR>)
;; Uses: X, Y, ADRESS
EDIT_CLEAR_SCREEN = $F420

EDIT_CLEAR_SCREEN_LOOP = $F429

EDIT_CLEAR_SCREEN_MAP = $F438

;; Puts the cursor in the top row at the left margin, or at column 0 in a graphics mode, as the start of a logical
;; line.
;;
;; The screen handler uses it when the cursor is out of range.
;; Out: A = 0, ROWCRS = 0, COLCRS, LOGCOL and BUFSTR+1 = the column, BUFSTR = 0
;; Uses: X
;; See: <SCREEN_LEFT_COLUMN>
HOME_CURSOR = $F440

;; Backspace ($7E): moves the cursor left and blanks the character there, going back to the end of the row above
;; from the start of a row.
;;
;; At the start of a logical line it does nothing. At the start of a later row of the logical line, that row is
;; deleted first when it's blank (<SCREEN_DROP_BLANK_LINE>).
;; Out: ROWCRS, COLCRS, LOGCOL, ATACHR = a space
;; Uses: A, X, Y
EDIT_BACKSPACE = $F450

EDIT_BACKSPACE_LEFT = $F45F

EDIT_BACKSPACE_BLANK = $F46F

EDIT_BACKSPACE_DONE = $F477

;; Tab ($7F): moves the cursor right to the next tab stop in its logical line, or to the start of the next logical
;; line.
;; Out: ROWCRS, COLCRS, LOGCOL
;; Uses: A, X, Y
;; See: <TABMAP>
EDIT_TAB = $F47A

EDIT_TAB_TEST = $F48B

EDIT_TAB_DONE = $F492

;; Set tab ($9F): makes the cursor's column in its logical line a tab stop.
;; Uses: A, X, BITMSK
;; See: <TABMAP>
EDIT_SET_TAB = $F495

;; Clear tab ($9E): stops the cursor's column in its logical line being a tab stop.
;; Uses: A, X, BITMSK
;; See: <TABMAP>
EDIT_CLEAR_TAB = $F49A

;; Insert character ($FF): moves the characters from the cursor to the end of its logical line right one place, and
;; blanks the cursor's place.
;;
;; A character moved past the end of a row moves to the next; when that row starts another logical line and the
;; character isn't a blank, a row is inserted for it (<SCREEN_ADVANCE_KEEP>), so the logical line grows. A blank
;; carried there is dropped. The last character of a full logical line is lost. The cursor stays where it was, less
;; any rows the screen scrolled up to make room (counted in SCRFLG).
;; Uses: A, X, Y, INSDAT, SCRFLG, TMPROW, TMPCOL
EDIT_INSERT_CHARACTER = $F49F

EDIT_INSERT_CHARACTER_LOOP = $F4AC

EDIT_INSERT_CHARACTER_END = $F4C6

EDIT_INSERT_CHARACTER_SCROLLED = $F4C9

EDIT_INSERT_CHARACTER_DONE = $F4D2

;; Delete character ($FE): removes the character at the cursor, moving the rest of its logical line left one place.
;;
;; The place at the end of the logical line is blanked, and its last row is deleted when that leaves it blank
;; (<SCREEN_DROP_BLANK_LINE>), so the logical line shrinks. The cursor stays.
;; Uses: A, X, Y, ADRESS, SAVADR, INSDAT, TMPROW, TMPCOL
EDIT_DELETE_CHARACTER = $F4D5

EDIT_DELETE_CHARACTER_LOOP = $F4D8

EDIT_DELETE_CHARACTER_END = $F4FE

;; Insert line ($9D): moves the cursor's row and those below it down a row, and blanks the cursor's row as the start
;; of a new logical line.
;; Out: COLCRS = LMARGN, LOGCOL
;; Uses: A, X, Y, ADRESS, SAVADR, TOADR, BITMSK
;; See: <INSERT_ROW>
EDIT_INSERT_LINE = $F50C

;; Inserts a blank row at the cursor's row, moving it and the rows below it down; the bottom row is lost.
;;
;; The rows move whole, 40 bytes at a time, down to the screen's or the text window's last. The blank row is blanked
;; from its left margin to its right.
;;
;; The screen handler uses it with carry clear when a logical line grows into the row below.
;; In: carry = set for the new row to start a logical line, clear for it to continue the one above
;; Out: COLCRS = LMARGN, LOGCOL
;; Uses: A, X, Y, ADRESS, SAVADR, TOADR, BITMSK
;; See: <SCREEN_INSERT_LOGMAP>, <SCREEN_PUSH_LINES>, <SCREEN_CLEAR_LINE>
INSERT_ROW = $F50D

INSERT_ROW_BLANK = $F51A

;; Delete line ($9C): deletes the cursor's logical line, moving the screen below it up, and puts the cursor at its
;; start.
;; Out: ROWCRS, COLCRS = LMARGN, LOGCOL
;; Uses: A, X, Y, ADRESS, BITMSK, HOLD1, COUNTR
;; See: <DELETE_ROWS>
EDIT_DELETE_LINE = $F520

;; Deletes the cursor's row, and the rows after it up to the next logical line, moving the screen below up a row
;; each time.
;;
;; Each new bottom row is blank and starts a logical line. The screen handler uses it to delete a blank row that
;; continues a logical line.
;; Out: COLCRS = LMARGN, LOGCOL
;; Uses: A, X, Y, ADRESS, BITMSK, HOLD1, COUNTR
;; See: <SCREEN_SCROLL_FROM>
DELETE_ROWS = $F527

DELETE_ROWS_MAP = $F529

;; Bell ($FD): sounds the console speaker, as 33 key clicks.
;;
;; The editor also rings it when the cursor reaches column $71 of a logical line, seven from its end.
;; Uses: X, Y
;; See: <SCREEN_CLICK>
EDIT_BELL = $F556

EDIT_BELL_LOOP = $F558

;; SHIFT+F2: moves the cursor to the bottom left corner of the screen.
;; Out: ROWCRS, COLCRS, LOGCOL
;; Uses: A, X, Y
EDIT_CURSOR_BOTTOM = $F55F

;; Reserves two bytes below ADRESS, for the address of the display list's closing JVB, which is written later.
;; Out: ADRESS = two bytes lower
;; Uses: A, SUBTMP
;; Keeps: X, Y
;; Errors: DSTAT = SCRMEM when the room reaches APPMHI
;; See: <SCREEN_RESERVE>
SCREEN_RESERVE_2 = $F565

;; Puts a mode line in the display list, scrolled when FINE is set.
;; In: A = the line's instruction
;; Out: ADRESS = one byte lower
;; Uses: A, Y, SUBTMP
;; Keeps: X
;; See: <SCREEN_PUT_BYTE>
SCREEN_PUT_SCROLLED = $F569

;; Puts a byte of the display list, which is built downward from its end, and moves ADRESS down past it.
;;
;; Once DSTAT holds an error, it does nothing.
;; In: A = the byte, ADRESS = where it goes
;; Out: ADRESS = one byte lower
;; Uses: A, Y, SUBTMP
;; Keeps: X
;; Errors: DSTAT = SCRMEM when the room reaches APPMHI
;; See: <SCREEN_RESERVE>
SCREEN_PUT_BYTE = $F570

;; Reserves a byte below ADRESS.
;; Out: ADRESS = one byte lower
;; Uses: A, SUBTMP
;; Keeps: X, Y
;; Errors: DSTAT = SCRMEM when the room reaches APPMHI
;; See: <SCREEN_RESERVE>
SCREEN_RESERVE_1 = $F578

;; Moves ADRESS down by A bytes, reserving them for the screen or its display list, and checks that it stays above
;; APPMHI, the top of the application's memory.
;;
;; The screen's open reserves memory downward from RAMTOP with it. Once DSTAT holds an error, it does nothing.
;; In: A = the number of bytes, ADRESS = the lowest byte reserved so far
;; Out: ADRESS = A bytes lower
;; Uses: A, SUBTMP
;; Keeps: X, Y
;; Errors: DSTAT = SCRMEM when ADRESS is at or below APPMHI
SCREEN_RESERVE = $F57A

SCREEN_RESERVE_CHECK = $F58D

SCREEN_RESERVE_FULL = $F59B

SCREEN_RESERVE_DONE = $F59F

;; Puts the last two lines of a finely scrolling text screen in the display list: the last, which doesn't scroll, and
;; the one before it, whose interrupt hides the last line's text.
;; In: X = the lines left to put
;; Out: X = one less, ADRESS = two bytes lower
;; Uses: A, Y, SUBTMP
;; Errors: DSTAT = SCRMEM when the room reaches APPMHI
;; See: <FINE_SCROLL_DLI>
SCREEN_PUT_LAST_LINE = $F5A0

;; Finds the cursor's byte on the screen and its pixel's mask in the byte.
;;
;; The row times 5, doubled as <MODE_LINE_SHIFTS> says, is the row's start; the column shifted right by
;; <MODE_PIXEL_SHIFTS> is the byte in it. TOADR starts at 1 and shifts left as often, so TOADR plus the pixel's place in
;; the byte indexes <PIXEL_MASKS>.
;; In: ROWCRS, COLCRS, DINDEX
;; Out: ADRESS = OLDADR = the byte's address, DMASK = SHFAMT = the pixel's mask, Y = 0
;; Uses: A, X, TOADR
SCREEN_LOCATE = $F5AC

SCREEN_LOCATE_BYTES = $F5C3

SCREEN_LOCATE_BYTES_LOOP = $F5C8

SCREEN_LOCATE_COLUMN_LOOP = $F5D9

SCREEN_LOCATE_ADD = $F5DF

SCREEN_LOCATE_SCREEN = $F5E5

SCREEN_ADVANCE_DONE = $F609

;; Moves the cursor on one column without changing the screen, wrapping to the next line at the right margin.
;;
;; INSDAT = 0 says the cursor is only moving: it neither scrolls nor extends a logical line.
;; Out: INSDAT = 0, LOGCOL = the cursor's column in its logical line
;; Uses: A, X, Y, HOLD1, HOLD3, BITMSK
;; See: <SCREEN_ADVANCE_KEEP>
SCREEN_ADVANCE = $F60A

;; Moves the cursor on one column after writing a character, wrapping to the next line at the right margin.
;;
;; INSDAT = EOL says a character was written: at the bottom the screen scrolls, and a full logical line ends.
;; Out: INSDAT = EOL, LOGCOL = the cursor's column in its logical line
;; Uses: A, X, Y, HOLD1, HOLD3, BITMSK, ADRESS, SAVADR, TOADR, COUNTR, SCRFLG, BUFSTR
;; See: <SCREEN_ADVANCE_KEEP>
SCREEN_ADVANCE_WRITE = $F60E

SCREEN_ADVANCE_1 = $F610

;; Moves the cursor on one column, wrapping to the next line at the right margin (GRAPHICS 0) or the screen's edge.
;;
;; A wrap in GRAPHICS 0 depends on INSDAT, which is zero when the cursor is only moving. A wrap off the third line of
;; a logical line, which can't grow further, starts a new logical line, and ends the line with an EOL when INSDAT is
;; nonzero. A wrap into a line that starts the next logical line inserts a blank line, to extend this logical line,
;; when INSDAT is nonzero. Wrapping off the bottom scrolls when INSDAT is nonzero (see <SCREEN_NEW_LINE>).
;; In: INSDAT = 0 to move only, or the character being written
;; Out: LOGCOL = the cursor's column in its logical line
;; Uses: A, X, Y, HOLD1, HOLD3, BITMSK, ADRESS, SAVADR, TOADR, COUNTR, SCRFLG, BUFSTR
;; See: <MODE_COLUMNS>
SCREEN_ADVANCE_KEEP = $F612

SCREEN_ADVANCE_CHECK = $F61A

SCREEN_ADVANCE_EDGE = $F62D

SCREEN_ADVANCE_WRAP = $F635

SCREEN_ADVANCE_NEXT = $F649

SCREEN_ADVANCE_FIND = $F65E

;; Ends the line with an EOL: moves the cursor to the start of the next line, which starts a new logical line, and
;; scrolls if it was the last.
;;
;; The screen editor's routine for EOL in <CONTROL_CODES>.
;; Out: INSDAT = EOL, ROWCRS, COLCRS = the start of the next line, LOGCOL = its column in its logical line
;; Uses: A, X, Y, HOLD1, HOLD3, BITMSK, ADRESS, COUNTR, SCRFLG, BUFSTR
;; See: <SCREEN_NEW_LINE>
SCREEN_NEW_LINE_EOL = $F661

;; Moves the cursor to the start of the next line, scrolling a text screen when it goes past the bottom and INSDAT is
;; nonzero.
;;
;; The bottom is the 24th line, the 4th of a split screen's text window when it is swapped in, or the mode's last row
;; (where the cursor is left out of range). Scrolling repeats until the top line starts a logical line, so whole
;; logical lines leave the screen; each scroll counts in SCRFLG and moves BUFSTR, the row the editor's input starts
;; on, up a line. The first line scrolled in starts a logical line when INSDAT is EOL, and continues the last one
;; otherwise.
;; In: INSDAT = 0 to move only, EOL to end the line, or the character being written
;; Out: ROWCRS, COLCRS = the start of the next line, LOGCOL = its column in its logical line
;; Uses: A, X, Y, HOLD1, HOLD3, BITMSK, ADRESS, COUNTR, SCRFLG, BUFSTR
SCREEN_NEW_LINE = $F665

SCREEN_NEW_LINE_ROWS = $F67B

SCREEN_NEW_LINE_BOTTOM = $F67E

SCREEN_NEW_LINE_SCROLL = $F691

SCREEN_NEW_LINE_LOGICAL = $F69D

SCREEN_NEW_LINE_DONE = $F6AB

;; Subtracts ENDPT from DRAWTO's row or column accumulator.
;; In: X = 0 for ROWAC, 2 for COLAC
;; Uses: A
;; Keeps: X, Y
SCREEN_SUBTRACT_ENDPT = $F6AE

;; Checks the cursor before a screen editor operation, first reopening a full screen in GRAPHICS 0 when it is in
;; another mode.
;;
;; A split screen's text window is left as it is.
;; Out: DSTAT = SUCCES
;; Uses: A, X, Y, BRKKEY
;; Errors: as <SCREEN_CHECK_CURSOR>'s
;; See: <EDITOR_OPEN>
SCREEN_EDITOR_CHECK = $F6BC

;; Checks that the cursor is on the screen and that BREAK hasn't been pressed, and if not returns to the handler's
;; caller with an error.
;;
;; It first limits RMARGN to 39. A cursor out of range is moved home (<HOME_CURSOR>). On an error it drops its caller's
;; return address, swaps a swapped-in text window back, and leaves through the handlers' return, <DISPLAY_RETURN>, with
;; the status in Y.
;; Out: DSTAT = SUCCES, BRKKEY = $80
;; Uses: A, X
;; Errors: DSTAT, Y = CRSROR when the cursor is out of range, BRKABT when BREAK was pressed; the return is to the
;;   caller's caller
SCREEN_CHECK_CURSOR = $F6CA

SCREEN_CHECK_CURSOR_ROW = $F6D2

SCREEN_CHECK_CURSOR_NARROW = $F6EB

SCREEN_CHECK_CURSOR_COLUMN = $F6EF

SCREEN_CHECK_CURSOR_IN = $F6F8

SCREEN_CHECK_CURSOR_OUT = $F705

SCREEN_CHECK_CURSOR_ERROR = $F70A

SCREEN_CHECK_CURSOR_RETURN = $F715

;; Takes the cursor off the screen, putting back the character it covered.
;; In: OLDCHR = the character, OLDADR = its address
;; Out: Y = 0
;; Uses: A
;; Keeps: X
SCREEN_ERASE_CURSOR = $F718

SCREEN_ERASE_CURSOR_DONE = $F722

;; Finds a bit of the map that TABMAP and LOGMAP make together: bits 0-119 are TABMAP's tab stops, one for each
;; column of a logical line, and bits 120-143 are LOGMAP's, one for each row that starts a logical line.
;;
;; Each byte's bit 7 comes first.
;; In: A = the bit's number
;; Out: A, X = the byte's offset from TABMAP, BITMSK = the bit's mask
;; Keeps: Y
;; See: <BIT_MASKS>
SCREEN_MAP_POSITION = $F723

;; Moves LOGMAP's bits up a row, for a scroll, with carry as the bottom row's.
;; In: carry = set when the bottom row starts a logical line
;; Keeps: A, X, Y
SCREEN_SCROLL_LOGMAP = $F732

;; Sets or clears a bit of the tab and logical line map, as carry says.
;; In: A = the bit's number, carry = set to set it, clear to clear it
;; Uses: A, X, BITMSK
;; Keeps: Y
;; See: <SCREEN_MAP_POSITION>
SCREEN_MAP_WRITE = $F73C

;; Sets a bit of the tab and logical line map, such as a tab stop.
;; In: A = the bit's number
;; Uses: A, X, BITMSK
;; Keeps: Y
;; See: <SCREEN_MAP_POSITION>
SCREEN_MAP_SET = $F73E

;; Clears a bit of the tab and logical line map, such as a tab stop.
;; In: A = the bit's number
;; Uses: A, X, BITMSK
;; Keeps: Y
;; See: <SCREEN_MAP_POSITION>
SCREEN_MAP_CLEAR = $F74A

;; Tests whether the cursor's row starts a logical line.
;; Out: carry = set when it does
;; Uses: A, X, BITMSK
;; Keeps: Y
SCREEN_CURSOR_LINE_STARTS = $F758

;; Tests whether a row starts a logical line.
;; In: A = the row
;; Out: carry = set when it does
;; Uses: A, X, BITMSK
;; Keeps: Y
SCREEN_ROW_STARTS = $F75A

;; Tests whether a row, plus carry, starts a logical line: with carry set, the row after A.
;; In: A = the row, carry = set for the next row
;; Out: carry = set when it starts a logical line
;; Uses: A, X, BITMSK
;; Keeps: Y
SCREEN_ROW_STARTS_PLUS = $F75B

;; Tests a bit of the tab and logical line map.
;; In: A = the bit's number
;; Out: carry = set when the bit is set
;; Uses: A, X, BITMSK
;; Keeps: Y
;; See: <SCREEN_MAP_POSITION>
SCREEN_MAP_TEST = $F75D

SCREEN_MAP_TEST_DONE = $F769

;; Converts the internal code in CHAR to ATASCII, in ATACHR; in the pixel modes, GRAPHICS 3-11 and 14-15, the value is
;; copied as it is.
;; In: CHAR = the internal code or pixel value, DINDEX = the display mode
;; Out: A, ATACHR = the ATASCII character or pixel value
;; Uses: X, Y
;; See: <INTERNAL_TO_ATASCII>
SCREEN_TO_ATASCII = $F76A

SCREEN_TO_ATASCII_TEXT = $F77B

SCREEN_TO_ATASCII_DONE = $F78A

SCREEN_PUSH_LINES_DONE = $F78D

;; Moves the rows from the cursor's down a row, losing the last, for an inserted line.
;; In: ROWCRS = the row
;; Uses: A, X, Y, SAVADR, TOADR
SCREEN_PUSH_LINES = $F78E

SCREEN_PUSH_LINES_LOOP = $F79F

SCREEN_PUSH_LINES_COPY = $F7A7

;; Moves LOGMAP's bits from the cursor's row down a row, for an inserted line, with carry as the inserted row's.
;; In: ROWCRS = the inserted row, carry = set when it starts a logical line
;; Uses: A, X, Y, BITMSK
SCREEN_INSERT_LOGMAP = $F7C2

SCREEN_INSERT_LOGMAP_LOOP = $F7C5

SCREEN_INSERT_LOGMAP_ROW = $F7D9

;; Clears the cursor's line from the left margin to the right.
;; Out: COLCRS = LMARGN, ADRESS = the line's address at the margin, Y = $FF
;; Uses: A, X, OLDADR, DMASK, SHFAMT, TOADR
;; See: <SCREEN_LOCATE>
SCREEN_CLEAR_LINE = $F7E2

SCREEN_CLEAR_LINE_LOOP = $F7F1

;; Scrolls the screen up a line, with carry saying whether the new bottom line starts a logical line.
;;
;; Every byte from SAVMSC up to RAMTOP takes the byte a line after it; the last line's are cleared.
;; In: carry = set when the bottom line starts a logical line
;; Out: LOGCOL = the cursor's column in its logical line, HOLD1 = the row its logical line starts on
;; Uses: A, X, Y, ADRESS, BITMSK, COUNTR, VSFLAG
;; Entry: SCREEN_SCROLL_FROM = moves the lines up from ADRESS only, without LOGMAP
SCREEN_SCROLL = $F7F7

SCREEN_SCROLL_WAIT = $F7FF

SCREEN_SCROLL_WAIT_LAST = $F809

SCREEN_SCROLL_WAIT_FRAME = $F810

SCREEN_SCROLL_WAIT_LINE = $F822

SCREEN_SCROLL_NOW = $F827

;; Moves the rows from ADRESS to the end of the screen up a row, and blanks the last.
;;
;; The rows below ADRESS's move up in blocks of 240 bytes, with Y going up to 0, so the first block is as much as brings
;; the rest to a whole number of blocks below RAMTOP.
;; In: ADRESS = the row to lose
;; Out: LOGCOL = the cursor's column in its logical line, HOLD1 = the row its logical line starts on
;; Uses: A, X, Y, ADRESS, COUNTR, BITMSK
SCREEN_SCROLL_FROM = $F82A

SCREEN_SCROLL_COUNT = $F82E

SCREEN_SCROLL_REMAINDER = $F839

SCREEN_SCROLL_ALIGN = $F847

SCREEN_SCROLL_BLOCK = $F855

SCREEN_SCROLL_COPY = $F862

SCREEN_SCROLL_BLANK = $F87C

SCREEN_SCROLL_STORE = $F889

;; Works out LOGCOL, the cursor's column in its logical line, from the rows above it back to the row the logical
;; line starts on.
;; Out: LOGCOL = 40 for each row above the cursor's in the logical line, plus COLCRS; HOLD1 = the logical line's first
;;   row
;; Uses: A, X, BITMSK
;; Keeps: Y
SCREEN_FIND_LOGCOL = $F88E

SCREEN_FIND_LOGCOL_LOOP = $F896

SCREEN_FIND_LOGCOL_ADD = $F8A9

;; Measures the logical line the editor returns after RETURN, from BUFSTR to its end without trailing blanks.
;;
;; It moves a copy of the cursor from BUFSTR until it enters the next logical line or reaches the bottom of the
;; screen, then back over blanks. The cursor itself is kept.
;; In: BUFSTR = the row and column the line starts on
;; Out: BUFCNT = the number of characters to return, plus 1
;; Uses: A, X, Y, INSDAT, HOLD1, HOLD3, BITMSK, TMPROW, TMPCOL, ADRESS, OLDADR, DMASK, SHFAMT, TOADR, CHAR
;; Keeps: ROWCRS, COLCRS, LOGCOL
SCREEN_MEASURE_LINE = $F8B1

SCREEN_MEASURE_LINE_LOOP = $F8C3

SCREEN_MEASURE_LINE_BOTTOM = $F8CB

SCREEN_MEASURE_LINE_STEP = $F8DA

SCREEN_MEASURE_LINE_TRIM = $F8EA

SCREEN_MEASURE_LINE_NEXT = $F902

SCREEN_MEASURE_LINE_DONE = $F906

;; Makes the start of the cursor's logical line the start of the editor's input, in BUFSTR, after the cursor moves up
;; or down.
;; Out: BUFSTR = the logical line's first row, BUFSTR+1 = LMARGN, LOGCOL = the cursor's column in its logical line
;; Uses: A, X, HOLD1, BITMSK
;; Keeps: Y
SCREEN_SET_BUFSTR = $F90C

SCREEN_DROP_BLANK_LINE_DONE = $F917

;; Deletes the last line of the logical line before the cursor's when it has become blank, after a character was
;; deleted.
;;
;; When the cursor is at the start of a logical line, it moves up to the line before, then joins
;; <SCREEN_DROP_BLANK_LINE>.
;; Uses: A, X, Y, ROWCRS, ADRESS, OLDADR, DMASK, SHFAMT, TOADR, HOLD1, BITMSK, COUNTR
;; See: <SCREEN_DROP_BLANK_LINE>
SCREEN_DROP_LAST_LINE = $F918

SCREEN_DROP_LAST_LINE_1 = $F920

;; Deletes the cursor's line when it is blank, unless it is the first line of its logical line.
;;
;; It checks RMARGN - LMARGN + 1 bytes from the cursor, which is at the left margin when the editor calls it. The
;; deletion is the editor's delete line, from <DELETE_ROWS>, which shortens the logical line.
;; Uses: A, X, Y, ADRESS, OLDADR, DMASK, SHFAMT, TOADR, HOLD1, BITMSK, COUNTR
SCREEN_DROP_BLANK_LINE = $F923

SCREEN_DROP_BLANK_LINE_LOOP = $F932

;; Looks ATACHR up in the screen editor's control codes.
;; In: ATACHR = the character
;; Out: zero = set when it is a control code, X = its entry's offset in CONTROL_CODES
;; Uses: A
;; Keeps: Y
;; See: <CONTROL_CODES>
SCREEN_FIND_CONTROL_CODE = $F93C

SCREEN_FIND_CONTROL_CODE_LOOP = $F93E

SCREEN_FIND_CONTROL_CODE_DONE = $F94B

;; Saves the cursor's row and column in TMPROW and TMPCOL.
;; Out: X = $FF
;; Uses: A
;; Keeps: Y
;; See: <SCREEN_RESTORE_CURSOR>
SCREEN_SAVE_CURSOR = $F94C

SCREEN_SAVE_CURSOR_LOOP = $F94E

;; Puts back the cursor's row and column from TMPROW and TMPCOL.
;; Out: X = $FF
;; Uses: A
;; Keeps: Y
;; See: <SCREEN_SAVE_CURSOR>
SCREEN_RESTORE_CURSOR = $F957

SCREEN_RESTORE_CURSOR_LOOP = $F959

SCREEN_SWAP_RETURN = $F962

;; Swaps the split screen's text window's cursor and screen variables (TXTROW to TXTOLD) with the main ones
;; (ROWCRS to OLDADR), and turns SWPFLG over; on a full screen it does nothing.
;;
;; The editor works on the text window by swapping its variables in, and swaps them out again before it returns.
;; Out: Y = DSTAT as it was, A = ATACHR, DSTAT = SUCCES
;; Uses: X, SWPFLG
;; See: <DISPLAY_RETURN>
SCREEN_SWAP_WINDOW = $F962

SCREEN_SWAP_WINDOW_LOOP = $F96B

SCREEN_SWAP_WINDOW_DONE = $F980

;; Clicks the speaker in CONSOL, for a key and, 33 times over, the bell.
;;
;; X counts down by 2 a line pair, and is written to CONSOL, whose bit 3, the speaker, turns over every 8.
;; Out: X = $FE
;; Keeps: A, Y
SCREEN_CLICK = $F983

SCREEN_CLICK_LOOP = $F986

SCREEN_CLICK_WAIT = $F98C

;; Moves the cursor to the left margin, or to column 0 in a graphics mode; COLCRS+1 is unchanged.
;; Out: A, COLCRS = the column
;; Uses: X
;; Keeps: Y
SCREEN_LEFT_COLUMN = $F997

SCREEN_LEFT_COLUMN_MARGIN = $F9A1

SCREEN_LEFT_COLUMN_SET = $F9A3

;; Points ADRESS at the screen's top left corner, SAVMSC.
;; Out: A = SAVMSC's high byte, ADRESS = SAVMSC
;; Keeps: X, Y
SCREEN_TOP_ADDRESS = $F9A6

;; The display handler's SPECIAL entry: runs DRAWTO (CDRAW) or FILL (CFILL), and refuses any other command.
;; In: ICCOMZ = the command
;; Out: Y = the status: NVALID for another command, otherwise as <DRAW_LINE>'s
;; Uses: A, X
;; See: <DRAW_LINE>
SCREEN_SPECIAL = $F9AF

SCREEN_SPECIAL_FILL = $F9BE

;; Draws a line in ATACHR's colour from the last point drawn (OLDROW, OLDCOL) to the cursor, optionally filling.
;;
;; The longer of the row and column changes is ENDPT, the number of points drawn after the first; the first isn't
;; drawn again. For each point, DELTAR is added to ROWAC and DELTAC to COLAC, and an accumulator that reaches ENDPT
;; steps its axis by ROWINC or COLINC and drops by ENDPT. The longer axis so steps every time; the shorter one's
;; accumulator starts at half of ENDPT, so its steps fall midway.
;;
;; When filling, each point is followed by a run to the right in FILDAT's colour, up to the first point that isn't
;; colour 0, wrapping from the right edge to the left edge of the same row.
;;
;; It ends with the cursor at the line's end. The next DRAWTO starts from OLDROW and OLDCOL, the last point drawn,
;; which after a FILL can be the end of the last run rather than the line's end. A point out of range for the mode
;; ends it with CRSROR, and BREAK with BRKABT (<SCREEN_CHECK_CURSOR>).
;; In: X = 1 to fill, 0 not to, ATACHR = the line's colour, FILDAT = the fill's colour
;; Out: Y = the status, A = ATACHR
;; Uses: X, FILFLG, NEWROW, NEWCOL, ROWAC, COLAC, ENDPT, DELTAR, DELTAC, ROWINC, COLINC, COUNTR, OLDROW, OLDCOL,
;;   HOLD4, TMPROW, TMPCOL
DRAW_LINE = $F9BF

DRAW_LINE_COLUMNS = $F9F1

DRAW_LINE_START = $FA19

DRAW_LINE_CLEAR = $FA1F

DRAW_LINE_LONGER = $FA40

DRAW_LINE_LOOP = $FA4D

DRAW_LINE_ROW = $FA56

DRAW_LINE_ROW_TEST = $FA61

DRAW_LINE_ROW_STEP = $FA6F

DRAW_LINE_COLUMN = $FA7C

DRAW_LINE_COLUMN_STEP = $FA95

DRAW_LINE_RIGHT = $FAAA

DRAW_LINE_COLUMN_DONE = $FAB0

DRAW_LINE_PLOT = $FAB5

DRAW_LINE_FILL = $FAC9

DRAW_LINE_FILL_DONE = $FAE6

DRAW_LINE_COUNT = $FAEF

DRAW_LINE_DONE = $FB01

;; The mask of the column's bits that say a pixel's place in its byte, by the mode's pixel shift.
;; See: <SCREEN_LOCATE>, <MODE_PIXEL_SHIFTS>
PIXEL_COLUMN_MASKS = $FB04

;; The colours the screen's open puts in COLOR0-COLOR4: orange, light green, dark blue, red and black.
DEFAULT_COLOURS = $FB08

;; The control codes the screen editor obeys, unless ESC came before or DSPFLG is set, each a `CONTROL_CODE`.
;;
;; <SCREEN_FIND_CONTROL_CODE> searches it; the editor jumps to the routine with the character in ATACHR.
;; See: <SCREEN_FIND_CONTROL_CODE>
CONTROL_CODES = $FB0D

;; The cursor moves the function keys make with SHIFT, each a `CONTROL_CODE`, which the editor obeys when SUPERF is set.
;;
;; <SCREEN_FIND_CONTROL_CODE> finds the character in <CONTROL_CODES>, and the editor then looks here for its routine, so
;; these are in the same order as the four cursor moves there.
SUPER_CONTROL_CODES = $FB3D

;; What to OR into an ATASCII character, with its bits 5 and 6 cleared, for its internal code, indexed by those two
;; bits: $00-$1F become $40-$5F, $20-$3F become $00-$1F, $40-$5F become $20-$3F, and $60-$7F stay.
;; See: <INTERNAL_TO_ATASCII>
ATASCII_TO_INTERNAL = $FB49

;; What to OR into an internal code, with its bits 5 and 6 cleared, for its ATASCII character, indexed by those two
;; bits: the reverse of <ATASCII_TO_INTERNAL>.
;; See: <SCREEN_TO_ATASCII>
INTERNAL_TO_ATASCII = $FB4D

;; The keyboard's definition: the ATASCII character for each key code, 64 alone, then 64 with SHIFT, then 64 with
;; CTRL. The keyboard handler takes CTRL+SHIFT combinations as none.
;;
;; The key code's bits 0-5 are the key, bit 6 SHIFT and bit 7 CTRL. The keys, eight codes to a row, with (none)
;; for the codes no key gives:
;;
;; > $00: L J ; F1 F2 K + *
;; > $08: O (none) P U RETURN I - =
;; > $10: V HELP C F3 F4 B X Z
;; > $18: 4 (none) 3 6 ESC 5 2 1
;; > $20: , SPACE . N (none) M / ATARI
;; > $28: R (none) E Y TAB T W Q
;; > $30: 9 (none) 0 7 BACK-S 8 < >
;; > $38: F H D (none) CAPS/LOWR G S A
;;
;; The codes $80-$85 are the keyboard handler's own, <KEYDEF_NONE> to <KEYDEF_END_OF_FILE>, and so are $89-$8D,
;; <KEYDEF_CLICK> and <KEYDEF_F1> to F4, and in the 1200XL's revision 10 $88, `KEYDEF_GONZO`. HELP and most of the
;; function keys with CTRL never get here either. CTRL+1 never gets here: the keyboard interrupt toggles SSFLAG for it.
;; In revision 10 a held CTRL+F4 does get here, as it repeats, and types nothing.
KEYBOARD_DEFINITIONS = $FB51

;; The function keys' definitions: the character for F1 to F4 alone and then with SHIFT.
;;
;; They are the four cursor characters, and the <KEYDEF_SUPER> values, which move the cursor to an edge of the screen.
;; See: <FKDEF>
FUNCTION_KEY_DEFINITIONS = $FC11

;; The keyboard interrupt's handler: puts the new key's code in CH for <KEYBOARD_GET>, or does what the key is for.
;;
;; CTRL+1 toggles SSFLAG; HELP sets HELPFG; CTRL+F1 turns the keyboard off and on, and light 1 with it; CTRL+F2 turns
;; the screen off until the next key; CTRL+F4 swaps the character sets, with light 2 on for the international one. The
;; lights are the 1200XL's: their bits of PORTB drive nothing on a 600XL or an 800XL, and choose the bank on a 130XE.
;; The same key again before the vertical blank has counted KEYDEL down is a bounce, and ignored. A key other than
;; CTRL+F2, while the keyboard is on, ends attract mode and restarts the auto-repeat delay, which the vertical blank
;; counts. It ends with PLA and RTI, the IRQ handler having pushed A before jumping through VKEYBD.
;; Uses: CH, CH1, KEYDEL, KEYDIS, HELPFG, ATRACT, SSFLAG, SRTIMR, SDMCTL, DMASAV, CHBAS, CHSALT, PORTB
;; Keeps: A, X, Y
;; See: <VKEYBD>, <IRQ_ENTRY>
KEYBOARD_IRQ = $FC19

KEYBOARD_IRQ_NEW = $FC2D

KEYBOARD_IRQ_LIGHT_1_ON = $FC41

KEYBOARD_IRQ_LIGHT_1 = $FC44

KEYBOARD_IRQ_ENABLED = $FC47

KEYBOARD_IRQ_HELP = $FC5C

KEYBOARD_IRQ_STORE = $FC67

KEYBOARD_IRQ_TAKEN = $FC6D

KEYBOARD_IRQ_HELD = $FC76

KEYBOARD_IRQ_DONE = $FC87

KEYBOARD_IRQ_FUNCTION = $FC90

KEYBOARD_IRQ_LIGHT_2_ON = $FCAE

KEYBOARD_IRQ_SCREEN_OFF = $FCB5

;; The display list interrupt of a finely scrolling screen, at the last line but one: gives the text of the last line
;; the background's colour, so the row that comes up behind it stays hidden until it has moved into place.
;; Uses: COLPF1
;; See: <SCREEN_PUT_LAST_LINE>, <EDITOR_OPEN>
FINE_SCROLL_DLI = $FCC4

;; <SCREEN_CLICK>'s address in rev. B
SCREEN_CLICK_REV_B = $FCD8

;; Initializes the cassette handler: sets the baud rate, CBAUDL/CBAUDH, to 600 baud.
;; Out: A = >SIO_CASSETTE_DIVIDER
;; Keeps: X, Y
;; Entry: CASSETTE_SPECIAL = returns at once, for SPECIAL, which the cassette lacks: Y is CIO's FNCNOT
CASSETTE_INIT = $FCDB

CASSETTE_SPECIAL = $FCE5

;; The cassette's OPEN: opens the tape for reading or writing, as ICAX1Z says.
;;
;; ICAX2Z picks the gaps between records, kept in FTYPE: negative for short ones, written and read without stopping
;; the motor. An open mode that is neither reading nor writing returns with CIO's FNCNOT, where the OS User's Manual
;; says NVALID.
;; In: ICAX1Z = the open mode, OREAD or OWRIT, ICAX2Z = the gaps' type
;; Out: Y = the status; the flags don't follow it
;; Uses: A, X, FTYPE, WMODE, FEOF, BPTR, BLIM, FREQ, PACTL, CDTMV3, CDTMF3, AUDF3, AUDF4, DDEVIC, SSKCTL, SKCTL, POKMSK
;; Errors: Y = BRKABT for BREAK, or the keyboard's status
;; See: <CASSETTE_OPEN_READ>, <CASSETTE_OPEN_WRITE>
CASSETTE_OPEN = $FCE6

;; Opens the tape for reading, through CSOPIV: beeps once, waits for a key, then starts the motor and waits about 10
;; seconds for the leader to go by.
;;
;; The buffer is left empty, so the first get reads a record. BREAK isn't tested during the wait.
;; In: FTYPE = the gaps' type
;; Out: Y = the status; the flags don't follow it
;; Uses: A, X, WMODE, FEOF, BPTR, BLIM, FREQ, CDTMV3, CDTMF3, PACTL
;; Errors: Y = the keyboard's status: BRKABT for BREAK, EOFERR for CTRL+3
;; Entry: CASSETTE_OPEN_BREAK = ends an open for BREAK, with Y = BRKABT and BRKKEY set again,
;;   CASSETTE_OPEN_FAILED = ends an open that failed, with Y = the status
;; See: <CSOPIV>, <CASSETTE_BEEP>
CASSETTE_OPEN_READ = $FCF7

CASSETTE_OPEN_MOTOR = $FD05

CASSETTE_OPEN_READ_WAIT = $FD1B

CASSETTE_OPEN_BREAK = $FD2A

CASSETTE_OPEN_FAILED = $FD2E

;; Opens the tape for writing: beeps twice, waits for a key, then starts the motor and writes about 20 seconds of
;; leader.
;;
;; SENDEV puts POKEY in two-tone mode, so the leader is the steady mark tone, channel 1's.
;; In: FTYPE = the gaps' type
;; Out: Y = the status; the flags don't follow it
;; Uses: A, X, WMODE, BPTR, FREQ, PACTL, AUDF3, AUDF4, DDEVIC, CDTMV3, CDTMF3, SSKCTL, SKCTL, POKMSK (SENDEV)
;; Errors: Y = BRKABT for BREAK, or the keyboard's status
;; Entry: CASSETTE_OPEN_DONE = ends an open that succeeded, with Y = SUCCES
;; See: <CASSETTE_BEEP>, <SENDEV>
CASSETTE_OPEN_WRITE = $FD34

CASSETTE_OPEN_WRITE_WAIT = $FD6A

CASSETTE_OPEN_DONE = $FD77

;; The cassette's GET: returns the next byte of the file, reading a record when the buffer is used up.
;; Out: A = the byte, Y = the status, negative = set on an error or at the end of the file
;; Uses: X, BPTR, BLIM, FEOF, DDEVIC..DAUX2
;; Errors: Y = EOFERR at the end of the file, or SIO's status
;; Entry: CASSETTE_GET_DONE = returns, for <CASSETTE_READ_BLOCK>'s errors
;; See: <CASSETTE_READ_BLOCK>
CASSETTE_GET = $FD7A

CASSETTE_GET_DONE = $FD8C

;; Reads a record into CASBUF, through RBLOKV, then returns its first byte as <CASSETTE_GET> does.
;;
;; A full record holds 128 bytes and a partial one as many as its last byte says. An end-of-file record sets FEOF, and
;; every get after it returns EOFERR. A partial record that counts 0 bytes is passed over to the next record.
;; In: FTYPE = the gaps' type
;; Out: A = the byte, Y = the status, negative = set on an error or at the end of the file
;; Uses: X, BPTR, BLIM, FEOF, DDEVIC..DAUX2
;; Errors: Y = EOFERR at the end of the file, or SIO's status
;; Entry: CASSETTE_READ_BLOCK_EOF = returns EOFERR, for <CASSETTE_GET>
;; See: <RBLOKV>, <CASSETTE_SIO>
CASSETTE_READ_BLOCK = $FD8D

CASSETTE_READ_BLOCK_LIMIT = $FDA9

CASSETTE_READ_BLOCK_END = $FDAF

CASSETTE_READ_BLOCK_EOF = $FDB1

;; The cassette's PUT: adds a byte to the record in CASBUF, writing it as a full record when it holds 128 bytes.
;; In: A = the byte
;; Out: Y = SUCCES, or the status when a record was written; the flags don't follow it
;; Uses: A, X, BPTR, DDEVIC..DAUX2
;; Errors: Y = SIO's status
;; See: <CASSETTE_WRITE_RECORD>
CASSETTE_PUT = $FDB4

CASSETTE_PUT_RECORD = $FDC2

;; The cassette's STATUS, which has nothing to tell.
;; Out: Y = SUCCES
;; Keeps: A, X
CASSETTE_STATUS = $FDCC

;; The cassette's CLOSE: after writing, writes what is left in a partial record and then the end-of-file record; then
;; stops the motor.
;;
;; A partial record's unused bytes are whatever the buffer held. An error writing it skips the end-of-file record.
;; In: WMODE = negative when writing
;; Out: Y = the status; the flags don't follow it
;; Uses: A, X, CASBUF, DDEVIC..DAUX2
;; Errors: Y = SIO's status
;; See: <CASSETTE_WRITE_RECORD>
CASSETTE_CLOSE = $FDCF

CASSETTE_CLOSE_MOTOR_OFF = $FDD6

CASSETTE_CLOSE_WRITE = $FDDC

CASSETTE_CLOSE_END = $FDEA

CASSETTE_CLOSE_CLEAR = $FDEE

;; Beeps the console speaker a number of times, then waits for a key, the prompt to set up the tape.
;;
;; Each beep is half a second of a tone made by toggling CONSOL's speaker bit in a delay loop, timed by RTCLOK, and the
;; beeps are a sixth of a second apart. The key comes from the keyboard handler's GET.
;; In: A = the number of beeps
;; Out: Y = the keyboard's status, A = Y, negative = set on an error
;; Uses: X, FREQ, CONSOL
;; Errors: Y = BRKABT for BREAK, EOFERR for CTRL+3
;; See: <CASSETTE_WAIT_KEY>
CASSETTE_BEEP = $FDFC

CASSETTE_BEEP_NEXT = $FDFE

CASSETTE_BEEP_CYCLE = $FE07

CASSETTE_BEEP_HIGH = $FE10

CASSETTE_BEEP_LOW = $FE18

CASSETTE_BEEP_GAP_WAIT = $FE2B

CASSETTE_BEEP_KEY = $FE31

;; Waits for a key through the keyboard handler's GET, whose address less 1 it pushes from KEYBDV and returns to.
;; Out: A = the key, Y = the status: BRKABT for BREAK, EOFERR for CTRL+3
;; See: <KEYBDV>
CASSETTE_WAIT_KEY = $FE36

;; Reads or writes a record of CASBUF through SIO, with the gaps FTYPE asks for.
;; In: A = CASSETTE_READ or CASSETTE_WRITE, FTYPE = the gaps' type
;; Out: Y = the status, negative = set on an error
;; Uses: A, X, DDEVIC..DAUX2
;; Errors: Y = SIO's status
;; See: <SIOV>
CASSETTE_SIO = $FE3F

CASSETTE_SIO_DIRECTION = $FE70

;; Writes CASBUF's record with its speed bytes and the control byte given.
;; In: A = the control byte, CASSETTE_FULL, CASSETTE_PARTIAL or CASSETTE_END
;; Out: Y = the status, negative = set on an error
;; Uses: A, X, CASBUF..CASBUF+2, DDEVIC..DAUX2
;; Errors: Y = SIO's status
;; See: <CASSETTE_SIO>
CASSETTE_WRITE_RECORD = $FE7C

;; The high byte of the leader written, about 20 seconds.
CASSETTE_WRITE_LEADERS_HIGH = $FE8D

;; The low byte of the leader written.
CASSETTE_WRITE_LEADERS_LOW = $FE8F

;; The high byte of the wait for the leader to go by when reading, about 10 seconds.
CASSETTE_READ_WAITS_HIGH = $FE91

;; The low byte of the wait for the leader when reading.
CASSETTE_READ_WAITS_LOW = $FE93

;; The length of a beep, half a second.
CASSETTE_BEEP_TIMES = $FE95

;; The gap between two beeps.
CASSETTE_BEEP_GAPS = $FE97

;; Initializes the printer handler: sets the timeout, PTIMOT, to 30 seconds.
;; Out: A = PRINTER_FIRST_TIMEOUT
;; Keeps: X, Y
;; See: <PRINTER_STATUS>
PRINTER_INIT = $FE99

;; The address of DVSTAT, where a status goes, for <PRINTER_SET_DCB>.
PRINTER_STATUS_ADDRESS = $FE9F

;; The address of PRNBUF, the line buffer, for <PRINTER_SET_DCB>.
PRINTER_BUFFER_ADDRESS = $FEA1

;; The printer's STATUS: reads its 4-byte status into DVSTAT, and keeps its timeout from it in PTIMOT.
;;
;; The command's auxiliary byte is also 'S'. PBUFSZ is left at 4 until the next put or close sets it from the mode.
;; Out: Y = the status, negative = set on an error (on success the flags follow PTIMOT), DVSTAT = the printer's status
;; Uses: A, X, PBUFSZ, DDEVIC..DAUX1
;; Errors: Y = SIO's status: TIMOUT, DNACK, DERROR, FRMERR, OVRRUN, CHKERR or BRKABT
;; Entry: PRINTER_STATUS_DONE = returns at once, for GET and SPECIAL, which the printer lacks: Y is CIO's FNCNOT
;; See: <PRINTER_SAVE_TIMEOUT>
PRINTER_STATUS = $FEA3

PRINTER_STATUS_DONE = $FEC1

;; The printer's OPEN: reads the printer's status, for its timeout, and empties the line buffer.
;;
;; The printer's mode is read from ICAX2Z on each put and close, so the open doesn't look at it.
;; Out: Y = the status; the flags don't follow it
;; Uses: A, X, PBPNT, PBUFSZ, DDEVIC..DAUX1
;; Errors: Y = SIO's status: TIMOUT, DNACK, DERROR, FRMERR, OVRRUN, CHKERR or BRKABT
;; See: <PRINTER_STATUS>
PRINTER_OPEN = $FEC2

;; The printer's PUT BYTE: puts the character in the line buffer, and prints the line when it is full or ended.
;; In: A = the character, X = the IOCB's offset, which only the 800XL's and later builds use
;; Out: Y = the status
;; Uses: A, X, PRNBUF, PBPNT, PBUFSZ
PRINTER_PUT = $FECB

PRINTER_PUT_PAD = $FEEB

PRINTER_PUT_PAD_LOOP = $FEED

PRINTER_PUT_LINE = $FEF6

;; The printer's CLOSE: ends and prints a line that is waiting.
;; Out: Y = the status
;; Uses: A, X
PRINTER_CLOSE = $FF07

;; Fills in DDEVIC..DAUX1 for the printer, with DCOMND and DAUX1 already set.
;;
;; A status receives; a line is sent. The byte count is PBUFSZ and the timeout PTIMOT.
;; In: X = the buffer's low byte, Y = its high byte, DCOMND = the command
;; Uses: A, X, DBUFLO/DBUFHI, DDEVIC, DUNIT, DSTATS, DBYTLO/DBYTHI, DTIMLO
;; Keeps: Y
PRINTER_SET_DCB = $FF14

PRINTER_SET_DCB_1 = $FF2F

;; Keeps the printer's timeout from the status in DVSTAT, in PTIMOT.
;; Out: A = PTIMOT = the timeout, in seconds
;; Keeps: X, Y
PRINTER_SAVE_TIMEOUT = $FF44

;; Sets up a line for the mode in ICAX2Z: its length in PBUFSZ, and a write command with the mode as its auxiliary
;; byte.
;;
;; A mode other than 'N', 'D' or 'S' is taken as 'N'. The OS User's Manual names 'W' for wide printing, but the code
;; tests 'D'.
;; In: ICAX2Z = the mode
;; Out: PBUFSZ = the line's length, DCOMND = 'W', DAUX1 = the mode
;; Uses: A, X, Y
PRINTER_SET_MODE = $FF4B

PRINTER_SET_MODE_TEST = $FF4F

PRINTER_SET_MODE_DOUBLE = $FF57

PRINTER_SET_MODE_SIDEWAYS = $FF5F

PRINTER_SET_MODE_STORE = $FF65

PRINTER_SET_MODE_UNKNOWN = $FF6F

;; Checks the first half of the ROM: $C002-$CFFF, the self-test, which must be in, and the floating point package.
;; Out: carry = set when the checksum is wrong
;; Uses: A, X, Y, CHECKSUM_SUM, CHECKSUM_POINTER, CHECKSUM_END
;; See: <ROM_1_CHECKSUM>
CHECKSUM_ROM_1 = $FF73

CHECKSUM_ROM_1_LOOP = $FF79

CHECKSUM_COMPARE = $FF86

CHECKSUM_BAD = $FF90

;; Checks the second half of the ROM: $E000-$FFFF, but for its checksum.
;; Out: carry = set when the checksum is wrong
;; Uses: A, X, Y, CHECKSUM_SUM, CHECKSUM_POINTER, CHECKSUM_END
;; See: <ROM_2_CHECKSUM>
CHECKSUM_ROM_2 = $FF92

;; Adds the bytes of a range to the sum.
;; In: X = the range's offset in <CHECKSUM_RANGES>
;; Out: X = the next range's
;; Uses: A, Y, CHECKSUM_SUM, CHECKSUM_POINTER, CHECKSUM_END
CHECKSUM_RANGE = $FFA9

CHECKSUM_RANGE_ADDRESSES = $FFAB

CHECKSUM_RANGE_LOOP = $FFB9

CHECKSUM_RANGE_NEXT = $FFC4

CHECKSUM_RANGE_TEST = $FFCA

;; The ranges <CHECKSUM_ROM_1> adds up, each a first byte and the byte after the last.
CHECKSUM_RANGES = $FFD7

;; The ranges <CHECKSUM_ROM_2> adds up. The second ends past $FFFF, at 0.
CHECKSUM_ROM_2_RANGES = $FFE3

;; The second half's identity: the date (day, month and year, in BCD), an option byte, the part number (two letters
;; and six BCD digits) and the revision, the build's VERSION.
;; See: <ROM_1_IDENTITY>
ROM_2_IDENTITY = $FFEE

;; The checksum of the ROM's second half, which <CHECKSUM_ROM_2> compares: the 16-bit sum of the bytes of $E000-$FFF7
;; and $FFFA-$FFFF.
ROM_2_CHECKSUM = $FFF8

;; The 6502's vectors: NMI, reset and IRQ.
;; See: <NMI_HANDLER>, <RESET>, <IRQ_ENTRY>
CPU_VECTORS = $FFFA

