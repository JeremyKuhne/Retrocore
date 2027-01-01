; rom: $E000-$E7FF sha256=d3b7b8fd3405055df62b265e01141464532fd0500b907bb9b9164740b2210bac
; data: $E535-$E535
; data: $E5D0-$E5FF
; data: $E60B-$E7FF
;; The names of the PET's screen editor of BASIC 4, for the business keyboard, $E000-$E7FF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.include "../PetEquates.asm"

ST_WRITE_TIMEOUT = 1

TAPE_PROGRAM = 1

ST_READ_TIMEOUT = 2

TAPE_DATA = 2

TAPE_DATA_HEADER = 4

TAPE_END_OF_TAPE = 5

STATUS_BREAK = 16

LINNUM = 17

TXTTAB = 40

VARTAB = 42

ST_EOI = 64

KEY_COUNT = 80

CHRGOT = 118

TXTPTR = 119

KEY_FIXED = 128

KEY_SHIFTED = 128

ST_NOT_PRESENT = 128

CQTIMR = 141

NMINV = 148

CQSTAT = 150

;; The byte that makes the chip's checksum $E0, its page: the sum of its bytes, adding each carry back in.
CHECKSUM_BYTE = 152

STKEY = 155

VERCK = 157

BSOUR = 165

PASSES = 189

CHECKSUM = 195

EAL = 201

TAPE_SPEED = 203

FNLEN = 209

LA = 210

SA = 211

FA = 212

TAPE1 = 214

FNADR = 218

TAPE_BYTE = 221

FSBLK = 222

STAL = 251

BAD = 256

STACK = 256

BUF = 512

LAT = 593

FAT = 603

SAT = 613

TBUFFR1 = 634

TBUFFR2 = 826

USRCMD = 1018

BOB = 1020

CINV = $90

CBINV = $92

LSTX = $97

SHFLAG = $98

NDX = $9E

RVS = $9F

INDX = $A1

INPUT_ROW = $A3

INPUT_COLUMN = $A4

SFDX = $A6

BLNSW = $A7

BLNCT = $A8

GDBLN = $A9

BLNON = $AA

CRSW = $AC

DFLTN = $AF

DFLTO = $B0

PNT = $C4

PNTR = $C6

SAL = $C7

QTSW = $CD

LNMX = $D5

TBLX = $D8

CHAR_TEMP = $D9

INSRT = $DC

LDTB1 = $E0

CAS1 = $F9

CAS2 = $FA

KEYD = $026F

TAB_COLUMN = $033A

TAB_BIT = $033E

TAB_STOPS = $03EE

REPEAT_KEY = $03F8

REPEAT_COUNT = $03F9

;; Sets up the I/O chips, the editor's page zero and the screen, at reset.
;;
;; It clears page zero from <CQTIMR> to <CAS2>, points <CINV> at <KEY>, makes the screen the output device,
;; sets each chip's port directions and lines (the keyboard row select and the bus outputs, the motors off, the
;; retrace interrupt on, the character set), then clears the screen. The graphics editor picks the uppercase and
;; graphics characters, the business editor the set with lowercase, and clears the tab stops.
;; Uses: A, X, Y
CINT = $E000

CINT_1 = $E009

;; Clears the screen: links every row as a line of its own, fills video RAM with spaces and homes the cursor.
;; Uses: A, X, Y
CLSR = $E04B

CLSR_1 = $E04F

CLSR_2 = $E05D

CLSR_3 = $E05E

CLSR_4 = $E06A

;; Moves the cursor to the top left of the screen.
;; Uses: A, X, Y
NXTD = $E079

;; Points <PNT> at the cursor's line and sets <LNMX> for its length, 40 or 80 columns.
;;
;; A column past the first row's end is moved back by 40, whatever the line's length; a caller that keeps the column
;; in a second row saves <PNTR> around the call, as <JSTS2> does.
;; In: TBLX = the line's first row
;; Uses: A, X
STUPT = $E07F

STUPT_1 = $E09C

STUPT_2 = $E0A6

;; Takes the first key from the keyboard buffer, moving the others up.
;; Out: A = the key
;; Uses: X, Y
LP2 = $E0A7

LP2_1 = $E0AC

;; Echoes a key typed and waits for the next, while a line is typed.
;;
;; The cursor blinks while the buffer is empty. Shifted RUN types <RUNTB>; RETURN ends the line: the logical
;; line the cursor is on is then read from its first column, or from where the INPUT began when that was on this
;; line, up to its last nonblank character.
LOOP4 = $E0BC

;; Waits for a key while a line is typed, then as <LOOP4>.
LOOP3 = $E0BF

LOOP3_1 = $E0D3

LOOP3_2 = $E0DF

LOOP3_3 = $E0EA

LOOP3_4 = $E0F2

LOOP3_5 = $E0FB

;; Reads a character from the screen for the kernal's BASIN.
;;
;; Reading from the keyboard, it waits for a line (<LOOP3>) first. It reads the cursor's logical line from
;; video RAM, turning each screen code back into the character code that prints it (reversed characters inside
;; quotes giving the cursor keys), and ends with a carriage return, which it also prints, moving the cursor to
;; the next line, when the output goes elsewhere or the input comes from the screen as a file.
;; Out: A = the character
;; Keeps: X, Y
LOOP5 = $E116

LOOP5_1 = $E11E

LOOP5_2 = $E12E

LOOP5_3 = $E134

LOOP5_4 = $E138

LOOP5_5 = $E141

LOOP5_6 = $E153

LOOP5_7 = $E156

LOOP5_8 = $E158

LOOP5_9 = $E166

;; Turns quote mode on or off for a quotation mark.
;; In: A = the character
;; Out: A = the character, QTSW = toggled for a quotation mark
QTSWC = $E167

QTSWC_1 = $E173

;; Prints a shifted character (bit 6 added), then as <NXT3>.
;; In: A = the screen code
NXT33 = $E174

;; Prints a screen code at the cursor, reversed while <RVS> is on, and moves the cursor right.
;;
;; Running off the end of the logical line's first row makes the line two rows long, scrolling first at the
;; bottom; off the second, it goes to the next line. Then it returns from <PRT>.
;; In: A = the screen code
NXT3 = $E176

;; Prints a screen code reversed at the cursor.
;; Inherit: <NXT3> In
NC3 = $E17A

NC3_1 = $E17C

NC3_2 = $E182

NC3_3 = $E19F

;; Ends <PRT>: pulls Y, X and A, which it pushed, ends quote mode when inserts are pending, and enables
;; interrupts.
LOOP2 = $E1A6

LOOP2_1 = $E1AE

;; Marks the row two below a row as starting a logical line, when there is one.
;; In: X = the row
;; Uses: A
JSTSX = $E1B3

JSTSX_1 = $E1BD

;; Makes the cursor's line two rows long and ends <PRT>, for <NXT3> running off a line's first row.
JTS2 = $E1BE

;; Scrolls the screen up, then makes the cursor's line (now a row higher) two rows long.
;;
;; The row where the current INPUT began moves up with the screen.
SCRL = $E1C4

;; Makes a logical line two rows long: links the row below it, and starts a line at the row after.
;; In: X = the line's row
;; Uses: A, X
JSTS2 = $E1CD

;; Moves the cursor back to the last column of the logical line above, for DEL and cursor left at a line's start.
;;
;; On the top row it leaves the cursor in column 0 and returns from <PRT>.
;; Uses: A, X, Y
BKLN = $E1DE

BKLN_1 = $E1EA

BKLN_2 = $E1F3

;; Prints a character on the screen at the cursor: the kernal's BSOUT for the screen.
;;
;; Printable characters are stored as their screen codes. RETURN (or shifted RETURN) moves to the next line and
;; ends quote mode, inserts and reversing. The cursor keys, HOME, CLR, RVS, DEL and INST do their jobs, except in
;; quote mode or while inserts are pending, where they print as reversed characters instead. Two keys differ: DEL
;; deletes in quote mode too, printing reversed only while inserts are pending, and INST inserts while inserts are
;; pending, printing reversed only in quote mode. The business editor also takes TAB, which moves to the next tab
;; stop, and shifted TAB, which sets or clears one at the cursor.
;; In: A = the character
;; Keeps: A, X, Y
PRT = $E202

PRT_1 = $E216

PRT_2 = $E21D

PRT_3 = $E229

PRT_4 = $E230

PRT_5 = $E23F

PRT_6 = $E24A

PRT_7 = $E250

PRT_8 = $E257

PRT_9 = $E25D

PRT_10 = $E264

PRT_11 = $E275

PRT_12 = $E277

PRT_13 = $E27A

PRT_14 = $E27E

;; Inherit: <LOOP2>
JPL3 = $E28C

;; Inherit: <PRT>
;; Prints a character with bit 7 set: the shifted characters, cursor up and left, CLR, RVS off and INST.
NXTX = $E2A4

NXTX_1 = $E2AC

NXTX_2 = $E2B3

NXTX_3 = $E2BA

NXTX_4 = $E2CE

NXTX_5 = $E2D5

NXTX_6 = $E2D7

NXTX_7 = $E2EA

NXTX_8 = $E2EE

NXTX_9 = $E2F3

NXTX_10 = $E303

NXTX_11 = $E312

NXTX_12 = $E322

NXTX_13 = $E32A

NXTX_14 = $E339

NXTX_15 = $E33D

NXTX_16 = $E340

;; Moves the cursor down to the next logical line, scrolling at the bottom, and clears <INPUT_ROW>'s top bit.
;; Uses: A, X, Y
NXLN = $E343

NXLN_1 = $E348

NXLN_2 = $E350

;; Prints RETURN: ends quote mode, inserts and reversing, and moves to the start of the next line.
NXT1 = $E359

;; Scrolls the screen up by the top logical line, one row or two, and clears the rows it opens at the bottom.
;;
;; PIA 1's CA2 is low while video RAM moves, which blanked the 2001's screen. With the key in row 9, column 0 down
;; and no other in its row (RVS on the graphics keyboard, the left arrow on the business keyboard), it then waits
;; about half a second and empties the keyboard buffer, so holding the key slows a listing.
;; Out: X = TBLX
;; Uses: A, Y
SCROL = $E369

SCROL_1 = $E37B

SCROL_2 = $E382

SCROL_3 = $E39B

SCROL_4 = $E3A7

SCROL_5 = $E3AB

SCROL_6 = $E3B5

SCROL_7 = $E3D2

SCROL_8 = $E3D5

SCROL_9 = $E3DF

;; Opens a row below the cursor's line, for INST when the line is full, moving the rows below down one.
;;
;; The row becomes the line's second row. On the last rows it scrolls instead. It ends by enabling interrupts.
;; Uses: A, X, Y
NEWLN = $E3E2

NEWLN_1 = $E3F3

NEWLN_2 = $E3F5

NEWLN_3 = $E401

NEWLN_4 = $E414

NEWLN_5 = $E421

NEWLN_6 = $E434

;; Takes the IRQ and BRK: pushes A, X and Y, then goes through <CBINV> for BRK or <CINV> for an interrupt.
PULS = $E442

PULS_1 = $E452

;; Handles the retrace interrupt, sixty times a second.
;;
;; It updates the jiffy clock (<UDTIM>), blinks the cursor every 20 jiffies while <BLNSW> is zero, starts each
;; cassette's motor while its PLAY key is down (unless the kernal runs it), and scans the keyboard: a key found
;; down that wasn't at the last scan goes into <KEYD>, shifted with SHIFT. On the graphics keyboard a key held
;; down doesn't repeat. On the business keyboard, a key held with REPEAT goes in again every 4 jiffies, the cursor
;; blinks every 2 while REPEAT is down, and SHIFT turns the digits, ":", ";", ",", "-", "." and "/" into the
;; symbols above them (the digits, ":" and ";" less $10; the others plus $10) and adds bit 7 to the other keys,
;; except those with <KEY_FIXED> in <CHAR>.
KEY = $E455

KEY_1 = $E469

KEY_2 = $E46B

KEY_3 = $E479

KEY_4 = $E47D

KEY_5 = $E49E

KEY_6 = $E4A4

KEY_7 = $E4A7

KEY_8 = $E4B2

KEY_9 = $E4BB

KEY_10 = $E4C3

KEY_11 = $E4CD

KEY_12 = $E4DD

KEY_13 = $E4E9

KEY_14 = $E4EB

KEY_15 = $E4EC

KEY_16 = $E4F7

KEY_17 = $E513

KEY_18 = $E536

KEY_19 = $E538

KEY_20 = $E544

KEY_21 = $E546

;; Prints cursor down, or TAB, for <PRT> on the business keyboard.
;;
;; TAB moves the cursor right to the next tab stop in its logical line, or to the line's last column when there
;; is none. Other characters print nothing.
;; In: A = the character, Y = PNTR
TABKEY = $E549

TABKEY_1 = $E550

TABKEY_2 = $E557

TABKEY_3 = $E56A

TABKEY_4 = $E579

TABKEY_5 = $E584

;; Prints CLR, or shifted TAB, for <NXTX> on the business keyboard.
;;
;; Shifted TAB sets a tab stop at the cursor's column, or clears the one there. Other characters print nothing.
;; In: A = the character less bit 7
SETTAB = $E587

SETTAB_1 = $E58E

SETTAB_2 = $E59E

;; Finds the cursor's column in <TAB_STOPS>.
;; Out: X = the byte, TAB_BIT = the column's bit in it, TAB_COLUMN = the column, Y = PNTR
;; Uses: A
TABPOS = $E5A1

TABPOS_1 = $E5B3

TABPOS_2 = $E5C1

;; Disables the VIA's interrupts and clears the tab stops and REPEAT, for <CINT>.
;;
;; It clears a byte past <TAB_STOPS>: <REPEAT_KEY>.
;; In: A = VIA_IRQ_ALL
;; Uses: A, X
CLRTAB = $E5C2

CLRTAB_1 = $E5C9

;; Ends an interrupt: pulls Y, X and A, which <PULS> pushed, and returns.
PREND = $E600

;; Stores a screen code at the cursor.
;; In: A = the screen code
;; Out: Y = PNTR
;; Keeps: A, X
DSPP = $E606

;; The keyboard's matrix, from the last place scanned to the first: each row from column 7 (PB7) down to column 0
;; (PB0), from row 9 up to row 0. <KEY> counts an index down from <KEY_COUNT> as it scans, and reads the
;; key at the index less one, so the table's first byte is index 1. On the graphics keyboard a key typed with
;; SHIFT gets <KEY_SHIFTED> added; on the business keyboard <KEY> works out the shifted key itself.
CHAR = $E60B

;; The low byte of each screen row's address in video RAM; <LDTB1> holds the high bytes.
LDTB2 = $E65B

;; What SHIFT and RUN type: DLOAD "*" (its abbreviation, D and shifted L), then RUN, each with RETURN.
RUNTB = $E674

;; <CHECKSUM_BYTE>, which makes the chip's checksum come out to its page.
CKSUME = $E67D

RUN_TEXT_END = $E67D

;; Inherit: <Kernal4:UDTIM>
UDTIM = $F768

