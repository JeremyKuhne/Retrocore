; retrocore: style=strict

;; WHAT THE KANJI DRIVER NEEDS THAT THE FIRST MSX DOESN'T HAVE
;;
;; Ports, variables and hooks of the MSX2, the disk system and the kanji driver itself, and the layouts of the driver's
;; own data. The names used elsewhere are those of the MSX2 Technical Handbook (MSX2TH), the MSX-Datapack (MSXDP) and
;; the MSX turbo R Technical Handbook (MSXTRTH).

; Ports.

;; The low 6 bits of the number of a kanji of level 1, when written.
KanjiLevel1Low = $D8
;; The high 6 bits of the number of a kanji of level 1, when written, and its 32 bytes of dots, when read.
KanjiLevel1High = $D9
;; The low 6 bits of the number of a kanji of level 2, when written.
KanjiLevel2Low = $DA
;; The high 6 bits of the number of a kanji of level 2, when written, and its 32 bytes of dots, when read.
KanjiLevel2High = $DB
;; Chooses the device that ports $41 to $4F belong to, when written. When read, it gives the complement of that.
DeviceSelect = $40
;; A port of the device chosen.
DevicePort1 = $41
;; Chooses a block of the ROM with characters 12 dots wide.
NarrowFontBlock = $42
;; The high byte of the number of a character 12 dots wide.
NarrowFontHigh = $47
;; The low byte of the number of a character 12 dots wide.
NarrowFontLow = $48
;; The dots of the character 12 dots wide, one byte after the other.
NarrowFontData = $49
;; The device with the ROM of characters 12 dots wide, as <DeviceSelect> takes it.
NARROW_FONT_DEVICE = $F7

; The BIOS, and the devices of the extended BIOS.

;; The BIOS's pointer to its font.
FONT_ADDRESS = $0004
;; Calls the MSX2's second ROM, the sub-ROM, at the address in IX.
;; Also: EXTROM (MSX2TH)
CallSubRom = $015F
;; The sub-ROM's entry that changes Roman letters typed into kana, for a key.
SUB_ROM_KANA_KEY = $0139
;; The kanji driver's number among the devices of the extended BIOS.
KANJI_DEVICE = $11
;; The number of an MSX-JE among the devices of the extended BIOS.
JE_DEVICE = $10

;; BASIC's error number for "Syntax error".
ERROR_SYNTAX = 2
;; BASIC's error number for "Illegal function call".
ERROR_ILLEGAL_FUNCTION_CALL = 5
;; BASIC's error number for "Type mismatch".
ERROR_TYPE_MISMATCH = 13
;; BASIC's error number for "String too long".
ERROR_STRING_TOO_LONG = 15

; The disk system's variables.

;; The first and the last first byte of a character of two bytes that the disk system knows, for the lower ones. Both
;; are one too far, $80 and $A0.
DiskKanjiRange1 = $F30F
;; The first and the last first byte of a character of two bytes that the disk system knows, for the higher ones. The
;; last is one too far.
DiskKanjiRange2 = $F311
;; The top of the memory that the disk system leaves free.
;; Also: HIMSAV (MSX2TH)
DiskMemoryTop = $F349
;; A routine of the disk system, which is a jump while MSX-DOS runs.
DiskSwitchRoutine = $F36B

; The MSX2's variables.

;; The active page of the screen.
;; Also: ACPAGE (MSX2TH)
ActivePage = $FAF6
;; The slot of the sub-ROM, or 0 on an MSX1.
;; Also: EXBRSA (MSX2TH)
SubRomSlot = $FAF8
;; The number of Roman letters waiting to become a kana.
;; Also: CHRCNT (MSX2TH)
RomajiCount = $FAF9
;; What the video chip is and does: bit 7 is set for katakana from Roman letters, bit 6 with a kanji ROM of level 2, bit
;; 5 for SCREEN 11, bit 3 to keep SCREEN 0 to 3 in the first 16K; bits 2 and 1 are the size of video RAM, 0 for 16K, 1
;; for 64K and 2 for 128K; and bit 0 is set to change Roman letters into kana.
;; Also: MODE (MSX2TH)
VideoFlags = $FAFC
;; The kanji driver's flags. Bits 0 to 3 are the logical operation characters are drawn with. Bit 5 is set while a
;; converter takes the keys as they come, bit 6 lets the cursor keys with SHIFT list the program, and bit 7 gives
;; graphics screens the text cursor and the interlaced picture, and keeps the BIOS from going back to text.
;; Also: NORUSE (MSX2TH)
KanjiFlags = $FAFD
;; Bit 0 is set if <ExtendedBios> has a routine.
;; Also: HOKVLD (MSXDP)
ExtendedBiosFlag = $FB20
;; What was in <ExtendedBios> before the kanji driver took it: a byte, and two more after it.
SavedExtendedBios = $FD0A
;; What was in <HookTimer> before the kanji driver took it: a byte, and two more after it.
SavedTimerHook = $FD0D
;; The entry of the extended BIOS, which a program calls with a device in D and a function in E.
;; Also: EXTBIO (MSXDP)
ExtendedBios = $FFCA
;; Register 8 of the video chip as last written.
;; Also: RG8SAV (MSX2TH)
VdpRegister8 = $FFE7
;; Register 9 of the video chip as last written.
;; Also: RG9SAV (MSX2TH)
VdpRegister9 = $FFE8
;; Register 23 of the video chip as last written.
;; Also: RG23SA (MSX2TH)
VdpRegister23 = $FFF6
;; Register 25 of the MSX2+'s video chip as last written.
;; Also: RG25SA (MSXTRTH)
VdpRegister25 = $FFFA

; The driver's variables that share memory with BASIC's.

;; The dots of a character, 8 bytes each for its upper left, upper right, lower left and lower right quarter, over
;; BASIC's work area for numbers.
GlyphBuffer = $F806
;; The dot where a block for the video chip's commands starts.
BlockX = $F82A
;; The line where a block for the video chip's commands starts.
BlockY = $F82C
;; The width of a block for the video chip's commands, in dots.
BlockWidth = $F82E
;; The height of a block for the video chip's commands, in lines.
BlockHeight = $F830
;; How many dots of each byte of a character are drawn.
BlockDotsPerByte = $F833
;; How many lines of a character are sent at a time.
BlockLines = $F834
;; From the last byte of a line of a character to the next line that is drawn: 1, or 2 when the lines are interlaced.
;; For a kanji it is 8 less, as its right half is 8 bytes on.
BlockLineStep = $F835
;; The queue for the characters that move on when something is inserted, in <LineBuffer>.
InsertQueue = $F600

; The driver's work, eight bytes of <SlotWork>, at IX.

;; The mode: bits 0 to 2 are the screen's number less 1. Bit 3 is set with a kanji ROM, bit 4 with a ROM of characters
;; 12 dots wide, bit 5 on a screen for text, bit 6 for characters 12 dots wide, and bit 7 if the lines are interlaced.
DRIVER_MODE = 0
;; The screen that is set in bits 0 to 3, or $F to have it set again. Bit 4 is set while the printer is in kanji mode,
;; bit 5 while the driver is on, and bit 6 if the ROM of characters 12 dots wide has those of level 2.
DRIVER_SCREEN = 1
;; The first byte of a character that waits for the second, or 0.
DRIVER_LEAD_BYTE = 2
;; The first byte of a character for the printer that waits for the second, or 0.
DRIVER_PRINTER_LEAD = 3
;; The address of the converter's work. Bit 15 is clear if the converter is the driver's own.
DRIVER_CONVERTER = 4
;; The length of a line of text.
DRIVER_LINE_LENGTH = 6

;; What makes <SetScreen> set the screen even if it is the same, in the first byte of <LineEnds>.
SCREEN_CHANGED = $18
;; A space as wide as a kanji, in shift JIS.
FULL_WIDTH_SPACE = $8140

; What the work of both converters starts with, at IY.

;; A call of the converter: `LD HL,nn`, `RST $30`, the slot, the address and `RET`.
CONVERTER_CALL = 0
;; The converter's state: bit 0 is set while it is on, bit 1 while an MSX-JE has something to do, and bit 2 if the
;; function keys were shown when it was turned on, or if it has a line of its own.
CONVERTER_STATE = 8

; The rest of the work with an MSX-JE, at IY.

;; The address of the text to hand out next, or 0.
JE_RESULT = 9
;; The column in the converter's line.
JE_COLUMN = 11
;; The colors of the text and of what is behind it.
JE_COLORS = 12
;; The low byte of <KeyBufferOut> while text is handed out.
JE_SAVED_KEY_OUT = 14
.if MODEL = MODEL_FSA1ST
;; The size of the MSX-JE's own memory, to start it with when it is turned on.
JE_SIZE = 15
;; The function keys' texts of the user.
JE_FUNCTION_KEYS = 17
.else
;; The function keys' texts of the user.
JE_FUNCTION_KEYS = 15
.endif
;; Keys on their way between the forms they have for the converter and for the driver.
JE_WAITING_KEYS = JE_FUNCTION_KEYS + 5 * 16
;; The end of the stack for calls, and the start of the MSX-JE's own memory.
JE_WORK = JE_WAITING_KEYS + 256
;; The size of the table that the extended BIOS lists the MSX-JEs in.
JE_TABLE_SIZE = 64

; The rest of the work with the driver's own converter, at IY.

;; The number of candidates in the first row, with the reading.
KANJI_IN_FIRST_ROW = 9
;; The gap between two candidates in the first row, in columns.
KANJI_GAP = 10
;; The low byte of <KeyBufferOut> while text is handed out.
KANJI_SAVED_KEY_OUT = 11
;; The address of the text to hand out next, or 0.
KANJI_RESULT = 12
;; The reading: the number of characters, a 0, and their JIS codes. It is also where the text to hand out is.
KANJI_READING = 14
;; The parameters for <KanjiConverter>.
KANJI_PARAMETERS = 30
;; The candidates: their number, a byte that isn't used, and their JIS codes.
KANJI_LIST = 34
;; The size of the work, with the stack for calls at its end.
KANJI_WORK = 546
;; The number of candidates for a JIS code.
KANJI_MOST = 127

;; The number of signs in <SingleSigns> and <WideSigns>.
SIGN_COUNT = 42

; The work of <RomajiToKana>, at IX.

;; The address of the letters that are tried.
ROMAJI_PLACE = 0
;; The number of letters that are tried, and then of the kana made.
ROMAJI_COUNT = 2
;; 1 if the last letter was a small one.
ROMAJI_WAS_SMALL = 3
;; 5 times the number of the second consonant.
ROMAJI_SECOND = 4
;; 0 for katakana, or else hiragana.
ROMAJI_HIRAGANA = 5
;; The number of letters left.
ROMAJI_LEFT = 7
;; The address of the text.
ROMAJI_TEXT = 9
;; The number of letters taken from the text this time.
ROMAJI_TRIED = 11
;; The number of characters in the result so far.
ROMAJI_DONE = 12
;; 1 if a letter wasn't made into kana.
ROMAJI_FAILED = 13
;; The address of the result, the same as <ROMAJI_TEXT>.
ROMAJI_OUTPUT = 14
;; The letters that are tried, to put them back.
ROMAJI_SAVED = 16
;; 5 times the number of the consonant that was copied last, or $FF. After an X it is the low byte of the letter's
;; address.
ROMAJI_LONE_CONSONANT = 22
;; 5 times the number of the first consonant of the last syllable, or $FF.
ROMAJI_CONSONANT = 23
;; The number of kana made last. Nothing reads it.
ROMAJI_MADE = 24
;; Where the second kana are in <SyllableKana>.
SMALL_KANA = 100

; The work of <FindKanji>, at IX, which is $80 after the start of the result.

;; The number of kanji found, at the start of the result.
SEARCH_FOUND = -$80
;; The number of kana after the first.
SEARCH_LENGTH = 92
;; Where the kanji or the part of the dictionary to look in start.
SEARCH_START = 93
;; Where the part of the dictionary ends.
SEARCH_END = 95
;; The places of the kana after the first.
SEARCH_KEY = 97
;; A copy of an address, which nothing reads.
SEARCH_WORK = 103
;; 1 at the end of the part of the dictionary.
SEARCH_AT_END = 105
;; 0 if the entry has the right kana.
SEARCH_DIFFERS = 106
;; The places of an entry's kana.
SEARCH_ENTRY = 107
;; The number of an entry's kana.
SEARCH_ENTRY_LENGTH = 113
;; How many kana are left to be copied to <SEARCH_KEY>.
SEARCH_KANA_LEFT = 114
