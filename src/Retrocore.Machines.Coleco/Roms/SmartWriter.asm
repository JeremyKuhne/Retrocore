;; COLECO ADAM SMARTWRITER (REV 57) ($0000-$7FFF)
;;
;; The Adam's built-in word processor, which also starts the machine: the lower half of memory at power-on, its
;; three 8K ROMs ($0000-$5FFF) and the second half of the "EOS 6 rev 57" chip ($6000-$7FFF). BOOT starts an
;; expansion ROM if there is one, else copies EOS to RAM at $E000 and starts it; EOS boots from a disk or the Data
;; Pack, or else comes back to WP_START, which starts the electronic typewriter. The ESCAPE/WP key starts the word
;; processor, whose loop runs each key's handler from WP_KEY_TABLE.
;;
;; The text is kept in a text store split at the cursor: a front buffer holds what is before it and a back buffer
;; what is after (PUT_BEFORE, TAKE_AFTER and the like), and 1K blocks page out to the rest of RAM and the memory
;; expander's (BLOCK_TABLE). The workspace (WORKSPACE) holds the text on the screen, 20 rows of 36 cells with a
;; line taking up to three rows, which the page view, a picture of the page, draws. Its last three rows are
;; the screen line (SCREEN_LINE_FLAGS), the line the cursor is on. The moving window shows 20 rows of 80 cells
;; instead. Files, the keyboard, the printer and the screen go through EOS's jump table.
;;
;; Coleco documented none of SmartWriter's names, so they are the SDK's own, after what each routine does; EOS's
;; entries and variables have EOS's source's names (ADAMTRM's).
;;
;; Maintained by hand. ColecoRomSourceTests check that it assembles byte-identically to the ROMs.

.cpu Z80

; EOS's half of its chip, at $6000 while switched in (MAP_EOS_ROM).
;; Where LOAD_EOS finds EOS in its ROM.
EOS_ROM = $6000
;; Where EOS runs.
EOS_ORIGIN = $E000
;; EOS's size.
EOS_SIZE = $2000
;; The port that switches EOS's half of its chip in at $6000.
EOS_SWITCH_PORT = $3F
;; Its value for EOS's half.
EOS_ROM_ON = $02
;; Its value for SmartWriter's.
EOS_ROM_OFF = $00

; An expansion ROM, in the high half of memory.
;; Where BOOT looks for an expansion ROM.
EXPANSION_ROM = $8000
;; The first byte of its signature.
EXPANSION_SIGNATURE_1 = $66
;; The second.
EXPANSION_SIGNATURE_2 = $99
;; Where BOOT starts it, with HL = BOOT_FROM_EOS.
EXPANSION_ROM_START = $8002

;; Where BOOT_FROM_EOS copies the ROM's first page, in the RAM MAP_RAM_HIGH maps there.
BOOT_COPY = $8000

;; The top of SmartWriter's stack.
SMARTWRITER_STACK = $D350

; The end of a text.
ETX = $03

;; POLLER's controller readings (also where BOOT looks for an expansion ROM).
CONTROLLER_1_JOYSTICK = $8000
CONTROLLER_1_FIRE = $8001
CONTROLLER_1_ARM = $8002
CONTROLLER_1_KEYPAD = $8003
CONTROLLER_0_JOYSTICK = $8005
CONTROLLER_0_FIRE = $8006
CONTROLLER_0_ARM = $8007
CONTROLLER_0_KEYPAD = $8008
;; Where the UNDO key goes (WP_UNDO).
UNDO_HANDLER = $800A
;; The screen's colors: 1 to 5 as chosen, 6 and 7 for the directories.
SCREEN_COLOR = $800C
GLYPH_BITS_FREE = $800D
GLYPH_BUFFER = $800E
NAME_ROW_BUFFER = $80FE
NAME_ROW_BUFFER_2 = $8100
NAME_ROW_BUFFER_3 = $8101
NAME_ROW_BUFFER_23 = $8115
NAME_ROW_BUFFER_24 = $8116
NAME_ROW_BUFFER_26 = $8118
PATTERN_BUFFER = $831A
TAB_MARK_PATTERNS = $8332
;; Scratch over the tab marks' patterns: an edge name byte for each of the page view's 20 rows while it scrolls.
ROW_EDGES = $8332
TAB_MARK_PATTERNS_2 = $833A
TAB_MARK_PATTERNS_3 = $8342
LINE_FULL = $839E
TYPEWRITER_COLUMN = $839F
VDP_INTERRUPT_STATE = $83A0
KEY_HANDLER = $83A1
KEY_RETURN = $83A3
LAST_KEYPAD_KEY = $83A5
ANSWER_LIMIT = $83A6
;; 0 = all sounds; 1 = partial: no key clicks, sound 13 or escape sound; 2 = off: only the bell, the margin stop
;; and the error sound.
SOUND_MODE = $83A7
INIT_CLEARED_BYTE = $83E7
;; A byte for each of 80 columns: 1 where a tab stop is.
TAB_STOPS = $83E8
SAVED_TAB_STOPS = $8438
;; The screen's text: cells of two bytes, a flag and a character with bit 7 for hi-lite; 20 rows of 36 cells (80 in
;; the moving window), a line taking up to three rows. The last three rows are the screen line, the cursor's.
WORKSPACE = $8488
WORKSPACE_SCROLL_LIMIT = $84E0
SCREEN_LINE = $894F
SCREEN_LINE_FLAGS = $8950
SCREEN_TEXT = $8951
SCREEN_ROW_2_TEXT = $8999
SCREEN_ROW_3_TEXT = $89E1
SCREEN_AREA_END = $8A27
SCREEN_AREA_LIMIT = $8A28
WINDOW_FLAGS = $9068
WINDOW_TEXT = $9069
WINDOW_AREA_END = $9107
LABEL_BUFFER = $9108
;; The cursor's column on the ruler.
CURSOR_COLUMN = $916C
SAVED_CURSOR_COLUMN = $916D
;; The page line, in half lines from the page's top.
PAGE_LINE = $916E
TOP_MARGIN = $916F
BOTTOM_LINE = $9170
;; The left margin's column.
LEFT_MARGIN = $9171
;; The right margin's column.
RIGHT_MARGIN = $9172
;; The workspace's cell at the page view's top left.
WORKSPACE_TOP = $9173
LABEL_END = $9176
INIT_POINTER_1 = $9178
INIT_CLEARED_FLAG = $917A
;; The cursor's row: 0 to 2 in the screen line, or 0 to 19 in the moving window.
CURSOR_ROW = $917B
;; The cursor's column in its row.
CURSOR_LINE_COLUMN = $917C
SAVED_CURSOR_ROW = $917D
SAVED_LINE_COLUMN = $917E
PAPER_LINES = $917F
LINE_WIDTH = $9180
INIT_POINTER_4 = $9185
INIT_POINTER_2 = $9187
INIT_POINTER_3 = $9189
INSERT_REST = $918D
;; Bit 0 hi-lite on, bit 1 erase on, bit 2 the moving window, bit 6 the word processor (page lines), bit 7
;; legal paper.
EDIT_FLAGS = $918F
;; Bit 3 set while the screen is drawn as the text changes.
EDIT_FLAGS_2 = $9190
FRONT_POINTER = $9193
BACK_POINTER = $9197
REFORMAT_MODE = $9199
;; A copy of the screen's text, for UNDO and for MOVE/COPY.
UNDO_BUFFER = $919A
SAVED_SCREEN_LINES = $9662
SAVED_TEXT_END = $973A
SAVED_WINDOW_LINES = $9D7A
SAVED_FRONT_POINTER = $9E1A
SAVED_BACK_POINTER = $9E1C
SAVED_WORKSPACE_TOP = $9E1E
KEYPAD_REPEAT = $9E20
SAVED_LEFT_MARGIN = $9E21
SAVED_RIGHT_MARGIN = $9E22
TYPED_AT = $9E23
TYPED_UNDERLINE = $9E25
SAVED_TOP_MARGIN = $9E26
SAVED_BOTTOM_LINE = $9E27
NAME_TABLE_DELAY = $9E28
PUT_CHARACTER = $9E29
;; The text store's front buffer: the text before the cursor, 1K.
FRONT_BUFFER = $9E2A
FRONT_BUFFER_KEPT = $9E6A
FRONT_BUFFER_END = $A22A
;; The text store's back buffer: the text after the cursor, 1K.
BACK_BUFFER = $A26A
BACK_BUFFER_KEPT = $A2AA
BACK_BUFFER_END = $A66A
;; The paging blocks' table: their count, then three bytes for each (a 0, the address's high byte, the
;; state: $Fx free, $Cx text before the cursor, $Ax text after).
BLOCK_TABLE = $A6AA
;; The paging blocks that are free.
FREE_BLOCKS = $A7C2
;; The text to look for, 32 characters.
SEARCH_TEXT = $A886
;; The text to put in its place, 32 characters.
REPLACE_TEXT = $A8A7
HEADING_TEXT = $A8C8
FIND_START = $A944
FIND_LENGTH_AT = $A946
FIND_ROW = $A948
SEARCH_SAVED_TOP = $A94A
SEARCH_TEXT_END = $A94C
SEARCH_LENGTH = $A94F
REPLACE_LENGTH = $A950
FIND_MATCHED = $A951
SEARCH_SAVED_LEFT = $A952
SEARCH_SAVED_RIGHT = $A953
FOUND_AT = $A955
;; The search's state, bit by bit.
SEARCH_FLAGS = $A957
FIND_NEXT_CHARACTER = $A958
SPRITE_TABLE = $A95A
NEW_LINE_SPACING = $A97E
;; The line spacing, in half lines.
LINE_SPACING = $A97F
FILE_BYTES = $A980
;; The device STORE and GET use: 8 Data Pack 1, 24 Data Pack 2, 4 disk 1.
CURRENT_DEVICE = $A982
DRIVE_A_KEY = $A983
DRIVE_B_KEY = $A984
DRIVE_C_KEY = $A985
DRIVE_D_KEY = $A986
CHOOSE_STATE = $A987
CHOOSE_CELL = $A988
GET_SAVED_COLOR = $A98A
STORE_LABEL = $A98C
DIRECTORY_HEADING = $A98E
NAME_HEADING = $A990
MORE_FILES = $A992
DIRECTORY_PAGED = $A993
GETTING = $A994
CHOOSE_LABEL = $A995
DRIVE_HEADING = $A997
STORE_GET_STATE = $A999
STORE_GET_CANCELLED = $A99A
STORING_SCREEN = $A99B
STORE_NEW_NAME = $A99C
STORING_HI_LITE = $A99D
STORE_GET_SAVED_TOP = $AA76
;; The file's type letter: 'H' for SmartWriter's files, 'A' for ASCII.
FILE_TYPE = $AA79
SAVED_FILE_TYPE = $AA7A
FILE_NAME_END = $AA7B
FILE_NAME = $AA7D
NEW_FILE_NAME = $AA89
DOCUMENT_NAME = $AA95
NAME_LENGTH = $AAA1
CHOOSE_FIRST = $AAA3
CHOOSE_AT = $AAA5
FILE_NUMBER = $AAA7
ENTRY_NAME = $AACB
DIRECTORY_ENTRY = $AAD7
DIRECTORY_FILE = $AAF1
DIRECTORY_TYPES = $AAF2
DIRECTORY_COUNT = $AB22
DIRECTORY_AT = $AB23
DIRECTORY_LEFT = $AB25
PAGE_VIEW_COLOR = $AB27
PAGE_VIEW_COLOR_2 = $AB28
BACKSPACE_STATE = $AB29
BACKSPACE_HANDLER = $AB2A
DELETED_AT = $AB2D
BACKSPACE_ROW = $AB35
CLOSE_UP_COUNTS = $AB37
COLLECT_HI_LITE = $AB39
WORD_SCAN = $AB3A
WORD_LENGTH = $AB3C
;; Bit 0 set while a routine uses the video display processor; bit 7 set when a frame interrupt came meanwhile.
VDP_BUSY = $AB3D
;; Counts the frame interrupts.
TICKS = $AB3E
PRINT_STACK = $AB3F
SINGLE_SHEET_COUNT = $AB41
AUTO_PAGE_COUNT = $AB42
FIRST_PAGE_NUMBER = $AB43
HI_LITE_FOUND = $AB44
PRINT_TOP = $AB45
PRINT_BOTTOM = $AB46
PRINT_LEFT = $AB47
PRINT_RIGHT = $AB48
PRINT_HI_LITE_COUNT = $AB4A
PRINT_PAGE_LINES = $AB4B
PRINT_COLUMN = $AB4C
PRINT_LINE_LENGTH = $AB4D
PRINT_PAGE_NUMBER = $AB4E
FIRST_PRINTED = $AB4F
LAST_PRINTED = $AB50
;; The print head's column, 0 after a carriage return.
PRINT_HEAD_COLUMN = $AB51
PRINT_COLUMNS_LEFT = $AB52
PRINTED_COUNT = $AB53
PRINT_ENDED = $AB54
PRINT_STATE = $AB55
PRINT_FLAGS = $AB56
PRINT_SCRIPT = $AB57
BLANK_LINES = $AB58
PRINT_LINE = $AB59
PRINT_SUPERSCRIPT_LINE = $AC58
PRINT_SUBSCRIPT_LINE = $AD57
;; A character held back while the spaces before it were skipped (PRINT_SCRIPT bit 6); INIT_PRINT clears
;; 10 bytes here, of which only this one is used.
PRINT_HELD_CHARACTER = $AE56
FILE_BUFFER = $AE60
FILE_BUFFER_1 = $AE61
FILE_BUFFER_2 = $AE62
FILE_BUFFER_3 = $AE63
FILE_BUFFER_4 = $AE64
FILE_BUFFER_TABS = $AE65
MOVE_COPY_AREA_END = $CEC4
SAVED_MARK_END = $CEC8
MOVE_COPY_AREA_SIZE = $CECA
MOVE_COPY_KIND = $CECC
MARK_MOVED = $CECD
MARK_STATE = $CECE
MARK_LAST = $CECF
MARK_FIRST = $CED1
INSERTED_IN_LINE = $CED3
SAVED_CLEAR_FILE_TYPE = $CED4
SAVED_DOCUMENT_NAME = $CED5
SAVED_PAGE_LINE = $CED6
CLEARED_WORKSPACE = $CED7
RETYPE_END = $CED8
RETYPE_FROM = $CEDA
TAB_COLUMN = $CEDC
WINDOW_SHIFT = $CEDD
END_COLUMN = $CEDE
END_ROW = $CEDF
PAGE_MOVED = $CEE0
HOME_CELL = $CEE1
HOME_CURSOR_ROW = $CEE3
LINE_BUFFER = $CEE4
LINE_BUFFER_1 = $CEE5
LINE_READ_POINTER = $CF3E
LINE_DIRECTION = $CF40
LINE_LENGTH = $CF41
ROW_LENGTHS = $CF43
LINES_MOVED = $CF48
LINES_BEFORE = $CF4A
LINES_AFTER = $CF4B
LINE_POSITION = $CF4C
LINE_MARK_STATE = $CF4D
MARK_CODES = $CF4E
ADVANCE_FLAG = $CF4F
LINE_SAVED_A = $CF50
NEW_LINE_WIDTH = $CF51
NEW_LEFT_MARGIN = $CF52
FORMAT_WRAPPED = $CF54
FORMAT_LENGTH = $CF55
FORMAT_LINE = $CF56
WORD_BUFFER = $CFB0
FORMAT_LINES = $D00A
FORMAT_LINE_END = $D00C
FORMAT_MARKS_OPEN = $D00D
FORMAT_MARK_CODES = $D00E
CURSOR_CELL_CHAR = $D00F
FORMAT_CURSOR_PLACED = $D010
DRAW_ROW = $D012
DRAW_FIRST_ROW = $D013
DRAW_LAST_ROW = $D014
ROW_START_MARKED = $D015
ROW_FILL = $D016
WRAP_AFTER_SCROLL = $D017
;; 1 while REPLACE ALL replaces each match.
REPLACING_ALL = $D018
REPLACE_FLAGS = $D019
REPLACE_WORKSPACE_TOP = $D01B
INT_VCTR_TBL = $FBFF
VECTOR_10H = $FC02
VECTOR_18H = $FC05
VECTOR_20H = $FC08
VECTOR_28H = $FC0B
VECTOR_30H = $FC0E
VECTOR_38H = $FC11
VECTOR_66H = $FC14
MEM_CNFG00 = $FC17
SWITCH_TABLE = $FC17
MEM_CNFG01 = $FC18
MEM_CNFG02 = $FC19
MEM_CNFG08 = $FC1F
MEM_CNFG09 = $FC20
MEM_SWITCH_PORT = $FC27
_EOS_START = $FC30
_END_RD_KBD = $FC4B
_FIND_DCB = $FC54
_PR_BUFF = $FC63
_PR_CH = $FC66
_REQUEST_STATUS = $FC7E
_SOFT_RES_KBD = $FC93
_START_RD_KBD = $FCA8
_OPEN_FILE = $FCC0
_CLOSE_FILE = $FCC3
_MAKE_FILE = $FCC9
_READ_FILE = $FCD2
_WRITE_FILE = $FCD5
_RENAME_FILE = $FCDE
_DELETE_FILE = $FCE1
CYA = $FD0E
SWITCH_MEM = $FD14
WRITE_VRAM = $FD1A
READ_VRAM = $FD1D
WRITE_REGISTER = $FD20
READ_REGISTER = $FD23
FILL_VRAM = $FD26
INIT_TABLE = $FD29
PUT_VRAM = $FD2C
POLLER = $FD3E
SOUND_INIT = $FD50
PLAY_IT = $FD56
SOUNDS = $FD59
VDP_MODE_WORD = $FD61
VDP_STATUS_BYTE = $FD63
CUR_BANK = $FD6E
CURSOR = $FEA5

.org $0000
;; Power-on and reset: goes to BOOT.
COLD_START:
    DI
    JP BOOT
    .res 4,$FF
;; RST $08: goes to EOS's vector for it in RAM, as do the other restarts.
RST_08H:
    JP INT_VCTR_TBL
    .res 5,$FF
RST_10H:
    JP VECTOR_10H
    .res 5,$FF
RST_18H:
    JP VECTOR_18H
    .res 5,$FF
RST_20H:
    JP VECTOR_20H
    .res 5,$FF
RST_28H:
    JP VECTOR_28H
    .res 5,$FF
RST_30H:
    JP VECTOR_30H
    .res 5,$FF
RST_38H:
    JP VECTOR_38H
    .res 43,$FF
;; The NMI, the video display processor's frame interrupt: goes to EOS's vector for it in RAM.
NMI:
    JP VECTOR_66H
    .res 23,$FF
;; Starts an expansion ROM whose first two bytes are $66 and $99, or else copies 255 bytes of this page to
;; BOOT_COPY and runs LOAD_EOS there.
BOOT:
    LD BC,[MAP_EXPANSION_ROM]
    OUT [C],B
    LD A,[EXPANSION_ROM]
    CP EXPANSION_SIGNATURE_1
    JR NZ,BOOT_FROM_EOS
    LD A,[EXPANSION_ROM + 1]
    CP EXPANSION_SIGNATURE_2
    JR NZ,BOOT_FROM_EOS
    LD HL,BOOT_FROM_EOS
    JP EXPANSION_ROM_START
BOOT_FROM_EOS:
    LD BC,[MAP_RAM_HIGH]
    OUT [C],B
    LD HL,COLD_START
    LD DE,BOOT_COPY
    LD BC,$00FF
    LDIR
    JP LOAD_EOS

    ; Copied to $8000 with the rest of this page and run there, while the low half switches to the EOS ROM.
    .logicalorg $80AE
LOAD_EOS:
    LD BC,[MAP_EOS_ROM]
    OUT [C],B
    LD HL,EOS_ROM
    LD DE,EOS_ORIGIN
    LD BC,EOS_SIZE
    LDIR
    LD BC,[MAP_SMARTWRITER_ROM]
    OUT [C],B
    JP _EOS_START
MAP_EOS_ROM:
    .byte EOS_SWITCH_PORT, EOS_ROM_ON
MAP_SMARTWRITER_ROM:
    .byte EOS_SWITCH_PORT, EOS_ROM_OFF
    .logicalorg
MAP_EXPANSION_ROM:
    .byte $7F, $04
MAP_RAM_HIGH:
    .byte $7F, $00
    .res 48,$FF
;; Where EOS goes back to SmartWriter when it finds nothing to boot (WP_START): sets EOS's NMI vector to
;; NMI_HANDLER, starts the sounds, the text store and the screen, and starts the electronic typewriter.
WP_START:
    JR SMARTWRITER_START
;; The font's address, for EOS's console.
WP_ASCII_TABLE:
    .word CHARACTER_SET
SMARTWRITER_START:
    LD HL,NMI_JUMP
    LD DE,VECTOR_66H
    LD BC,$0003
    LDIR
    LD SP,SMARTWRITER_STACK
    CALL INIT_SOUNDS
    CALL INIT_TEXT_STORE
    CALL INIT_VIDEO
    CALL INIT_WORD_PROCESSOR
    CALL SOUND_ON
    CALL PLAY_ESCAPE
    JP TYPEWRITER
NMI_JUMP:
    JP NMI_HANDLER
;; Draws the label of a smart key in its box at the screen's bottom.
;; In: A = the key (1-6), HL = the label's text
DRAW_SMART_KEY_LABEL:
    PUSH BC
    PUSH HL
    DEC A
    EXX
    LD B,A
    EXX
    LD C,A
    ADD A,A
    ADD A,A
    ADD A,C
    LD B,$00
    LD C,A
    LD HL,SMART_KEY_BOXES
    ADD HL,BC
    LD C,[HL]
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    PUSH DE
    PUSH HL
    LD B,$03
    LD HL,$2000
    EXX
    LD A,B
    EXX
    OR A
    JR NZ,DRAW_SMART_KEY_LABEL_TOP
    LD HL,$1FF8
DRAW_SMART_KEY_LABEL_TOP:
    ADD HL,DE
    LD DE,$0028
    OR A
    JR Z,DRAW_SMART_KEY_LABEL_WIDE
    CP $05
    JR NZ,DRAW_SMART_KEY_LABEL_ROW
DRAW_SMART_KEY_LABEL_WIDE:
    LD DE,$0030
DRAW_SMART_KEY_LABEL_ROW:
    PUSH DE
    LD A,C
    CALL FILL_VRAM_SAFE
    LD DE,$0100
    ADD HL,DE
    POP DE
    DJNZ DRAW_SMART_KEY_LABEL_ROW
    EX AF,AF'
    LD A,C
    EX AF,AF'
    LD BC,$FD08
    EXX
    LD A,B
    EXX
    OR A
    JR NZ,DRAW_SMART_KEY_LABEL_EDGE
    LD BC,$FD10
DRAW_SMART_KEY_LABEL_EDGE:
    ADD HL,BC
    PUSH HL
    LD HL,PATTERN_BUFFER
    EX AF,AF'
    LD [HL],A
    EX AF,AF'
    INC HL
    LD DE,PATTERN_BUFFER + 2
    LD BC,$0006
    LD [HL],$F1
    LDIR
    POP DE
    LD B,$03
DRAW_SMART_KEY_LABEL_EDGE_ROW:
    PUSH BC
    PUSH DE
    LD HL,PATTERN_BUFFER
    LD BC,$0008
    CALL WRITE_VRAM_SAFE
    POP DE
    LD HL,$0008
    ADD HL,DE
    EX DE,HL
    POP BC
    DJNZ DRAW_SMART_KEY_LABEL_EDGE_ROW
    POP HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    POP BC
    PUSH BC
    PUSH DE
    LD HL,$0000
    ADD HL,BC
    LD DE,$0028
    XOR A
    CALL FILL_VRAM_SAFE
    POP DE
    POP BC
    PUSH BC
    LD HL,$0010
    ADD HL,BC
    EX DE,HL
    LD BC,$0008
    CALL WRITE_VRAM_SAFE
    POP BC
    LD HL,$0100
    ADD HL,BC
    PUSH HL
    EXX
    POP DE
    LD BC,$0028
    EXX
    POP HL
    CALL DRAW_TEXT
    POP BC
    RET
;; Draws a text in the proportional font into video RAM, a CR going on to the next line, up to an ETX, then
;; clears the rest of the pattern table up to $1800.
;; In: HL = the text, DE' = where it goes
DRAW_TEXT:
    PUSH IX
    PUSH IY
    PUSH HL
    CALL CLEAR_GLYPH_BUFFER
    POP HL
DRAW_TEXT_NEXT:
    LD A,[HL]
    CP $03
    JR Z,DRAW_TEXT_FILL
    CP $0D
    JR Z,DRAW_TEXT_LINE
    CALL FIND_GLYPH
    CALL DRAW_GLYPH
    JR DRAW_TEXT_ADVANCE
DRAW_TEXT_LINE:
    CALL FLUSH_GLYPH_BUFFER
DRAW_TEXT_ADVANCE:
    INC HL
    JR DRAW_TEXT_NEXT
DRAW_TEXT_FILL:
    EXX
    PUSH DE
    EXX
    POP HL
    LD BC,$1800
    OR A
    SBC HL,BC
    JR NC,DRAW_TEXT_DONE
    CALL FLUSH_GLYPH_BUFFER
    JR DRAW_TEXT_FILL
DRAW_TEXT_DONE:
    POP IY
    POP IX
    RET
SMART_KEY_BOXES:
    .byte $F5, $08, $15, $C0, $08, $F4, $30, $15, $C8, $08, $F5, $58, $15, $D0, $08, $F4
    .byte $80, $15, $D8, $08, $F5, $A8, $15, $E0, $08, $F4, $D0, $15, $E8, $08
;; Empties the glyph buffer DRAW_GLYPH fills.
CLEAR_GLYPH_BUFFER:
    LD HL,GLYPH_BITS_FREE
    LD [HL],$08
    INC HL
    LD DE,GLYPH_BUFFER + 1
    LD BC,$00EF
    LD [HL],$00
    LDIR
    LD IX,GLYPH_BUFFER
    RET
;; Finds a character's glyph in GLYPHS: digits, then letters, then the punctuation of GLYPH_PUNCTUATION.
;; In: A = the character
FIND_GLYPH:
    PUSH HL
    PUSH AF
    AND $7F
    CP $30
    JR C,FIND_GLYPH_NOT_DIGIT
    CP $3A
    JR C,FIND_GLYPH_DIGIT
FIND_GLYPH_NOT_DIGIT:
    CP $41
    JR C,FIND_GLYPH_PUNCTUATION
    CP $5B
    JR C,FIND_GLYPH_LETTER
FIND_GLYPH_PUNCTUATION:
    LD HL,GLYPH_PUNCTUATION
    LD BC,$000C
    CPIR
    LD A,$0B
    SUB C
    ADD A,$24
    JR FIND_GLYPH_INDEX
FIND_GLYPH_DIGIT:
    ADD A,$D0
    JR FIND_GLYPH_INDEX
FIND_GLYPH_LETTER:
    ADD A,$C9
FIND_GLYPH_INDEX:
    LD B,$00
    LD C,A
    LD H,B
    LD L,C
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,BC
    LD BC,GLYPHS
    ADD HL,BC
    LD B,[HL]
    POP AF
    AND $80
    OR B
    INC HL
    PUSH HL
    POP IY
    POP HL
    RET
;; Adds a glyph to the glyph buffer, shifted to the bits still free, inverted if bit 7 of A is set.
DRAW_GLYPH:
    PUSH HL
    LD H,$00
    PUSH IX
    LD B,$08
DRAW_GLYPH_ROW:
    PUSH AF
    LD E,A
    LD A,[IY+$00]
    BIT 7,E
    JR Z,DRAW_GLYPH_SHIFT
    RES 7,E
    CPL
DRAW_GLYPH_SHIFT:
    LD C,A
    LD A,[GLYPH_BITS_FREE]
    LD D,A
    LD A,[IX+$00]
DRAW_GLYPH_BIT:
    RL C
    RLA
    DEC E
    DEC D
    JR NZ,DRAW_GLYPH_NEXT_BIT
    LD [IX+$00],A
    LD A,[IX+$08]
    LD D,$08
    LD H,$01
DRAW_GLYPH_NEXT_BIT:
    LD L,A
    LD A,E
    OR A
    LD A,L
    JR NZ,DRAW_GLYPH_BIT
    LD L,A
    LD A,H
    OR A
    JR Z,DRAW_GLYPH_SAME_COLUMN
    LD [IX+$08],L
    JR DRAW_GLYPH_ROW_DONE
DRAW_GLYPH_SAME_COLUMN:
    LD [IX+$00],L
DRAW_GLYPH_ROW_DONE:
    INC IX
    INC IY
    POP AF
    DJNZ DRAW_GLYPH_ROW
    LD A,H
    OR A
    JR NZ,DRAW_GLYPH_NEW_COLUMN
    POP IX
    JR DRAW_GLYPH_DONE
DRAW_GLYPH_NEW_COLUMN:
    POP BC
DRAW_GLYPH_DONE:
    LD A,D
    LD [GLYPH_BITS_FREE],A
    POP HL
    RET
;; Writes the glyph buffer to video RAM.
FLUSH_GLYPH_BUFFER:
    LD A,[GLYPH_BITS_FREE]
    CP $08
    JR Z,FLUSH_GLYPH_BUFFER_WRITE
    LD C,$08
FLUSH_GLYPH_BUFFER_ROW:
    PUSH AF
    LD B,A
    LD A,[IX+$00]
FLUSH_GLYPH_BUFFER_ALIGN:
    RLCA
    DJNZ FLUSH_GLYPH_BUFFER_ALIGN
    LD [IX+$00],A
    INC IX
    POP AF
    DEC C
    JR NZ,FLUSH_GLYPH_BUFFER_ROW
FLUSH_GLYPH_BUFFER_WRITE:
    EXX
    PUSH BC
    PUSH DE
    LD HL,GLYPH_BUFFER
    CALL WRITE_VRAM_SAFE
    CALL CLEAR_GLYPH_BUFFER
    POP DE
    LD HL,$0100
    ADD HL,DE
    EX DE,HL
    POP BC
    EXX
    RET
CHARACTER_SET:
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $20, $00, $00, $00, $00, $00
    .byte $38, $44, $AA, $82, $BA, $44, $38, $00, $10, $28, $44, $82, $82, $82, $FE, $00
    .byte $00, $22, $77, $7F, $7F, $3E, $1C, $08, $00, $08, $1C, $3E, $7F, $3E, $1C, $08
    .byte $08, $1C, $2A, $7F, $2A, $08, $08, $08, $08, $1C, $3E, $7F, $7F, $7F, $2A, $08
    .byte $20, $30, $38, $3C, $3E, $20, $FE, $00, $00, $00, $39, $FF, $3D, $00, $00, $00
    .byte $00, $00, $7E, $24, $24, $24, $00, $00, $7C, $40, $20, $10, $20, $40, $7C, $00
    .byte $F8, $88, $B8, $88, $B8, $88, $F8, $00, $10, $30, $70, $F0, $70, $30, $10, $00
    .byte $03, $04, $04, $08, $88, $50, $30, $00, $00, $6C, $92, $92, $92, $6C, $00, $00
    .byte $30, $30, $00, $FC, $00, $30, $30, $00, $00, $20, $10, $08, $10, $20, $FC, $00
    .byte $00, $08, $10, $20, $10, $08, $7E, $00, $10, $10, $7C, $10, $10, $00, $FC, $00
    .byte $07, $04, $04, $04, $04, $1C, $3C, $18, $04, $04, $04, $04, $04, $1C, $3C, $18
    .byte $04, $04, $04, $04, $1C, $24, $24, $18, $00, $00, $38, $C6, $C6, $38, $00, $00
    .byte $18, $24, $24, $38, $20, $20, $20, $20, $18, $3C, $38, $20, $20, $20, $20, $20
    .byte $18, $3C, $38, $20, $20, $20, $20, $E0, $08, $0C, $0E, $0F, $0E, $0C, $08, $00
    .byte $80, $80, $80, $80, $80, $F0, $F0, $00, $10, $10, $10, $10, $10, $F0, $F0, $00
    .byte $F0, $F0, $80, $80, $80, $80, $80, $00, $F0, $F0, $10, $10, $10, $10, $10, $00
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $20, $20, $20, $20, $20, $00, $20, $00
    .byte $50, $50, $50, $00, $00, $00, $00, $00, $50, $50, $F8, $50, $F8, $50, $50, $00
    .byte $20, $78, $A0, $70, $28, $F0, $20, $00, $C0, $C8, $10, $20, $40, $98, $18, $00
    .byte $40, $A0, $A0, $40, $A8, $90, $68, $00, $20, $20, $20, $00, $00, $00, $00, $00
    .byte $20, $40, $80, $80, $80, $40, $20, $00, $20, $10, $08, $08, $08, $10, $20, $00
    .byte $20, $A8, $70, $A8, $70, $A8, $20, $00, $00, $20, $20, $F8, $20, $20, $00, $00
    .byte $00, $00, $00, $00, $00, $20, $20, $40, $00, $00, $00, $F8, $00, $00, $00, $00
    .byte $00, $00, $00, $00, $00, $00, $20, $00, $00, $08, $10, $20, $40, $80, $00, $00
    .byte $70, $88, $98, $A8, $C8, $88, $70, $00, $20, $60, $20, $20, $20, $20, $70, $00
    .byte $70, $88, $08, $30, $40, $80, $F8, $00, $F8, $08, $10, $30, $08, $88, $70, $00
    .byte $10, $30, $50, $90, $F8, $10, $10, $00, $F8, $80, $F0, $08, $08, $88, $70, $00
    .byte $38, $40, $80, $F0, $88, $88, $70, $00, $F8, $08, $10, $20, $40, $40, $40, $00
    .byte $70, $88, $88, $70, $88, $88, $70, $00, $70, $88, $88, $78, $08, $10, $E0, $00
    .byte $00, $00, $00, $20, $00, $20, $00, $00, $00, $00, $00, $20, $00, $20, $20, $40
    .byte $10, $20, $40, $80, $40, $20, $10, $00, $00, $00, $F8, $00, $F8, $00, $00, $00
    .byte $40, $20, $10, $08, $10, $20, $40, $00, $70, $88, $10, $20, $20, $00, $20, $00
    .byte $70, $88, $A8, $B8, $B0, $80, $78, $00, $20, $50, $88, $88, $F8, $88, $88, $00
    .byte $F0, $88, $88, $F0, $88, $88, $F0, $00, $70, $88, $80, $80, $80, $88, $70, $00
    .byte $F0, $88, $88, $88, $88, $88, $F0, $00, $F8, $80, $80, $F0, $80, $80, $F8, $00
    .byte $F8, $80, $80, $F0, $80, $80, $80, $00, $70, $88, $80, $80, $98, $88, $78, $00
    .byte $88, $88, $88, $F8, $88, $88, $88, $00, $70, $20, $20, $20, $20, $20, $70, $00
    .byte $08, $08, $08, $08, $08, $88, $70, $00, $88, $90, $A0, $C0, $A0, $90, $88, $00
    .byte $80, $80, $80, $80, $80, $80, $F8, $00, $88, $D8, $A8, $A8, $88, $88, $88, $00
    .byte $88, $88, $C8, $A8, $98, $88, $88, $00, $70, $88, $88, $88, $88, $88, $70, $00
    .byte $F0, $88, $88, $F0, $80, $80, $80, $00, $70, $88, $88, $88, $A8, $90, $68, $00
    .byte $F0, $88, $88, $F0, $A0, $90, $88, $00, $70, $88, $80, $70, $08, $88, $70, $00
    .byte $F8, $20, $20, $20, $20, $20, $20, $00, $88, $88, $88, $88, $88, $88, $70, $00
    .byte $88, $88, $88, $88, $88, $50, $20, $00, $88, $88, $88, $A8, $A8, $D8, $88, $00
    .byte $88, $88, $50, $20, $50, $88, $88, $00, $88, $88, $50, $20, $20, $20, $20, $00
    .byte $F8, $08, $10, $20, $40, $80, $F8, $00, $F8, $C0, $C0, $C0, $C0, $C0, $F8, $00
    .byte $00, $80, $40, $20, $10, $08, $00, $00, $F8, $18, $18, $18, $18, $18, $F8, $00
    .byte $00, $00, $20, $50, $88, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $F8
    .byte $40, $20, $10, $00, $00, $00, $00, $00, $00, $00, $60, $98, $88, $98, $68, $00
    .byte $40, $40, $50, $68, $48, $48, $30, $00, $00, $00, $38, $40, $40, $40, $38, $00
    .byte $08, $08, $28, $58, $48, $48, $30, $00, $00, $00, $30, $48, $70, $40, $38, $00
    .byte $30, $28, $20, $70, $20, $20, $20, $00, $00, $00, $30, $48, $48, $38, $08, $38
    .byte $40, $40, $50, $68, $48, $48, $48, $00, $20, $00, $60, $20, $20, $20, $70, $00
    .byte $08, $00, $08, $08, $08, $08, $48, $70, $40, $40, $48, $50, $70, $48, $48, $00
    .byte $60, $20, $20, $20, $20, $20, $70, $00, $00, $00, $D0, $A8, $A8, $A8, $88, $00
    .byte $00, $00, $70, $48, $48, $48, $48, $00, $00, $00, $30, $48, $48, $48, $30, $00
    .byte $00, $00, $30, $48, $48, $70, $40, $40, $00, $00, $38, $48, $48, $38, $08, $08
    .byte $00, $00, $58, $68, $40, $40, $40, $00, $00, $00, $38, $40, $30, $08, $70, $00
    .byte $20, $20, $70, $20, $20, $20, $30, $00, $00, $00, $48, $48, $48, $58, $28, $00
    .byte $00, $00, $88, $88, $50, $50, $20, $00, $00, $00, $88, $A8, $A8, $A8, $D0, $00
    .byte $00, $00, $D8, $50, $20, $50, $D8, $00, $00, $00, $48, $48, $58, $28, $08, $18
    .byte $00, $00, $78, $08, $30, $40, $78, $00, $18, $60, $40, $20, $40, $60, $18, $00
    .byte $20, $20, $20, $00, $20, $20, $20, $00, $C0, $30, $10, $20, $10, $30, $C0, $00
    .byte $40, $A8, $10, $00, $00, $00, $00, $00, $A8, $50, $A8, $50, $A8, $50, $A8, $00
GLYPHS:
    .byte $06, $00, $70, $88, $98, $A8, $C8, $70, $00, $06, $00, $20, $60, $20, $20, $20
    .byte $70, $00, $06, $00, $70, $88, $08, $70, $80, $F8, $00, $06, $00, $F8, $08, $30
    .byte $08, $88, $70, $00, $06, $00, $30, $50, $90, $F8, $10, $10, $00, $06, $00, $F8
    .byte $80, $F0, $08, $88, $70, $00, $06, $00, $78, $80, $F0, $88, $88, $70, $00, $06
    .byte $00, $F8, $08, $10, $20, $40, $40, $00, $06, $00, $70, $88, $70, $88, $88, $70
    .byte $00, $06, $00, $70, $88, $88, $78, $08, $F0, $00, $05, $00, $60, $90, $90, $F0
    .byte $90, $90, $00, $05, $00, $E0, $90, $E0, $90, $90, $E0, $00, $05, $00, $70, $80
    .byte $80, $80, $80, $70, $00, $05, $00, $E0, $90, $90, $90, $90, $E0, $00, $05, $00
    .byte $F0, $80, $E0, $80, $80, $F0, $00, $05, $00, $F0, $80, $E0, $80, $80, $80, $00
    .byte $05, $00, $60, $90, $80, $B0, $90, $70, $00, $05, $00, $90, $90, $90, $F0, $90
    .byte $90, $00, $02, $00, $80, $80, $80, $80, $80, $80, $00, $05, $00, $10, $10, $10
    .byte $10, $90, $60, $00, $05, $00, $80, $90, $A0, $C0, $A0, $90, $00, $05, $00, $80
    .byte $80, $80, $80, $80, $F0, $00, $06, $00, $88, $D8, $A8, $A8, $88, $88, $00, $05
    .byte $00, $90, $D0, $D0, $B0, $90, $90, $00, $05, $00, $60, $90, $90, $90, $90, $60
    .byte $00, $05, $00, $E0, $90, $90, $E0, $80, $80, $00, $05, $00, $60, $90, $90, $90
    .byte $B0, $70, $00, $05, $00, $E0, $90, $90, $E0, $A0, $90, $00, $05, $00, $70, $80
    .byte $60, $10, $10, $E0, $00, $06, $00, $F8, $20, $20, $20, $20, $20, $00, $05, $00
    .byte $90, $90, $90, $90, $90, $60, $00, $06, $00, $88, $88, $88, $50, $50, $20, $00
    .byte $06, $00, $88, $88, $A8, $A8, $D8, $88, $00, $06, $00, $88, $50, $20, $20, $50
    .byte $88, $00, $06, $00, $88, $88, $50, $20, $20, $20, $00, $05, $00, $F0, $10, $20
    .byte $40, $80, $F0, $00, $05, $00, $00, $00, $00, $00, $00, $00, $00, $02, $00, $00
    .byte $00, $80, $00, $80, $00, $00, $05, $00, $10, $10, $20, $20, $40, $40, $00, $03
    .byte $00, $00, $00, $00, $00, $00, $80, $00, $06, $50, $50, $F8, $50, $F8, $50, $50
    .byte $00, $04, $20, $20, $20, $00, $00, $00, $00, $00, $04, $00, $00, $00, $E0, $00
    .byte $00, $00, $00, $06, $70, $88, $10, $20, $20, $00, $20, $00, $08, $FF, $00, $40
    .byte $A2, $15, $08, $00, $FF, $08, $FF, $80, $84, $8A, $91, $A0, $80, $FF, $08, $FC
    .byte $04, $14, $24, $44, $84, $04, $FC, $08, $00, $00, $00, $00, $00, $00, $00, $00
GLYPH_PUNCTUATION:
    .byte $20, $3A, $2F, $2E, $23, $27, $2D, $3F, $11, $12, $13, $7F, $00, $1C, $08, $08
    .byte $08, $08, $1C, $00, $00, $3E, $14, $14, $14, $14, $3E, $00, $00, $7F, $2A, $2A
    .byte $2A, $2A, $7F, $00, $00, $F1, $51, $51, $4A, $4A, $E4, $00, $00, $22, $22, $22
    .byte $14, $14, $08, $00, $00, $8F, $8A, $8A, $52, $52, $27, $00
;; Starts the word processor's state: margins, tabs, line spacing, colors and an empty workspace.
INIT_WORD_PROCESSOR:
    XOR A
    LD [INIT_CLEARED_BYTE],A
    LD [DOCUMENT_NAME],A
    LD [EDIT_FLAGS],A
    LD [REFORMAT_MODE],A
    SET 3,A
    LD [EDIT_FLAGS_2],A
    CALL CLEAR_WORKSPACE
    CALL BOOT_FROM_PORT
    CALL CLEAR_SEARCH_TEXT
    XOR A
    LD [DOCUMENT_NAME],A
    LD A,$48
    LD [FILE_TYPE],A
    LD A,$09
    LD [CURSOR_COLUMN],A
    LD [LEFT_MARGIN],A
    LD A,$0C
    LD [PAGE_LINE],A
    LD [TOP_MARGIN],A
    LD A,$45
    LD [RIGHT_MARGIN],A
    LD A,$78
    LD [BOTTOM_LINE],A
    LD A,$02
    LD [LINE_SPACING],A
    XOR A
    LD [INIT_CLEARED_FLAG],A
    LD A,$05
    LD [SCREEN_COLOR],A
    LD A,[LEFT_MARGIN]
    LD B,A
    LD A,[RIGHT_MARGIN]
    SUB B
    INC A
    LD [LINE_WIDTH],A
    LD HL,WORKSPACE
    LD [WORKSPACE_TOP],HL
    CALL _START_RD_KBD
    XOR A
    LD [CURSOR_LINE_COLUMN],A
    LD [CURSOR_ROW],A
    LD HL,$CEC3
    LD [INIT_POINTER_1],HL
    LD [INIT_POINTER_2],HL
    LD HL,$CE60
    LD [INIT_POINTER_3],HL
    LD [INIT_POINTER_4],HL
    LD HL,TAB_STOPS
    XOR A
    LD [HL],A
    PUSH HL
    POP DE
    LD BC,$0050
    INC DE
    LDIR
    LD HL,TAB_STOPS + 4
    LD DE,$0005
    LD B,$0F
INIT_WORD_PROCESSOR_TABS:
    LD A,$01
    LD [HL],A
    ADD HL,DE
    DJNZ INIT_WORD_PROCESSOR_TABS
    CALL DRAW_TABS
    CALL DRAW_SCREEN
    JP PRINT_LEFT_MARGIN
;; Empties the workspace, the screen's lines of text.
CLEAR_WORKSPACE:
    LD HL,WORKSPACE
    XOR A
    LD [HL],A
    INC HL
    LD A,$00
    LD [HL],A
    LD DE,WORKSPACE + 2
    LD HL,WORKSPACE
    LD BC,$0C7E
    LDIR
    LD A,$01
    LD [SCREEN_LINE_FLAGS],A
    RET
;; Draws the whole screen: the ruler, its margin, tab and column markers, the colors and the text.
DRAW_SCREEN:
    CALL CLEAR_SCREEN
    CALL DRAW_RULER
    LD A,[LEFT_MARGIN]
    CALL MOVE_LEFT_MARGIN_MARKER
    LD A,[RIGHT_MARGIN]
    CALL MOVE_RIGHT_MARGIN_MARKER
    CALL DRAW_TABS
    LD A,[CURSOR_COLUMN]
    CALL MOVE_COLUMN_MARKER
    CALL APPLY_SCREEN_COLOR
    LD A,[EDIT_FLAGS]
    BIT 2,A
    LD A,[CURSOR_ROW]
    JR NZ,DRAW_SCREEN_WINDOW
    CALL DRAW_PAGE_VIEW_LINES
    CALL DRAW_SCREEN_LINES
    JR DRAW_SCREEN_DONE
DRAW_SCREEN_WINDOW:
    CALL DRAW_PAGE_VIEW
DRAW_SCREEN_DONE:
    JP PLACE_CURSOR
;; Draws the whole screen again (DRAW_SCREEN).
REDRAW_ALL:
    CALL DRAW_SCREEN
;; Draws the page rulers with their top margin, page line and bottom margin markers.
DRAW_RULER_MARKS:
    CALL DRAW_PAGE_RULERS
    LD A,[TOP_MARGIN]
    CALL MOVE_TOP_MARGIN_MARKER
    LD A,[PAGE_LINE]
    CALL MOVE_PAGE_LINE_MARKER
    LD A,[BOTTOM_LINE]
    JP MOVE_BOTTOM_MARGIN_MARKER
;; The electronic typewriter: prints each key at once, until the ESCAPE/WP key starts the word processor.
TYPEWRITER:
    CALL CLEAR_LINE_FULL
    LD A,[LEFT_MARGIN]
    LD [TYPEWRITER_COLUMN],A
    CALL SHOW_TYPEWRITER_LABELS
TYPEWRITER_LOOP:
    CALL SET_VDP_INTERRUPT
    CALL GET_KEY
    JP C,WORD_PROCESSOR
    CP $91
    JR Z,TYPEWRITER_LOOP
    CP $12
    JR Z,TYPEWRITER_SHOW_REVISION
    CP $85
    JR NZ,TYPEWRITER_NOT_MARGINS
    CALL MARGIN_TAB_MENU
    JP C,WORD_PROCESSOR
    CALL SHOW_TYPEWRITER_LABELS
    JR TYPEWRITER_LOOP
TYPEWRITER_NOT_MARGINS:
    CP $86
    JR NZ,TYPEWRITER_OTHER
    CALL CLEAR_LINE_FULL
    JR TYPEWRITER_LOOP
TYPEWRITER_OTHER:
    CALL TYPEWRITER_KEY
    JR TYPEWRITER_LOOP
TYPEWRITER_SHOW_REVISION:
    CALL LABEL_IV
    .word TEXT_REVISION
    JR TYPEWRITER_LOOP
;; Clears LINE_FULL.
CLEAR_LINE_FULL:
    XOR A
    LD [LINE_FULL],A
    RET
;; Handles a key in the electronic typewriter: prints it at once and moves the column marker.
;; In: A = the key
TYPEWRITER_KEY:
    CP $08
    JR NZ,TYPEWRITER_NOT_BACKSPACE
    LD A,[LEFT_MARGIN]
    LD B,A
    LD A,[TYPEWRITER_COLUMN]
    CP B
    JP Z,PLAY_MARGIN_STOP
    SUB $02
    LD [TYPEWRITER_COLUMN],A
    CALL KEY_LEFT
    CALL CLEAR_LINE_FULL
    LD A,$08
    JR TYPEWRITER_NOT_RETURN
TYPEWRITER_NOT_BACKSPACE:
    CP $0D
    JR NZ,TYPEWRITER_NOT_RETURN
    CALL TYPEWRITER_NEW_LINE
    LD A,$0D
    CALL TYPE_CHARACTER
    JR TYPEWRITER_SHOW_COLUMN
TYPEWRITER_NOT_RETURN:
    LD B,A
    LD A,[LINE_FULL]
    OR A
    JP NZ,PLAY_ERROR
    LD A,B
    CP $09
    JR NZ,TYPEWRITER_CHARACTER
    LD A,[TYPEWRITER_COLUMN]
    LD B,A
    CALL NEXT_TAB_STOP
    LD HL,TYPEWRITER_COLUMN
    LD A,B
    SUB [HL]
    LD B,A
TYPEWRITER_TAB_SPACE:
    LD A,$20
    PUSH BC
    CALL TYPEWRITER_CHARACTER
    POP BC
    DJNZ TYPEWRITER_TAB_SPACE
    JR TYPEWRITER_SHOW_COLUMN
;; Prints a character in the electronic typewriter and moves its column on.
;; In: A = the character
TYPEWRITER_CHARACTER:
    CP $80
    JR NC,TYPEWRITER_SHOW_COLUMN
    LD B,A
    LD A,[TYPEWRITER_COLUMN]
    CP $50
    JP Z,PLAY_ERROR
    LD A,B
    PUSH AF
    CALL _PR_CH
    POP AF
    CP $20
    JR NZ,TYPEWRITER_NOT_SPACE
    CALL KEY_RIGHT
    JR TYPEWRITER_ADVANCE
TYPEWRITER_NOT_SPACE:
    CALL TYPE_CHARACTER
TYPEWRITER_ADVANCE:
    LD A,[TYPEWRITER_COLUMN]
    INC A
    LD [TYPEWRITER_COLUMN],A
    LD B,A
    LD A,[RIGHT_MARGIN]
    CP B
    JR NZ,TYPEWRITER_NOT_AT_MARGIN
    CALL PLAY_ERROR
    LD A,$01
    LD [LINE_FULL],A
    RET
TYPEWRITER_NOT_AT_MARGIN:
    SUB $05
    CP B
    JR NZ,TYPEWRITER_SHOW_COLUMN
    CALL PLAY_BELL
TYPEWRITER_SHOW_COLUMN:
    LD A,[TYPEWRITER_COLUMN]
    JP MOVE_COLUMN_MARKER
;; Starts a new line in the electronic typewriter: a carriage return and LINE_SPACING half-line feeds ($0B).
TYPEWRITER_NEW_LINE:
    CALL CLEAR_LINE_FULL
    LD A,$0D
    CALL _PR_CH
    LD A,[LINE_SPACING]
    LD B,A
TYPEWRITER_NEW_LINE_FEED:
    PUSH BC
    LD A,$0B
    CALL _PR_CH
    POP BC
    DJNZ TYPEWRITER_NEW_LINE_FEED
    LD A,[LEFT_MARGIN]
    LD [TYPEWRITER_COLUMN],A
    LD B,A
    OR A
    JR Z,TYPEWRITER_NEW_LINE_DONE
TYPEWRITER_NEW_LINE_MARGIN:
    LD A,$20
    CALL _PR_CH
    DJNZ TYPEWRITER_NEW_LINE_MARGIN
TYPEWRITER_NEW_LINE_DONE:
    RET
;; Starts the printer's line: a carriage return and spaces up to the left margin.
PRINT_LEFT_MARGIN:
    LD A,$0D
    CALL _PR_CH
    LD A,[LEFT_MARGIN]
    LD B,A
PRINT_LEFT_MARGIN_NEXT:
    LD A,$20
    CALL _PR_CH
    DJNZ PRINT_LEFT_MARGIN_NEXT
    RET
;; Shows the electronic typewriter's heading and smart key labels.
SHOW_TYPEWRITER_LABELS:
    CALL HEADING_IV
    .word TEXT_ELECTRONIC_TYPEWRITER
    CALL LABEL_V
    .word TEXT_MARGIN_TAB_ETC
    CALL LABEL_VI
    .word TEXT_MARGIN_RELEASE
    RET
;; Shows the word processor's smart key labels, as hi-lite and erase stand.
SHOW_WORD_PROCESSOR_LABELS:
    CALL LABEL_I
    .word TEXT_MARGIN_TAB_ETC
    CALL LABEL_II
    .word TEXT_SCREEN_OPTIONS
    CALL LABEL_III
    .word TEXT_SEARCH
    LD A,[EDIT_FLAGS]
    BIT 0,A
    JR Z,SHOW_WORD_PROCESSOR_LABELS_IV
    CALL LABEL_IV
    .word TEXT_HI_LITE_OFF
    JR SHOW_WORD_PROCESSOR_LABELS_V
SHOW_WORD_PROCESSOR_LABELS_IV:
    CALL LABEL_IV
    .word TEXT_HI_LITE_LABEL
SHOW_WORD_PROCESSOR_LABELS_V:
    LD A,[EDIT_FLAGS]
    BIT 1,A
    JR NZ,SHOW_WORD_PROCESSOR_LABELS_V_ON
    CALL LABEL_V
    .word TEXT_HI_LITE_ERASE_LABEL
    JR SHOW_WORD_PROCESSOR_LABELS_VI
SHOW_WORD_PROCESSOR_LABELS_V_ON:
    CALL LABEL_V
    .word TEXT_ERASE_OFF
SHOW_WORD_PROCESSOR_LABELS_VI:
    CALL LABEL_VI
    .word TEXT_SUPER_SUBSCRIPT
    RET
WP_RESTART_KEYBOARD:
    CALL _SOFT_RES_KBD
    CALL _START_RD_KBD
    JR WP_LOOP
WP_FROM_SMART_KEY:
    CALL PLAY_SOUND_13
    JR WP_SHOW_LABELS
;; Starts the word processor (EDIT_FLAGS bit 6) and its loop, which runs each key's handler from WP_KEY_TABLE.
WORD_PROCESSOR:
    LD A,[EDIT_FLAGS]
    SET 6,A
    LD [EDIT_FLAGS],A
    CALL SET_UNDO_RETURN
    CALL DRAW_RULER_MARKS
WP_SHOW_LABELS:
    CALL SHOW_WORD_PROCESSOR_LABELS
WP_LOOP:
    CALL SET_VDP_INTERRUPT
    CALL GET_KEY
    JR C,WP_LOOP
    CP $91
    JR NZ,WP_NOT_UNDO
    CALL WP_UNDO
    CALL SET_UNDO_RETURN
    JR WP_LOOP
WP_NOT_UNDO:
    CP $08
    JR Z,WP_DISPATCH
    LD HL,BACKSPACE_STATE
    LD [HL],$00
WP_DISPATCH:
    CALL SET_UNDO_RETURN
    LD HL,WP_KEY_TABLE
    CALL FIND_IN_TABLE
    JR NZ,WP_CHARACTER
    INC HL
    LD DE,KEY_HANDLER
    LD BC,$0004
    LDIR
    LD HL,[KEY_RETURN]
    PUSH HL
    LD HL,[KEY_HANDLER]
    JP [HL]
WP_CHARACTER:
    CP $1F
    CALL NC,TYPE_CHARACTER
    JP WP_LOOP
;; Makes the UNDO key go back to the word processor's loop (UNDO_RETURN).
SET_UNDO_RETURN:
    LD HL,UNDO_RETURN
    LD [UNDO_HANDLER],HL
    RET
;; The UNDO key's handler: clicks and goes to UNDO_HANDLER.
WP_UNDO:
    CALL PLAY_SOUND_13
    LD HL,[UNDO_HANDLER]
    PUSH HL
    RET
;; The WILD CARD key's handler: keeps the cursor's column.
WILD_CARD_KEY:
    LD A,[CURSOR_COLUMN]
    LD [SAVED_CURSOR_COLUMN],A
    RET
UNDO_RETURN:
    LD A,[CURSOR_COLUMN]
    LD [SAVED_CURSOR_COLUMN],A
    JP PLAY_ERROR
;; Turns the video display processor's frame interrupt on or off, as VDP_INTERRUPT_STATE asks.
SET_VDP_INTERRUPT:
    LD A,[VDP_INTERRUPT_STATE]
    OR A
    RET Z
    DEC A
    LD A,[VDP_MODE_WORD + 1]
    SET 5,A
    JR Z,SET_VDP_INTERRUPT_WRITE
    RES 5,A
SET_VDP_INTERRUPT_WRITE:
    LD C,A
    LD B,$01
    CALL WRITE_REGISTER_SAFE
    XOR A
    LD [VDP_INTERRUPT_STATE],A
    RET
WP_KEY_TABLE_SIZE:
    .byte 25, 5                     ; the entries, and the bytes in each
WP_KEY_TABLE:
    .byte $81
    .word MARGIN_TAB_MENU, WP_FROM_SMART_KEY
    .byte $82
    .word SCREEN_OPTIONS, WP_FROM_SMART_KEY
    .byte $83
    .word SEARCH, WP_FROM_SMART_KEY
    .byte $84
    .word TOGGLE_HI_LITE, WP_FROM_SMART_KEY
    .byte $85
    .word TOGGLE_ERASE_KEY, WP_FROM_SMART_KEY
    .byte $86
    .word SUPER_SUBSCRIPT, WP_FROM_SMART_KEY
    .byte $93
    .word STORE_GET, WP_SHOW_LABELS
    .byte $80
    .word KEY_HOME, WP_RESTART_KEYBOARD
    .byte $A0
    .word KEY_UP, WP_RESTART_KEYBOARD
    .byte $A1
    .word KEY_RIGHT, WP_LOOP
    .byte $A2
    .word KEY_DOWN, WP_RESTART_KEYBOARD
    .byte $A3
    .word KEY_LEFT, WP_LOOP
    .byte $AC
    .word KEY_HOME_UP, WP_LOOP
    .byte $AD
    .word KEY_HOME_RIGHT, WP_LOOP
    .byte $AE
    .word KEY_HOME_DOWN, WP_LOOP
    .byte $AF
    .word KEY_HOME_LEFT, WP_LOOP
    .byte $08
    .word BACKSPACE, WP_RESTART_KEYBOARD
    .byte $0D
    .word TYPE_CHARACTER, WP_LOOP
    .byte $09
    .word TYPE_CHARACTER, WP_LOOP
    .byte $90
    .word WILD_CARD_KEY, WP_LOOP
    .byte $95
    .word PRINT, WP_SHOW_LABELS
    .byte $94
    .word INSERT, WP_SHOW_LABELS
    .byte $92
    .word MOVE_COPY, WP_SHOW_LABELS
    .byte $96
    .word CLEAR, WP_SHOW_LABELS
    .byte $97
    .word DELETE, WP_SHOW_LABELS
;; Finds a key in a table whose count and stride are the two bytes before it.
;; In: A = the key, HL = the table
;; Out: HL = the entry, zero = set if found
FIND_IN_TABLE:
    DEC HL
    LD E,[HL]
    LD D,$00
    DEC HL
    LD B,[HL]
    INC HL
    INC HL
FIND_IN_TABLE_NEXT:
    LD C,[HL]
    CP C
    RET Z
    ADD HL,DE
    DJNZ FIND_IN_TABLE_NEXT
    RET
;; Resets the keyboard and asks it for the next key (_SOFT_RES_KBD, _START_RD_KBD).
RESTART_KEYBOARD:
    CALL _SOFT_RES_KBD
    JP _START_RD_KBD
;; Reads a key from the keyboard, or a direction or key from a controller.
;; Out: A = the key, carry = set if there is one
READ_INPUT:
    CALL _END_RD_KBD
    JP C,READ_INPUT_KEYBOARD
    LD A,[CONTROLLER_1_JOYSTICK]
    CP $00
    JR NZ,READ_INPUT_JOYSTICK
    LD A,[CONTROLLER_0_JOYSTICK]
    CP $00
    JR NZ,READ_INPUT_JOYSTICK
    LD A,[CONTROLLER_1_KEYPAD]
    CP $0C
    JR C,READ_INPUT_KEYPAD
    LD A,[CONTROLLER_0_KEYPAD]
    CP $0C
    JR C,READ_INPUT_KEYPAD
    LD A,[CONTROLLER_1_FIRE]
    CP $00
    JP NZ,READ_INPUT_FIRE
    LD A,[CONTROLLER_0_FIRE]
    CP $00
    JP NZ,READ_INPUT_FIRE
    LD A,[CONTROLLER_1_ARM]
    CP $00
    JP NZ,READ_INPUT_FIRE
    LD A,[CONTROLLER_0_ARM]
    CP $00
    JR NZ,READ_INPUT_FIRE
    LD A,$00
    LD [KEYPAD_REPEAT],A
    JP READ_INPUT_NONE
READ_INPUT_JOYSTICK:
    CALL KEY_DELAY
    CP $01
    JR NZ,READ_INPUT_NOT_UP
    LD A,$A0
READ_INPUT_NOT_UP:
    CP $03
    JR NZ,READ_INPUT_NOT_UP_RIGHT
    LD A,$A8
READ_INPUT_NOT_UP_RIGHT:
    CP $02
    JR NZ,READ_INPUT_NOT_RIGHT
    LD A,$A1
READ_INPUT_NOT_RIGHT:
    CP $06
    JR NZ,READ_INPUT_NOT_DOWN_RIGHT
    LD A,$A9
READ_INPUT_NOT_DOWN_RIGHT:
    CP $04
    JR NZ,READ_INPUT_NOT_DOWN
    LD A,$A2
READ_INPUT_NOT_DOWN:
    CP $0C
    JR NZ,READ_INPUT_NOT_DOWN_LEFT
    LD A,$AA
READ_INPUT_NOT_DOWN_LEFT:
    CP $08
    JR NZ,READ_INPUT_NOT_LEFT
    LD A,$A3
READ_INPUT_NOT_LEFT:
    CP $09
    JR NZ,READ_INPUT_JOYSTICK_DONE
    LD A,$AB
READ_INPUT_JOYSTICK_DONE:
    JR READ_INPUT_CLICK
READ_INPUT_KEYPAD:
    LD B,A
    LD A,[KEYPAD_REPEAT]
    CP $00
    JR Z,READ_INPUT_KEYPAD_COUNT
    LD A,[LAST_KEYPAD_KEY]
    CP B
    JR Z,READ_INPUT_KEYPAD_SAME
    LD A,$00
    LD [KEYPAD_REPEAT],A
READ_INPUT_KEYPAD_SAME:
    CALL KEY_DELAY
    LD A,[KEYPAD_REPEAT]
    CP $02
    JR Z,READ_INPUT_KEYPAD_KEY
READ_INPUT_KEYPAD_COUNT:
    INC A
    LD [KEYPAD_REPEAT],A
    CP $02
    JP Z,READ_INPUT_NONE
READ_INPUT_KEYPAD_KEY:
    LD A,B
    LD [LAST_KEYPAD_KEY],A
    CP $0A
    JR NZ,READ_INPUT_KEYPAD_NOT_STAR
    LD A,$2E
    JR READ_INPUT_CLICK
READ_INPUT_KEYPAD_NOT_STAR:
    CP $0B
    JR NZ,READ_INPUT_KEYPAD_DIGIT
    LD A,$0D
    JR READ_INPUT_CLICK
READ_INPUT_KEYPAD_DIGIT:
    ADD A,$30
    JR READ_INPUT_CLICK
READ_INPUT_FIRE:
    CALL KEY_DELAY
    LD A,$80
    JR READ_INPUT_CLICK
READ_INPUT_KEYBOARD:
    JR Z,READ_INPUT_KEY
    CALL _START_RD_KBD
    LD A,$00
    LD [KEYPAD_REPEAT],A
    JP READ_INPUT_NONE
READ_INPUT_KEY:
    PUSH AF
    CALL _START_RD_KBD
    LD A,$00
    LD [KEYPAD_REPEAT],A
    POP AF
READ_INPUT_CLICK:
    PUSH AF
    CP $80
    JP NC,READ_INPUT_MAP
    CP $1F
    JP C,READ_INPUT_MAP
    CP $27
    JP NC,READ_INPUT_CLICK_NOT_21
    CP $21
    JP NC,READ_INPUT_SHIFTED_CLICK
READ_INPUT_CLICK_NOT_21:
    CP $2B
    JP NC,READ_INPUT_CLICK_NOT_28
    CP $28
    JP NC,READ_INPUT_SHIFTED_CLICK
READ_INPUT_CLICK_NOT_28:
    CP $3A
    JP Z,READ_INPUT_SHIFTED_CLICK
    CP $5B
    JP NC,READ_INPUT_CLICK_NOT_3C
    CP $3C
    JP NC,READ_INPUT_SHIFTED_CLICK
READ_INPUT_CLICK_NOT_3C:
    CP $61
    JP NC,READ_INPUT_CLICK_NOT_5F
    CP $5F
    JP NC,READ_INPUT_SHIFTED_CLICK
READ_INPUT_CLICK_NOT_5F:
    CP $7F
    JP NC,READ_INPUT_PLAIN_CLICK
    CP $7B
    JP C,READ_INPUT_PLAIN_CLICK
READ_INPUT_SHIFTED_CLICK:
    CALL PLAY_SHIFT_CLICK
    JR READ_INPUT_MAP
READ_INPUT_PLAIN_CLICK:
    CALL PLAY_CLICK
READ_INPUT_MAP:
    POP AF
    CP $B9
    JR NZ,READ_INPUT_NOT_TAB
    LD A,$09
READ_INPUT_NOT_TAB:
    CP $B8
    JR NZ,READ_INPUT_NOT_SHIFT_BACKSPACE
    CALL PLAY_ERROR
    SCF
    RET
READ_INPUT_NOT_SHIFT_BACKSPACE:
    CP $87
    JP C,READ_INPUT_MAP_2
    CP $8F
    JP NC,READ_INPUT_MAP_2
    RES 3,A
READ_INPUT_MAP_2:
    CP $98
    JP C,READ_INPUT_MAP_3
    CP $A0
    JP NC,READ_INPUT_MAP_3
    RES 3,A
READ_INPUT_MAP_3:
    CP $B8
    JP C,READ_INPUT_MAP_4
    CP $BA
    JP NC,READ_INPUT_MAP_4
    RES 3,A
READ_INPUT_MAP_4:
    CP $A7
    JP C,READ_INPUT_DONE
    CP $AC
    JP NC,READ_INPUT_DONE
    RES 3,A
READ_INPUT_DONE:
    SCF
    RET
READ_INPUT_NONE:
    OR A
    RET
;; Waits for a key; Escape plays its sound.
;; Out: A = the key, carry = set for Escape
GET_KEY:
    CALL READ_INPUT
    JR NC,GET_KEY
    CP $1B
    JR Z,GET_KEY_ESCAPE
    OR A
    RET
GET_KEY_ESCAPE:
    CALL PLAY_ESCAPE
    LD A,$1B
    SCF
    RET
;; Waits for a key that answers a question: a character, Backspace, Tab, Return, the right or left arrow, or a
;; smart key from the one A names to VI.
;; In: A = the first smart key taken (1-6, 0 for HOME too)
;; Out: A = the key, carry = set for Escape
GET_ANSWER_KEY:
    LD [ANSWER_LIMIT],A
GET_ANSWER_KEY_NEXT:
    CALL GET_KEY
    JR C,GET_ANSWER_KEY_ESCAPE
    CP $08
    JR Z,GET_ANSWER_KEY_DONE
    CP $09
    JR Z,GET_ANSWER_KEY_DONE
    CP $0D
    JR Z,GET_ANSWER_KEY_DONE
    CP $A1
    JR Z,GET_ANSWER_KEY_DONE
    CP $A3
    JR Z,GET_ANSWER_KEY_DONE
    CP $20
    JR C,GET_ANSWER_KEY_BEEP
    CP $7F
    JR C,GET_ANSWER_KEY_DONE
    PUSH AF
    LD B,$80
    LD A,[ANSWER_LIMIT]
    ADD A,B
    LD B,A
    POP AF
    CP B
    JR C,GET_ANSWER_KEY_BEEP
    LD B,$87
    CP B
    JR C,GET_ANSWER_KEY_DONE
GET_ANSWER_KEY_BEEP:
    CALL PLAY_ERROR
    JR GET_ANSWER_KEY_NEXT
GET_ANSWER_KEY_DONE:
    OR A
GET_ANSWER_KEY_ESCAPE:
    RET
SONG_TABLE:
    .byte $ED, $0E, $A8, $83, $FA, $0E, $B2, $83, $07, $0F, $BC, $83, $76, $0E, $A8, $83
    .byte $81, $0E, $B2, $83, $B4, $0E, $C6, $83, $C7, $0E, $D0, $83, $DA, $0E, $DA, $83
    .byte $8C, $0E, $C6, $83, $92, $0E, $D0, $83, $97, $0E, $A8, $83, $9D, $0E, $B2, $83
    .byte $A2, $0E, $B2, $83, $30, $0F, $A8, $83, $37, $0F, $A8, $83, $14, $0F, $B2, $83
    .byte $40, $87, $50, $03, $42, $8F, $30, $0A, $17, $11, $50, $80, $D6, $50, $03, $82
    .byte $E2, $30, $0A, $17, $11, $90, $02, $63, $0A, $00, $00, $10, $C0, $4C, $F0, $0A
    .byte $D0, $02, $67, $02, $00, $00, $10, $C0, $0A, $F0, $02, $D0, $41, $40, $60, $02
    .byte $55, $15, $40, $80, $60, $05, $50, $81, $57, $63, $02, $44, $A3, $90, $41, $40
    .byte $40, $02, $33, $FC, $41, $40, $40, $02, $33, $FC, $42, $40, $40, $09, $1D, $11
    .byte $50, $81, $4C, $20, $02, $33, $FB, $81, $4C, $20, $02, $33, $FB, $82, $4C, $20
    .byte $09, $1D, $11, $90, $C1, $60, $20, $02, $33, $FA, $C1, $60, $20, $02, $33, $FA
    .byte $C2, $60, $20, $09, $1D, $11, $D0, $42, $20, $40, $10, $24, $14, $42, $20, $30
    .byte $14, $24, $16, $50, $82, $40, $40, $10, $18, $13, $82, $40, $30, $14, $18, $15
    .byte $90, $C2, $80, $40, $10, $18, $12, $C2, $80, $30, $14, $18, $11, $D0, $82, $40
    .byte $40, $0F, $18, $15, $90, $42, $20, $30, $14, $26, $1B, $50, $82, $40, $30, $14
    .byte $1B, $19, $90, $C2, $80, $30, $14, $1B, $14, $D0, $82, $D6, $70, $04, $32, $12
    .byte $90, $82, $CA, $70, $04, $32, $12, $90
;; Gives OS7's sound routines SmartWriter's songs (SOUND_INIT with SONG_TABLE).
INIT_SOUNDS:
    LD HL,SONG_TABLE
    LD B,$06
    JP SOUND_INIT
;; Plays sounds 11 and 12, unless the sounds are off.
PLAY_SOUND_11:
    LD A,[SOUND_MODE]
    BIT 1,A
    RET NZ
    LD B,$0B
    CALL PLAY_IT
    LD B,$0C
    JR PLAY_SOUND
;; Plays sound 13, unless the sounds are off or partial.
PLAY_SOUND_13:
    LD A,[SOUND_MODE]
    OR A
    RET NZ
    LD B,$0D
    JR PLAY_SOUND
;; Plays sound 16, unless the sounds are off.
PLAY_SOUND_16:
    LD A,[SOUND_MODE]
    BIT 1,A
    RET NZ
    LD B,$10
    JR PLAY_SOUND
;; Plays the margin stop, sounds 6 to 8.
PLAY_MARGIN_STOP:
    LD B,$06
    CALL PLAY_IT
    LD B,$07
    CALL PLAY_IT
    LD B,$08
PLAY_SOUND:
    JP PLAY_IT
;; Plays the bell, sounds 1 to 3.
PLAY_BELL:
    LD B,$01
    CALL PLAY_IT
    LD B,$02
    CALL PLAY_IT
    LD B,$03
    JR PLAY_SOUND
;; Plays the key click, sound 14, unless the sounds are off or partial.
PLAY_CLICK:
    LD A,[SOUND_MODE]
    OR A
    RET NZ
    LD B,$0E
    JR PLAY_SOUND
;; Plays the shifted key click, sound 15, unless the sounds are off or partial.
PLAY_SHIFT_CLICK:
    LD A,[SOUND_MODE]
    OR A
    RET NZ
    LD B,$0F
    JR PLAY_SOUND
;; Plays the error sound, sounds 9 and 10.
PLAY_ERROR:
    LD B,$09
    CALL PLAY_IT
    LD B,$0A
    JR PLAY_SOUND
;; Plays the escape sound, sounds 4 and 5, unless the sounds are off or partial.
PLAY_ESCAPE:
    LD A,[SOUND_MODE]
    OR A
    RET NZ
    LD B,$04
    CALL PLAY_IT
    LD B,$05
    JR PLAY_SOUND
;; Turns the sounds on (SOUND_MODE 0).
SOUND_ON:
    XOR A
    LD [SOUND_MODE],A
    RET
;; Makes the sounds partial: no key clicks, sound 13 or escape sound (SOUND_MODE 1).
SOUND_PARTIAL:
    LD A,$01
    LD [SOUND_MODE],A
    RET
;; Turns the sounds off but the bell, the margin stop and the error sound (SOUND_MODE 2).
SOUND_OFF:
    LD A,$02
    LD [SOUND_MODE],A
    RET
;; Turns a number into two ASCII digits, dropping its hundreds.
;; In: B = the number
;; Out: D = the tens digit, or a space for none, E = the ones digit
TWO_DIGITS:
    PUSH BC
    LD A,B
TWO_DIGITS_HUNDREDS:
    CP $64
    JR C,TWO_DIGITS_TENS
    SUB $64
    JR TWO_DIGITS_HUNDREDS
TWO_DIGITS_TENS:
    LD B,$00
TWO_DIGITS_TENS_NEXT:
    CP $0A
    JR C,TWO_DIGITS_ONES
    INC B
    SUB $0A
    JR TWO_DIGITS_TENS_NEXT
TWO_DIGITS_ONES:
    JR NC,TWO_DIGITS_HUNDREDS
    ADD A,$30
    LD E,A
    LD A,B
    POP BC
    LD D,$20
    CP $00
    RET Z
    ADD A,$30
    LD D,A
    RET
;; Shows a number in a label COPY_LABEL copied.
;; In: A = the smart key, or $80 + the key for a heading, B = the number
SHOW_NUMBER_LABEL:
    PUSH AF
    JR SHOW_NUMBER_LABEL_DRAW
;; Shows a label with a number in it.
;; In: A = the smart key, or $80 + the key for a heading, B = the number, HL = the
;; label (COPY_LABEL)
SHOW_NUMBER_LABEL_COPY:
    PUSH AF
    PUSH BC
    CALL COPY_LABEL
    POP BC
SHOW_NUMBER_LABEL_DRAW:
    CALL TWO_DIGITS
    LD HL,[LABEL_END]
    LD [HL],D
    INC HL
    LD [HL],E
    LD HL,LABEL_BUFFER
    POP AF
    BIT 7,A
    JP Z,DRAW_SMART_KEY_LABEL
    JP DRAW_HEADING
;; Finds the next tab stop right of a column, up to the right margin.
;; In: B = the column
NEXT_TAB_STOP:
    LD A,[RIGHT_MARGIN]
    CP B
    JR Z,NEXT_TAB_STOP_NONE
    LD HL,TAB_STOPS
    LD C,B
    LD B,$00
    ADD HL,BC
    LD B,C
NEXT_TAB_STOP_LOOP:
    INC HL
    INC B
    LD A,[RIGHT_MARGIN]
    CP B
    JR Z,NEXT_TAB_STOP_NONE
    LD A,[HL]
    CP $01
    JR NZ,NEXT_TAB_STOP_LOOP
    OR A
    RET
NEXT_TAB_STOP_NONE:
    SCF
    RET
;; Waits between repeated keys, shorter while a key repeats (KEYPAD_REPEAT).
KEY_DELAY:
    PUSH HL
    PUSH AF
    LD A,[KEYPAD_REPEAT]
    CP $00
    JR Z,KEY_DELAY_SHORT
    CP $02
    JR Z,KEY_DELAY_SHORT
    LD HL,$A000
    JR KEY_DELAY_LOOP
KEY_DELAY_SHORT:
    LD HL,$1C00
KEY_DELAY_LOOP:
    DEC HL
    LD A,H
    OR L
    JR NZ,KEY_DELAY_LOOP
    POP AF
    POP HL
    RET
;; Looks for a program at an I/O port that answers $AA, $55, and runs it.
BOOT_FROM_PORT:
    LD BC,[BOOT_PORT_RESET]
    LD A,B
    OUT [C],A
    LD BC,[BOOT_PORT_SELECT]
    LD A,B
    OUT [C],A
    LD A,[BOOT_PORT_DATA]
    LD C,A
    IN A,[C]
    CP $AA
    JP NZ,BOOT_FROM_PORT_NONE
    IN A,[C]
    CP $55
    JP NZ,BOOT_FROM_PORT_NONE
    IN E,[C]
    IN D,[C]
    IN L,[C]
    IN H,[C]
    PUSH HL
BOOT_FROM_PORT_LOAD:
    IN A,[C]
    LD [HL],A
    INC HL
    DEC DE
    LD A,E
    OR D
    JR NZ,BOOT_FROM_PORT_LOAD
    POP HL
    JP [HL]
BOOT_FROM_PORT_NONE:
    RET
BOOT_PORT_RESET:
    .byte $5E, $00
BOOT_PORT_SELECT:
    .byte $5E, $80
BOOT_PORT_DATA:
    .byte $5F
;; Sets the video display processor's registers and tables for the word processor's screen.
INIT_VIDEO:
    LD BC,$0002
    CALL WRITE_REGISTER_SAFE
    LD BC,$01C0
    CALL WRITE_REGISTER_SAFE
    LD BC,$0707
    CALL WRITE_REGISTER_SAFE
    LD A,$00
    LD HL,$3C00
    CALL INIT_TABLE_SAFE
    LD A,$01
    LD HL,$3800
    CALL INIT_TABLE_SAFE
    LD A,$02
    LD HL,$1800
    CALL INIT_TABLE_SAFE
    LD A,$03
    LD HL,$0000
    CALL INIT_TABLE_SAFE
    LD A,$04
    LD HL,$2000
    CALL INIT_TABLE_SAFE
    CALL CLEAR_SCREEN
    LD A,[VDP_MODE_WORD + 1]
    SET 5,A
    LD C,A
    LD B,$01
    CALL WRITE_REGISTER_SAFE
    LD HL,CONTROLLER_1_JOYSTICK
    LD DE,CONTROLLER_1_FIRE
    LD BC,$0009
    LD [HL],$00
    LDIR
    LD A,$0F
    LD [CONTROLLER_1_KEYPAD],A
    LD [CONTROLLER_0_KEYPAD],A
    LD A,$01
    LD [VDP_INTERRUPT_STATE],A
    RET
;; Clears video RAM and sets the name table's rows of patterns.
CLEAR_SCREEN:
    XOR A
    LD DE,$3FFF
    LD HL,$0000
    CALL FILL_VRAM_SAFE
    LD HL,$2000
    LD DE,$1800
    LD A,$10
    CALL FILL_VRAM_SAFE
    CALL INIT_NAME_TABLE
    LD HL,NAME_ROW_BUFFER
    LD C,$07
    LD A,$23
    CALL FILL_NAME_ROWS
    LD C,$08
    LD A,$03
    CALL FILL_NAME_ROWS
    LD C,$05
    LD A,$03
    CALL FILL_NAME_ROWS
    JP INIT_SPRITES
;; Fills C rows of 27 names, each counting up from A.
;; In: A = the first name, C = the rows, HL = where
FILL_NAME_ROWS:
    LD B,$1B
FILL_NAME_ROWS_NEXT:
    LD [HL],A
    INC A
    INC HL
    DJNZ FILL_NAME_ROWS_NEXT
    ADD A,$05
    DEC C
    JP NZ,FILL_NAME_ROWS
    RET
;; Blanks the screen (register 1 bit 6 clear).
BLANK_SCREEN:
    LD A,[VDP_MODE_WORD + 1]
    RES 6,A
    LD C,A
    LD B,$01
    JP WRITE_REGISTER_SAFE
;; Shows the screen (register 1 bit 6 set).
SHOW_SCREEN:
    LD A,[VDP_MODE_WORD + 1]
    SET 6,A
    LD C,A
    LD B,$01
    JP WRITE_REGISTER_SAFE
;; The horizontal margins menu: the arrows move the left and right margins.
HORIZONTAL_MARGINS:
    CALL PLAY_SOUND_16
    LD A,[LEFT_MARGIN]
    LD [SAVED_LEFT_MARGIN],A
    LD A,[RIGHT_MARGIN]
    LD [SAVED_RIGHT_MARGIN],A
    CALL HEADING_II
    .word TEXT_HORIZ_MARGINS
    CALL SHOW_LEFT_MARGIN
    CALL SHOW_RIGHT_MARGIN
    LD HL,EDIT_FLAGS
    BIT 6,[HL]
    JR Z,HORIZONTAL_MARGINS_TYPEWRITER
    CALL LABEL_V
    .word TEXT_TO_VERT_MARGIN_AGAIN
    JR HORIZONTAL_MARGINS_LABELS
HORIZONTAL_MARGINS_TYPEWRITER:
    CALL LABEL_V
    .word TEXT_NO_LABEL
HORIZONTAL_MARGINS_LABELS:
    CALL LABEL_VI
    .word TEXT_DONE
HORIZONTAL_MARGINS_KEY:
    CALL GET_KEY
    JP C,HORIZONTAL_MARGINS_ESCAPE
    CP $86
    JP Z,HORIZONTAL_MARGINS_DONE
    LD HL,EDIT_FLAGS
    BIT 6,[HL]
    JR Z,HORIZONTAL_MARGINS_NOT_V
    CP $85
    JP Z,VERTICAL_MARGINS
HORIZONTAL_MARGINS_NOT_V:
    CP $83
    JR Z,SET_LEFT_MARGIN
    CP $84
    JP Z,SET_RIGHT_MARGIN
    CALL PLAY_ERROR
    JR HORIZONTAL_MARGINS_KEY
SET_LEFT_MARGIN:
    CALL PLAY_SOUND_16
    CALL SHOW_LEFT_MARGIN_LABELS
SET_LEFT_MARGIN_KEY:
    CALL GET_KEY
    JP C,HORIZONTAL_MARGINS_ESCAPE
    CP $86
    JP Z,HORIZONTAL_MARGINS_DONE
    CP $84
    JR Z,SET_RIGHT_MARGIN
    CP $85
    JP Z,HORIZONTAL_MARGINS_TO_VERTICAL
    CP $A3
    JR Z,SET_LEFT_MARGIN_LEFT
    CP $08
    JR NZ,SET_LEFT_MARGIN_NOT_LEFT
SET_LEFT_MARGIN_LEFT:
    LD A,[LEFT_MARGIN]
    CP $00
    JR Z,SET_LEFT_MARGIN_ERROR
    DEC A
    LD [LEFT_MARGIN],A
    CALL MOVE_LEFT_MARGIN_MARKER
    CALL UPDATE_LEFT_MARGIN
    JR SET_LEFT_MARGIN_KEY
SET_LEFT_MARGIN_NOT_LEFT:
    CP $A1
    JR Z,SET_LEFT_MARGIN_RIGHT
    CP $20
    JR NZ,SET_LEFT_MARGIN_NOT_RIGHT
SET_LEFT_MARGIN_RIGHT:
    LD A,[LEFT_MARGIN]
    LD HL,RIGHT_MARGIN
    SUB [HL]
    NEG
    CP $06
    LD A,[LEFT_MARGIN]
    JR C,SET_LEFT_MARGIN_ERROR
    INC A
    LD [LEFT_MARGIN],A
    CALL MOVE_LEFT_MARGIN_MARKER
    CALL UPDATE_LEFT_MARGIN
    JP SET_LEFT_MARGIN_KEY
SET_LEFT_MARGIN_NOT_RIGHT:
    CP $09
    JR NZ,SET_LEFT_MARGIN_ERROR
    LD A,[LEFT_MARGIN]
    LD B,A
    CALL NEXT_TAB_STOP
    JR C,SET_LEFT_MARGIN_ERROR
    LD A,B
    LD [LEFT_MARGIN],A
    CALL MOVE_LEFT_MARGIN_MARKER
    CALL UPDATE_LEFT_MARGIN
    JP SET_LEFT_MARGIN_KEY
SET_LEFT_MARGIN_ERROR:
    CALL PLAY_ERROR
    CALL UPDATE_LEFT_MARGIN
    JP SET_LEFT_MARGIN_KEY
SET_RIGHT_MARGIN:
    CALL PLAY_SOUND_16
    CALL SHOW_RIGHT_MARGIN_LABELS
SET_RIGHT_MARGIN_KEY:
    CALL GET_KEY
    JP C,HORIZONTAL_MARGINS_ESCAPE
    CP $86
    JP Z,HORIZONTAL_MARGINS_DONE
    CP $83
    JP Z,SET_LEFT_MARGIN
    CP $85
    JP Z,HORIZONTAL_MARGINS_TO_VERTICAL
    CP $A1
    JR Z,SET_RIGHT_MARGIN_RIGHT
    CP $20
    JR NZ,SET_RIGHT_MARGIN_NOT_RIGHT
SET_RIGHT_MARGIN_RIGHT:
    LD A,[RIGHT_MARGIN]
    CP $4F
    JR Z,SET_RIGHT_MARGIN_ERROR
    INC A
    LD [RIGHT_MARGIN],A
    CALL MOVE_RIGHT_MARGIN_MARKER
    CALL UPDATE_RIGHT_MARGIN
    JR SET_RIGHT_MARGIN_KEY
SET_RIGHT_MARGIN_NOT_RIGHT:
    CP $A3
    JR Z,SET_RIGHT_MARGIN_LEFT
    CP $08
    JR NZ,SET_RIGHT_MARGIN_ERROR
SET_RIGHT_MARGIN_LEFT:
    LD A,[LEFT_MARGIN]
    LD B,A
    LD A,[RIGHT_MARGIN]
    SUB B
    CP $06
    LD A,[RIGHT_MARGIN]
    JR C,SET_RIGHT_MARGIN_ERROR
    DEC A
    LD [RIGHT_MARGIN],A
    CALL MOVE_RIGHT_MARGIN_MARKER
    CALL UPDATE_RIGHT_MARGIN
    JP SET_RIGHT_MARGIN_KEY
SET_RIGHT_MARGIN_ERROR:
    CALL PLAY_ERROR
    CALL UPDATE_RIGHT_MARGIN
    JR SET_RIGHT_MARGIN_KEY
HORIZONTAL_MARGINS_ESCAPE:
    LD A,[SAVED_LEFT_MARGIN]
    LD [LEFT_MARGIN],A
    CALL MOVE_LEFT_MARGIN_MARKER
    LD A,[SAVED_RIGHT_MARGIN]
    LD [RIGHT_MARGIN],A
    CALL MOVE_RIGHT_MARGIN_MARKER
    SCF
    RET
;; Leaves the horizontal margins menu, reformatting the text if the margins changed.
HORIZONTAL_MARGINS_DONE:
    LD A,[LEFT_MARGIN]
    LD B,A
    LD A,[RIGHT_MARGIN]
    SUB B
    INC A
    LD [NEW_LINE_WIDTH],A
    LD B,A
    LD A,[LINE_WIDTH]
    CP B
    JR NZ,HORIZONTAL_MARGINS_REFORMAT
    LD A,[LEFT_MARGIN]
    LD B,A
    LD A,[SAVED_LEFT_MARGIN]
    CP B
    JR Z,HORIZONTAL_MARGINS_SAME
HORIZONTAL_MARGINS_REFORMAT:
    LD A,[LEFT_MARGIN]
    LD [NEW_LEFT_MARGIN],A
    LD A,[SAVED_LEFT_MARGIN]
    LD [LEFT_MARGIN],A
    CALL REFORMAT_WITH_NEW_MARGINS
    CALL PLACE_CURSOR
    LD A,[CURSOR_COLUMN]
    CALL MOVE_COLUMN_MARKER
HORIZONTAL_MARGINS_SAME:
    OR A
    RET
HORIZONTAL_MARGINS_TO_VERTICAL:
    CALL HORIZONTAL_MARGINS_DONE
    JP VERTICAL_MARGINS
;; Shows the horizontal margins heading and the left margin's label.
SHOW_LEFT_MARGIN_LABELS:
    CALL HEADING_II
    .word TEXT_HORIZ_MARGINS_ARROWS
;; Shows the left margin's label with its column.
SHOW_LEFT_MARGIN:
    LD HL,TEXT_LEFT_MARGIN
    LD A,[LEFT_MARGIN]
    LD B,A
    INC B
    LD A,$03
    JP SHOW_NUMBER_LABEL_COPY
;; Shows the left margin's column in its label.
UPDATE_LEFT_MARGIN:
    LD A,[LEFT_MARGIN]
    LD B,A
    INC B
    LD A,$03
    JP SHOW_NUMBER_LABEL
;; Shows the horizontal margins heading and the right margin's label.
SHOW_RIGHT_MARGIN_LABELS:
    CALL HEADING_II
    .word TEXT_HORIZ_MARGINS_ARROWS
;; Shows the right margin's label with its column.
SHOW_RIGHT_MARGIN:
    LD HL,TEXT_RIGHT_MARGIN
    LD A,[RIGHT_MARGIN]
    LD B,A
    INC B
    LD A,$04
    JP SHOW_NUMBER_LABEL_COPY
;; Shows the right margin's column in its label.
UPDATE_RIGHT_MARGIN:
    LD A,[RIGHT_MARGIN]
    LD B,A
    INC B
    LD A,$04
    JP SHOW_NUMBER_LABEL
TEXT_DONE:
    .byte "  DONE"
TEXT_NO_LABEL:
    .byte ETX
TEXT_REVISION:
    .byte "  R57", ETX
TEXT_ELECTRONIC_TYPEWRITER:
    .byte " ADAM'S ", $0D, " ELECTRONIC TYPEWRITER", ETX
TEXT_MARGIN_RELEASE:
    .byte " MARGIN", $0D, " RELEASE", ETX
TEXT_MARGIN_TAB_ETC:
    .byte " MARGIN/", $0D, "TAB/ETC", ETX
TEXT_SCREEN_OPTIONS:
    .byte " SCREEN", $0D, " OPTIONS", ETX
TEXT_SEARCH:
    .byte " SEARCH", ETX
TEXT_HI_LITE_LABEL:
    .byte " HI-LITE", ETX
TEXT_HI_LITE_OFF:
    .byte " HI-LITE", $0D, "  OFF", ETX
TEXT_HI_LITE_ERASE_LABEL:
    .byte " HI-LITE", $0D, $7F, "ERASE", ETX
TEXT_ERASE_OFF:
    .byte $7F, "ERASE", $0D, $7F, " OFF", ETX
TEXT_SUPER_SUBSCRIPT:
    .byte " SUPER/", $0D, "SUBSCRIPT", ETX
TEXT_PRESS_V_OR_VI:
    .byte "  PRESS V OR VI FOR", $0D, "  SUPER/SUBSCRIPT", ETX
TEXT_SUB_SCRIPT:
    .byte $7F, " SUB", $0D, $7F, "SCRIPT", ETX
TEXT_SUPER_SCRIPT:
    .byte "  SUPER", $0D, $7F, "SCRIPT", ETX
TEXT_TYPE_SUBSCRIPT:
    .byte " TYPE SUBSCRIPT TEXT", ETX
TEXT_TYPE_SUPERSCRIPT:
    .byte " TYPE SUPERSCRIPT TEXT", ETX
TEXT_TYPE_OF_PAPER:
    .byte "TYPE OF", $0D, "  PAPER", ETX
TEXT_HORIZ_MARGIN:
    .byte "  HORIZ", $0D, $7F, "MARGIN", ETX
TEXT_VERT_MARGIN:
    .byte "  VERT", $0D, $7F, "MARGIN", ETX
TEXT_TAB:
    .byte "  TAB", ETX
TEXT_LINE_SPACING:
    .byte "~ LINE", $0D, " SPACING", ETX
TEXT_END_PAGE:
    .byte $7F, " END", $0D, "  PAGE", ETX
TEXT_PAPER_LETTER:
    .byte " PAPER:", $0D, " LETTER", ETX
TEXT_PAPER_LEGAL:
    .byte " PAPER:", $0D, " LEGAL", ETX
TEXT_LEGAL_14:
    .byte "  LEGAL", $0D, "   14", ETX
TEXT_LETTER_11:
    .byte " LETTER", $0D, "   11", ETX
TEXT_TO_VERT_MARGIN:
    .byte "TO: VERT", $0D, " MARGIN", ETX
TEXT_HORIZ_MARGINS:
    .byte " HORIZ MARGINS", ETX
TEXT_HORIZ_MARGINS_ARROWS:
    .byte " HORIZ MARGINS", $0D, " USE ARROW KEYS", ETX
TEXT_LEFT_MARGIN:
    .byte $0A, $0D, "  LEFT", $0D, "     ", ETX
TEXT_RIGHT_MARGIN:
    .byte $0B, $0E, "  RIGHT", $0D, "     ", ETX
TEXT_TO_VERT_MARGIN_AGAIN:
    .byte "TO: VERT", $0D, " MARGIN", ETX
TEXT_VERT_MARGINS:
    .byte " VERT MARGINS", ETX
TEXT_VERT_MARGINS_ARROWS:
    .byte " VERT MARGINS", $0D, " USE ARROW KEYS", ETX
TEXT_TOP_MARGIN:
    .byte $09, $11, $7F, " TOP", $0D, "       ", ETX
TEXT_BOTTOM_MARGIN:
    .byte $0B, $11, " BOTTOM", $0D, "       ", ETX
TEXT_TO_HORIZ_MARGIN:
    .byte "TO: HORIZ", $0D, " MARGIN", ETX
TEXT_TAB_POINTER:
    .byte $0D, "' TAB POINTER   ", $0D, " USE ARROW KEYS", ETX
TEXT_TAB_SET:
    .byte "  TAB", $0D, "  SET", ETX
TEXT_TAB_CLEAR:
    .byte "  TAB", $0D, $7F, "CLEAR", ETX
TEXT_ALL_CLEAR:
    .byte "   ALL", $0D, "  CLEAR", ETX
TEXT_UP:
    .byte "   UP", ETX
TEXT_DOWN:
    .byte "  DOWN", ETX
TEXT_LINE_SPACE_HALF:
    .byte $0E, $19, $0D, " LINE SPACE     1/2", ETX
TEXT_LINE_SPACE:
    .byte $0E, $19, $0D, " LINE SPACE        ", ETX
TEXT_COLOR_SELECT:
    .byte $7F, "COLOR", $0D, " SELECT", ETX
TEXT_NO_SOUND:
    .byte "   NO", $0D, $7F, "SOUND", ETX
TEXT_PARTIAL_SOUND:
    .byte " PARTIAL", $0D, $7F, "SOUND", ETX
TEXT_FULL_SOUND:
    .byte "  FULL", $0D, $7F, "SOUND", ETX
TEXT_MOVING_WINDOW:
    .byte " MOVING", $0D, " WINDOW", ETX
TEXT_STANDARD_FORMAT:
    .byte "STANDARD", $0D, " FORMAT", ETX
TEXT_WHITE:
    .byte "  WHITE", ETX
TEXT_GREEN:
    .byte "  GREEN", ETX
TEXT_BLACK:
    .byte "  BLACK", ETX
TEXT_GRAY:
    .byte "  GRAY", ETX
TEXT_BLUE:
    .byte "  BLUE", ETX
;; Not used, and with no ETX it runs on into TEXT_MOVE.
TEXT_MOVES_TO_CURSOR:
    .byte "  MOVES", $0D, "   TO", $0D, " CURSOR"
TEXT_MOVE:
    .byte "  MOVE", ETX
TEXT_COPY:
    .byte "  COPY", ETX, "INSERT TAPE", ETX
TEXT_PRINT_OPTIONS:
    .byte " PRINT OPTIONS", ETX
TEXT_PRINT_HI_LITE:
    .byte "  PRINT", $0D, " HI-LITE", ETX
TEXT_PRINT_SCREEN:
    .byte "  PRINT", $0D, " SCREEN", ETX
TEXT_PRINT_WORKSPACE:
    .byte "  PRINT", $0D, "WK-SPACE", ETX, "  PRINT", $0D, $7F, " FILE", ETX
TEXT_SINGLE_SHEET:
    .byte " SINGLE", $0D, " SHEET", ETX
TEXT_FAN_FOLD:
    .byte " FAN-", $0D, " FOLD", ETX
TEXT_FAN_FOLD_ASK:
    .byte "  FAN", $0D, $7F, "FOLD?", ETX
TEXT_SINGLE_SHEET_ASK:
    .byte " SINGLE", $0D, " SHEET?", ETX
TEXT_FIRST_PAGE_IS:
    .byte $0E, $14, "1ST PAGE", $0D, "  IS   ", ETX
TEXT_NO_PAGE_NUMBER:
    .byte "   NO", $0D, "PAGE #?", ETX
TEXT_AUTO_PAGE_NUMBER:
    .byte "  AUTO", $0D, "PAGE #?", ETX
TEXT_PRINT:
    .byte "  PRINT", ETX
TEXT_STOP_PRINT:
    .byte "  STOP", $0D, "  PRINT", ETX
TEXT_CLEAR_SCREEN:
    .byte "  CLEAR", $0D, " SCREEN", ETX
TEXT_CLEAR_WK_SPACE:
    .byte "  CLEAR", $0D, "WK SPACE", ETX
TEXT_CLEAR_SCREEN_SURE:
    .byte " CLEAR SCREEN: ARE YOU SURE?", ETX
TEXT_CLEAR_WORKSPACE_SURE:
    .byte " CLEAR WORK SPACE: ARE YOU SURE?", ETX
TEXT_FINAL_CLEAR:
    .byte " FINAL", $0D, " CLEAR", ETX, " PRINT", $0D, "SELECT DRIVE", ETX, "PRINTER", $0D, "CONTROL", ETX
    .byte "  DATA PACK/PRINTER", $0D, "  IN USE", ETX, " ABORT", $0D, " PRINT", ETX, " CANNOT", $0D, " READ FILE"
    .byte ETX
;; Copies a label's text to LABEL_BUFFER, to add a number to; LABEL_END is where the number goes.
;; In: HL = the label: the place for the number, the length, then the text
COPY_LABEL:
    LD C,[HL]
    LD B,$00
    PUSH BC
    INC HL
    LD C,[HL]
    INC HL
    LD DE,LABEL_BUFFER
    LDIR
    POP BC
    LD HL,LABEL_BUFFER
    ADD HL,BC
    LD [LABEL_END],HL
    RET
;; Types a character into the text without drawing on the screen (EDIT_FLAGS_2 bit 3 clear meanwhile).
;; In: A = the character
TYPE_CHARACTER_QUIET:
    PUSH AF
    XOR A
    LD [TYPED_UNDERLINE],A
    POP AF
    LD HL,EDIT_FLAGS_2
    RES 3,[HL]
    CALL TYPE_CHARACTER_KEEP
    LD HL,EDIT_FLAGS_2
    SET 3,[HL]
    RET
;; Types a character, a Tab or a Return into the text at the cursor, wrapping and scrolling as needed.
;; In: A = the character
TYPE_CHARACTER:
    PUSH AF
    XOR A
    LD [TYPED_UNDERLINE],A
    POP AF
;; TYPE_CHARACTER, keeping TYPED_UNDERLINE.
TYPE_CHARACTER_KEEP:
    CP $09
    JR NZ,TYPE_NOT_TAB
    LD A,[CURSOR_COLUMN]
    LD B,A
    CALL NEXT_TAB_STOP
TYPE_TAB_NEXT:
    LD A,[CURSOR_COLUMN]
    CP B
    JP Z,TYPE_DONE
    LD HL,RIGHT_MARGIN
    CP [HL]
    JP Z,TYPE_DONE
    PUSH BC
    CALL CURSOR_CELL
    INC HL
    LD A,[HL]
    CP $1C
    JR NC,TYPE_TAB_CHARACTER
    LD A,$20
TYPE_TAB_CHARACTER:
    CALL TYPE_CHARACTER
    POP BC
    JR TYPE_TAB_NEXT
TYPE_NOT_TAB:
    CP $5F
    JR NZ,TYPE_NOT_UNDERLINE
    CALL PLAY_SHIFT_CLICK
    CALL CURSOR_CELL
    INC HL
    LD A,[HL]
    CP $00
    LD A,$5F
    JR Z,TYPE_NOT_UNDERLINE
    DEC HL
    LD A,$80
    LD [TYPED_UNDERLINE],A
    CALL MARK_LINE_START
    CALL REDRAW_CURSOR_CELL
    JP KEY_RIGHT
TYPE_NOT_UNDERLINE:
    CP $0C
    JR NZ,TYPE_NOT_PAGE_BREAK
    CALL TYPE_LINE_END
    JP PAGE_LINE_TOP
TYPE_NOT_PAGE_BREAK:
    CP $0D
    JR Z,TYPE_LINE_END
    CP $80
    JP NC,TYPE_DONE
    CP $1B
    JP C,TYPE_DONE
;; Types a Return or page end at the cursor.
TYPE_LINE_END:
    CALL CURSOR_CELL
    LD B,A
    INC HL
    LD A,[HL]
    CP $20
    JR NC,TYPE_LINE_END_NOT_CONTROL
    CP $1B
    JR C,TYPE_LINE_END_NOT_CONTROL
    JP PLAY_ERROR
TYPE_LINE_END_NOT_CONTROL:
    CP $0D
    JR NZ,TYPE_LINE_END_NOT_RETURN
    LD A,B
    CALL TYPE_PRINTABLE
    LD A,$0D
    JR TYPE_LINE_END_STORE
TYPE_LINE_END_NOT_RETURN:
    CP $0C
    LD A,B
    JR NZ,TYPE_PRINTABLE
    CALL TYPE_PRINTABLE
    LD A,$0C
TYPE_LINE_END_STORE:
    CALL CURSOR_CELL
    INC HL
    LD [HL],A
    LD A,[CURSOR_ROW]
    LD C,A
    LD A,[CURSOR_LINE_COLUMN]
    LD B,A
    CALL IS_MOVING_WINDOW
    JP Z,DRAW_SCREEN_CELL
    JP REDRAW_CELL
;; Types a printable character over the cell at the cursor (TYPE_IN_WINDOW in the moving window).
TYPE_PRINTABLE:
    CALL IS_MOVING_WINDOW
    JR Z,TYPE_PRINTABLE_SCREEN
    JP TYPE_IN_WINDOW
TYPE_PRINTABLE_SCREEN:
    CALL CURSOR_CELL
    LD [TYPED_AT],HL
    CP $0C
    JR Z,TYPE_OVER_LINE_END
    CP $0D
    JR NZ,TYPE_PRINTABLE_STORE
TYPE_OVER_LINE_END:
    CALL MARK_LINE_START
    INC HL
    LD B,A
    LD A,[HL]
    OR A
    LD A,B
    JR Z,TYPE_OVER_LINE_END_STORE
    CALL PLAY_ERROR
    JP TYPE_DONE
TYPE_OVER_LINE_END_STORE:
    LD [HL],A
    CALL REFORMAT_LINE
    JP TYPE_DONE
TYPE_PRINTABLE_STORE:
    LD HL,[TYPED_AT]
    CALL MARK_LINE_START
    INC HL
    LD B,A
    LD A,[EDIT_FLAGS]
    AND $01
    JR Z,TYPE_PRINTABLE_PLAIN
    LD A,$80
TYPE_PRINTABLE_PLAIN:
    OR B
    LD [HL],A
    LD A,[CURSOR_LINE_COLUMN]
    CP $22
    JR NZ,TYPE_ADVANCE
    LD A,[CURSOR_ROW]
    CP $02
    JR NZ,TYPE_ADVANCE
TYPE_AT_COLUMN:
    PUSH AF
    CALL REFORMAT_LINE
    POP AF
    LD [CURSOR_LINE_COLUMN],A
    LD B,A
    LD A,[LEFT_MARGIN]
    ADD A,B
    LD [CURSOR_COLUMN],A
    CALL MOVE_COLUMN_MARKER
    CALL PLACE_CURSOR
    JP TYPE_DONE
TYPE_ADVANCE:
    LD A,[CURSOR_COLUMN]
    LD B,A
    INC B
    LD A,[RIGHT_MARGIN]
    CP B
    JR NC,TYPE_BEFORE_MARGIN
    CALL FIND_WORD_START
    XOR A
    CP B
    JR Z,TYPE_ADVANCE_SAME_LINE
    LD A,[LINE_WIDTH]
    CP B
    JR Z,TYPE_ADVANCE_SAME_LINE
    LD A,[CURSOR_LINE_COLUMN]
    INC A
    CP B
    JR Z,TYPE_AT_COLUMN
    LD A,[LINE_WIDTH]
    LD D,A
    LD A,[LEFT_MARGIN]
    ADD A,D
    PUSH BC
    SUB B
    LD [CURSOR_COLUMN],A
    CALL FIND_CURSOR_CELL
    CALL REFORMAT_LINE
    POP BC
    LD A,[CURSOR_COLUMN]
    ADD A,B
    LD [CURSOR_COLUMN],A
    CALL FIND_CURSOR_CELL
    CALL IS_SCREEN_SHOWN
    CALL NZ,MOVE_COLUMN_MARKER
    CALL PLACE_CURSOR
    JP TYPE_DONE
TYPE_ADVANCE_SAME_LINE:
    CALL REFORMAT_LINE
    JP TYPE_DONE
TYPE_BEFORE_MARGIN:
    LD A,[CURSOR_LINE_COLUMN]
    CP $23
    JR Z,TYPE_WRAP
    LD A,[CURSOR_LINE_COLUMN]
    LD B,A
    LD A,[CURSOR_ROW]
    LD C,A
    CALL IS_SCREEN_SHOWN
    CALL NZ,DRAW_SCREEN_CELL
    CALL KEY_RIGHT_MOVE
    JR TYPE_DONE
TYPE_WRAP:
    LD HL,[TYPED_AT]
    CALL FIND_WORD_START
    LD A,B
    CP $00
    JR Z,TYPE_WRAP_TO_NEXT_ROW
    CP $24
    JR C,TYPE_WRAP_WORD
TYPE_WRAP_TO_NEXT_ROW:
    CALL IS_SCREEN_SHOWN
    CALL NZ,DRAW_SCREEN_LINES
    XOR A
    LD [CURSOR_LINE_COLUMN],A
    LD A,[CURSOR_ROW]
    INC A
    LD [CURSOR_ROW],A
    CALL CURSOR_RIGHT
    CALL PLACE_CURSOR
    JR TYPE_DONE
TYPE_WRAP_WORD:
    LD A,B
    LD [CURSOR_LINE_COLUMN],A
    LD HL,[TYPED_AT]
    LD B,A
    CALL OPEN_LINE_GAP
    LD A,[CURSOR_ROW]
    INC A
    LD [CURSOR_ROW],A
    CALL PLACE_CURSOR
    CALL CURSOR_RIGHT
TYPE_DONE:
    RET
;; Moves the cursor a column right and moves the column marker.
CURSOR_RIGHT:
    LD A,[CURSOR_COLUMN]
    INC A
    LD [CURSOR_COLUMN],A
    CALL IS_SCREEN_SHOWN
    CALL NZ,MOVE_COLUMN_MARKER
    RET
;; Moves the cursor a column right in its line and places the cursor.
CURSOR_COLUMN_RIGHT:
    LD A,[CURSOR_LINE_COLUMN]
    INC A
    LD [CURSOR_LINE_COLUMN],A
    JP PLACE_CURSOR
;; Moves the cursor's sprite to its row and column, if the screen is shown.
PLACE_CURSOR:
    CALL IS_MOVING_WINDOW
    LD A,[CURSOR_ROW]
    JR NZ,PLACE_CURSOR_ROW
    ADD A,$11
PLACE_CURSOR_ROW:
    LD C,A
    LD A,[CURSOR_LINE_COLUMN]
    LD B,A
    CALL IS_SCREEN_SHOWN
    CALL NZ,MOVE_CURSOR_SPRITE
    JP HI_LITE_AT_CURSOR
;; Moves the page line to the top margin, when page lines are on (EDIT_FLAGS bit 6).
;; Keeps: AF, BC, HL
PAGE_LINE_TOP:
    PUSH HL
    PUSH BC
    PUSH AF
    LD A,[TOP_MARGIN]
    JR SET_PAGE_LINE
;; Moves the page line LINE_SPACING lines down, going on from the top margin past the bottom one, when page lines
;; are on (EDIT_FLAGS bit 6).
;; Keeps: AF, BC, HL
PAGE_LINE_DOWN:
    PUSH HL
    PUSH BC
    PUSH AF
    LD A,[BOTTOM_LINE]
    LD B,A
    INC B
    LD A,[PAGE_LINE]
    LD HL,LINE_SPACING
    ADD A,[HL]
    CP B
    JR C,SET_PAGE_LINE
    SUB B
    LD B,A
    LD A,[TOP_MARGIN]
    ADD A,B
SET_PAGE_LINE:
    LD HL,EDIT_FLAGS
    BIT 6,[HL]
    JR Z,SET_PAGE_LINE_DONE
    LD [PAGE_LINE],A
    CALL IS_SCREEN_SHOWN
    CALL NZ,MOVE_PAGE_LINE_MARKER
SET_PAGE_LINE_DONE:
    POP AF
    POP BC
    POP HL
    RET
;; Moves the page line LINE_SPACING lines up, when page lines are on (EDIT_FLAGS bit 6).
;; Keeps: AF, BC, HL
PAGE_LINE_UP:
    PUSH HL
    PUSH BC
    PUSH AF
    LD A,[TOP_MARGIN]
    LD B,A
    LD A,[PAGE_LINE]
    LD HL,LINE_SPACING
    SUB [HL]
    CP B
    JR NC,SET_PAGE_LINE
    INC A
    SUB B
    LD B,A
    LD A,[BOTTOM_LINE]
    ADD A,B
    JR SET_PAGE_LINE
;; Opens a gap of B cells in a line, moving the rest along.
OPEN_LINE_GAP:
    LD A,B
    PUSH AF
    ADD A,A
    LD C,A
    LD B,$00
    INC HL
    PUSH HL
    ADD HL,BC
    LD E,L
    LD D,H
    POP HL
    LDDR
    INC HL
    LD [HL],$00
    INC HL
    LD [HL],$01
    DEC HL
    LD D,H
    LD E,L
    POP AF
    INC DE
    INC DE
    DEC A
    JR Z,OPEN_LINE_GAP_DONE
    ADD A,A
    LD C,A
    LD B,$00
    LDIR
OPEN_LINE_GAP_DONE:
    CALL IS_SCREEN_SHOWN
    CALL NZ,DRAW_SCREEN_LINES
    RET
CURSOR_TO_LINE_START:
    XOR A
    LD [CURSOR_LINE_COLUMN],A
    LD [CURSOR_ROW],A
    CALL PLACE_CURSOR
    LD A,[SCREEN_LINE_FLAGS]
    SET 0,A
    LD [SCREEN_LINE_FLAGS],A
    CALL PAGE_LINE_DOWN
    LD A,[LEFT_MARGIN]
    LD [CURSOR_COLUMN],A
    CALL IS_SCREEN_SHOWN
    CALL NZ,MOVE_COLUMN_MARKER
    RET
;; Out: zero = clear when the screen is shown (EDIT_FLAGS_2 bit 3)
;; Keeps: A, BC, DE, HL
IS_SCREEN_SHOWN:
    PUSH HL
    LD HL,EDIT_FLAGS_2
    BIT 3,[HL]
    POP HL
    RET
;; Out: zero = clear in the moving window (EDIT_FLAGS bit 2)
;; Keeps: A, BC, DE, HL
IS_MOVING_WINDOW:
    PUSH BC
    LD B,A
    LD A,[EDIT_FLAGS]
    BIT 2,A
    LD A,B
    POP BC
    RET
;; Wraps the line the cursor is in after typing past its end.
REFORMAT_LINE:
    PUSH AF
    CALL PLAY_SOUND_16
    POP AF
    LD HL,REFORMAT_MODE
    INC [HL]
    DEC [HL]
    JR Z,REFORMAT_LINE_PLAIN
    CALL DROP_TOP_LINE
    CALL WRAP_WORD_ABOVE
    CALL REDRAW_EDIT_TEXT
    JR REFORMAT_LINE_DONE
REFORMAT_LINE_PLAIN:
    CALL SCROLL_UP_AND_WRAP
REFORMAT_LINE_DONE:
    JP CURSOR_TO_LINE_START
;; Finds the cursor's place in the screen's line from CURSOR_COLUMN and sets CURSOR_LINE_COLUMN.
FIND_CURSOR_CELL:
    LD A,[LEFT_MARGIN]
    LD B,A
    LD A,[CURSOR_COLUMN]
    LD C,A
    LD D,$00
    LD E,D
    LD HL,SCREEN_LINE
FIND_CURSOR_CELL_NEXT:
    LD A,B
    CP C
    JR Z,FIND_CURSOR_CELL_DONE
    INC HL
    INC HL
    LD A,[HL]
    DEC A
    JR Z,FIND_CURSOR_CELL_STEP
    INC B
FIND_CURSOR_CELL_STEP:
    INC D
    LD A,D
    CP $24
    JR NZ,FIND_CURSOR_CELL_NEXT
    INC E
    XOR A
    LD D,A
    JR FIND_CURSOR_CELL_NEXT
FIND_CURSOR_CELL_DONE:
    LD A,D
    LD [CURSOR_LINE_COLUMN],A
    LD A,E
    LD [CURSOR_ROW],A
    RET
;; Marks a cell as a line's start (bit 0) when the cursor is at the top left.
MARK_LINE_START:
    PUSH AF
    LD A,[CURSOR_LINE_COLUMN]
    LD B,A
    LD A,[CURSOR_ROW]
    OR B
    LD A,$00
    JR NZ,MARK_LINE_START_STORE
    LD A,$01
MARK_LINE_START_STORE:
    LD C,A
    LD A,[TYPED_UNDERLINE]
    AND $FE
    OR C
    LD C,A
    LD A,[HL]
    AND $FE
    OR C
    LD [HL],A
    POP AF
    RET
;; Draws smart key I's label, whose address is the word after the CALL.
LABEL_I:
    LD A,$01
    JR LABEL_SMART_KEY
;; Draws smart key II's label, whose address is the word after the CALL.
LABEL_II:
    LD A,$02
    JR LABEL_SMART_KEY
;; Draws smart key III's label, whose address is the word after the CALL.
LABEL_III:
    LD A,$03
    JR LABEL_SMART_KEY
;; Draws smart key IV's label, whose address is the word after the CALL.
LABEL_IV:
    LD A,$04
    JR LABEL_SMART_KEY
;; Draws smart key V's label, whose address is the word after the CALL.
LABEL_V:
    LD A,$05
    JR LABEL_SMART_KEY
;; Draws smart key VI's label, whose address is the word after the CALL.
LABEL_VI:
    LD A,$06
LABEL_SMART_KEY:
    POP HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    PUSH HL
    EX DE,HL
    JP DRAW_SMART_KEY_LABEL
;; Draws a heading above the smart keys, from key I, whose text's address is the word after the CALL.
HEADING_I:
    LD A,$81
    JR HEADING_SMART_KEY
;; Draws a heading above the smart keys, from key II, whose text's address is the word after the CALL.
HEADING_II:
    LD A,$82
    JR HEADING_SMART_KEY
;; Draws a heading above the smart keys, from key III, whose text's address is the word after the CALL.
HEADING_III:
    LD A,$83
    JR HEADING_SMART_KEY
;; Draws a heading above the smart keys, from key IV, whose text's address is the word after the CALL.
HEADING_IV:
    LD A,$84
    JR HEADING_SMART_KEY
;; Draws a heading above the smart keys, from key V, whose text's address is the word after the CALL.
HEADING_V:
    LD A,$85
    JR HEADING_SMART_KEY
;; Draws a heading above the smart keys, from key VI, whose text's address is the word after the CALL.
HEADING_VI:
    LD A,$86
HEADING_SMART_KEY:
    POP HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    PUSH HL
    EX DE,HL
    JP DRAW_HEADING
;; Draws a heading from a smart key's box to the right.
;; In: A = $80 + the key, HL = the text
DRAW_HEADING:
    PUSH HL
    AND $7F
    LD B,A
    ADD A,A
    ADD A,A
    ADD A,B
    INC A
    ADD A,A
    ADD A,A
    ADD A,A
    LD D,$00
    LD E,A
    LD HL,$3500
    LD B,$03
DRAW_HEADING_CLEAR:
    PUSH DE
    LD A,$1A
    CALL FILL_VRAM_SAFE
    LD DE,$0100
    ADD HL,DE
    POP DE
    DJNZ DRAW_HEADING_CLEAR
    PUSH DE
    EXX
    POP HL
    LD BC,$0008
    OR A
    SBC HL,BC
    LD B,H
    LD C,L
    LD DE,$1508
    EXX
    POP HL
    JP DRAW_TEXT
;; Writes the name table: each third of the screen counts through all 256 patterns.
INIT_NAME_TABLE:
    XOR A
    LD HL,NAME_ROW_BUFFER
    LD B,$00
INIT_NAME_TABLE_FILL:
    LD [HL],A
    INC A
    INC HL
    DJNZ INIT_NAME_TABLE_FILL
    LD B,$03
    LD DE,$1800
INIT_NAME_TABLE_WRITE:
    PUSH BC
    PUSH DE
    LD HL,NAME_ROW_BUFFER
    LD BC,$0100
    CALL WRITE_VRAM_SAFE
    POP DE
    POP BC
    LD HL,$0100
    ADD HL,DE
    EX DE,HL
    DJNZ INIT_NAME_TABLE_WRITE
    RET
PAPER_TYPE:
    CALL LABEL_III
    .word TEXT_LETTER_11
    CALL LABEL_IV
    .word TEXT_LEGAL_14
    CALL LABEL_V
    .word TEXT_TO_VERT_MARGIN
    CALL LABEL_VI
    .word TEXT_DONE
    LD A,[EDIT_FLAGS]
    BIT 7,A
    JR NZ,PAPER_TYPE_LEGAL_HEADING
PAPER_TYPE_LETTER_HEADING:
    CALL HEADING_II
    .word TEXT_PAPER_LETTER
    JR PAPER_TYPE_KEY
PAPER_TYPE_LEGAL_HEADING:
    CALL HEADING_II
    .word TEXT_PAPER_LEGAL
PAPER_TYPE_KEY:
    CALL GET_KEY
    JR C,PAPER_TYPE_ESCAPE
    CP $86
    JR Z,PAPER_TYPE_DONE
    CP $85
    JP Z,VERTICAL_MARGINS
    CP $84
    JR Z,PAPER_TYPE_LEGAL
    CP $83
    JR Z,PAPER_TYPE_LETTER
    CALL PLAY_ERROR
    JR PAPER_TYPE_KEY
PAPER_TYPE_LEGAL:
    CALL PLAY_SOUND_16
    LD A,[EDIT_FLAGS]
    SET 7,A
    LD [EDIT_FLAGS],A
    CALL DRAW_PAGE_RULERS
    LD A,$0C
    LD [TOP_MARGIN],A
    CALL MOVE_TOP_MARGIN_MARKER
    LD A,$9C
    LD [BOTTOM_LINE],A
    CALL MOVE_BOTTOM_MARGIN_MARKER
    JR PAPER_TYPE_LEGAL_HEADING
PAPER_TYPE_LETTER:
    CALL PLAY_SOUND_16
    LD A,[EDIT_FLAGS]
    RES 7,A
    LD [EDIT_FLAGS],A
    LD A,$0C
    LD [TOP_MARGIN],A
    CALL MOVE_TOP_MARGIN_MARKER
    LD A,$78
    LD [BOTTOM_LINE],A
    CALL MOVE_BOTTOM_MARGIN_MARKER
    CALL DRAW_PAGE_RULERS
    JR PAPER_TYPE_LETTER_HEADING
PAPER_TYPE_DONE:
    OR A
PAPER_TYPE_ESCAPE:
    RET
;; The MARGIN/TAB/ETC smart key's menu: margins, tabs, line spacing and page end.
MARGIN_TAB_MENU:
    CALL PLAY_SOUND_16
    CALL LABEL_II
    .word TEXT_HORIZ_MARGIN
    CALL LABEL_IV
    .word TEXT_TAB
    CALL LABEL_V
    .word TEXT_LINE_SPACING
    LD HL,EDIT_FLAGS
    BIT 6,[HL]
    JR NZ,MARGIN_TAB_MENU_WORD_PROCESSOR
    CALL LABEL_I
    .word TEXT_NO_LABEL
    CALL LABEL_III
    .word TEXT_NO_LABEL
    CALL LABEL_VI
    .word TEXT_DONE
    JR MARGIN_TAB_MENU_KEY
MARGIN_TAB_MENU_WORD_PROCESSOR:
    CALL LABEL_I
    .word TEXT_TYPE_OF_PAPER
    CALL LABEL_III
    .word TEXT_VERT_MARGIN
    CALL LABEL_VI
    .word TEXT_END_PAGE
MARGIN_TAB_MENU_KEY:
    CALL GET_KEY
    JR C,MARGIN_TAB_MENU_DONE
    CP $82
    LD HL,HORIZONTAL_MARGINS
    JP Z,MARGIN_TAB_MENU_GO
    CP $84
    LD HL,TABS
    JP Z,MARGIN_TAB_MENU_GO
    CP $85
    LD HL,LINE_SPACING_MENU
    JP Z,MARGIN_TAB_MENU_GO
    LD HL,EDIT_FLAGS
    BIT 6,[HL]
    JP Z,MARGIN_TAB_MENU_TYPEWRITER
    CP $81
    LD HL,PAPER_TYPE
    JP Z,MARGIN_TAB_MENU_GO
    CP $83
    LD HL,VERTICAL_MARGINS
    JP Z,MARGIN_TAB_MENU_GO
    CP $86
    LD HL,INSERT_PAGE_BREAK
    JP Z,MARGIN_TAB_MENU_GO
    CALL PLAY_ERROR
    JP MARGIN_TAB_MENU_KEY
MARGIN_TAB_MENU_TYPEWRITER:
    CP $86
    LD HL,MARGIN_TAB_MENU_DONE
    JP Z,MARGIN_TAB_MENU_GO
    CALL PLAY_ERROR
    JP MARGIN_TAB_MENU_KEY
MARGIN_TAB_MENU_DONE:
    OR A
    RET
MARGIN_TAB_MENU_GO:
    PUSH HL
    JP PLAY_SOUND_16
;; The vertical margins menu: the arrows move the top and bottom margins.
VERTICAL_MARGINS:
    CALL PLAY_SOUND_16
    LD A,[TOP_MARGIN]
    LD [SAVED_TOP_MARGIN],A
    LD A,[BOTTOM_LINE]
    LD [SAVED_BOTTOM_LINE],A
    CALL HEADING_II
    .word TEXT_VERT_MARGINS
    CALL SHOW_TOP_MARGIN
    CALL SHOW_BOTTOM_MARGIN
    CALL LABEL_V
    .word TEXT_TO_HORIZ_MARGIN
    CALL LABEL_VI
    .word TEXT_DONE
VERTICAL_MARGINS_KEY:
    CALL GET_KEY
    JP C,VERTICAL_MARGINS_ESCAPE
    CP $86
    JP Z,VERTICAL_MARGINS_DONE
    CP $85
    JP Z,HORIZONTAL_MARGINS
    CP $84
    JR Z,SET_BOTTOM_MARGIN
    CP $83
    JP Z,SET_TOP_MARGIN
    CALL PLAY_ERROR
    JR VERTICAL_MARGINS_KEY
SET_BOTTOM_MARGIN:
    CALL PLAY_SOUND_16
    CALL SHOW_BOTTOM_MARGIN_LABELS
SET_BOTTOM_MARGIN_KEY:
    CALL GET_KEY
    JP C,VERTICAL_MARGINS_ESCAPE
    CP $86
    JP Z,VERTICAL_MARGINS_DONE
    CP $83
    JP Z,SET_TOP_MARGIN
    CP $85
    JP Z,HORIZONTAL_MARGINS
    CP $A0
    JR NZ,SET_BOTTOM_MARGIN_NOT_UP
    LD A,[TOP_MARGIN]
    LD B,A
    LD A,[BOTTOM_LINE]
    CP B
    JR Z,SET_BOTTOM_MARGIN_ERROR
    SUB $02
    LD [BOTTOM_LINE],A
    CALL MOVE_BOTTOM_MARGIN_MARKER
    CALL UPDATE_BOTTOM_MARGIN
    JP SET_BOTTOM_MARGIN_KEY
SET_BOTTOM_MARGIN_NOT_UP:
    CP $A2
    JR NZ,SET_BOTTOM_MARGIN_ERROR
    LD A,[EDIT_FLAGS]
    BIT 7,A
    JR NZ,SET_BOTTOM_MARGIN_LEGAL
    LD A,[BOTTOM_LINE]
    CP $84
    JR Z,SET_BOTTOM_MARGIN_ERROR
    JR SET_BOTTOM_MARGIN_DOWN
SET_BOTTOM_MARGIN_LEGAL:
    LD A,[BOTTOM_LINE]
    CP $A8
    JR Z,SET_BOTTOM_MARGIN_ERROR
SET_BOTTOM_MARGIN_DOWN:
    ADD A,$02
    LD [BOTTOM_LINE],A
    CALL MOVE_BOTTOM_MARGIN_MARKER
    CALL UPDATE_BOTTOM_MARGIN
    JP SET_BOTTOM_MARGIN_KEY
SET_BOTTOM_MARGIN_ERROR:
    CALL PLAY_ERROR
    JP SET_BOTTOM_MARGIN_KEY
SET_TOP_MARGIN:
    CALL PLAY_SOUND_16
    CALL SHOW_TOP_MARGIN_LABELS
SET_TOP_MARGIN_KEY:
    CALL GET_KEY
    JP C,VERTICAL_MARGINS_ESCAPE
    CP $86
    JR Z,VERTICAL_MARGINS_DONE
    CP $85
    JP Z,HORIZONTAL_MARGINS
    CP $84
    JP Z,SET_BOTTOM_MARGIN
    CP $A2
    JR NZ,SET_TOP_MARGIN_NOT_DOWN
    LD A,[BOTTOM_LINE]
    LD B,A
    LD A,[TOP_MARGIN]
    CP B
    JR Z,SET_TOP_MARGIN_ERROR
    ADD A,$02
    LD [TOP_MARGIN],A
    CALL MOVE_TOP_MARGIN_MARKER
    CALL UPDATE_TOP_MARGIN
    JP SET_TOP_MARGIN_KEY
SET_TOP_MARGIN_NOT_DOWN:
    CP $A0
    JR NZ,SET_TOP_MARGIN_ERROR
    LD A,[TOP_MARGIN]
    CP $02
    JR Z,SET_TOP_MARGIN_ERROR
    SUB $02
    LD [TOP_MARGIN],A
    CALL MOVE_TOP_MARGIN_MARKER
    CALL UPDATE_TOP_MARGIN
    JP SET_TOP_MARGIN_KEY
SET_TOP_MARGIN_ERROR:
    CALL PLAY_ERROR
    JP SET_TOP_MARGIN_KEY
VERTICAL_MARGINS_ESCAPE:
    LD A,[SAVED_TOP_MARGIN]
    LD [TOP_MARGIN],A
    CALL MOVE_TOP_MARGIN_MARKER
    LD A,[SAVED_BOTTOM_LINE]
    LD [BOTTOM_LINE],A
    CALL MOVE_BOTTOM_MARGIN_MARKER
    SCF
    RET
;; Leaves the vertical margins menu, wrapping the text again (REFORMAT_TEXT) when the top margin changed, or when
;; the bottom line is unchanged (the reverse of the top margin's test).
VERTICAL_MARGINS_DONE:
    LD A,[SAVED_TOP_MARGIN]
    LD HL,TOP_MARGIN
    CP [HL]
    JR NZ,VERTICAL_MARGINS_REPAGE
    LD A,[SAVED_BOTTOM_LINE]
    LD HL,BOTTOM_LINE
    CP [HL]
    JR NZ,VERTICAL_MARGINS_NO_WRAP
VERTICAL_MARGINS_REPAGE:
    CALL REFORMAT_TEXT
VERTICAL_MARGINS_NO_WRAP:
    OR A
    RET
VERTICAL_MARGINS_TO_HORIZONTAL:
    CALL VERTICAL_MARGINS_DONE
    JP HORIZONTAL_MARGINS
;; Shows the vertical margins heading and the top margin's label.
SHOW_TOP_MARGIN_LABELS:
    CALL HEADING_II
    .word TEXT_VERT_MARGINS_ARROWS
;; Shows the top margin's label with its line.
SHOW_TOP_MARGIN:
    LD HL,TEXT_TOP_MARGIN
    LD A,[TOP_MARGIN]
    SRL A
    LD B,A
    LD A,$03
    JP SHOW_NUMBER_LABEL_COPY
;; Shows the top margin's line in its label.
UPDATE_TOP_MARGIN:
    LD A,[TOP_MARGIN]
    SRL A
    LD B,A
    LD A,$03
    JP SHOW_NUMBER_LABEL
;; Shows the vertical margins heading and the bottom margin's label.
SHOW_BOTTOM_MARGIN_LABELS:
    CALL HEADING_II
    .word TEXT_VERT_MARGINS_ARROWS
;; Shows the bottom margin's label with its line.
SHOW_BOTTOM_MARGIN:
    LD HL,TEXT_BOTTOM_MARGIN
    LD A,[BOTTOM_LINE]
    SRL A
    LD B,A
    LD A,$04
    JP SHOW_NUMBER_LABEL_COPY
;; Shows the bottom margin's line in its label.
UPDATE_BOTTOM_MARGIN:
    LD A,[BOTTOM_LINE]
    SRL A
    LD B,A
    LD A,$04
    JP SHOW_NUMBER_LABEL
;; Finds a cell of the workspace from the page view's place.
;; In: B = the row, C = the column
;; Out: HL = the cell
CELL_ADDRESS:
    LD HL,[WORKSPACE_TOP]
    LD DE,WORKSPACE
    OR A
    SBC HL,DE
    LD A,L
    SRA A
    ADD A,C
    LD C,A
    LD D,$00
    LD E,B
    LD A,$50
    CALL MULTIPLY
    LD B,$00
    ADD HL,BC
    ADD HL,HL
    LD DE,WORKSPACE
    ADD HL,DE
    RET
LINE_CELL_ADDRESS:
    LD D,$00
    LD E,B
    LD A,$24
    CALL MULTIPLY
    LD B,$00
    ADD HL,BC
    ADD HL,HL
    LD DE,[WORKSPACE_TOP]
    ADD HL,DE
    RET
;; Packs four characters, 6 pixels wide, into three cells of the page view's patterns (PATTERN_BUFFER).
PACK_FOUR_CHARACTERS:
    LD DE,PATTERN_BUFFER
    EX AF,AF'
    XOR A
    EX AF,AF'
    CALL FIND_CHARACTER_PATTERN
    PUSH IY
    POP IX
    EXX
    LD B,C
    LD D,A
    EXX
    INC HL
    INC HL
    CALL FIND_CHARACTER_PATTERN
    EXX
    LD E,A
    EXX
    XOR A
    CALL PACK_CHARACTER
    CALL FIND_CHARACTER_PATTERN
    PUSH IY
    POP IX
    EXX
    LD B,C
    LD D,A
    EXX
    INC HL
    INC HL
    CALL FIND_CHARACTER_PATTERN
    EXX
    LD E,A
    EXX
    LD A,$02
    CALL PACK_CHARACTER
    CALL FIND_CHARACTER_PATTERN
    PUSH IY
    POP IX
    EXX
    LD B,C
    LD D,A
    EXX
    INC HL
    INC HL
    CALL FIND_CHARACTER_PATTERN
    EXX
    LD E,A
    EXX
    LD A,$04
    CALL PACK_CHARACTER
    INC HL
    INC HL
    RET
;; Writes a packed cell of the page view to video RAM with its color.
DRAW_PACKED_CELL:
    LD A,[EDIT_FLAGS]
    BIT 2,A
    LD A,[PAGE_VIEW_COLOR]
    JP NZ,DRAW_PACKED_CELL_COLOR
    LD D,A
    LD A,B
    CP $11
    LD A,D
    JP C,DRAW_PACKED_CELL_COLOR
    LD A,[PAGE_VIEW_COLOR_2]
DRAW_PACKED_CELL_COLOR:
    AND $F0
    EXX
    LD B,A
    EXX
    EXX
    LD C,$60
    EXX
    LD A,$01
    ADD A,B
    LD D,A
    SRL D
    SRL D
    SRL D
    PUSH DE
    LD A,B
    LD DE,$001B
    CALL MULTIPLY
    SRL C
    SRL C
    LD A,C
    ADD A,A
    ADD A,C
    LD B,$00
    LD C,A
    ADD HL,BC
    LD DE,NAME_ROW_BUFFER
    ADD HL,DE
    POP DE
    LD E,[HL]
    EX DE,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    PUSH HL
    LD DE,$0000
    ADD HL,DE
    EX DE,HL
    LD HL,PATTERN_BUFFER
    LD BC,$0018
    CALL WRITE_VRAM_SAFE
    POP HL
    LD DE,$2007
    ADD HL,DE
    LD B,$03
DRAW_PACKED_CELL_ROW:
    PUSH BC
    PUSH HL
    EX AF,AF'
    RRCA
    JP NC,DRAW_PACKED_CELL_PLAIN
    EX AF,AF'
    EXX
    LD A,C
    EXX
    JP DRAW_PACKED_CELL_WRITE
DRAW_PACKED_CELL_PLAIN:
    EX AF,AF'
    EXX
    LD A,B
    EXX
DRAW_PACKED_CELL_WRITE:
    PUSH HL
    PUSH AF
    EX DE,HL
    LD HL,PATTERN_BUFFER
    LD BC,$0001
    CALL READ_VRAM_SAFE
    LD A,[PATTERN_BUFFER]
    AND $0F
    LD B,A
    POP AF
    OR B
    POP HL
    LD DE,$0001
    CALL FILL_VRAM_SAFE
    POP HL
    LD DE,$0008
    ADD HL,DE
    POP BC
    DJNZ DRAW_PACKED_CELL_ROW
    RET
;; Finds a character's pattern in the font.
FIND_CHARACTER_PATTERN:
    PUSH HL
    LD A,[HL]
    EXX
    LD C,A
    EXX
    INC HL
    LD A,[HL]
    LD H,$00
    LD L,A
    RES 7,L
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    LD B,H
    LD C,L
    LD IY,CHARACTER_SET
    ADD IY,BC
    POP HL
    RET
;; Packs a character's pattern (IX) and the first two pixels of the next one's (IY) into a cell of
;; PATTERN_BUFFER, shifted A (0, 2 or 4) pixels left.
PACK_CHARACTER:
    PUSH HL
    EX DE,HL
    LD B,$07
PACK_CHARACTER_ROW:
    PUSH BC
    LD E,$00
    LD C,[IY+$00]
    RL C
    RL E
    RL C
    RL E
    LD B,A
    LD A,[IX+$00]
    OR E
    LD E,A
    LD A,B
    OR A
    JP Z,PACK_CHARACTER_STORE
PACK_CHARACTER_SHIFT:
    RL C
    RL E
    DJNZ PACK_CHARACTER_SHIFT
PACK_CHARACTER_STORE:
    LD [HL],E
    INC HL
    INC IX
    INC IY
    POP BC
    DJNZ PACK_CHARACTER_ROW
    LD D,A
    OR A
    JP NZ,PACK_CHARACTER_HI_LITE
    LD D,$01
PACK_CHARACTER_HI_LITE:
    PUSH AF
    XOR A
    EXX
    BIT 7,D
    JP Z,PACK_CHARACTER_HI_LITE_2
    SET 3,A
PACK_CHARACTER_HI_LITE_2:
    BIT 7,B
    JP Z,PACK_CHARACTER_HI_LITE_3
    SET 2,A
PACK_CHARACTER_HI_LITE_3:
    BIT 7,E
    JP Z,PACK_CHARACTER_HI_LITE_4
    SET 1,A
PACK_CHARACTER_HI_LITE_4:
    BIT 7,C
    JP Z,PACK_CHARACTER_UNDERLINE
    SET 0,A
PACK_CHARACTER_UNDERLINE:
    OR A
    JP Z,PACK_CHARACTER_BOTTOM
    LD D,$00
    LD E,A
    LD HL,UNDERLINE_MASKS
    ADD HL,DE
    ADD HL,DE
    LD A,[HL]
    INC HL
    LD L,[HL]
    LD H,A
    PUSH HL
    LD HL,UNDERLINE_WIDTHS
    ADD HL,DE
    LD A,[HL]
    EXX
    POP BC
    LD E,A
    JP PACK_CHARACTER_LAST_ROW
PACK_CHARACTER_BOTTOM:
    EXX
    LD B,[IX+$00]
    LD C,[IY+$00]
    LD E,$00
PACK_CHARACTER_LAST_ROW:
    POP AF
    EX AF,AF'
    PUSH AF
    LD A,D
    AND E
    POP DE
    OR D
    EX AF,AF'
    LD E,$00
    RL C
    RL E
    RL C
    RL E
    LD D,A
    LD A,B
    OR E
    LD E,A
    LD A,D
    OR A
    JP Z,PACK_CHARACTER_DONE
    LD B,A
PACK_CHARACTER_LAST_SHIFT:
    RL C
    RL E
    DJNZ PACK_CHARACTER_LAST_SHIFT
PACK_CHARACTER_DONE:
    LD [HL],E
    INC HL
    EX DE,HL
    POP HL
    RET
UNDERLINE_MASKS:
    .byte $00, $00, $00, $FF, $00, $FF, $00, $FF, $FF, $00, $FF, $FF, $00, $FF, $00, $FF
    .byte $FF, $00, $FF, $00, $FF, $FF, $FF, $FF, $FF, $00, $FF, $00, $FF, $FF, $FF, $FF
UNDERLINE_WIDTHS:
    .byte $00, $00, $07, $07, $00, $00, $07, $07, $07, $07, $07, $07, $07, $07, $07, $07
;; Multiplies.
;; In: A, DE = the numbers
;; Out: HL = A times DE
;; Keeps: C, DE
MULTIPLY:
    LD HL,$0000
    LD B,$08
MULTIPLY_BIT:
    ADD HL,HL
    RLA
    JP NC,MULTIPLY_NEXT
    ADD HL,DE
MULTIPLY_NEXT:
    DJNZ MULTIPLY_BIT
    RET
;; Makes the page view's names be written 7 frames from now.
START_NAME_TABLE_DELAY:
    LD A,$07
    LD [NAME_TABLE_DELAY],A
    RET
;; Counts NAME_TABLE_DELAY down, writing the page view's names when it reaches 0.
COUNT_NAME_TABLE_DELAY:
    LD A,[NAME_TABLE_DELAY]
    OR A
    RET Z
    DEC A
    LD [NAME_TABLE_DELAY],A
    RET NZ
    JP WRITE_PAGE_VIEW_NAMES
;; Writes the page view's 20 rows of names to video RAM.
WRITE_PAGE_VIEW_NAMES:
    LD B,$14
    LD HL,NAME_ROW_BUFFER
    LD DE,$1823
WRITE_PAGE_VIEW_NAMES_ROW:
    PUSH BC
    PUSH DE
    LD BC,$001B
    CALL WRITE_VRAM_SAFE
    POP DE
    EX DE,HL
    LD BC,$0020
    ADD HL,BC
    EX DE,HL
    POP BC
    DJNZ WRITE_PAGE_VIEW_NAMES_ROW
    RET
;; Draws the page view, the picture of the page, from WORKSPACE_TOP.
DRAW_PAGE_VIEW:
    LD HL,[WORKSPACE_TOP]
    LD A,$B4
    LD BC,$0000
DRAW_PAGE_VIEW_NEXT:
    PUSH AF
    PUSH HL
    PUSH BC
    CALL PACK_FOUR_CHARACTERS
    POP BC
    PUSH BC
    CALL DRAW_PACKED_CELL
    POP BC
    POP HL
    LD DE,$0008
    ADD HL,DE
    LD A,C
    ADD A,$04
    CP $24
    JP C,DRAW_PAGE_VIEW_SAME_ROW
    XOR A
    INC B
    LD DE,$0058
    ADD HL,DE
DRAW_PAGE_VIEW_SAME_ROW:
    LD C,A
    POP AF
    DEC A
    JP NZ,DRAW_PAGE_VIEW_NEXT
    RET
SCROLL_PAGE_VIEW:
    LD HL,$00D8
    LD DE,$04C8
    ADD HL,DE
    PUSH HL
    LD DE,[WORKSPACE_TOP]
    ADD HL,DE
    INC HL
    LD [HL],$20
    INC HL
    LD D,H
    LD E,L
    LD BC,$0048
    LDIR
    POP HL
    LD B,H
    LD C,L
    LD DE,[WORKSPACE_TOP]
    LD HL,$0048
    ADD HL,DE
    LDIR
    CALL DRAW_PAGE_VIEW
    RET
;; Empties the text store: its front and back buffers, and the paging blocks.
INIT_TEXT_STORE:
    PUSH HL
    PUSH BC
    LD HL,FRONT_BUFFER
    LD [FRONT_POINTER],HL
    LD HL,BACK_BUFFER
    LD [BACK_POINTER],HL
    CALL INIT_PAGING
    JP TEXT_STORE_OK
;; Counts the free room in the text store: what is left of the front and back buffers, and the free blocks.
;; Out: C, DE = the bytes (C the high byte)
COUNT_FREE_ROOM:
    PUSH HL
    PUSH AF
    LD A,[FREE_BLOCKS]
    LD HL,BACK_BUFFER
    LD BC,[FRONT_POINTER]
    OR A
    SBC HL,BC
    EX DE,HL
    LD HL,BLOCK_TABLE
    LD BC,[BACK_POINTER]
    OR A
    SBC HL,BC
    ADD HL,DE
    EX DE,HL
    LD H,A
    LD L,$00
    ADD HL,HL
    XOR A
    ADD HL,HL
    ADC A,$00
    ADD HL,DE
    ADC A,$00
    EX DE,HL
    LD C,A
    LD B,$00
    POP AF
    POP HL
    JP TEXT_STORE_CLEAR_CARRY
TEXT_FITS:
    PUSH HL
    PUSH BC
    PUSH DE
    CALL COUNT_FREE_ROOM
    LD A,C
    OR A
    JP NZ,TEXT_STORE_DROP_OK
    EX DE,HL
    LD BC,$0120
    OR A
    SBC HL,BC
    JP C,TEXT_STORE_DROP_FULL
    JP TEXT_STORE_DROP_OK
;; Counts the characters in the text store: its room ($8080 bytes, or $17C80 with the memory expander) less
;; COUNT_FREE_ROOM.
;; Out: C, DE = the count (C the high byte)
COUNT_TEXT_SIZE:
    PUSH HL
    PUSH AF
    LD A,[BLOCK_TABLE]
    CP $5D
    JP Z,COUNT_TEXT_SIZE_EXPANDED
    LD HL,$8080
    XOR A
    JP COUNT_TEXT_SIZE_COUNT
COUNT_TEXT_SIZE_EXPANDED:
    LD HL,$7C80
    LD A,$01
COUNT_TEXT_SIZE_COUNT:
    CALL COUNT_FREE_ROOM
    OR A
    SBC HL,DE
    SBC A,C
    LD B,$00
    LD C,A
    EX DE,HL
    POP AF
    POP HL
    RET
;; Puts a character in the text store before the cursor, paging a 1K block out when the front buffer is full.
;; In: A = the character
;; Out: carry = set when the store is full
PUT_BEFORE:
    PUSH HL
    PUSH BC
    LD HL,BACK_BUFFER - 1
    LD BC,[FRONT_POINTER]
    OR A
    SBC HL,BC
    JR NC,PUT_BEFORE_STORE
    LD [PUT_CHARACTER],A
    CALL FIND_FIRST_FREE_BLOCK
    JP Z,TEXT_STORE_FAILED
    AND $0F
    OR $C0
    LD [HL],A
    LD HL,FREE_BLOCKS
    DEC [HL]
    LD HL,FRONT_BUFFER
    PUSH HL
    CALL BUFFER_TO_BLOCK
    POP DE
    LD HL,FRONT_BUFFER_END
    LD BC,$0040
    LDIR
    LD HL,FRONT_BUFFER_KEPT
    LD [FRONT_POINTER],HL
    LD A,[PUT_CHARACTER]
PUT_BEFORE_STORE:
    LD HL,[FRONT_POINTER]
    LD [HL],A
    INC HL
    JR TAKE_BEFORE_DONE
;; Takes the character before the cursor from the text store, paging a block in when the front buffer is empty.
;; Out: A = the character, carry = set at the text's start
TAKE_BEFORE:
    PUSH HL
    PUSH BC
    LD BC,FRONT_BUFFER
    LD HL,[FRONT_POINTER]
    OR A
    SBC HL,BC
    JR NZ,TAKE_BEFORE_LOAD
    CALL FIND_LAST_FRONT_BLOCK
    JP Z,TEXT_STORE_FAILED
    OR $F0
    LD [HL],A
    LD HL,FREE_BLOCKS
    INC [HL]
    LD HL,FRONT_BUFFER
    EX DE,HL
    CALL BLOCK_TO_BUFFER
    LD HL,FRONT_BUFFER_END
    LD [FRONT_POINTER],HL
TAKE_BEFORE_LOAD:
    LD HL,[FRONT_POINTER]
    DEC HL
    LD A,[HL]
TAKE_BEFORE_DONE:
    LD [FRONT_POINTER],HL
    JP TEXT_STORE_OK
;; Puts a character in the text store after the cursor, paging a 1K block out when the back buffer is full.
;; In: A = the character
;; Out: carry = set when the store is full
PUT_AFTER:
    PUSH HL
    PUSH BC
    LD HL,BLOCK_TABLE - 1
    LD BC,[BACK_POINTER]
    OR A
    SBC HL,BC
    JR NC,PUT_AFTER_STORE
    LD [PUT_CHARACTER],A
    CALL FIND_LAST_FREE_BLOCK
    JP Z,TEXT_STORE_FAILED
    AND $0F
    OR $A0
    LD [HL],A
    LD HL,FREE_BLOCKS
    DEC [HL]
    LD HL,BACK_BUFFER
    PUSH HL
    CALL BUFFER_TO_BLOCK
    POP DE
    LD HL,BACK_BUFFER_END
    LD BC,$0040
    LDIR
    LD HL,BACK_BUFFER_KEPT
    LD [BACK_POINTER],HL
    LD A,[PUT_CHARACTER]
PUT_AFTER_STORE:
    LD HL,[BACK_POINTER]
    LD [HL],A
    INC HL
    JR TAKE_AFTER_DONE
;; Takes the character after the cursor from the text store, paging a block in when the back buffer is empty.
;; Out: A = the character, carry = set at the text's end
TAKE_AFTER:
    PUSH HL
    PUSH BC
    LD BC,BACK_BUFFER
    LD HL,[BACK_POINTER]
    OR A
    SBC HL,BC
    JR NZ,TAKE_AFTER_LOAD
    CALL FIND_FIRST_BACK_BLOCK
    JR Z,TEXT_STORE_FAILED
    OR $F0
    LD [HL],A
    LD HL,FREE_BLOCKS
    INC [HL]
    LD HL,BACK_BUFFER
    EX DE,HL
    CALL BLOCK_TO_BUFFER
    LD HL,BACK_BUFFER_END
    LD [BACK_POINTER],HL
TAKE_AFTER_LOAD:
    LD HL,[BACK_POINTER]
    DEC HL
    LD A,[HL]
TAKE_AFTER_DONE:
    LD [BACK_POINTER],HL
    JP TEXT_STORE_OK
TEXT_STORE_DROP_OK:
    POP DE
;; Ends a text store routine.
;; Out: carry = clear
TEXT_STORE_OK:
    POP BC
    POP HL
TEXT_STORE_CLEAR_CARRY:
    OR A
    RET
TEXT_STORE_DROP_FULL:
    POP DE
;; Ends a text store routine that failed.
;; Out: carry = set
TEXT_STORE_FAILED:
    POP BC
    POP HL
    SCF
    RET
;; Finds the last block of the text before the cursor in BLOCK_TABLE.
FIND_LAST_FRONT_BLOCK:
    LD B,$C0
    JR FIND_BLOCK_FROM_END
;; Finds the last free block in BLOCK_TABLE.
FIND_LAST_FREE_BLOCK:
    LD B,$F0
FIND_BLOCK_FROM_END:
    LD HL,BLOCK_TABLE
    LD DE,[BLOCK_TABLE]
    LD D,$00
    ADD HL,DE
    ADD HL,DE
    ADD HL,DE
    LD DE,$FFFD
    JR FIND_BLOCK
;; Finds the first block of the text after the cursor in BLOCK_TABLE.
FIND_FIRST_BACK_BLOCK:
    LD B,$A0
    JR FIND_BLOCK_FROM_START
;; Finds the first free block in BLOCK_TABLE.
FIND_FIRST_FREE_BLOCK:
    LD B,$F0
FIND_BLOCK_FROM_START:
    LD HL,BLOCK_TABLE + 3
    LD DE,$0003
FIND_BLOCK:
    LD A,[BLOCK_TABLE]
FIND_BLOCK_NEXT:
    EX AF,AF'
    LD A,[HL]
    AND $F0
    CP B
    JR Z,FIND_BLOCK_FOUND
    ADD HL,DE
    EX AF,AF'
    DEC A
    JR NZ,FIND_BLOCK_NEXT
    RET
FIND_BLOCK_FOUND:
    DEC HL
    DEC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LD A,[HL]
    OR A
    RET
;; Tests for the memory expander at $8000 of its bank, copies the paging routines to RAM and fills BLOCK_TABLE
;; with 30 blocks, or 93 with the expander.
INIT_PAGING:
    LD A,[CUR_BANK]
    EX AF,AF'
    LD A,[MEM_SWITCH_PORT]
    LD C,A
    LD A,[MEM_CNFG08]
    OUT [C],A
    LD HL,$8000                     ; the expander's first bytes
    LD DE,$55AA
    LD [HL],D
    INC HL
    LD [HL],E
    DEC HL
    LD B,[HL]
    INC HL
    LD A,[HL]
    CP E
    JR NZ,INIT_PAGING_TESTED
    LD A,D
    CP B
INIT_PAGING_TESTED:
    EX AF,AF'
    OUT [C],A
    LD HL,RELOCATED_PAGING
    LD DE,INSTALL_LOW_RAM
    LD BC,$0043
    LDIR
    CALL INSTALL_LOW_RAM
    LD HL,RELOCATED_BLOCK_COPY
    LD DE,BLOCK_TO_BUFFER
    LD BC,$00B3                     ; also copies the 67 bytes after the routines
    LDIR
    LD HL,FRONT_BUFFER
    LD [FRONT_POINTER],HL
    LD HL,BACK_BUFFER
    LD [BACK_POINTER],HL
    EX AF,AF'
    LD A,$1E
    JR NZ,INIT_PAGING_BLOCKS
    LD A,$5D
INIT_PAGING_BLOCKS:
    LD HL,BLOCK_TABLE
    LD [HL],A
    LD [FREE_BLOCKS],A
    INC HL
    LD B,$1E
    LD C,$F1
    LD A,$08
    CALL ADD_BLOCKS
    LD B,$20
    LD C,$F3
    LD A,$80
    CALL ADD_BLOCKS
    LD B,$1F
    LD C,$F2
    LD A,$04
;; Adds B blocks to BLOCK_TABLE, each a 0, an address's high byte (A, up by 4) and a state (C).
ADD_BLOCKS:
    LD [HL],$00
    INC HL
    LD [HL],A
    INC HL
    LD [HL],C
    INC HL
    ADD A,$04
    DJNZ ADD_BLOCKS
    RET
RELOCATED_PAGING:
    ; Copied to $9E2A by INIT_PAGING and run there once.
    .logicalorg $9E2A
INSTALL_LOW_RAM:
    LD A,[MEM_CNFG01]
    CALL SWITCH_MEM
    LD B,$02
INSTALL_LOW_RAM_BANK:
    PUSH BC
    LD HL,LOW_RAM_CODE
    LD DE,LOW_RAM_NMI
    LD BC,$0040                     ; the 31 bytes of LOW_RAM_CODE and the next 33
    LDIR
    LD A,[MEM_CNFG02]
    CALL SWITCH_MEM
    POP BC
    DJNZ INSTALL_LOW_RAM_BANK
    LD A,[MEM_CNFG00]
    CALL SWITCH_MEM
    RET
LOW_RAM_CODE:
    ; Copied to $0066 in each of the RAM banks INSTALL_LOW_RAM maps low.
    .logicalorg $0066
LOW_RAM_NMI:
    RETN
LOW_RAM_LDIR:
    EXX
    LD HL,$0000
    ADD HL,SP
    LD SP,$0065
    LD A,[CUR_BANK]
    LD B,A
    LD A,[MEM_SWITCH_PORT]
    LD C,A
    LD A,[MEM_CNFG09]
    OUT [C],A
    EXX
    LDIR
    EXX
    OUT [C],B
    LD SP,HL
    RET
    .logicalorg
RELOCATED_BLOCK_COPY:
    ; Copied to $A7C3 by INIT_PAGING.
    .logicalorg $A7C3
BLOCK_TO_BUFFER:
    AND $0F
    CP $03
    JR NC,BLOCK_COPY_TO_BUFFER
BUFFER_TO_BLOCK:
    AND $0F
    CP $03
    JR NC,BLOCK_COPY_FROM_BUFFER
    EXX
    EX AF,AF'
    PUSH AF
    EX AF,AF'
    PUSH HL
    PUSH DE
    PUSH BC
    EXX
    OR A
    JR Z,BLOCK_COPY_LOW
    EXX
    LD BC,SWITCH_TABLE
    LD L,A
    LD H,$00
    ADD HL,BC
    LD A,[HL]
    CALL SWITCH_MEM
    EXX
BLOCK_COPY_LOW:
    LD BC,$0400
    LDIR
    JR BLOCK_COPY_DONE
BLOCK_COPY_FROM_BUFFER:
    SCF
    .byte $30                       ; JR NC,: skips the OR A, as carry is set
BLOCK_COPY_TO_BUFFER:
    OR A
    EXX
    EX AF,AF'
    PUSH AF
    EX AF,AF'
    PUSH HL
    PUSH DE
    PUSH BC
    EXX
    EX AF,AF'
    PUSH DE
    LD A,[MEM_CNFG01]
    EXX
    CALL SWITCH_MEM
    EXX
    LD DE,$0400
    LD B,D
    LD C,E
    PUSH BC
    EX AF,AF'
    JR C,BLOCK_COPY_TO_BLOCK
    CALL LOW_RAM_LDIR
    POP BC
    LD H,B
    LD L,C
    POP DE
    LDIR
    JR BLOCK_COPY_DONE
BLOCK_COPY_TO_BLOCK:
    LDIR
    POP HL
    LD B,H
    LD C,L
    POP DE
    CALL LOW_RAM_LDIR
BLOCK_COPY_DONE:
    LD A,[MEM_CNFG00]
    CALL SWITCH_MEM
    CALL READ_REGISTER
    EXX
    POP BC
    POP DE
    POP HL
    EX AF,AF'
    POP AF
    EX AF,AF'
    EXX
    XOR A
    RET
    .logicalorg
;; Empties the search and replace texts.
CLEAR_SEARCH_TEXT:
    LD HL,SEARCH_TEXT
    LD DE,SEARCH_TEXT + 1
    LD [HL],$00
    LD BC,$009D
    LDIR
    RET
;; The SEARCH smart key's handler: asks for the text to look for, then finds it, and offers REPLACE.
SEARCH:
    CALL PLAY_SOUND_16
    CALL END_HI_LITE
    LD HL,SEARCH_TEXT
    LD [SEARCH_TEXT_END],HL
    CALL SAVE_SCREEN_LINES
    CALL WIDEN_MARGINS
    CALL SAVE_CURSOR
    CALL CLEAR_SCREEN_FOR_SEARCH
    CALL SHOW_SEARCH_PROMPT
    LD HL,SEARCH_FLAGS
    LD [HL],$0A
SEARCH_TYPE_KEY:
    CALL GET_KEY
    JP NC,SEARCH_TYPE_NOT_DONE
    CALL RESTORE_SCREEN_LINES
    CALL RESTORE_MARGINS
    CALL RESTORE_SAVED_CURSOR
    JP SEARCH_ESCAPE
SEARCH_TYPE_NOT_DONE:
    CP $86
    JR Z,SEARCH_START
    CP $81
    JR Z,SEARCH_TYPE_ERROR
    CP $82
    JR Z,SEARCH_TYPE_ERROR
    CP $83
    JR Z,SEARCH_TYPE_ERROR
    CP $84
    JR Z,SEARCH_TYPE_ERROR
    CP $85
    JR NZ,SEARCH_TYPE_CHARACTER
SEARCH_TYPE_ERROR:
    CALL PLAY_ERROR
    JR SEARCH_TYPE_KEY
SEARCH_TYPE_CHARACTER:
    CALL SEARCH_EDIT_KEY
    JR SEARCH_TYPE_KEY
SEARCH_START:
    CALL PLAY_SOUND_16
    LD HL,SEARCH_LENGTH
    LD DE,SEARCH_TEXT
    CALL TRIM_SEARCH_TEXT
    JR Z,SEARCH_TYPE_ERROR
    CALL SHOW_SEARCH_PROMPT
    CALL FIND_FIRST
    JR NC,SEARCH_FOUND
SEARCH_NOT_FOUND:
    CALL PLACE_CURSOR
    LD A,[CURSOR_COLUMN]
    CALL MOVE_COLUMN_MARKER
    CALL SAVE_VIEW
    XOR A
    LD [CURSOR_ROW],A
    CALL REFORMAT_TEXT
    CALL RESTORE_VIEW
    CALL COPY_SEARCH_HEADING
    LD HL,TEXT_NOT_FOUND
    LD BC,$001A
    LDIR
    CALL HEADING_V
    .word HEADING_TEXT
    CALL LABEL_VI
    .word TEXT_SEARCH_DONE
    LD B,$05
    LD HL,$0000
SEARCH_NOT_FOUND_WAIT:
    DEC L
    JR NZ,SEARCH_NOT_FOUND_WAIT
    DEC H
    JR NZ,SEARCH_NOT_FOUND_WAIT
    DJNZ SEARCH_NOT_FOUND_WAIT
    OR A
    RET
SEARCH_FOUND:
    CALL REDRAW_VIEW
    CALL SHOW_SEARCH_COMPLETE
SEARCH_FOUND_KEY:
    CALL GET_KEY
    JP C,SEARCH_ESCAPE
    CP $81
    JP Z,SEARCH_FOUND_ERROR
    CP $82
    JP Z,SEARCH_FOUND_ERROR
    CP $83
    JP Z,SEARCH_FOUND_ERROR
    CP $84
    JP NZ,SEARCH_NOT_NEXT
    CALL PLAY_SOUND_16
    LD A,[SEARCH_FLAGS]
    BIT 5,A
    JR NZ,SEARCH_NEXT
    CALL IS_MOVING_WINDOW
    JR Z,SEARCH_SKIP
    LD A,[RIGHT_MARGIN]
    LD HL,CURSOR_COLUMN
    INC [HL]
    CP [HL]
    JR NC,SEARCH_SKIP_WINDOW
    LD A,[LEFT_MARGIN]
    LD [HL],A
    XOR A
    LD [CURSOR_LINE_COLUMN],A
    JR SEARCH_NEXT
SEARCH_SKIP_WINDOW:
    LD HL,CURSOR_LINE_COLUMN
    INC [HL]
    JR SEARCH_NEXT
SEARCH_SKIP:
    LD HL,CURSOR_COLUMN
    INC [HL]
    LD HL,CURSOR_LINE_COLUMN
    LD A,[HL]
    INC [HL]
    CP $24
    JR C,SEARCH_NEXT
    SUB $24
    LD [HL],A
    LD HL,CURSOR_ROW
    INC [HL]
SEARCH_NEXT:
    CALL SHOW_SEARCH_PROMPT
    LD HL,SEARCH_FLAGS
    SET 3,[HL]
    RES 5,[HL]
    LD HL,SEARCH_LENGTH
    LD DE,SEARCH_TEXT
    CALL FIND_TEXT
    JP C,SEARCH_NOT_FOUND
    JP SEARCH_FOUND
SEARCH_NOT_NEXT:
    CP $85
    JP NZ,SEARCH_NOT_REPLACE
    LD HL,SEARCH_FLAGS
    BIT 3,[HL]
    JP Z,SEARCH_FOUND_ERROR
    RES 3,[HL]
    SET 1,[HL]
    SET 5,[HL]
    XOR A
    LD [REPLACE_FLAGS],A
    LD [REPLACING_ALL],A
    CALL REPLACE
    JP C,SEARCH_ESCAPE
    LD A,[REPLACING_ALL]
    DEC A
    JP Z,SEARCH_NOT_FOUND
    CALL BACK_TO_MATCH
    CALL REDRAW_VIEW
    CALL PLACE_CURSOR
    CALL COPY_SEARCH_HEADING
    LD A,$03
    LD [DE],A
    CALL HEADING_III
    .word HEADING_TEXT
    CALL SHOW_SEARCH_LABELS
    LD HL,SEARCH_TEXT
    LD [SEARCH_TEXT_END],HL
    JR SEARCH_FOUND_AGAIN
SEARCH_NOT_REPLACE:
    CP $86
    JR Z,SEARCH_DONE
    JR SEARCH_FOUND_AGAIN
SEARCH_FOUND_ERROR:
    CALL PLAY_ERROR
SEARCH_FOUND_AGAIN:
    JP SEARCH_FOUND_KEY
SEARCH_DONE:
    CALL PLAY_SOUND_13
    CALL SAVE_VIEW
    XOR A
    LD [CURSOR_ROW],A
    CALL REFORMAT_TEXT
    CALL RESTORE_VIEW
    OR A
    RET
SEARCH_ESCAPE:
    SCF
    RET
;; Shows the search prompt: the search text as a heading and START SEARCH.
SHOW_SEARCH_PROMPT:
    CALL COPY_SEARCH_HEADING
    LD A,$03
    LD [DE],A
    CALL HEADING_V
    .word HEADING_TEXT
    CALL LABEL_VI
    .word TEXT_START_SEARCH
    RET
;; Shows SEARCH COMPLETE as a heading.
SHOW_SEARCH_COMPLETE:
    CALL COPY_SEARCH_HEADING
    LD HL,TEXT_SEARCH_COMPLETE
    LD BC,$0017
    LDIR
    CALL HEADING_III
    .word HEADING_TEXT
;; Shows the search's smart key labels: SEARCH NEXT, REPLACE and DONE.
SHOW_SEARCH_LABELS:
    CALL LABEL_IV
    .word TEXT_SEARCH_NEXT
    CALL LABEL_V
    .word TEXT_REPLACE_LABEL
    CALL LABEL_VI
    .word TEXT_SEARCH_DONE
    RET
;; Tells a letter or space from other characters.
;; Out: carry = clear for a letter or space
IS_LETTER:
    CP $20
    RET Z
    CP $41
    RET C
    CP $5B
    JR NC,IS_LETTER_NOT_UPPER
    OR A
    RET
IS_LETTER_NOT_UPPER:
    CP $61
    RET C
    CP $7B
    JR NC,IS_LETTER_NO
    OR A
    RET
IS_LETTER_NO:
    SCF
    RET
;; Copies a text in capitals, any character but a letter becoming a space.
;; In: HL = the text, DE = where, B = its length
COPY_UPPER_CASE:
    LD A,[HL]
    CP $20
    JR Z,COPY_UPPER_CASE_STORE
    OR A
    JR NZ,COPY_UPPER_CASE_LETTER
COPY_UPPER_CASE_SPACE:
    LD A,$20
    JR COPY_UPPER_CASE_STORE
COPY_UPPER_CASE_LETTER:
    CALL IS_LETTER
    JR C,COPY_UPPER_CASE_SPACE
    RES 5,A
COPY_UPPER_CASE_STORE:
    LD [DE],A
    INC DE
    INC HL
    DJNZ COPY_UPPER_CASE
    RET
;; Handles a key while the search or replace text is typed: arrows move, letters and spaces type (IS_LETTER).
;; In: A = the key
SEARCH_EDIT_KEY:
    CP $A3
    JR NZ,SEARCH_EDIT_NOT_LEFT
    LD A,[CURSOR_LINE_COLUMN]
    OR A
    RET Z
    CALL KEY_LEFT
    OR A
    RET
SEARCH_EDIT_NOT_LEFT:
    CP $A1
    JR NZ,SEARCH_EDIT_TYPE
    LD A,[CURSOR_LINE_COLUMN]
    CP $20
    RET NC
    CALL KEY_RIGHT
    OR A
    RET
SEARCH_EDIT_TYPE:
    CALL IS_LETTER
    RET C
    CALL TYPE_CHARACTER
    LD A,[CURSOR_LINE_COLUMN]
    CP $21
    JR C,SEARCH_EDIT_STORE
    LD HL,CURSOR_COLUMN
    DEC [HL]
    DEC A
    LD [CURSOR_LINE_COLUMN],A
    CALL PLACE_CURSOR
SEARCH_EDIT_STORE:
    LD HL,SEARCH_FLAGS
    BIT 1,[HL]
    JR Z,SEARCH_EDIT_COPY
    RES 1,[HL]
    LD HL,[SEARCH_TEXT_END]
    PUSH HL
    POP DE
    INC DE
    LD BC,$001F
    LD [HL],$00
    LDIR
SEARCH_EDIT_COPY:
    LD HL,SCREEN_TEXT
    CALL IS_MOVING_WINDOW
    JR Z,SEARCH_EDIT_COPY_FROM
    LD HL,[WORKSPACE_TOP]
    LD DE,WORKSPACE
    OR A
    SBC HL,DE
    LD DE,WINDOW_TEXT
    ADD HL,DE
SEARCH_EDIT_COPY_FROM:
    LD DE,[SEARCH_TEXT_END]
    LD B,$20
SEARCH_EDIT_COPY_NEXT:
    LD A,[HL]
    LD [DE],A
    INC HL
    INC HL
    INC DE
    DJNZ SEARCH_EDIT_COPY_NEXT
    OR A
    RET
;; Finds the length of a search or replace text of up to 32 characters, dropping the 0s (unused places) at both
;; ends, and moves it to its start.
;; In: HL = where the length goes, DE = the text
;; Out: zero = set when it is empty
TRIM_SEARCH_TEXT:
    LD [FIND_LENGTH_AT],HL
    LD [FIND_START],DE
    EX DE,HL
    LD BC,$001F
    ADD HL,BC
    EX DE,HL
    LD [HL],$20
TRIM_SEARCH_TEXT_END:
    LD A,[DE]
    OR A
    JR Z,TRIM_SEARCH_TEXT_END_NULL
    JR TRIM_SEARCH_TEXT_START
TRIM_SEARCH_TEXT_END_NULL:
    DEC [HL]
    RET Z
    DEC DE
    JR TRIM_SEARCH_TEXT_END
TRIM_SEARCH_TEXT_START:
    LD C,$00
    LD DE,[FIND_START]
TRIM_SEARCH_TEXT_START_NEXT:
    LD A,[DE]
    OR A
    JR Z,TRIM_SEARCH_TEXT_START_NULL
    JR TRIM_SEARCH_TEXT_SHIFT
TRIM_SEARCH_TEXT_START_NULL:
    DEC [HL]
    RET Z
    INC C
    INC DE
    JR TRIM_SEARCH_TEXT_START_NEXT
TRIM_SEARCH_TEXT_SHIFT:
    INC C
    DEC C
    JR Z,TRIM_SEARCH_TEXT_DONE
    LD B,$00
    LD HL,[FIND_START]
    PUSH HL
    ADD HL,BC
    POP DE
    LD BC,[FIND_LENGTH_AT]
    LD A,[BC]
    LD B,A
TRIM_SEARCH_TEXT_SHIFT_NEXT:
    LD A,[HL]
    LD [DE],A
    LD [HL],$00
    INC DE
    INC HL
    DJNZ TRIM_SEARCH_TEXT_SHIFT_NEXT
TRIM_SEARCH_TEXT_DONE:
    LD A,$01
    OR A
    RET
;; Looks for a text in the text from the cursor on, screen by screen.
;; In: HL = the address of its length, DE = the text
;; Out: carry = set when not found
FIND_TEXT:
    LD [FIND_START],DE
    LD [FIND_NEXT_CHARACTER],DE
    LD [FIND_LENGTH_AT],HL
    CALL PREPARE_WINDOW_SEARCH
    CALL IS_MOVING_WINDOW
    CALL NZ,FIND_FIRST_ROW
    XOR A
    LD [FIND_MATCHED],A
    CALL CURSOR_CELL
    INC HL
    EX DE,HL
FIND_TEXT_NEXT:
    PUSH DE
    CALL READ_INPUT
    POP DE
    CP $1B
    JP Z,FIND_TEXT_NONE
    LD A,[DE]
    OR A
    JP Z,FIND_TEXT_LINE_END
    CP $01
    JP Z,FIND_TEXT_STEP
    CP $0C
    JR NZ,FIND_TEXT_COMPARE
    LD HL,SEARCH_FLAGS
    SET 2,[HL]
    CALL IS_MOVING_WINDOW
    JP Z,FIND_TEXT_NEXT_SCREEN
    JP FIND_TEXT_NEXT_LINE
FIND_TEXT_COMPARE:
    AND $7F
    RES 5,A
    LD HL,[FIND_NEXT_CHARACTER]
    LD B,[HL]
    RES 5,B
    CP B
    JP NZ,FIND_TEXT_MISMATCH
    INC HL
    LD [FIND_NEXT_CHARACTER],HL
    LD A,[FIND_MATCHED]
    OR A
    JR NZ,FIND_TEXT_MATCHED
    CALL SAVE_CURSOR
    DEC DE
    LD A,[DE]
    SET 4,A
    LD [DE],A
    INC DE
FIND_TEXT_MATCHED:
    LD HL,FIND_MATCHED
    INC [HL]
    LD BC,[FIND_LENGTH_AT]
    LD A,[BC]
    CP [HL]
    JP Z,FIND_TEXT_FOUND
FIND_TEXT_STEP:
    CALL IS_MOVING_WINDOW
    JR NZ,FIND_TEXT_STEP_WINDOW
    LD HL,CURSOR_LINE_COLUMN
    INC [HL]
    LD A,$23
    CP [HL]
    JR NC,FIND_TEXT_STEP_COLUMN
    LD [HL],$00
    LD BC,CURSOR_ROW
    LD A,[BC]
    INC A
    CP $03
    JR Z,FIND_TEXT_NEXT_SCREEN
    LD [BC],A
FIND_TEXT_STEP_COLUMN:
    LD HL,CURSOR_COLUMN
    INC [HL]
    JR FIND_TEXT_STEP_CELL
FIND_TEXT_STEP_WINDOW:
    LD HL,CURSOR_COLUMN
    INC [HL]
    LD A,[RIGHT_MARGIN]
    CP [HL]
    JR NC,FIND_TEXT_STEP_SAME_LINE
    LD A,[LEFT_MARGIN]
    LD [CURSOR_COLUMN],A
    CP $2C
    JR C,FIND_TEXT_STEP_LINE_START
    LD A,$50
    SUB $24
    LD B,A
    LD A,[LEFT_MARGIN]
    SUB B
    LD [CURSOR_LINE_COLUMN],A
    JP FIND_TEXT_STEP_ROW
FIND_TEXT_STEP_LINE_START:
    XOR A
    LD [CURSOR_LINE_COLUMN],A
FIND_TEXT_STEP_ROW:
    LD HL,CURSOR_ROW
    INC [HL]
    JR FIND_TEXT_NEXT_LINE
FIND_TEXT_STEP_SAME_LINE:
    LD HL,CURSOR_LINE_COLUMN
    INC [HL]
    LD A,$23
    CP [HL]
    JR NC,FIND_TEXT_STEP_CELL
    LD [HL],$23
FIND_TEXT_STEP_CELL:
    INC DE
    INC DE
    JR FIND_TEXT_AGAIN
FIND_TEXT_LINE_END:
    CALL IS_MOVING_WINDOW
    JR NZ,FIND_TEXT_STEP
FIND_TEXT_NEXT_SCREEN:
    CALL NEXT_SCREEN_LINE
    JR C,FIND_TEXT_NONE
    CALL NEXT_PAGE_LINE
    LD DE,SCREEN_TEXT
    JR FIND_TEXT_AGAIN
FIND_TEXT_NEXT_LINE:
    LD A,[CURSOR_ROW]
    CP $14
    JP C,FIND_TEXT_NEXT_ROW
    LD A,$13
    LD [CURSOR_ROW],A
    CALL NEXT_SCREEN_LINE
    JR C,FIND_TEXT_NONE
    CALL NEXT_PAGE_LINE
    LD DE,[FIND_ROW]
    JR FIND_TEXT_AGAIN
FIND_TEXT_NEXT_ROW:
    LD HL,[FIND_ROW]
    LD BC,$00A0
    ADD HL,BC
    LD [FIND_ROW],HL
    LD A,[HL]
    OR A
    JR Z,FIND_TEXT_NONE
    EX DE,HL
    PUSH DE
    CALL NEXT_PAGE_LINE
    POP DE
FIND_TEXT_AGAIN:
    JP FIND_TEXT_NEXT
FIND_TEXT_NONE:
    LD HL,SEARCH_FLAGS
    RES 2,[HL]
    CALL IS_MOVING_WINDOW
    CALL NZ,SCROLL_TO_CURSOR
    CALL REDRAW_VIEW
    SCF
    RET
FIND_TEXT_MISMATCH:
    LD HL,FIND_MATCHED
    LD A,[HL]
    LD [HL],$00
    LD HL,[FIND_START]
    LD [FIND_NEXT_CHARACTER],HL
    OR A
    JR NZ,FIND_TEXT_AGAIN
    JP FIND_TEXT_STEP
FIND_TEXT_FOUND:
    CALL IS_MOVING_WINDOW
    CALL NZ,SCROLL_TO_CURSOR
    CALL CURSOR_CELL
    INC HL
    INC HL
    LD [FOUND_AT],HL
    CALL RESTORE_SAVED_CURSOR
    CALL IS_MOVING_WINDOW
    CALL NZ,SCROLL_TO_CURSOR
    CALL CURSOR_CELL
    BIT 4,[HL]
    RES 4,[HL]
    JR NZ,FIND_TEXT_DONE
    CALL PAGE_LINE_UP
    CALL IS_MOVING_WINDOW
    JR Z,FIND_TEXT_FOUND_SCROLL
    LD HL,CURSOR_ROW
    DEC [HL]
    JR FIND_TEXT_DONE
FIND_TEXT_FOUND_SCROLL:
    CALL BACK_LINE
    LD HL,SEARCH_FLAGS
    SET 6,[HL]
FIND_TEXT_DONE:
    OR A
    RET
;; Goes back to where the search started and looks for the search text from there.
FIND_FIRST:
    CALL RESTORE_MARGINS
    CALL RESTORE_SAVED_CURSOR
    LD HL,[SEARCH_SAVED_TOP]
    LD [WORKSPACE_TOP],HL
    CALL RESTORE_SCREEN_LINES
    LD DE,SEARCH_TEXT
    LD HL,SEARCH_LENGTH
    JP FIND_TEXT
;; Saves WORKSPACE_TOP before a search, then empties the screen line (the last row in the moving window) and puts
;; the cursor at its start.
CLEAR_SCREEN_FOR_SEARCH:
    LD HL,[WORKSPACE_TOP]
    LD [SEARCH_SAVED_TOP],HL
    CALL IS_MOVING_WINDOW
    JR NZ,CLEAR_SCREEN_FOR_SEARCH_WINDOW
    LD DE,SCREEN_TEXT
    LD HL,SCREEN_LINE_FLAGS
    LD [HL],$00
    LD BC,$00D7
    LDIR
    CALL DRAW_SCREEN_LINES
    XOR A
    LD [CURSOR_LINE_COLUMN],A
    LD [CURSOR_ROW],A
    CALL PLACE_CURSOR
    RET
CLEAR_SCREEN_FOR_SEARCH_WINDOW:
    LD HL,WINDOW_FLAGS
    LD DE,WINDOW_TEXT
    LD BC,$009F
    LD [HL],$00
    LDIR
    LD A,$13
    LD [CURSOR_ROW],A
    XOR A
    LD [CURSOR_LINE_COLUMN],A
    CALL PLACE_CURSOR
    JP DRAW_PAGE_VIEW
;; Puts "SEARCH FOR: " and the search text in capitals in HEADING_TEXT.
;; Out: DE = the heading's end
COPY_SEARCH_HEADING:
    LD HL,SEARCH_HEADING
    LD DE,HEADING_TEXT
    LD BC,$000D
    LDIR
    LD HL,SEARCH_TEXT
    LD DE,HEADING_TEXT + $0D
    LD B,$20
    JP COPY_UPPER_CASE
;; Finds where the moving window's search starts, from the cursor's row.
FIND_FIRST_ROW:
    LD A,[CURSOR_ROW]
    LD B,A
    LD HL,$0000
    LD E,$A0
    LD D,L
    LD C,D
    OR A
    JR Z,FIND_FIRST_ROW_COLUMN
FIND_FIRST_ROW_NEXT:
    ADD HL,DE
    DJNZ FIND_FIRST_ROW_NEXT
FIND_FIRST_ROW_COLUMN:
    INC HL
    LD A,[LEFT_MARGIN]
    SLA A
    LD B,C
    LD C,A
    ADD HL,BC
    LD DE,WORKSPACE
    ADD HL,DE
    LD [FIND_ROW],HL
    RET
;; Widens the margins to the whole line for a search, saving them.
WIDEN_MARGINS:
    LD HL,LEFT_MARGIN
    LD A,[LEFT_MARGIN]
    LD [SEARCH_SAVED_LEFT],A
    LD [HL],$00
    LD HL,RIGHT_MARGIN
    LD A,[RIGHT_MARGIN]
    LD [SEARCH_SAVED_RIGHT],A
    LD [HL],$6F
    RET
;; Puts back the margins WIDEN_MARGINS saved.
RESTORE_MARGINS:
    LD A,[SEARCH_SAVED_LEFT]
    LD [LEFT_MARGIN],A
    LD A,[SEARCH_SAVED_RIGHT]
    LD [RIGHT_MARGIN],A
    RET
;; Saves the screen line's three rows, or the moving window's last row.
SAVE_SCREEN_LINES:
    CALL IS_MOVING_WINDOW
    JP NZ,SAVE_SCREEN_LINES_WINDOW
    LD DE,SAVED_SCREEN_LINES
    LD HL,SCREEN_LINE_FLAGS
    LD BC,$00D8
    LDIR
    RET
SAVE_SCREEN_LINES_WINDOW:
    LD DE,SAVED_WINDOW_LINES
    LD HL,WINDOW_FLAGS
    LD BC,$00A0
    LDIR
    RET
;; Puts back the rows SAVE_SCREEN_LINES saved.
RESTORE_SCREEN_LINES:
    CALL IS_MOVING_WINDOW
    JP NZ,RESTORE_SCREEN_LINES_WINDOW
    LD DE,SCREEN_LINE_FLAGS
    LD HL,SAVED_SCREEN_LINES
    LD BC,$00D8
    LDIR
    JR RESTORE_SCREEN_LINES_DONE
RESTORE_SCREEN_LINES_WINDOW:
    LD DE,WINDOW_FLAGS
    LD HL,SAVED_WINDOW_LINES
    LD BC,$00A0
    LDIR
RESTORE_SCREEN_LINES_DONE:
    JP REDRAW_VIEW
;; Scrolls the moving window so the cursor is in view.
SCROLL_TO_CURSOR:
    LD BC,CURSOR_COLUMN
    LD A,[CURSOR_LINE_COLUMN]
    CP $23
    JR NC,SCROLL_TO_CURSOR_END
    LD A,[LEFT_MARGIN]
    LD D,A
    LD A,[BC]
    SUB D
    CP $24
    JR C,SCROLL_TO_CURSOR_LINE
    LD HL,[SEARCH_SAVED_TOP]
    JR SCROLL_TO_CURSOR_STORE
SCROLL_TO_CURSOR_LINE:
    LD A,[CURSOR_LINE_COLUMN]
    LD D,A
    LD A,[BC]
    SUB D
    JR SCROLL_TO_CURSOR_SET
SCROLL_TO_CURSOR_END:
    LD A,[BC]
    SUB $23
SCROLL_TO_CURSOR_SET:
    SLA A
    LD E,A
    LD D,$00
    LD HL,WORKSPACE
    ADD HL,DE
SCROLL_TO_CURSOR_STORE:
    LD [WORKSPACE_TOP],HL
    RET
;; Moves the page line down a line, or to the top margin after a page end (SEARCH_FLAGS bit 2).
NEXT_PAGE_LINE:
    LD HL,SEARCH_FLAGS
    BIT 2,[HL]
    RES 2,[HL]
    JP Z,PAGE_LINE_DOWN
    JP PAGE_LINE_TOP
;; Moves the cursor back to the match the search marked (cell bit 5).
BACK_TO_MATCH:
    CALL CURSOR_CELL
    DEC HL
    DEC HL
    BIT 5,[HL]
    RES 5,[HL]
    RET NZ
    CALL BACK_ONE_LINE
    CALL CURSOR_CELL
    DEC HL
    DEC HL
    BIT 5,[HL]
    RES 5,[HL]
    RET NZ
;; Moves back a line of text and the page line with it.
BACK_ONE_LINE:
    CALL BACK_LINE
    JP PAGE_LINE_UP
;; In the moving window, clears what is outside the margins and after each Return before a search.
PREPARE_WINDOW_SEARCH:
    CALL IS_MOVING_WINDOW
    RET Z
    CALL CLEAR_OUTSIDE_MARGINS
    JP CLEAR_AFTER_RETURNS
SEARCH_HEADING:
    .byte " SEARCH FOR: "
TEXT_START_SEARCH:
    .byte " START", $0D, " SEARCH", ETX
TEXT_SEARCH_COMPLETE:
    .byte $0D, "    [SEARCH COMPLETE]", ETX
TEXT_SEARCH_NEXT:
    .byte " SEARCH", $0D, $7F, "NEXT", ETX
TEXT_REPLACE_LABEL:
    .byte " REPLACE", $0D, " ", ETX
TEXT_SEARCH_DONE:
    .byte "  DONE", $0D, " ", ETX
TEXT_NOT_FOUND:
    .byte $0D, "          TEXT NOT FOUND", ETX
;; Draws the screen line's three rows in the page view's rows 17 to 19.
DRAW_SCREEN_LINES:
    LD HL,SCREEN_LINE_FLAGS
    LD B,$11
DRAW_SCREEN_LINES_NEXT:
    CALL DRAW_PAGE_VIEW_ROW
    INC B
    LD A,B
    CP $14
    JP C,DRAW_SCREEN_LINES_NEXT
    RET
;; Moves the left margin's marker to a column of the ruler.
;; In: A = the column
MOVE_LEFT_MARGIN_MARKER:
    LD L,$08
    LD DE,SPRITE_TABLE + 9
    JR MOVE_RULER_MARKER
;; Moves the right margin's marker to a column of the ruler.
;; In: A = the column
MOVE_RIGHT_MARGIN_MARKER:
    LD L,$0C
    LD DE,SPRITE_TABLE + $0D
    JR MOVE_RULER_MARKER
;; Moves the cursor's column marker to a column of the ruler.
;; In: A = the column
MOVE_COLUMN_MARKER:
    LD L,$04
    LD DE,SPRITE_TABLE + 5
    JR MOVE_RULER_MARKER
;; Moves sprite 0, a marker on the ruler, to a column.
;; In: A = the column
MOVE_MARKER_0:
    LD L,$00
    LD DE,SPRITE_TABLE + 1
MOVE_RULER_MARKER:
    LD B,A
    ADD A,A
    ADD A,B
    ADD A,$08
    LD [DE],A
    JP WRITE_SPRITE
;; Moves the bottom margin's marker to a line of the page ruler.
;; In: A = the line
MOVE_BOTTOM_MARGIN_MARKER:
    LD L,$10
    LD DE,SPRITE_TABLE + $10
    JR MOVE_SIDE_MARKER
;; Moves the top margin's marker to a line of the page ruler.
;; In: A = the line
MOVE_TOP_MARGIN_MARKER:
    LD L,$14
    LD DE,SPRITE_TABLE + $14
    JR MOVE_SIDE_MARKER
;; Moves the page line marker to a line of the page ruler, in the screen's colors.
;; In: A = the line
MOVE_PAGE_LINE_MARKER:
    LD L,A
    LD A,[SCREEN_COLOR]
    DEC A
    LD BC,PAGE_LINE_COLORS
    ADD A,C
    LD C,A
    JR NC,MOVE_PAGE_LINE_MARKER_COLOR
    INC B
MOVE_PAGE_LINE_MARKER_COLOR:
    LD A,[BC]
    LD DE,SPRITE_TABLE + $1B
    LD [DE],A
    LD A,L
    LD L,$18
    LD DE,SPRITE_TABLE + $18
MOVE_SIDE_MARKER:
    SRL A
    LD B,A
    SRL A
    LD C,A
    ADD A,A
    ADD A,C
    LD C,A
    LD A,[EDIT_FLAGS]
    LD H,A
    BIT 0,B
    JP Z,MOVE_SIDE_MARKER_BASE
    BIT 7,H
    LD A,$01
    JP Z,MOVE_SIDE_MARKER_HALF
    LD A,$02
MOVE_SIDE_MARKER_HALF:
    ADD A,C
    LD C,A
MOVE_SIDE_MARKER_BASE:
    BIT 7,H
    LD A,$1C
    JP Z,MOVE_SIDE_MARKER_STORE
    LD A,$0E
MOVE_SIDE_MARKER_STORE:
    ADD A,C
    LD [DE],A
    JP WRITE_SPRITE
;; Moves the cursor's sprite.
;; In: B = the column, C = the row
MOVE_CURSOR_SPRITE:
    LD L,$1C
    LD DE,SPRITE_TABLE + $1D
    LD A,B
    ADD A,A
    LD B,A
    ADD A,A
    ADD A,B
    ADD A,$18
    LD [DE],A
    LD DE,SPRITE_TABLE + $1C
    LD A,C
    ADD A,A
    ADD A,A
    ADD A,A
    LD C,A
    LD B,$08
    LD A,C
    ADD A,B
    LD [DE],A
    LD A,[EDIT_FLAGS]
    LD H,A
    BIT 0,A
    LD DE,SPRITE_TABLE + $1F
    LD A,$06
    JR NZ,MOVE_CURSOR_SPRITE_STORE
    BIT 2,H
    LD BC,WINDOW_CURSOR_COLORS
    JR NZ,MOVE_CURSOR_SPRITE_COLOR
    LD BC,CURSOR_COLORS
MOVE_CURSOR_SPRITE_COLOR:
    LD A,[SCREEN_COLOR]
    DEC A
    ADD A,C
    LD C,A
    JR NC,MOVE_CURSOR_SPRITE_COLOR_PAGE
    INC B
MOVE_CURSOR_SPRITE_COLOR_PAGE:
    LD A,[BC]
MOVE_CURSOR_SPRITE_STORE:
    LD [DE],A
    JP WRITE_SPRITE
;; Moves the sprite that marks a directory entry, or hides it.
;; In: A = the entry (bit 0 its column, the rest its row), or $FF to hide it
MOVE_ENTRY_SPRITE:
    LD HL,SPRITE_TABLE + $20
    CP $FF
    JP NZ,MOVE_ENTRY_SPRITE_SHOWN
    LD [HL],$D1
    JP MOVE_ENTRY_SPRITE_WRITE
MOVE_ENTRY_SPRITE_SHOWN:
    LD B,A
    SRL A
    ADD A,$03
    ADD A,A
    ADD A,A
    ADD A,A
    SUB $01
    LD [HL],A
    LD A,$28
    BIT 0,B
    JP Z,MOVE_ENTRY_SPRITE_STORE
    LD A,$80
MOVE_ENTRY_SPRITE_STORE:
    INC HL
    LD [HL],A
MOVE_ENTRY_SPRITE_WRITE:
    LD L,$20
    JP WRITE_SPRITE
;; Writes a sprite's four attribute bytes from SPRITE_TABLE.
;; In: L = the sprite's offset in the table
WRITE_SPRITE:
    LD C,L
    LD H,$00
    LD B,H
    LD DE,$3C00
    ADD HL,DE
    EX DE,HL
    LD HL,SPRITE_TABLE
    ADD HL,BC
    LD BC,$0004
    JP WRITE_VRAM_SAFE
CURSOR_COLORS:
    .byte $0F, $0F, $01, $0F, $0F
WINDOW_CURSOR_COLORS:
    .byte $01, $0F, $07, $01, $01
PAGE_LINE_COLORS:
    .byte $07, $0F, $0F, $0F, $0F
;; Starts the sprites: their attributes and patterns.
INIT_SPRITES:
    LD HL,SPRITE_ATTRIBUTES_START
    LD DE,SPRITE_TABLE
    LD BC,$0024
    LDIR
    LD HL,SPRITE_PATTERNS
    LD DE,$3800
    LD BC,$0048
    CALL WRITE_VRAM_SAFE
    RET
SPRITE_ATTRIBUTES_START:
    .byte $FF, $25, $00, $0A, $FF, $25, $00, $0F, $FF, $25, $00, $06, $FF, $D8, $00, $06
    .byte $7F, $0D, $01, $06, $1D, $0D, $01, $06, $4F, $0D, $02, $0F, $97, $26, $03, $0F
    .byte $D0, $28, $04, $01
SPRITE_PATTERNS:
    .byte $E0, $E0, $E0, $E0, $E0, $E0, $E0, $E0, $DF, $C1, $DF, $00, $00, $00, $00, $00
    .byte $DF, $DF, $DF, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $FC, $FC
    .byte $C0, $E0, $F0, $F8, $F0, $E0, $C0, $00
LINE_SPACING_MENU:
    CALL LABEL_IV
    .word TEXT_UP
    CALL LABEL_V
    .word TEXT_DOWN
    CALL LABEL_VI
    .word TEXT_DONE
    LD A,[LINE_SPACING]
    LD [NEW_LINE_SPACING],A
LINE_SPACING_SHOW:
    CALL SHOW_LINE_SPACING
LINE_SPACING_KEY:
    CALL GET_KEY
    JR C,LINE_SPACING_ESCAPE
    CP $84
    JR NZ,LINE_SPACING_NOT_UP
    LD A,[PAPER_LINES]
    CP $0B
    JR NZ,LINE_SPACING_LEGAL
    LD A,[NEW_LINE_SPACING]
    CP $76
    JR C,LINE_SPACING_UP
    CALL PLAY_ERROR
    JR LINE_SPACING_KEY
LINE_SPACING_LEGAL:
    CALL PLAY_SOUND_16
    LD A,[NEW_LINE_SPACING]
    CP $A8
    JR C,LINE_SPACING_UP
    CALL PLAY_ERROR
    JR LINE_SPACING_KEY
LINE_SPACING_UP:
    INC A
    LD [NEW_LINE_SPACING],A
    JR LINE_SPACING_SHOW
LINE_SPACING_NOT_UP:
    CP $85
    JR NZ,LINE_SPACING_NOT_DOWN
    LD A,[NEW_LINE_SPACING]
    CP $03
    JR NC,LINE_SPACING_DOWN
    CALL PLAY_ERROR
    JR LINE_SPACING_KEY
LINE_SPACING_DOWN:
    DEC A
    LD [NEW_LINE_SPACING],A
    PUSH AF
    CALL PLAY_SOUND_16
    POP AF
    JR LINE_SPACING_SHOW
LINE_SPACING_NOT_DOWN:
    CP $86
    JR Z,LINE_SPACING_DONE
    CALL PLAY_ERROR
    JR LINE_SPACING_KEY
LINE_SPACING_DONE:
    CALL PLAY_ESCAPE
    LD A,[NEW_LINE_SPACING]
    LD [LINE_SPACING],A
    OR A
LINE_SPACING_ESCAPE:
    RET
;; Shows the line spacing's label, with a half for odd values.
;; In: A = the spacing in half lines
SHOW_LINE_SPACING:
    SRL A
    JR NC,SHOW_LINE_SPACING_WHOLE
    LD HL,TEXT_LINE_SPACE_HALF
    JR SHOW_LINE_SPACING_DRAW
SHOW_LINE_SPACING_WHOLE:
    LD HL,TEXT_LINE_SPACE
SHOW_LINE_SPACING_DRAW:
    LD B,A
    LD A,$83
    JP SHOW_NUMBER_LABEL_COPY
TEXT_STORE_HI_LITE:
    .byte $7F, "STORE", $0D, " HI-LITE", ETX
TEXT_STORE_SCREEN:
    .byte $7F, "STORE", $0D, " SCREEN", ETX
TEXT_STORE_WORKSPACE:
    .byte $7F, "STORE", $0D, "WK-SPACE", ETX
TEXT_GET:
    .byte $7F, " GET", ETX
TEXT_GET_SELECT_DRIVE:
    .byte " GET", $0D, " SELECT DRIVE", ETX
TEXT_STORE_SELECT_DRIVE:
    .byte " STORE", $0D, " SELECT DRIVE", ETX
TEXT_DRIVE_A:
    .byte " DRIVE A", ETX
TEXT_DRIVE_B:
    .byte " DRIVE B", ETX
TEXT_DRIVE_C:
    .byte " DRIVE C", ETX
TEXT_INSERT_TAPE_OR_DISK:
    .byte " PLEASE INSERT", $0D, " TAPE OR DISK", ETX
TEXT_GET_FILE:
    .byte $7F, " GET", $0D, $7F, " FILE", ETX
TEXT_SELECT_DRIVE:
    .byte " SELECT", $0D, "  DRIVE", ETX
TEXT_BACKUP_FILE_DIRECTORY:
    .byte " BACKUP", $0D, "FILE DIR.", ETX
TEXT_FILE_DIRECTORY_LABEL:
    .byte "  FILE", $0D, $7F, " DIR.", ETX
TEXT_FINAL_DELETE_LABEL:
    .byte " FINAL", $0D, " DELETE", ETX
TEXT_GETTING_DIRECTORY:
    .byte " ONE MOMENT-", $0D, " GETTING DIRECTORY", ETX
TEXT_GETTING_FILE:
    .byte " ONE MOMENT-", $0D, " GETTING FILE", ETX
TEXT_STORING_FILE:
    .byte " ONE MOMENT-", $0D, " STORING FILE", ETX
TEXT_CANNOT_EDIT:
    .byte " THIS FILE CANNOT BE", $0D, " EDITED-PRESS ESCAPE", $0D, " TO SELECT ANOTHER FILE", ETX
TEXT_NEW_FILE_DRIVE_A:
    .byte " FOR NEW FILE", $0D, " TYPE FILE NAME", $0D, " (DRIVE A)", ETX
TEXT_NEW_FILE_DRIVE_B:
    .byte " FOR NEW FILE", $0D, " TYPE FILE NAME", $0D, " (DRIVE B)", ETX
TEXT_NEW_FILE_DRIVE_C:
    .byte " FOR NEW FILE", $0D, " TYPE FILE NAME", $0D, " (DRIVE C)", ETX
TEXT_DELETE_FILE_SURE:
    .byte " DELETE FILE: ARE YOU SURE?", ETX
TEXT_DELETING_FILE:
    .byte " ONE MOMENT-", $0D, " DELETING FILE", ETX
TEXT_SELECT_FILE_DRIVE_A:
    .byte " SELECT FILE FROM", $0D, " DRIVE A", $0D, " USE ARROW KEYS", ETX
TEXT_SELECT_FILE_DRIVE_B:
    .byte " SELECT FILE FROM", $0D, " DRIVE B", $0D, " USE ARROW KEYS", ETX
TEXT_SELECT_FILE_DRIVE_C:
    .byte " SELECT FILE FROM", $0D, " DRIVE C", $0D, " USE ARROW KEYS", ETX
TEXT_NEW_FILE_TYPE_NAME:
    .byte " NEW FILE", $0D, " PLEASE TYPE", $0D, " NAME OF FILE", ETX
TEXT_NOT_ENOUGH_ROOM:
    .byte " NOT ENOUGH ROOM", $0D, " IN WORKSPACE", $0D, " FOR ENTIRE FILE", ETX
TEXT_CANNOT_ACCESS:
    .byte " CANNOT ACCESS THIS", $0D, " FILE", ETX
TEXT_CANNOT_WRITE:
    .byte " CANNOT WRITE TO", $0D, " THIS FILE", ETX
TEXT_CANNOT_READ:
    .byte " CANNOT READ FROM", $0D, " THIS FILE", ETX
TEXT_RESTORING_FILES:
    .byte " ONE MOMENT-", $0D, " RESTORING FILES", ETX
TEXT_NO_ROOM:
    .byte " NO ROOM FOR FILE", $0D, " USE ANOTHER TAPE", $0D, " OR DISK", ETX
TEXT_FILE_EXISTS:
    .byte " THIS FILE ALREADY EXISTS", $0D, " USE ANOTHER NAME", ETX
TEXT_NO_TEXT_TO_SAVE:
    .byte " NO TEXT TO SAVE-", $0D, " ENTER TEXT BEFORE", $0D, " STORING", ETX
;; The STORE/GET key's handler: stores the hi-lited text, the screen or the workspace, or gets a file.
STORE_GET:
    CALL PLAY_SOUND_13
    SUB A
    LD [STORE_GET_STATE],A
    LD [GETTING],A
    LD [STORE_GET_CANCELLED],A
    LD [STORING_SCREEN],A
    LD [DIRECTORY_PAGED],A
    LD [STORE_NEW_NAME],A
    LD HL,[WORKSPACE_TOP]
    LD [STORE_GET_SAVED_TOP],HL
    LD HL,WORKSPACE
    LD [WORKSPACE_TOP],HL
    CALL HEADING_II
    .word TEXT_NO_LABEL
    CALL LABEL_III
    .word TEXT_STORE_HI_LITE
    CALL LABEL_IV
    .word TEXT_STORE_SCREEN
    CALL LABEL_V
    .word TEXT_STORE_WORKSPACE
    CALL LABEL_VI
    .word TEXT_GET
STORE_GET_KEY:
    CALL GET_KEY
    JR C,STORE_GET_ESCAPE
    PUSH AF
    CALL PLAY_SOUND_16
    POP AF
    CP $83
    JP Z,STORE_HI_LITE
    CP $84
    JP Z,STORE_SCREEN
    CP $85
    JP Z,STORE_WORKSPACE
    CP $86
    JP Z,GET_FILE
    CALL PLAY_ERROR
    JR STORE_GET_KEY
STORE_GET_ESCAPE:
    JP RESTORE_WORKSPACE_TOP
;; Puts back the WORKSPACE_TOP that STORE or GET saved.
RESTORE_WORKSPACE_TOP:
    LD HL,[STORE_GET_SAVED_TOP]
    LD [WORKSPACE_TOP],HL
    RET
STORE_SCREEN:
    CALL PUT_SCREEN_LINES
    LD HL,TEXT_STORE_SELECT_DRIVE
    CALL SELECT_DRIVE
    CALL PLAY_SOUND_16
    LD HL,TEXT_STORE_SCREEN
    CALL CHOOSE_FILE
    LD A,[STORE_GET_CANCELLED]
    AND A
    JP NZ,STORE_GET_CANCEL
    CALL PLAY_SOUND_16
    CALL RESTORE_WORKSPACE_TOP
    CALL REBUILD_SCREEN
    CALL BACK_TO_SCREEN_START
    JP Z,STORE_NO_TEXT
    LD A,$01
    LD [STORING_SCREEN],A
    JP STORE_FILE
STORE_HI_LITE:
    LD A,$01
    LD [STORING_HI_LITE],A
    LD HL,TEXT_STORE_HI_LITE
    LD [STORE_LABEL],HL
    JP STORE_TEXT
STORE_WORKSPACE:
    LD A,$00
    LD [STORING_HI_LITE],A
    LD HL,TEXT_STORE_WORKSPACE
    LD [STORE_LABEL],HL
    JP STORE_TEXT
STORE_TEXT:
    CALL PUT_SCREEN_LINES
    LD HL,TEXT_STORE_SELECT_DRIVE
    CALL SELECT_DRIVE
    CALL PLAY_SOUND_16
    LD HL,[STORE_LABEL]
    CALL CHOOSE_FILE
    LD A,[STORE_GET_CANCELLED]
    AND A
    JP NZ,STORE_GET_CANCEL
    CALL PLAY_SOUND_16
    CALL RESTORE_WORKSPACE_TOP
    CALL REBUILD_SCREEN
    LD A,[STORING_HI_LITE]
    CALL BACK_TO_TEXT_START
    JP Z,STORE_NO_TEXT
STORE_FILE:
    LD BC,$0000
    LD [FILE_BYTES],BC
    CALL HEADING_II
    .word TEXT_STORING_FILE
    CALL OPEN_CHOSEN_FILE
    JR C,STORE_FILE_CLOSE
    LD A,[FILE_TYPE]
    CP $48
    JR NZ,STORE_FILE_NEXT
    CALL STORE_LAYOUT
    JR NC,STORE_FILE_NEXT
    JR STORE_FILE_END
STORE_FILE_NEXT:
    LD A,[STORING_SCREEN]
    AND A
    JR Z,STORE_FILE_WORKSPACE
    CALL NEXT_LINE_CHAR
    JR Z,STORE_FILE_FLUSH
    JR STORE_FILE_CHARACTER
STORE_FILE_WORKSPACE:
    CALL NEXT_TEXT_CHAR
    JR Z,STORE_FILE_FLUSH
    LD B,A
    LD A,[STORING_HI_LITE]
    AND A
    LD A,B
    JR Z,STORE_FILE_CHARACTER
    BIT 7,A
    JR NZ,STORE_FILE_HI_LITED
    LD A,$20
    JR STORE_FILE_CHARACTER
STORE_FILE_HI_LITED:
    RES 7,A
STORE_FILE_CHARACTER:
    AND A
    JR Z,STORE_FILE_NEXT
    CALL STORE_BYTE
    JR NC,STORE_FILE_NEXT
STORE_FILE_LAST:
    CALL SHOW_CANNOT_WRITE
STORE_FILE_END:
    CALL UNDO_STORE
STORE_FILE_CLOSE:
    LD A,[FILE_NUMBER]
    CALL _CLOSE_FILE
STORE_FILE_SKIP:
    LD A,[STORING_SCREEN]
    AND A
    JR Z,STORE_FILE_SKIP_WORKSPACE
    CALL NEXT_LINE_CHAR
    JR STORE_FILE_SKIP_NEXT
STORE_FILE_SKIP_WORKSPACE:
    CALL NEXT_TEXT_CHAR
STORE_FILE_SKIP_NEXT:
    JR NZ,STORE_FILE_SKIP
    JR STORE_GET_DONE
STORE_GET_CANCEL:
    CALL REBUILD_SCREEN
    JR STORE_GET_DONE
STORE_FINISH:
    CALL FINISH_STORE
STORE_GET_DONE:
    CALL RESTORE_WORKSPACE_TOP
STORE_GET_FINISH:
    CALL RESTORE_CURSOR_SPRITE
    CALL REDRAW_TEXT
    CALL PLAY_ESCAPE
    RET
STORE_NO_TEXT:
    LD HL,TEXT_NO_TEXT_TO_SAVE
    CALL SHOW_ERROR
    JR STORE_GET_FINISH
STORE_FILE_FLUSH:
    LD BC,[FILE_BYTES]
    LD A,B
    OR C
    JR Z,STORE_FINISH
    LD BC,[FILE_BYTES]
    CALL WRITE_FILE_BUFFER
    JR C,STORE_FILE_LAST
    JR STORE_FINISH
;; Adds a byte to the file buffer, writing the buffer when it holds 8K.
;; In: A = the byte
;; Out: carry = set if writing failed
STORE_BYTE:
    LD HL,FILE_BUFFER
    LD BC,[FILE_BYTES]
    ADD HL,BC
    LD [HL],A
    INC BC
    LD HL,$2000
    AND A
    SBC HL,BC
    JR Z,STORE_BYTE_FULL
    LD [FILE_BYTES],BC
    AND A
    RET
STORE_BYTE_FULL:
    LD BC,$2000
;; Writes the file buffer to the open file and empties it.
;; Out: carry = set if writing failed
WRITE_FILE_BUFFER:
    LD HL,FILE_BUFFER
    LD A,[FILE_NUMBER]
    CALL _WRITE_FILE
    JR NZ,WRITE_FILE_BUFFER_FAILED
    LD BC,$0000
    LD [FILE_BYTES],BC
    AND A
    RET
WRITE_FILE_BUFFER_FAILED:
    SCF
    RET
;; GET: reads a file chosen from the directory into the workspace.
GET_FILE:
    LD A,[SCREEN_COLOR]
    LD [GET_SAVED_COLOR],A
    CALL PUT_SCREEN_LINES
GET_FILE_AGAIN:
    LD A,$01
    LD [GETTING],A
    LD HL,TEXT_GET_SELECT_DRIVE
    CALL SELECT_DRIVE
    CALL PLAY_SOUND_16
    LD HL,TEXT_GET_FILE
    CALL CHOOSE_FILE
    LD A,[STORE_GET_CANCELLED]
    AND A
    JP NZ,GET_FILE_CANCEL
    CALL PLAY_SOUND_16
    CALL GET_FILE_CLEAR
    CALL REBUILD_SCREEN
    CALL SHOW_GETTING_FILE
    CALL OPEN_CHOSEN_FILE
    JP C,GET_FILE_OPEN_FAILED
    LD A,[FILE_TYPE]
    CP $48
    JR NZ,GET_FILE_OPEN
    CALL GET_LAYOUT
    JP C,GET_FILE_LAYOUT_FAILED
GET_FILE_OPEN:
    CALL PUT_SCREEN_AND_MARKER
    JP C,GET_FILE_LAYOUT_FAILED
    LD HL,FILE_NAME
    LD DE,DOCUMENT_NAME
    LD BC,$000C
    LDIR
    CALL SHOW_GETTING_FILE
GET_FILE_READ:
    LD A,[FILE_NUMBER]
    LD HL,FILE_BUFFER
    LD BC,$2000
    CALL _READ_FILE
    JR Z,GET_FILE_READ_MORE
    CP $0A
    JR NZ,GET_FILE_READ_ERROR
    CALL PUT_BUFFER_BEFORE
    JR C,GET_FILE_FULL
    JR GET_FILE_END
GET_FILE_READ_ERROR:
    JR GET_FILE_FAILED
GET_FILE_READ_MORE:
    CALL PUT_BUFFER_BEFORE
    JR C,GET_FILE_FULL
    JR GET_FILE_READ
GET_FILE_FAILED:
    CALL SHOW_CANNOT_READ
    JR GET_FILE_ADD_RETURN
GET_FILE_END:
    LD A,[FILE_TYPE]
    CP $41
    JR NZ,GET_FILE_SHOW
GET_FILE_ADD_RETURN:
    LD A,$0D
    LD [FILE_BUFFER],A
    LD BC,$0001
    CALL PUT_BUFFER_BEFORE
    JR NC,GET_FILE_SHOW
GET_FILE_FULL:
    CALL SHOW_NOT_ENOUGH_ROOM
    CALL TAKE_BEFORE
    CP $FF
    JR Z,GET_FILE_CLOSE
    LD A,$0D
    LD [FILE_BUFFER],A
    LD BC,$0001
    CALL PUT_BUFFER_BEFORE
GET_FILE_SHOW:
    CALL BACK_TO_MARKER
GET_FILE_CLOSE:
    LD A,[FILE_NUMBER]
    CALL _CLOSE_FILE
    CALL PLAY_ESCAPE
    RET
;; Leaves the directory: puts back WORKSPACE_TOP, the colors and the cursor, empties the workspace and draws the
;; screen again.
GET_FILE_CLEAR:
    LD A,$FF
    CALL MOVE_ENTRY_SPRITE
    CALL RESTORE_WORKSPACE_TOP
    LD A,[GET_SAVED_COLOR]
    LD [SCREEN_COLOR],A
    CALL RESTORE_CURSOR_SPRITE
    CALL CLEAR_WORKSPACE
    JP REDRAW_ALL
GET_FILE_LAYOUT_FAILED:
    CALL RESTORE_FILE_TYPE
    JR GET_FILE_CLOSE
GET_FILE_OPEN_FAILED:
    CALL RESTORE_FILE_TYPE
    JR GET_FILE_CLOSE
GET_FILE_CANCEL:
    CALL GET_FILE_CLEAR
    JP REBUILD_SCREEN
;; Says there is not enough room in the workspace for the whole file, and waits for Escape.
SHOW_NOT_ENOUGH_ROOM:
    CALL HEADING_III
    .word TEXT_NOT_ENOUGH_ROOM
    JP WAIT_FOR_ESCAPE
;; Puts back the FILE_TYPE that was saved.
RESTORE_FILE_TYPE:
    LD A,[SAVED_FILE_TYPE]
    LD [FILE_TYPE],A
    RET
;; Shows ONE MOMENT- GETTING FILE.
SHOW_GETTING_FILE:
    CALL CLEAR_LABELS
    CALL HEADING_III
    .word TEXT_GETTING_FILE
    RET
;; Asks which drive to use, offering the drives that answer.
;; In: HL = the heading
SELECT_DRIVE:
    LD [DRIVE_HEADING],HL
    CALL CLEAR_LABELS
    CALL CLEAR_DRIVE_KEYS
SELECT_DRIVE_CHECK_TAPE:
    LD B,$00
    LD A,$08
    CALL _REQUEST_STATUS
    JR NZ,SELECT_DRIVE_CHECK_DISK
    LD A,$08
    CALL _FIND_DCB
    LD A,[IY+$14]
    PUSH AF
    AND $0F
    CP $03
    JR NC,SELECT_DRIVE_CHECK_TAPE_2
    LD A,$83
    LD [DRIVE_A_KEY],A
    INC B
    CALL LABEL_III
    .word TEXT_DRIVE_A
SELECT_DRIVE_CHECK_TAPE_2:
    POP AF
    SRL A
    SRL A
    SRL A
    SRL A
    AND $0F
    CP $03
    JR NC,SELECT_DRIVE_CHECK_DISK
    LD A,$84
    LD [DRIVE_B_KEY],A
    INC B
    CALL LABEL_IV
    .word TEXT_DRIVE_B
SELECT_DRIVE_CHECK_DISK:
    LD A,$04
    CALL _REQUEST_STATUS
    JR NZ,SELECT_DRIVE_FOUND
    LD A,$04
    CALL _FIND_DCB
    LD A,[IY+$14]
    AND $0F
    CP $03
    JR NC,SELECT_DRIVE_FOUND
    LD A,$85
    LD [DRIVE_C_KEY],A
    INC B
    CALL LABEL_V
    .word TEXT_DRIVE_C
SELECT_DRIVE_FOUND:
    LD A,B
    AND A
    JP NZ,SELECT_DRIVE_ASK
    CALL HEADING_II
    .word TEXT_INSERT_TAPE_OR_DISK
    LD A,$5A
    CALL WAIT_TICKS
    JP C,STORE_GET_ESCAPE_KEY
    CALL HEADING_II
    .word TEXT_NO_LABEL
    LD A,$5A
    CALL WAIT_TICKS
    JP C,STORE_GET_ESCAPE_KEY
    JP SELECT_DRIVE_CHECK_TAPE
SELECT_DRIVE_ASK:
    LD HL,[DRIVE_HEADING]
    LD A,$82
    CALL DRAW_HEADING
SELECT_DRIVE_KEY:
    CALL GET_KEY
    JP C,STORE_GET_ESCAPE_KEY
    CALL IS_DRIVE_KEY
    RET C
    CALL PLAY_ERROR
    JR SELECT_DRIVE_KEY
;; Lets the user choose a file: from the directory with the arrow keys for GET, or by typing a name for STORE.
;; In: HL = smart key VI's label
CHOOSE_FILE:
    LD [CHOOSE_LABEL],HL
    LD A,[STORE_GET_CANCELLED]
    AND A
    RET NZ
    CALL CLEAR_LABELS
    LD HL,SCREEN_LINE_FLAGS
    CALL CLEAR_SCREEN_LINE
    LD A,[GETTING]
    AND A
    JR Z,CHOOSE_FILE_NAME
    CALL HEADING_III
    .word TEXT_GETTING_DIRECTORY
    CALL SHOW_DIRECTORY
    LD A,[STORE_GET_CANCELLED]
    AND A
    RET NZ
    LD HL,[DIRECTORY_HEADING]
    LD A,$83
    CALL DRAW_HEADING
    CALL LABEL_IV
    .word TEXT_SELECT_DRIVE
    LD HL,TEXT_BACKUP_FILE_DIRECTORY
    LD A,[STORE_GET_STATE]
    AND A
    JR Z,CHOOSE_FILE_LABELS
    LD HL,TEXT_FILE_DIRECTORY_LABEL
CHOOSE_FILE_LABELS:
    LD A,$05
    CALL DRAW_SMART_KEY_LABEL
    LD A,$06
    LD HL,[CHOOSE_LABEL]
    CALL DRAW_SMART_KEY_LABEL
    JR CHOOSE_FILE_START
CHOOSE_FILE_NAME:
    LD B,$00
    LD C,$11
    LD [CHOOSE_CELL],BC
    CALL MOVE_CURSOR_SPRITE
    LD HL,SCREEN_LINE_FLAGS
    CALL CLEAR_SCREEN_LINE
    CALL DRAW_SCREEN_LINES
    LD HL,[NAME_HEADING]
    LD A,$82
    CALL DRAW_HEADING
    LD B,$00
    LD C,$EF
    LD A,[CURRENT_DEVICE]
    CP $08
    JR Z,CHOOSE_FILE_NOT_A
    LD A,[DRIVE_A_KEY]
    CP C
    JR Z,CHOOSE_FILE_NOT_A
    LD A,$83
    LD [DRIVE_A_KEY],A
    INC B
    CALL LABEL_III
    .word TEXT_DRIVE_A
CHOOSE_FILE_NOT_A:
    LD A,[CURRENT_DEVICE]
    CP $18
    JR Z,CHOOSE_FILE_NOT_B
    LD A,[DRIVE_B_KEY]
    CP C
    JR Z,CHOOSE_FILE_NOT_B
    LD A,$84
    LD [DRIVE_B_KEY],A
    INC B
    CALL LABEL_IV
    .word TEXT_DRIVE_B
CHOOSE_FILE_NOT_B:
    LD A,[CURRENT_DEVICE]
    CP $04
    JR Z,CHOOSE_FILE_START
    LD A,[DRIVE_C_KEY]
    CP C
    JR Z,CHOOSE_FILE_START
    LD A,$85
    LD [DRIVE_C_KEY],A
    INC B
    CALL LABEL_V
    .word TEXT_DRIVE_C
CHOOSE_FILE_START:
    SUB A
    LD [NAME_LENGTH],A
    LD [CHOOSE_STATE],A
    LD HL,SCREEN_TEXT
    LD [CHOOSE_FIRST],HL
    LD [CHOOSE_AT],HL
    LD A,$06
    LD HL,[CHOOSE_LABEL]
    CALL DRAW_SMART_KEY_LABEL
    LD A,$20
    LD HL,FILE_NAME
    LD B,$0C
CHOOSE_FILE_CLEAR_NAME:
    LD [HL],A
    INC HL
    DJNZ CHOOSE_FILE_CLEAR_NAME
CHOOSE_FILE_KEY:
    CALL GET_KEY
    JP C,STORE_GET_ESCAPE_KEY
    LD B,A
    LD A,[GETTING]
    AND A
    LD A,B
    JP Z,CHOOSE_FILE_TYPING
    CP $84
    JP Z,CHOOSE_FILE_OTHER_DRIVE
    CP $85
    JP Z,CHOOSE_FILE_TOGGLE
    CP $97
    JP Z,DELETE_CHOSEN_FILE
    CP $A3
    JP Z,CHOOSE_FILE_LEFT
    CP $A1
    JP Z,CHOOSE_FILE_RIGHT
    CP $A0
    JP Z,CHOOSE_FILE_UP
    CP $A2
    JP Z,CHOOSE_FILE_DOWN
    JR CHOOSE_FILE_OTHER
CHOOSE_FILE_TYPING:
    CP $5B
    JR NC,CHOOSE_FILE_NOT_UPPER
    CP $41
    JR C,CHOOSE_FILE_NOT_UPPER
    JP CHOOSE_FILE_ADD_LETTER
CHOOSE_FILE_NOT_UPPER:
    CP $7B
    JR NC,CHOOSE_FILE_NOT_LOWER
    CP $61
    JR C,CHOOSE_FILE_NOT_LOWER
    JP CHOOSE_FILE_ADD_LETTER
CHOOSE_FILE_NOT_LOWER:
    CP $3A
    JR NC,CHOOSE_FILE_NOT_DIGIT
    CP $30
    JR C,CHOOSE_FILE_NOT_DIGIT
    JP CHOOSE_FILE_ADD_LETTER
CHOOSE_FILE_NOT_DIGIT:
    CP $20
    JR NZ,CHOOSE_FILE_NOT_SPACE
    LD A,$5F
    JP CHOOSE_FILE_ADD_LETTER
CHOOSE_FILE_NOT_SPACE:
    CP $08
    JP Z,CHOOSE_FILE_BACKSPACE
    LD B,A
    CALL IS_DRIVE_KEY
    LD A,B
    LD HL,TEXT_STORE_WORKSPACE
    JP C,CHOOSE_FILE
CHOOSE_FILE_OTHER:
    CP $86
    JP Z,CHOOSE_FILE_DONE
    CALL PLAY_ERROR
    JR CHOOSE_FILE_KEY
DELETE_CHOSEN_FILE:
    CALL HEADING_V
    .word TEXT_DELETE_FILE_SURE
    CALL LABEL_VI
    .word TEXT_FINAL_DELETE_LABEL
DELETE_CHOSEN_FILE_KEY:
    CALL PLAY_SOUND_16
    CALL GET_KEY
    JR C,DELETE_CHOSEN_FILE_ESCAPE
    CP $86
    JR Z,DELETE_CHOSEN_FILE_YES
    CALL PLAY_ERROR
    JR DELETE_CHOSEN_FILE_KEY
DELETE_CHOSEN_FILE_YES:
    CALL PLAY_SOUND_16
    LD A,[CHOOSE_STATE]
    CALL DIRECTORY_CELL
    LD DE,FILE_NAME
    LD A,[HL]
    CALL COPY_FILE_NAME
    LD [FILE_NAME_END],DE
    LD BC,$0000
    LD A,[CHOOSE_STATE]
    LD C,A
    LD HL,DIRECTORY_TYPES
    ADD HL,BC
    LD A,[HL]
    LD HL,[FILE_NAME_END]
    LD [HL],A
    INC HL
    LD A,$03
    LD [HL],A
    CALL HEADING_V
    .word TEXT_DELETING_FILE
    LD HL,FILE_NAME
    LD A,[CURRENT_DEVICE]
    CALL _DELETE_FILE
    LD HL,[CHOOSE_LABEL]
    JP Z,CHOOSE_FILE
    CALL PLAY_ERROR
    CALL HEADING_V
    .word TEXT_CANNOT_ACCESS
    CALL WAIT_FOR_ESCAPE
DELETE_CHOSEN_FILE_ESCAPE:
    POP HL
    JP GET_FILE_CANCEL
CHOOSE_FILE_LEFT:
    LD A,[CHOOSE_STATE]
    AND A
    JP Z,CHOOSE_FILE_KEY
    BIT 0,A
    JP Z,CHOOSE_FILE_KEY
    DEC A
    JR CHOOSE_FILE_MOVE
CHOOSE_FILE_RIGHT:
    LD A,[CHOOSE_STATE]
    LD HL,DIRECTORY_COUNT
    LD C,[HL]
    DEC C
    CP C
    JP Z,CHOOSE_FILE_KEY
    BIT 0,A
    JP NZ,CHOOSE_FILE_KEY
    INC A
    JR CHOOSE_FILE_MOVE
CHOOSE_FILE_UP:
    LD A,[CHOOSE_STATE]
    AND A
    JP Z,CHOOSE_FILE_KEY
    CP $01
    JR Z,CHOOSE_FILE_UP_FROM_FIRST
    DEC A
    DEC A
    JR CHOOSE_FILE_MOVE
CHOOSE_FILE_UP_FROM_FIRST:
    LD A,[DIRECTORY_COUNT]
    BIT 0,A
    JR NZ,CHOOSE_FILE_UP_ODD
    DEC A
CHOOSE_FILE_UP_ODD:
    DEC A
    JR CHOOSE_FILE_MOVE
CHOOSE_FILE_DOWN:
    LD A,[CHOOSE_STATE]
    INC A
    INC A
    LD HL,DIRECTORY_COUNT
    LD C,[HL]
    CP C
    JR C,CHOOSE_FILE_MOVE
    BIT 0,A
    JR NZ,CHOOSE_FILE_NEXT_PAGE
    LD A,$01
CHOOSE_FILE_MOVE:
    LD [CHOOSE_STATE],A
    CALL MOVE_ENTRY_SPRITE
    JP CHOOSE_FILE_KEY
CHOOSE_FILE_NEXT_PAGE:
    LD A,[MORE_FILES]
    AND A
    JP Z,CHOOSE_FILE_FIRST_PAGE
    CALL SHOW_DIRECTORY_NEXT
    JP CHOOSE_FILE_START
CHOOSE_FILE_FIRST_PAGE:
    LD A,[DIRECTORY_PAGED]
    AND A
    JP Z,CHOOSE_FILE_KEY
    LD HL,[CHOOSE_LABEL]
    JP CHOOSE_FILE
CHOOSE_FILE_OTHER_DRIVE:
    CALL PLAY_SOUND_16
    LD A,[DIRECTORY_FILE]
    CALL _CLOSE_FILE
    CALL CLEAR_WORKSPACE
    LD HL,SCREEN_LINE_FLAGS
    CALL CLEAR_SCREEN_LINE
    CALL REDRAW_SCREEN_TEXT
    CALL DRAW_SCREEN_LINES
    POP HL
    JP GET_FILE_AGAIN
CHOOSE_FILE_TOGGLE:
    CALL PLAY_SOUND_16
    SUB A
    LD [DIRECTORY_PAGED],A
    LD [MORE_FILES],A
    LD A,[DIRECTORY_FILE]
    CALL _CLOSE_FILE
    LD B,$01
    LD A,[STORE_GET_STATE]
    AND A
    JR Z,CHOOSE_FILE_TOGGLE_STORE
    LD B,$00
CHOOSE_FILE_TOGGLE_STORE:
    LD A,B
    LD [STORE_GET_STATE],A
    LD HL,[CHOOSE_LABEL]
    JP CHOOSE_FILE
CHOOSE_FILE_ADD_LETTER:
    LD B,A
    LD A,[NAME_LENGTH]
    CP $0A
    JP Z,CHOOSE_FILE_KEY
    LD HL,[CHOOSE_AT]
    LD [HL],B
    INC HL
    INC HL
    LD [CHOOSE_AT],HL
    INC A
    LD [NAME_LENGTH],A
    LD BC,[CHOOSE_CELL]
    INC B
    LD [CHOOSE_CELL],BC
    CALL MOVE_CURSOR_SPRITE
    CALL DRAW_SCREEN_LINES
    JP CHOOSE_FILE_KEY
CHOOSE_FILE_BACKSPACE:
    CALL PLAY_SOUND_11
    LD A,[NAME_LENGTH]
    AND A
    JP Z,CHOOSE_FILE_KEY
    DEC A
    LD [NAME_LENGTH],A
    LD BC,[CHOOSE_CELL]
    DEC B
    LD [CHOOSE_CELL],BC
    CALL MOVE_CURSOR_SPRITE
    LD HL,[CHOOSE_AT]
    DEC HL
    DEC HL
    LD [HL],$00
    LD [CHOOSE_AT],HL
    CALL DRAW_SCREEN_LINES
    JP CHOOSE_FILE_KEY
CHOOSE_FILE_DONE:
    LD A,[GETTING]
    AND A
    JR Z,CHOOSE_FILE_DONE_STORING
    LD A,[CHOOSE_STATE]
    CALL DIRECTORY_CELL
    JR CHOOSE_FILE_DONE_NAME
CHOOSE_FILE_DONE_STORING:
    LD HL,[CHOOSE_FIRST]
    LD A,[HL]
    AND A
    JR Z,CHOOSE_FILE_DONE_SAME_NAME
    LD A,$01
    LD [STORE_NEW_NAME],A
    JR CHOOSE_FILE_DONE_NAME
CHOOSE_FILE_DONE_SAME_NAME:
    LD HL,DOCUMENT_NAME
    LD A,[HL]
    AND A
    JR Z,CHOOSE_FILE_NO_NAME
    LD DE,FILE_NAME
    LD BC,$000C
    LDIR
    JR CHOOSE_FILE_DONE_CLOSE
CHOOSE_FILE_DONE_NAME:
    LD DE,FILE_NAME
    CALL COPY_FILE_NAME
    LD A,[GETTING]
    AND A
    JR Z,CHOOSE_FILE_DONE_NEW
    LD A,[FILE_TYPE]
    LD [SAVED_FILE_TYPE],A
    LD HL,DIRECTORY_TYPES
    LD BC,$0000
    LD A,[CHOOSE_STATE]
    LD C,A
    ADD HL,BC
    LD A,[STORE_GET_STATE]
    AND A
    LD A,[HL]
    LD [DE],A
    JR Z,CHOOSE_FILE_DONE_TYPE
    SUB $20
CHOOSE_FILE_DONE_TYPE:
    CP $48
    JR Z,CHOOSE_FILE_DONE_KNOWN_TYPE
    CP $41
    JR Z,CHOOSE_FILE_DONE_KNOWN_TYPE
    LD HL,TEXT_CANNOT_EDIT
    CALL SHOW_ERROR
    LD A,[DIRECTORY_FILE]
    CALL _CLOSE_FILE
    LD HL,[CHOOSE_LABEL]
    JP CHOOSE_FILE
CHOOSE_FILE_DONE_KNOWN_TYPE:
    LD [FILE_TYPE],A
    JR CHOOSE_FILE_DONE_END
CHOOSE_FILE_DONE_NEW:
    LD A,[FILE_TYPE]
    LD [DE],A
CHOOSE_FILE_DONE_END:
    LD [FILE_NAME_END],DE
    INC DE
    LD A,$03
    LD [DE],A
CHOOSE_FILE_DONE_CLOSE:
    LD A,[DIRECTORY_FILE]
    JP _CLOSE_FILE
CHOOSE_FILE_NO_NAME:
    CALL HEADING_II
    .word TEXT_NEW_FILE_TYPE_NAME
    CALL PLAY_ERROR
    JP CHOOSE_FILE_KEY
;; Copies a file name out of the directory's cells, up to a space or 0.
;; In: HL = the name's first cell, DE = where
COPY_FILE_NAME:
    LD A,[HL]
    LD [DE],A
    INC DE
    INC HL
    INC HL
    LD A,[HL]
    CP $20
    JR Z,COPY_FILE_NAME_DONE
    AND A
    JR Z,COPY_FILE_NAME_DONE
    JR COPY_FILE_NAME
COPY_FILE_NAME_DONE:
    RET
STORE_GET_ESCAPE_KEY:
    CALL CLEAR_WORKSPACE
    LD HL,SCREEN_LINE_FLAGS
    CALL CLEAR_SCREEN_LINE
    LD A,$01
    LD [STORE_GET_CANCELLED],A
    RET
;; Reads the directory and shows its first page.
SHOW_DIRECTORY:
    CALL CLEAR_WORKSPACE
    CALL READ_DIRECTORY
    JR SHOW_DIRECTORY_SHOWN
;; Shows the directory's next page.
SHOW_DIRECTORY_NEXT:
    LD A,$01
    LD [DIRECTORY_PAGED],A
    CALL CLEAR_WORKSPACE
    CALL READ_DIRECTORY_MORE
SHOW_DIRECTORY_SHOWN:
    PUSH AF
    LD A,[STORE_GET_CANCELLED]
    AND A
    JR NZ,SHOW_DIRECTORY_FAILED
    POP AF
    JR NC,SHOW_DIRECTORY_LAST
    LD A,$01
    JR SHOW_DIRECTORY_STORE
SHOW_DIRECTORY_LAST:
    SUB A
SHOW_DIRECTORY_STORE:
    LD [MORE_FILES],A
    LD A,[DIRECTORY_COUNT]
    AND A
    JR Z,SHOW_DIRECTORY_HEADING
    LD A,$00
    LD [CHOOSE_STATE],A
    CALL MOVE_ENTRY_SPRITE
    LD BC,$0017
    CALL MOVE_CURSOR_SPRITE
SHOW_DIRECTORY_HEADING:
    LD A,$83
    LD HL,[DIRECTORY_HEADING]
    CALL DRAW_HEADING
    JP DRAW_DIRECTORY_LINES
SHOW_DIRECTORY_FAILED:
    POP AF
    JP SHOW_CANNOT_ACCESS
;; Draws the page view's rows and the screen's lines of text.
REDRAW_SCREEN_TEXT:
    CALL DRAW_PAGE_VIEW_LINES
    JP DRAW_SCREEN_LINES
;; Draws the text again: the page view in the moving window, else its rows and the screen's lines.
REDRAW_TEXT:
    LD A,[EDIT_FLAGS]
    BIT 2,A
    JR NZ,REDRAW_TEXT_PAGE_VIEW
    CALL DRAW_PAGE_VIEW_LINES
    JP DRAW_SCREEN_LINES
REDRAW_TEXT_PAGE_VIEW:
    JP DRAW_PAGE_VIEW
CLEAR_FOR_DIRECTORY:
    CALL PUT_SCREEN_LINES
    CALL CLEAR_WORKSPACE
    LD HL,SCREEN_LINE_FLAGS
    CALL CLEAR_SCREEN_LINE
    RET
;; Moves the cursor's sprite back to the cursor.
RESTORE_CURSOR_SPRITE:
    LD A,[CURSOR_LINE_COLUMN]
    LD B,A
    LD A,[CURSOR_ROW]
    LD C,A
    LD A,[EDIT_FLAGS]
    BIT 2,A
    JR NZ,RESTORE_CURSOR_SPRITE_MOVE
    LD A,C
    ADD A,$11
    LD C,A
RESTORE_CURSOR_SPRITE_MOVE:
    JP MOVE_CURSOR_SPRITE
;; Clears the drive keys SELECT_DRIVE offers.
CLEAR_DRIVE_KEYS:
    LD A,$EF
    LD [DRIVE_A_KEY],A
    LD [DRIVE_B_KEY],A
    LD [DRIVE_C_KEY],A
    LD [DRIVE_D_KEY],A
    RET
;; Finds the drive a smart key chose.
;; In: A = the key
;; Out: carry = set if a drive has the key
IS_DRIVE_KEY:
    LD B,A
    LD A,[DRIVE_A_KEY]
    CP B
    JR Z,IS_DRIVE_KEY_A
    LD A,[DRIVE_B_KEY]
    CP B
    JR Z,IS_DRIVE_KEY_B
    LD A,[DRIVE_C_KEY]
    CP B
    JR Z,IS_DRIVE_KEY_C
    SCF
    CCF
    RET
IS_DRIVE_KEY_A:
    LD A,$08
    LD HL,TEXT_NEW_FILE_DRIVE_A
    LD DE,TEXT_SELECT_FILE_DRIVE_A
    JR IS_DRIVE_KEY_SET
IS_DRIVE_KEY_B:
    LD A,$18
    LD HL,TEXT_NEW_FILE_DRIVE_B
    LD DE,TEXT_SELECT_FILE_DRIVE_B
    JR IS_DRIVE_KEY_SET
IS_DRIVE_KEY_C:
    LD A,$04
    LD HL,TEXT_NEW_FILE_DRIVE_C
    LD DE,TEXT_SELECT_FILE_DRIVE_C
IS_DRIVE_KEY_SET:
    LD [CURRENT_DEVICE],A
    LD [DIRECTORY_HEADING],DE
    LD [NAME_HEADING],HL
    PUSH AF
    PUSH HL
    PUSH BC
    PUSH DE
    CALL PLAY_SOUND_16
    POP DE
    POP BC
    POP HL
    POP AF
    SCF
    RET
;; Opens the chosen file: opens it to read for GET, or makes it for STORE, keeping the old one as a backup.
OPEN_CHOSEN_FILE:
    LD A,[GETTING]
    AND A
    JP NZ,OPEN_CHOSEN_FILE_READ
    LD DE,NEW_FILE_NAME
    LD HL,FILE_NAME
    LD BC,$000C
    LDIR
    LD HL,[FILE_NAME_END]
    LD A,[HL]
    ADD A,$20
    LD [HL],A
    CALL DELETE_BACKUPS
    JP C,SHOW_CANNOT_ACCESS
    LD A,[STORE_NEW_NAME]
    AND A
    JR NZ,OPEN_CHOSEN_FILE_SIZE
    LD HL,BACKUP_NAME
    LD DE,FILE_NAME
    LD A,[CURRENT_DEVICE]
    CALL _RENAME_FILE
    LD HL,BACKUP_NAME_2
    LD DE,NEW_FILE_NAME
    LD A,[CURRENT_DEVICE]
    CALL _RENAME_FILE
OPEN_CHOSEN_FILE_SIZE:
    LD A,[STORING_SCREEN]
    AND A
    JR Z,OPEN_CHOSEN_FILE_TEXT_SIZE
    LD BC,$0000
    LD DE,$0C00
    JR OPEN_CHOSEN_FILE_MAKE
OPEN_CHOSEN_FILE_TEXT_SIZE:
    CALL COUNT_TEXT_SIZE
    CALL ADD_SLACK
OPEN_CHOSEN_FILE_MAKE:
    LD A,[CURRENT_DEVICE]
    LD HL,NEW_FILE_NAME
    CALL _MAKE_FILE
    JR NZ,OPEN_CHOSEN_FILE_MAKE_FAILED
    LD A,[CURRENT_DEVICE]
    LD HL,NEW_FILE_NAME
    LD B,$02
    CALL _OPEN_FILE
    JR NZ,OPEN_CHOSEN_FILE_OPEN_FAILED
    LD [FILE_NUMBER],A
    SCF
    CCF
    RET
OPEN_CHOSEN_FILE_MAKE_FAILED:
    CP $0C
    JR Z,OPEN_CHOSEN_FILE_NO_ROOM
    CP $0D
    JR Z,OPEN_CHOSEN_FILE_NO_ROOM
    CP $06
    JR Z,OPEN_CHOSEN_FILE_EXISTS
OPEN_CHOSEN_FILE_OPEN_FAILED:
    CALL UNDO_STORE
    JR SHOW_CANNOT_ACCESS
OPEN_CHOSEN_FILE_NO_ROOM:
    CALL UNDO_STORE
    LD HL,TEXT_NO_ROOM
    JP SHOW_ERROR
OPEN_CHOSEN_FILE_READ:
    LD A,[CURRENT_DEVICE]
    LD HL,FILE_NAME
    LD B,$01
    CALL _OPEN_FILE
    JR NZ,SHOW_CANNOT_ACCESS
    LD [FILE_NUMBER],A
    LD A,[FILE_TYPE]
    LD HL,[FILE_NAME_END]
    LD [HL],A
    SCF
    CCF
    RET
OPEN_CHOSEN_FILE_EXISTS:
    LD HL,TEXT_FILE_EXISTS
    JP SHOW_ERROR
SHOW_CANNOT_ACCESS:
    LD HL,TEXT_CANNOT_ACCESS
    JP SHOW_ERROR
;; Adds 512 bytes to a file's size, as room to grow.
;; In: BC = the size's high word, DE = its low word
;; Out: BC, DE = the size plus 512
ADD_SLACK:
    LD HL,$0200
    ADD HL,DE
    EX DE,HL
    LD HL,$0000
    ADC HL,BC
    PUSH HL
    POP BC
    RET
;; Finishes STORE: renames BACKUP_NAME_2 to FILE_NAME, closes the new file and deletes the backups.
FINISH_STORE:
    LD HL,FILE_NAME
    LD DE,BACKUP_NAME_2
    LD A,[CURRENT_DEVICE]
    CALL _RENAME_FILE
    LD A,[FILE_NUMBER]
    CALL _CLOSE_FILE
    JR NZ,SHOW_CANNOT_WRITE
    JP DELETE_BACKUPS
;; Deletes the backup files.
;; Out: carry = set if deleting the first failed with error $16
DELETE_BACKUPS:
    LD A,[CURRENT_DEVICE]
    LD HL,BACKUP_NAME
    CALL _DELETE_FILE
    JR Z,DELETE_BACKUPS_SECOND
    CP $16
    JR NZ,DELETE_BACKUPS_SECOND
    SCF
    RET
DELETE_BACKUPS_SECOND:
    LD A,[CURRENT_DEVICE]
    LD HL,BACKUP_NAME_2
    CALL _DELETE_FILE
    SCF
    CCF
    RET
;; Undoes a STORE and says the file cannot be written.
SHOW_CANNOT_WRITE:
    CALL UNDO_STORE
    LD HL,TEXT_CANNOT_WRITE
    JR SHOW_ERROR
;; Says the file cannot be read.
SHOW_CANNOT_READ:
    LD HL,TEXT_CANNOT_READ
    JR SHOW_ERROR
;; Shows an error as a heading, sounds it and waits for Escape.
;; In: HL = the text
;; Out: carry = set
SHOW_ERROR:
    LD A,$83
    CALL DRAW_HEADING
    CALL PLAY_ERROR
    CALL WAIT_FOR_ESCAPE
    SCF
    RET
;; Waits for Escape, sounding an error for any other key.
WAIT_FOR_ESCAPE:
    CALL GET_KEY
    RET C
    CALL PLAY_ERROR
    JR WAIT_FOR_ESCAPE
;; Undoes a STORE that failed: deletes the new file and gives the old one its name back.
UNDO_STORE:
    CALL HEADING_III
    .word TEXT_RESTORING_FILES
    LD A,[CURRENT_DEVICE]
    CALL _CLOSE_FILE
    LD HL,NEW_FILE_NAME
    LD A,[CURRENT_DEVICE]
    CALL _DELETE_FILE
    LD HL,NEW_FILE_NAME
    LD DE,BACKUP_NAME_2
    LD A,[CURRENT_DEVICE]
    CALL _RENAME_FILE
    LD HL,FILE_NAME
    LD DE,BACKUP_NAME
    LD A,[CURRENT_DEVICE]
    CALL _RENAME_FILE
    JP DELETE_BACKUPS
;; Writes the layout (margins, tabs, spacing) at the start of a SmartWriter file.
STORE_LAYOUT:
    LD HL,$0100
    LD [FILE_BUFFER],HL
    LD A,$01
    LD [FILE_BUFFER_2],A
    LD A,[FILE_NUMBER]
    LD HL,FILE_BUFFER
    LD BC,$0003
    CALL _WRITE_FILE
    JP NZ,SHOW_CANNOT_WRITE
    LD A,[TOP_MARGIN]
    LD [FILE_BUFFER],A
    LD A,[BOTTOM_LINE]
    LD [FILE_BUFFER_1],A
    LD A,[LEFT_MARGIN]
    LD [FILE_BUFFER_2],A
    LD A,[RIGHT_MARGIN]
    LD [FILE_BUFFER_3],A
    LD A,[LINE_SPACING]
    LD [FILE_BUFFER_4],A
    LD HL,TAB_STOPS
    LD DE,FILE_BUFFER_TABS
    LD BC,$0050
    LDIR
    LD A,[FILE_NUMBER]
    LD HL,FILE_BUFFER
    LD BC,$0100
    CALL _WRITE_FILE
    JP NZ,SHOW_CANNOT_WRITE
    SCF
    CCF
    RET
;; Reads the layout at the start of a SmartWriter file and uses it.
GET_LAYOUT:
    CALL READ_FILE_HEADER
    RET C
    CP $01
    JP NZ,GET_LAYOUT_UNKNOWN
    PUSH DE
    POP HL
    LD BC,$0100
    AND A
    SBC HL,BC
    JP C,SKIP_HEADER
    LD A,[FILE_NUMBER]
    LD HL,FILE_BUFFER
    LD BC,$0100
    CALL _READ_FILE
    JP NZ,SHOW_CANNOT_READ
    LD A,[FILE_BUFFER]
    LD [TOP_MARGIN],A
    LD A,[FILE_BUFFER_1]
    LD [BOTTOM_LINE],A
    LD A,[FILE_BUFFER_2]
    LD [NEW_LEFT_MARGIN],A
    LD A,[FILE_BUFFER_3]
    LD [RIGHT_MARGIN],A
    LD A,[FILE_BUFFER_4]
    LD [LINE_SPACING],A
    LD DE,TAB_STOPS
    LD HL,FILE_BUFFER_TABS
    LD BC,$0050
    LDIR
    LD A,[NEW_LEFT_MARGIN]
    LD B,A
    LD A,[RIGHT_MARGIN]
    SUB B
    INC A
    LD [NEW_LINE_WIDTH],A
    CALL REFORMAT_WITH_NEW_MARGINS
    CALL REDRAW_ALL
GET_LAYOUT_DONE:
    SCF
    CCF
    RET
SKIP_HEADER:
    LD A,D
    OR E
    JR Z,SKIP_HEADER_DONE
    LD A,[CURRENT_DEVICE]
    LD HL,FILE_BUFFER
    LD BC,$0001
    CALL _READ_FILE
    JP NZ,SHOW_CANNOT_READ
    DEC DE
    JR SKIP_HEADER
SKIP_HEADER_DONE:
    SCF
    CCF
    RET
;; Reads a file's first three bytes.
;; Out: DE = the first word, A = the second byte, carry = set if reading failed
READ_FILE_HEADER:
    LD A,[FILE_NUMBER]
    LD HL,FILE_BUFFER
    LD BC,$0003
    CALL _READ_FILE
    JP NZ,SHOW_CANNOT_READ
    LD DE,[FILE_BUFFER]
    LD A,[FILE_BUFFER_1]
    SCF
    CCF
    RET
GET_LAYOUT_UNKNOWN:
    LD A,[FILE_NUMBER]
    CALL CYA
    JR Z,GET_LAYOUT_DONE
    LD HL,TEXT_CANNOT_EDIT
    JP SHOW_ERROR
;; Waits some ticks of the frame interrupt; Escape stops it sooner.
;; In: A = the ticks
WAIT_TICKS:
    LD B,A
    LD A,[TICKS]
    ADD A,B
    LD B,A
WAIT_TICKS_NEXT:
    PUSH BC
    CALL READ_INPUT
    POP BC
    JP NC,WAIT_TICKS_CHECK
    CP $1B
    JP Z,WAIT_TICKS_ESCAPE
WAIT_TICKS_CHECK:
    LD A,[TICKS]
    CP B
    JR NZ,WAIT_TICKS_NEXT
    SCF
    CCF
    RET
WAIT_TICKS_ESCAPE:
    SCF
    RET
;; Clears a screen line of text, 216 bytes.
;; In: HL = the line
CLEAR_SCREEN_LINE:
    SUB A
    LD B,$D8
CLEAR_SCREEN_LINE_NEXT:
    LD [HL],A
    INC HL
    DJNZ CLEAR_SCREEN_LINE_NEXT
    RET
;; Clears the labels of smart keys III to VI.
CLEAR_LABELS:
    LD B,$04
CLEAR_LABELS_NEXT:
    LD HL,TEXT_NO_LABEL
    LD A,$02
    ADD A,B
    PUSH BC
    CALL DRAW_SMART_KEY_LABEL
    POP BC
    DJNZ CLEAR_LABELS_NEXT
    RET
BACKUP_NAME:
    .byte $24
BACKUP_NAME_2:
    .byte $24, $24, $24, $24, $24, $24, $24, $24, $24, $24, $03
;; Reads the directory's next entries.
READ_DIRECTORY_MORE:
    SUB A
    LD [DIRECTORY_COUNT],A
    LD BC,[DIRECTORY_LEFT]
    JP READ_DIRECTORY_STEP
;; Reads the directory of the current device and puts its files in the workspace.
READ_DIRECTORY:
    LD A,[CURRENT_DEVICE]
    LD HL,DIRECTORY_FILE_NAME
    LD B,$01
    CALL _OPEN_FILE
    JP NZ,READ_DIRECTORY_FAILED
    LD [DIRECTORY_FILE],A
    LD HL,DIRECTORY_ENTRY
    LD BC,$001A
    CALL _READ_FILE
    JP NZ,READ_DIRECTORY_FAILED
    CALL START_DIRECTORY_SCREEN
    SUB A
    LD [DIRECTORY_COUNT],A
    LD A,[DIRECTORY_FILE]
    LD HL,DIRECTORY_ENTRY
    LD BC,$001A
    CALL _READ_FILE
    JR NZ,READ_DIRECTORY_FAILED
    LD B,$25
READ_DIRECTORY_NEXT:
    PUSH BC
    LD A,[DIRECTORY_FILE]
    LD HL,DIRECTORY_ENTRY
    LD BC,$001A
    CALL _READ_FILE
    POP BC
    JR NZ,READ_DIRECTORY_FAILED
    LD IY,DIRECTORY_ENTRY
    BIT 0,[IY+$0C]
    JR NZ,READ_DIRECTORY_END
    CP $0A
    JR Z,READ_DIRECTORY_FAILED
    BIT 2,[IY+$0C]
    JR NZ,READ_DIRECTORY_STEP
    BIT 3,[IY+$0C]
    JR NZ,READ_DIRECTORY_STEP
    CALL IS_OTHER_KIND
    JR C,READ_DIRECTORY_STEP
    CALL ADD_DIRECTORY_ENTRY
    LD A,[DIRECTORY_COUNT]
    CP $1E
    JR Z,READ_DIRECTORY_FULL
READ_DIRECTORY_STEP:
    DJNZ READ_DIRECTORY_NEXT
    CALL HEADING_III
    .word TEXT_GETTING_DIRECTORY
    LD A,[DIRECTORY_FILE]
    LD HL,DIRECTORY_ENTRY
    LD BC,$000A
    CALL _READ_FILE
    LD B,$27
    JR READ_DIRECTORY_NEXT
READ_DIRECTORY_END:
    LD A,[DIRECTORY_FILE]
    CALL _CLOSE_FILE
    SCF
    CCF
    RET
READ_DIRECTORY_FULL:
    LD [DIRECTORY_LEFT],BC
    SCF
    RET
READ_DIRECTORY_FAILED:
    LD A,[DIRECTORY_FILE]
    CALL _CLOSE_FILE
    LD A,$01
    LD [STORE_GET_CANCELLED],A
    RET
;; Tells whether a directory entry is a file that GET or the backup directory leaves out.
IS_OTHER_KIND:
    LD HL,DIRECTORY_ENTRY
IS_OTHER_KIND_FIND_END:
    LD A,[HL]
    INC HL
    CP $03
    JR NZ,IS_OTHER_KIND_FIND_END
    DEC HL
    DEC HL
    LD A,[STORE_GET_STATE]
    AND A
    LD A,[HL]
    JR NZ,IS_OTHER_KIND_BACKUP
    CP $7B
    JR NC,IS_OTHER_KIND_NO
    CP $61
    JR C,IS_OTHER_KIND_NO
    JR IS_OTHER_KIND_YES
IS_OTHER_KIND_BACKUP:
    CP $7B
    JR NC,IS_OTHER_KIND_YES
    CP $61
    JR C,IS_OTHER_KIND_YES
    JR IS_OTHER_KIND_NO
IS_OTHER_KIND_YES:
    SCF
    RET
IS_OTHER_KIND_NO:
    SCF
    CCF
    RET
;; Moves to the directory's next cell.
NEXT_DIRECTORY_CELL:
    LD A,[DIRECTORY_COUNT]
    CALL DIRECTORY_CELL
    INC A
    LD [DIRECTORY_COUNT],A
    RET
;; Puts a character in the directory's next place in the workspace.
;; In: A = the character
PUT_DIRECTORY_CHARACTER:
    PUSH AF
    PUSH HL
    LD HL,[DIRECTORY_AT]
    LD [HL],A
    INC HL
    LD A,$00
    LD [HL],A
    INC HL
    LD [DIRECTORY_AT],HL
    POP HL
    POP AF
    RET
;; Starts the directory's screen: its frame and title.
START_DIRECTORY_SCREEN:
    LD HL,WORKSPACE + 1
    LD [DIRECTORY_AT],HL
    LD A,[STORE_GET_STATE]
    AND A
    JR NZ,START_DIRECTORY_SCREEN_BACKUP
    CALL SHOW_DIRECTORY_FRAME
    LD HL,TEXT_FILE_DIRECTORY
    JR START_DIRECTORY_SCREEN_TITLE
START_DIRECTORY_SCREEN_BACKUP:
    CALL SHOW_BACKUP_DIRECTORY_FRAME
    LD HL,TEXT_BACKUP_DIRECTORY
START_DIRECTORY_SCREEN_TITLE:
    LD B,$10
START_DIRECTORY_SCREEN_NEXT:
    LD A,[HL]
    CALL PUT_DIRECTORY_CHARACTER
    INC HL
    DJNZ START_DIRECTORY_SCREEN_NEXT
    RET
;; Finds a cell of the directory in the workspace: two columns of entries.
;; In: A = the cell
DIRECTORY_CELL:
    PUSH AF
    PUSH BC
    PUSH DE
    LD HL,WORKSPACE + $99
    BIT 0,A
    JR Z,DIRECTORY_CELL_ROW
    LD DE,$001E
    ADD HL,DE
DIRECTORY_CELL_ROW:
    SCF
    CCF
    RR A
    AND A
    JR Z,DIRECTORY_CELL_DONE
    LD B,A
    LD DE,$0048
DIRECTORY_CELL_ROW_NEXT:
    ADD HL,DE
    DJNZ DIRECTORY_CELL_ROW_NEXT
DIRECTORY_CELL_DONE:
    LD [DIRECTORY_AT],HL
    POP DE
    POP BC
    POP AF
    RET
;; Puts a directory entry's name in the directory's next cell.
ADD_DIRECTORY_ENTRY:
    PUSH BC
    LD HL,DIRECTORY_ENTRY
    CALL COPY_ENTRY_NAME
    CALL NEXT_DIRECTORY_CELL
    LD B,$0C
    LD HL,ENTRY_NAME
ADD_DIRECTORY_ENTRY_NEXT:
    LD A,[HL]
    INC HL
    CALL PUT_DIRECTORY_CHARACTER
    DJNZ ADD_DIRECTORY_ENTRY_NEXT
    POP BC
    RET
;; Copies a directory entry's name to ENTRY_NAME, padded with spaces.
;; In: HL = the entry
COPY_ENTRY_NAME:
    PUSH HL
    LD DE,ENTRY_NAME
    LD B,$0C
COPY_ENTRY_NAME_CLEAR:
    LD A,$20
    LD [DE],A
    INC DE
    DJNZ COPY_ENTRY_NAME_CLEAR
    LD DE,ENTRY_NAME
    LD B,$0C
COPY_ENTRY_NAME_NEXT:
    LD A,[HL]
    CP $03
    JR Z,COPY_ENTRY_NAME_TYPE
    LD [DE],A
    INC DE
    INC HL
    DJNZ COPY_ENTRY_NAME_NEXT
COPY_ENTRY_NAME_TYPE:
    DEC DE
    LD A,[DE]
    LD B,A
    LD A,$20
    LD [DE],A
    LD HL,DIRECTORY_TYPES
    LD DE,$0000
    LD A,[DIRECTORY_COUNT]
    LD E,A
    ADD HL,DE
    LD [HL],B
    POP HL
    RET
DIRECTORY_FILE_NAME:
    .byte "DIRECTORY", ETX
TEXT_FILE_DIRECTORY:
    .byte " FILE DIRECTORY "
TEXT_BACKUP_DIRECTORY:
    .byte "BACKUP DIRECTORY"
;; Draws the page view's first 17 rows.
DRAW_PAGE_VIEW_LINES:
    LD HL,[WORKSPACE_TOP]
    LD B,$00
DRAW_PAGE_VIEW_LINES_NEXT:
    CALL DRAW_PAGE_VIEW_ROW
    INC B
    LD A,B
    CP $11
    JP C,DRAW_PAGE_VIEW_LINES_NEXT
    RET
DRAW_DIRECTORY_LINES:
    LD HL,[WORKSPACE_TOP]
    LD B,$00
DRAW_DIRECTORY_LINES_NEXT:
    CALL DRAW_PAGE_VIEW_ROW
    INC B
    LD A,B
    CP $13
    JP C,DRAW_DIRECTORY_LINES_NEXT
    RET
;; Draws a row of the page view.
;; In: B = the row, HL = its text
DRAW_PAGE_VIEW_ROW:
    LD C,$00
DRAW_PAGE_VIEW_ROW_NEXT:
    PUSH HL
    PUSH BC
    CALL PACK_FOUR_CHARACTERS
    POP BC
    PUSH BC
    CALL DRAW_PACKED_CELL
    POP BC
    POP HL
    LD DE,$0008
    ADD HL,DE
    LD A,$04
    ADD A,C
    LD C,A
    CP $24
    JP C,DRAW_PAGE_VIEW_ROW_NEXT
    RET
;; Colors the screen in the chosen colors.
COLOR_SCREEN:
    LD A,[EDIT_FLAGS]
    BIT 2,A
    JP NZ,COLOR_SCREEN_PAGE_VIEW
    LD A,[SCREEN_COLOR]
    DEC A
    LD B,$00
    LD C,A
    LD HL,SCREEN_COLORS
    ADD HL,BC
    LD A,[HL]
    LD [PAGE_VIEW_COLOR_2],A
    LD HL,PATTERN_BUFFER
    LD DE,PATTERN_BUFFER + 1
    LD BC,$0007
    LD [HL],A
    LDIR
    INC HL
    INC DE
    LD BC,$0007
    RLCA
    RLCA
    RLCA
    RLCA
    AND $F0
    LD [HL],A
    LDIR
    LD IX,DRAW_LIST_TEXT_SCREEN
    CALL RUN_DRAW_LIST
    JP COLOR_SCREEN_DONE
COLOR_SCREEN_PAGE_VIEW:
    LD HL,PATTERN_BUFFER
    LD DE,PATTERN_BUFFER + 1
    LD BC,$000F
    LD [HL],$00
    LDIR
    INC HL
    INC DE
    LD BC,$0007
    LD A,[PAGE_VIEW_COLOR]
    LD [HL],A
    LDIR
    LD IX,DRAW_LIST_PAGE_VIEW
    CALL RUN_DRAW_LIST
COLOR_SCREEN_DONE:
    RET
SCREEN_COLORS:
    .byte $F1, $F1, $1F, $F1, $F1, $1F, $1F
DRAW_LIST_TEXT_SCREEN:
    .byte $03
    .word DRAW_LIST_PAGE_VIEW_PATTERNS, $1200
    .byte $10, $03
    .byte $03
    .word DRAW_LIST_PAGE_VIEW_PATTERNS + $30, $12F0
    .byte $10, $03
    .byte $02
    .word DRAW_LIST_PAGE_VIEW_PATTERNS + $60, $3200
    .byte $08, $03
    .byte $02
    .word PATTERN_BUFFER + 8, $3208
    .byte $08, $03
    .byte $02
    .word PATTERN_BUFFER + 8, $32F0
    .byte $08, $03
    .byte $02
    .word DRAW_LIST_PAGE_VIEW_PATTERNS + $60, $32F8
    .byte $08, $03
    .byte $01
    .word PATTERN_BUFFER, $3210
    .byte $08, $1C
    .byte $01
    .word PATTERN_BUFFER, $3310
    .byte $08, $1C
    .byte $01
    .word PATTERN_BUFFER, $3410
    .byte $08, $1C
    .byte 0
DRAW_LIST_PAGE_VIEW:
    .byte $02
    .word PATTERN_BUFFER, $1200
    .byte $10, $03
    .byte $02
    .word PATTERN_BUFFER, $12F0
    .byte $10, $03
    .byte $01
    .word PATTERN_BUFFER + $10, $3200
    .byte $08, $20
    .byte $01
    .word PATTERN_BUFFER + $10, $3300
    .byte $08, $20
    .byte $01
    .word PATTERN_BUFFER + $10, $3400
    .byte $08, $20
    .byte 0
DRAW_LIST_PAGE_VIEW_PATTERNS:
    .byte $00, $0C, $1E, $3F, $3F, $3F, $3F, $3F, $0F, $0F, $1F, $1F, $3F, $3F, $7F, $7F
    .byte $3F, $FF, $FF, $FF, $FF, $FF, $FF, $3F, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF
    .byte $3F, $3F, $3F, $3F, $3F, $1E, $0C, $00, $7F, $7F, $3F, $3F, $1F, $1F, $0F, $0F
    .byte $F0, $F0, $F8, $F8, $FC, $FC, $FE, $FE, $00, $30, $78, $FC, $FC, $FC, $FC, $FC
    .byte $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FC, $FF, $FF, $FF, $FF, $FF, $FF, $FC
    .byte $FE, $FE, $FC, $FC, $F8, $F8, $F0, $F0, $FC, $FC, $FC, $FC, $FC, $78, $30, $00
    .byte $20, $20, $20, $20, $20, $20, $20, $20
;; Draws the ruler (DRAW_LIST_RULER).
DRAW_RULER:
    LD IX,DRAW_LIST_RULER
    JP RUN_DRAW_LIST
DRAW_LIST_RULER:
    .byte $01
    .word DRAW_LIST_RULER_PATTERNS, $2000
    .byte $08, $20
    .byte $01
    .word DRAW_LIST_RULER_PATTERNS + 8, $0008
    .byte $18, $0A
    .byte 0
DRAW_LIST_RULER_PATTERNS:
    .byte $F1, $F1, $71, $71, $71, $71, $F1, $00, $00, $00, $92, $92, $82, $82, $00, $00
    .byte $00, $00, $49, $49, $08, $08, $00, $00, $00, $00, $24, $24, $20, $20, $00, $00
;; Finds the cell at the cursor.
;; Out: HL = the cell's flag byte
;; Keeps: A, BC, DE
CURSOR_CELL:
    PUSH AF
    PUSH BC
    PUSH DE
    LD A,[EDIT_FLAGS]
    BIT 2,A
    JP NZ,CURSOR_CELL_WINDOW
    LD A,[CURSOR_ROW]
    CP $03
    JR NZ,CURSOR_CELL_SCREEN
    SUB $11
CURSOR_CELL_SCREEN:
    LD HL,SCREEN_LINE_FLAGS
    LD A,[CURSOR_ROW]
    CP $00
    JR Z,CURSOR_CELL_COLUMN
    LD DE,$0048
    ADD HL,DE
    CP $01
    JR Z,CURSOR_CELL_COLUMN
    ADD HL,DE
CURSOR_CELL_COLUMN:
    LD A,[CURSOR_LINE_COLUMN]
    LD C,A
    LD B,$00
    ADD HL,BC
    ADD HL,BC
    JR CURSOR_CELL_DONE
CURSOR_CELL_WINDOW:
    LD HL,[WORKSPACE_TOP]
    LD A,[CURSOR_ROW]
    LD HL,[WORKSPACE_TOP]
CURSOR_CELL_WINDOW_ROW:
    CP $00
    JR Z,CURSOR_CELL_WINDOW_COLUMN
    LD C,$A0
    LD B,$00
    ADD HL,BC
    DEC A
    JR CURSOR_CELL_WINDOW_ROW
CURSOR_CELL_WINDOW_COLUMN:
    LD A,[CURSOR_LINE_COLUMN]
    LD C,A
    LD B,$00
    ADD HL,BC
    ADD HL,BC
CURSOR_CELL_DONE:
    POP DE
    POP BC
    POP AF
    RET
;; Colors the page line and margin markers.
SET_COLORS:
    LD A,[PAGE_LINE]
    CALL MOVE_PAGE_LINE_MARKER
    CALL COLOR_MARGIN_MARKERS
;; Sets the backdrop and the page view's colors from SCREEN_COLOR.
APPLY_SCREEN_COLOR:
    LD A,[SCREEN_COLOR]
    DEC A
    LD B,$00
    LD C,A
    PUSH BC
    LD HL,BACKDROP_COLORS
    ADD HL,BC
    LD C,[HL]
    LD B,$07
    CALL WRITE_REGISTER_SAFE
    POP BC
    LD HL,PAGE_VIEW_COLORS
    ADD HL,BC
    LD A,[HL]
    LD [PAGE_VIEW_COLOR],A
    LD B,$11
    LD HL,$2118
APPLY_SCREEN_COLOR_ROW:
    PUSH AF
    LD DE,$00D8
    CALL FILL_VRAM_SAFE
    LD DE,$0100
    ADD HL,DE
    POP AF
    DJNZ APPLY_SCREEN_COLOR_ROW
    CALL COLOR_SCREEN
    LD A,[EDIT_FLAGS]
    BIT 2,A
    JP NZ,DRAW_PAGE_VIEW
    CALL DRAW_PAGE_VIEW_LINES
    JP DRAW_SCREEN_LINES
;; Colors the margin markers' patterns for SCREEN_COLOR.
COLOR_MARGIN_MARKERS:
    LD A,[SCREEN_COLOR]
    DEC A
    LD BC,MARKER_COLORS
    ADD A,C
    LD C,A
    JR NC,COLOR_MARGIN_MARKERS_FILL
    INC B
COLOR_MARGIN_MARKERS_FILL:
    LD A,[BC]
    LD B,$02
    LD HL,$2108
    CALL FILL_MARKER_COLOR
    LD B,$01
    LD HL,$2310
;; Fills B markers' patterns with a color, 6 bytes each 8 apart.
;; In: A = the color, B = the markers, HL = where
FILL_MARKER_COLOR:
    PUSH AF
    LD DE,$0006
    CALL FILL_VRAM_SAFE
    LD DE,$0008
    ADD HL,DE
    POP AF
    DJNZ FILL_MARKER_COLOR
    RET
BACKDROP_COLORS:
    .byte $0F, $0C, $01, $0E, $07, $07, $0C
PAGE_VIEW_COLORS:
    .byte $10, $10, $F0, $10, $10, $1F, $1F
MARKER_COLORS:
    .byte $10, $10, $50, $10, $10
;; Draws a cell of the screen's lines of text.
;; In: B = the column, C = the row
DRAW_SCREEN_CELL:
    PUSH BC
    LD A,C
    ADD A,A
    ADD A,A
    LD C,A
    ADD A,A
    ADD A,A
    ADD A,A
    ADD A,C
    LD C,A
    LD A,B
    AND $FC
    ADD A,C
    ADD A,A
    LD B,$00
    LD C,A
    LD HL,SCREEN_LINE_FLAGS
    ADD HL,BC
    CALL PACK_FOUR_CHARACTERS
    POP BC
    LD A,$11
    ADD A,C
    LD C,B
    LD B,A
    JP DRAW_PACKED_CELL
;; The SUPER/SUBSCRIPT smart key's handler: asks for V or VI, then takes the text to raise or lower.
SUPER_SUBSCRIPT:
    CALL PLAY_SOUND_16
    CALL HEADING_IV
    .word TEXT_PRESS_V_OR_VI
    CALL LABEL_V
    .word TEXT_SUB_SCRIPT
    CALL LABEL_VI
    .word TEXT_SUPER_SCRIPT
    CALL SAVE_CURSOR
SUPER_SUBSCRIPT_KEY:
    CALL GET_KEY
    JR C,SUPER_SUBSCRIPT_DONE
    CP $85
    JR Z,SUBSCRIPT
    CP $86
    JR Z,SUPERSCRIPT
    CALL PLAY_ERROR
    JR SUPER_SUBSCRIPT_KEY
SUBSCRIPT:
    CALL PLAY_SOUND_16
    LD HL,TEXT_TYPE_SUBSCRIPT
    CALL SHOW_SCRIPT_PROMPT
    LD A,$1C
    CALL TYPE_CHARACTER
SUBSCRIPT_NEXT:
    CALL GET_SCRIPT_KEY
    CP $86
    JR Z,SUBSCRIPT_END
    CALL TYPE_CHARACTER
    JR SUBSCRIPT_NEXT
SUPERSCRIPT:
    CALL PLAY_SOUND_16
    LD HL,TEXT_TYPE_SUPERSCRIPT
    CALL SHOW_SCRIPT_PROMPT
    LD A,$1E
    CALL TYPE_CHARACTER
SUPERSCRIPT_NEXT:
    CALL GET_SCRIPT_KEY
    CP $86
    JR Z,SUPERSCRIPT_END
    CALL TYPE_CHARACTER
    JR SUPERSCRIPT_NEXT
;; Gets a key while a superscript or subscript is typed: arrows move, Backspace deletes, others type.
GET_SCRIPT_KEY:
    CALL GET_KEY
    JR C,GET_SCRIPT_KEY_ESCAPE
    CALL INSERT_CURSOR_KEY
    JR NC,GET_SCRIPT_KEY
    CP $08
    JR NZ,GET_SCRIPT_KEY_NOT_BACKSPACE
    CALL INSERT_BACKSPACE
    JR GET_SCRIPT_KEY
GET_SCRIPT_KEY_NOT_BACKSPACE:
    CP $0D
    RET NZ
    CALL PLAY_ERROR
    JR GET_SCRIPT_KEY
GET_SCRIPT_KEY_ESCAPE:
    POP HL
    RET
SUBSCRIPT_END:
    LD A,$1D
    JR SCRIPT_END
SUPERSCRIPT_END:
    LD A,$1F
SCRIPT_END:
    CALL TYPE_CHARACTER
    OR A
SUPER_SUBSCRIPT_DONE:
    RET
;; Shows the superscript or subscript prompt as a heading, with DONE.
SHOW_SCRIPT_PROMPT:
    LD A,$85
    CALL DRAW_HEADING
    CALL LABEL_VI
    .word TEXT_DONE
    RET
;; Deletes another character back, as BACKSPACE does when the key repeats.
BACKSPACE_AGAIN:
    CALL PLAY_SOUND_11
    CALL CHOOSE_BACKSPACE
    JP BACKSPACE_DO
;; The BACKSPACE key's handler: deletes the character before the cursor, doing nothing at the left margin.
BACKSPACE:
    CALL PLAY_SOUND_11
    LD A,[BACKSPACE_STATE]
    OR A
    JR NZ,BACKSPACE_REPEAT
    LD A,$01
    LD [BACKSPACE_STATE],A
    CALL SAVE_FOR_BACKSPACE
    CALL CHOOSE_BACKSPACE
BACKSPACE_REPEAT:
    LD HL,BACKSPACE_UNDO
    LD [UNDO_HANDLER],HL
BACKSPACE_DO:
    LD HL,[BACKSPACE_HANDLER]
    JP [HL]
BACKSPACE_AT_MARGIN:
    RET
BACKSPACE_DELETE:
    CALL IS_AT_LEFT_MARGIN
    RET Z
    CALL KEY_LEFT
    CALL NOTE_BACKSPACE_ROW
    CALL CURSOR_CELL
    LD [DELETED_AT],HL
    INC HL
    LD A,[HL]
    AND $7F
    CP $1D
    JR Z,BACKSPACE_KEEP_MARK
    CP $1F
    JR Z,BACKSPACE_KEEP_MARK
    CP $1C
    JP Z,BACKSPACE_SCRIPT_START
    CP $1E
    JP NZ,BACKSPACE_CLOSE_UP
BACKSPACE_SCRIPT_START:
    INC HL
    INC HL
    LD A,[HL]
    AND $7F
    CP $1D
    JP Z,BACKSPACE_SCRIPT_PAIR
    CP $1F
    JR NZ,BACKSPACE_KEEP_MARK
BACKSPACE_SCRIPT_PAIR:
    CALL BACKSPACE_CLOSE_UP
;; Closes up the line after a Backspace deletes, wrapping the next line's text back into it.
BACKSPACE_CLOSE_UP:
    LD A,[EDIT_FLAGS]
    BIT 2,A
    JR NZ,BACKSPACE_CLOSE_UP_WINDOW
    LD A,[CURSOR_LINE_COLUMN]
    SUB $24
    NEG
    CALL CLOSE_UP
    CALL COLLECT_LINE
    CALL CLEAR_BOTTOM_LINE
    LD A,$11
    CALL DRAW_LINE_AT_ROW
    CALL RESTORE_CURSOR
BACKSPACE_REDRAW:
    JP DRAW_SCREEN_LINES
BACKSPACE_CLOSE_UP_WINDOW:
    LD IX,CLOSE_UP_COUNTS
    LD A,[CURSOR_COLUMN]
    SUB $50
    NEG
    CALL CLOSE_UP
BACKSPACE_WINDOW_REDRAW:
    JP REDRAW_CURSOR_ROW
BACKSPACE_KEEP_MARK:
    LD A,[EDIT_FLAGS]
    BIT 2,A
    JR NZ,BACKSPACE_WINDOW_REDRAW
    JR BACKSPACE_REDRAW
;; Picks what Backspace does: nothing at the left margin (BACKSPACE_AT_MARGIN), else delete.
CHOOSE_BACKSPACE:
    LD A,[CURSOR_ROW]
    LD [BACKSPACE_ROW],A
    CALL IS_AT_LEFT_MARGIN
    LD HL,BACKSPACE_AT_MARGIN
    JR Z,CHOOSE_BACKSPACE_STORE
    LD HL,BACKSPACE_DELETE
CHOOSE_BACKSPACE_STORE:
    LD [BACKSPACE_HANDLER],HL
    RET
;; Out: zero = set at the left margin, A = CURSOR_LINE_COLUMN
IS_AT_LEFT_MARGIN:
    LD A,[CURSOR_COLUMN]
    LD B,A
    LD A,[LEFT_MARGIN]
    CP B
    LD A,[CURSOR_LINE_COLUMN]
    RET
;; Closes up a row over a deleted cell (a line in the moving window).
;; In: A = the cells to the row's end (to the line's end in the moving window)
CLOSE_UP:
    LD C,A
    DEC C
    RET Z
    LD DE,[DELETED_AT]
    LD HL,[DELETED_AT]
    INC HL
    INC HL
    LD B,$00
    SLA C
    LDIR
    DEC HL
    LD [HL],$00
    LD A,[EDIT_FLAGS]
    BIT 2,A
    RET NZ
    LD A,[CURSOR_ROW]
    CALL IS_LINE_CONTINUED
    RET Z
    LD [HL],$01
    RET
;; Tells whether a line of text goes on to a second or third row.
;; In: A = the row in the line (0-2)
IS_LINE_CONTINUED:
    CP $01
    LD DE,SCREEN_ROW_2_TEXT
    JR C,IS_LINE_CONTINUED_TEST
    LD DE,SCREEN_ROW_3_TEXT
    JR Z,IS_LINE_CONTINUED_TEST
    RET
IS_LINE_CONTINUED_TEST:
    LD A,[DE]
    OR A
    RET
;; Notes the cursor's row for Backspace, at each delete.
NOTE_BACKSPACE_ROW:
    LD A,[EDIT_FLAGS]
    BIT 2,A
    JR NZ,NOTE_BACKSPACE_ROW_WINDOW
    LD HL,BACKSPACE_ROW
    LD A,[CURSOR_ROW]
    CP [HL]
    RET Z
    LD [HL],A
    RET
NOTE_BACKSPACE_ROW_WINDOW:
    XOR A
    RET
REDRAW_CURSOR_ROW:
    LD A,[CURSOR_ROW]
    LD C,A
    LD B,$24
REDRAW_CURSOR_ROW_NEXT:
    PUSH BC
    DEC B
    CALL REDRAW_CELL
    POP BC
    DJNZ REDRAW_CURSOR_ROW_NEXT
    RET
;; Collects the screen's line into LINE_BUFFER, with hi-lite codes for its hi-lited parts.
COLLECT_LINE:
    XOR A
    LD [COLLECT_HI_LITE],A
    CALL CLEAR_COLLECT_BUFFER
    LD HL,SCREEN_LINE_FLAGS
    LD DE,LINE_BUFFER
COLLECT_LINE_NEXT:
    LD A,[COLLECT_HI_LITE]
    ADD A,[HL]
    JP P,COLLECT_LINE_CHARACTER
    LD A,[HL]
    AND $80
    LD [COLLECT_HI_LITE],A
    BIT 7,A
    LD A,$13
    JR NZ,COLLECT_LINE_MARK
    LD A,$14
COLLECT_LINE_MARK:
    LD [DE],A
    INC DE
    INC C
COLLECT_LINE_CHARACTER:
    INC HL
    LD A,[HL]
    LD [DE],A
    CALL IS_LINE_END
    JR Z,COLLECT_LINE_DONE
    INC HL
    CP $01
    JR Z,COLLECT_LINE_NEXT
    OR A
    JR Z,COLLECT_LINE_DONE
    INC C
    INC DE
    DJNZ COLLECT_LINE_NEXT
COLLECT_LINE_DONE:
    RET
;; Empties LINE_BUFFER.
;; Out: B = LINE_WIDTH
CLEAR_COLLECT_BUFFER:
    LD HL,LINE_BUFFER
    LD [LINE_READ_POINTER],HL
    LD DE,LINE_BUFFER_1
    LD BC,$0059
    LD [HL],$00
    LDIR
    LD A,[LINE_WIDTH]
    LD B,A
    RET
;; Finds the cursor's cell and places the cursor.
RESTORE_CURSOR:
    CALL FIND_CURSOR_CELL
    JP PLACE_CURSOR
BACKSPACE_UNDO:
    XOR A
    LD [BACKSPACE_STATE],A
    LD A,[EDIT_FLAGS]
    BIT 2,A
    JP NZ,BACKSPACE_UNDO_WINDOW
    LD HL,UNDO_BUFFER
    LD DE,[WORKSPACE_TOP]
    LD BC,$04C8
    LDIR
    LD DE,SCREEN_LINE_FLAGS
    LD BC,$00D8
    LDIR
    CALL DRAW_PAGE_VIEW_LINES
    JP DRAW_SCREEN_LINES
BACKSPACE_UNDO_WINDOW:
    LD HL,UNDO_BUFFER
    LD DE,WORKSPACE
    LD BC,$0C80
    LDIR
    JP DRAW_PAGE_VIEW
;; Saves the screen's text in UNDO_BUFFER so UNDO can undo Backspace.
SAVE_FOR_BACKSPACE:
    LD A,[EDIT_FLAGS]
    BIT 2,A
    JP NZ,SAVE_FOR_BACKSPACE_WINDOW
    LD HL,[WORKSPACE_TOP]
    LD DE,UNDO_BUFFER
    LD BC,$04C8
    LDIR
    LD HL,SCREEN_LINE_FLAGS
    LD BC,$00D8
    LDIR
    RET
SAVE_FOR_BACKSPACE_WINDOW:
    LD HL,WORKSPACE
    LD DE,UNDO_BUFFER
    LD BC,$0C80
    LDIR
    RET
;; Finds the start of the word just typed.
;; Out: B = its length
FIND_WORD_START:
    LD HL,[TYPED_AT]
    INC HL
    LD [WORD_SCAN],HL
    LD B,$00
FIND_WORD_START_NEXT:
    LD HL,[WORD_SCAN]
    LD A,[HL]
    CALL IS_WORD_BREAK
    JR Z,FIND_WORD_START_DONE
    INC B
    DEC HL
    DEC HL
    LD DE,SCREEN_LINE_FLAGS
    LD [WORD_SCAN],HL
    OR A
    SBC HL,DE
    JR Z,FIND_WORD_START_DONE
    JR C,FIND_WORD_START_DONE
    JR FIND_WORD_START_NEXT
FIND_WORD_START_DONE:
    LD A,B
    LD [WORD_LENGTH],A
;; Tells a character that ends a word: 0, 1, space, period, comma and the like (hi-lite ignored).
;; Out: zero = set if it ends a word
IS_WORD_BREAK:
    AND $7F
    CP $00
    JR Z,IS_WORD_BREAK_DONE
    CP $01
    JR Z,IS_WORD_BREAK_DONE
    CP $20
    JR Z,IS_WORD_BREAK_DONE
    CP $2E
    JR Z,IS_WORD_BREAK_DONE
    CP $2C
    JR Z,IS_WORD_BREAK_DONE
    CP $3A
    JR Z,IS_WORD_BREAK_DONE
    CP $3B
    JR Z,IS_WORD_BREAK_DONE
    CP $3F
    JR Z,IS_WORD_BREAK_DONE
    CP $21
    JR Z,IS_WORD_BREAK_DONE
IS_WORD_BREAK_DONE:
    RET
;; FILL_VRAM while the frame interrupt leaves the video display processor alone (VDP_BUSY).
FILL_VRAM_SAFE:
    PUSH AF
    LD A,$01
    LD [VDP_BUSY],A
    POP AF
    PUSH BC
    PUSH HL
    PUSH HL
    LD HL,FILL_VRAM_SAFE_DONE
    EX [SP],HL
    JP FILL_VRAM
FILL_VRAM_SAFE_DONE:
    POP HL
    POP BC
    JP VDP_DONE
;; INIT_TABLE while the frame interrupt leaves the video display processor alone (VDP_BUSY).
INIT_TABLE_SAFE:
    PUSH AF
    LD A,$01
    LD [VDP_BUSY],A
    POP AF
    PUSH HL
    LD HL,VDP_DONE
    EX [SP],HL
    JP INIT_TABLE
PUT_VRAM_SAFE:
    PUSH AF
    LD A,$01
    LD [VDP_BUSY],A
    POP AF
    PUSH HL
    LD HL,VDP_DONE
    EX [SP],HL
    JP PUT_VRAM
;; WRITE_REGISTER while the frame interrupt leaves the video display processor alone (VDP_BUSY).
WRITE_REGISTER_SAFE:
    PUSH AF
    LD A,$01
    LD [VDP_BUSY],A
    POP AF
    PUSH HL
    LD HL,VDP_DONE
    EX [SP],HL
    JP WRITE_REGISTER
;; WRITE_VRAM while the frame interrupt leaves the video display processor alone (VDP_BUSY).
WRITE_VRAM_SAFE:
    PUSH AF
    LD A,$01
    LD [VDP_BUSY],A
    POP AF
    PUSH HL
    LD HL,VDP_DONE
    EX [SP],HL
    JP WRITE_VRAM
;; READ_VRAM while the frame interrupt leaves the video display processor alone (VDP_BUSY).
READ_VRAM_SAFE:
    PUSH AF
    LD A,$01
    LD [VDP_BUSY],A
    POP AF
    PUSH HL
    LD HL,VDP_DONE
    EX [SP],HL
    JP READ_VRAM
VDP_DONE:
    PUSH HL
    LD HL,VDP_BUSY
    RES 0,[HL]
    BIT 7,[HL]
    LD [HL],$00
    POP HL
    JP NZ,NMI_HANDLER
    RET
;; The frame interrupt (EOS's NMI vector): sounds, controllers and TICKS. While a routine uses the video display
;; processor (VDP_BUSY bit 0) it only sets VDP_BUSY bit 7, and VDP_DONE runs it afterwards.
NMI_HANDLER:
    PUSH AF
    LD A,[VDP_BUSY]
    BIT 0,A
    JR Z,NMI_HANDLER_WORK
    SET 7,A
    LD [VDP_BUSY],A
    JR NMI_HANDLER_DONE
NMI_HANDLER_WORK:
    PUSH BC
    PUSH DE
    PUSH HL
    PUSH IX
    PUSH IY
    EX AF,AF'
    PUSH AF
    EXX
    PUSH HL
    PUSH DE
    PUSH BC
    CALL SOUNDS
    LD A,$03
    LD IX,CONTROLLER_1_JOYSTICK
    CALL POLLER
    CALL COUNT_NAME_TABLE_DELAY
    LD A,[TICKS]
    INC A
    LD [TICKS],A
    POP BC
    POP DE
    POP HL
    EXX
    POP AF
    EX AF,AF'
    POP IY
    POP IX
    POP HL
    POP DE
    CALL READ_REGISTER
    LD [VDP_STATUS_BYTE],A
    POP BC
NMI_HANDLER_DONE:
    POP AF
    RETN
;; Types a character over the moving window's text.
TYPE_IN_WINDOW:
    PUSH AF
    LD A,[CURSOR_LINE_COLUMN]
    CP $23
    CALL Z,SCROLL_LINE_LEFT
    CALL CURSOR_CELL
    LD A,$00
    LD [HL],A
    INC HL
    POP AF
    PUSH AF
    LD B,A
    CALL IS_LINE_END
    JR NZ,TYPE_IN_WINDOW_STORE
    LD A,[HL]
    OR A
    JR Z,TYPE_IN_WINDOW_LINE_END
    JP PLAY_ERROR
TYPE_IN_WINDOW_LINE_END:
    LD A,B
TYPE_IN_WINDOW_STORE:
    LD A,[EDIT_FLAGS]
    AND $01
    JR Z,TYPE_IN_WINDOW_PUT
    LD A,$80
TYPE_IN_WINDOW_PUT:
    OR B
    LD [HL],A
    LD A,[CURSOR_LINE_COLUMN]
    LD B,A
    LD A,[CURSOR_ROW]
    LD C,A
    CALL IS_SCREEN_SHOWN
    CALL NZ,REDRAW_CELL
    POP AF
    CP $0C
    JR TYPE_IN_WINDOW_NOT_PAGE_BREAK
TYPE_IN_WINDOW_PAGE_BREAK:
    CALL PAGE_LINE_TOP
    JR WINDOW_NEW_LINE
TYPE_IN_WINDOW_NOT_PAGE_BREAK:
    CP $0D
    JR Z,WINDOW_NEW_LINE
    LD A,[CURSOR_COLUMN]
    LD B,A
    LD A,[RIGHT_MARGIN]
    CP B
    JR NZ,TYPE_IN_WINDOW_ADVANCE
    CALL CURSOR_CELL
    LD A,[LINE_WIDTH]
    LD B,A
    INC HL
    LD A,[HL]
    CALL IS_WORD_BREAK
    JR Z,WINDOW_NEW_LINE
    PUSH HL
    POP DE
TYPE_IN_WINDOW_FIND_BREAK:
    LD A,[HL]
    CALL IS_WORD_BREAK
    JR Z,TYPE_IN_WINDOW_WRAP
    DEC HL
    DEC HL
    DJNZ TYPE_IN_WINDOW_FIND_BREAK
    JR WINDOW_NEW_LINE
TYPE_IN_WINDOW_WRAP:
    LD A,[CURSOR_ROW]
    PUSH AF
    PUSH HL
    PUSH DE
    CALL WINDOW_NEW_LINE
    POP BC
    POP HL
    POP AF
    CP $13
    JR NZ,TYPE_IN_WINDOW_WRAP_NEXT
    LD DE,$FF60
    ADD HL,DE
    PUSH HL
    PUSH BC
    POP HL
    ADD HL,DE
    PUSH HL
    POP BC
    POP HL
TYPE_IN_WINDOW_WRAP_NEXT:
    INC HL
    INC HL
    LD A,[HL]
    LD [HL],$00
    PUSH HL
    PUSH BC
    CALL TYPE_CHARACTER
    POP BC
    POP HL
    LD A,B
    CP H
    JR NZ,TYPE_IN_WINDOW_WRAP_NEXT
    LD A,C
    CP L
    JR NZ,TYPE_IN_WINDOW_WRAP_NEXT
    CALL IS_SCREEN_SHOWN
    JP NZ,DRAW_PAGE_VIEW
    RET
TYPE_IN_WINDOW_ADVANCE:
    CALL CURSOR_COLUMN_RIGHT
    CALL PLACE_CURSOR
    JP CURSOR_RIGHT
;; Starts a new line in the moving window, scrolling at its bottom.
WINDOW_NEW_LINE:
    CALL PAGE_LINE_DOWN
    LD A,[CURSOR_ROW]
    CP $13
    JR Z,WINDOW_NEW_LINE_SCROLL
    INC A
    LD [CURSOR_ROW],A
    CALL PLAY_SOUND_16
    JR WINDOW_NEW_LINE_MARGIN
WINDOW_NEW_LINE_SCROLL:
    CALL PLAY_SOUND_16
    LD A,[REFORMAT_MODE]
    CP $00
    JR Z,WINDOW_NEW_LINE_READ
    CALL DROP_TOP_LINE
    JR WINDOW_NEW_LINE_CLEAR
WINDOW_NEW_LINE_READ:
    CALL SCROLL_UP_LINE
    JR NC,WINDOW_NEW_LINE_MARGIN
WINDOW_NEW_LINE_CLEAR:
    LD HL,WINDOW_FLAGS
    PUSH HL
    LD A,$00
    LD [HL],A
    INC HL
    LD A,$00
    LD [HL],A
    INC HL
    PUSH HL
    POP DE
    POP HL
    LD BC,$009E
    LDIR
WINDOW_NEW_LINE_MARGIN:
    LD A,[LEFT_MARGIN]
    LD [CURSOR_COLUMN],A
    CALL WINDOW_LEFT_EDGE
    EX DE,HL
    LD HL,[WORKSPACE_TOP]
    EX DE,HL
    LD [WORKSPACE_TOP],HL
    LD A,[CURSOR_ROW]
    CP $13
    JR Z,WINDOW_NEW_LINE_REDRAW
    OR A
    SBC HL,DE
    JR Z,WINDOW_NEW_LINE_CURSOR
WINDOW_NEW_LINE_REDRAW:
    CALL IS_SCREEN_SHOWN
    RET Z
    CALL DRAW_PAGE_VIEW
WINDOW_NEW_LINE_CURSOR:
    CALL IS_SCREEN_SHOWN
    RET Z
    CALL PLACE_CURSOR
    LD A,[CURSOR_COLUMN]
    JP MOVE_COLUMN_MARKER
;; Scrolls the moving window left as the cursor moves past its edge.
SCROLL_LINE_LEFT:
    LD HL,[WORKSPACE_TOP]
    LD DE,WORKSPACE_SCROLL_LIMIT
    LD B,$04
    LD A,[CURSOR_LINE_COLUMN]
    LD C,A
SCROLL_LINE_LEFT_NEXT:
    LD A,D
    CP H
    JR NZ,SCROLL_LINE_LEFT_STEP
    LD A,E
    CP L
    JR Z,SCROLL_LINE_LEFT_END
SCROLL_LINE_LEFT_STEP:
    DEC C
    INC HL
    INC HL
    DJNZ SCROLL_LINE_LEFT_NEXT
    LD [WORKSPACE_TOP],HL
    LD A,C
    LD [CURSOR_LINE_COLUMN],A
    CALL IS_SCREEN_SHOWN
    CALL NZ,SCROLL_PAGE_VIEW_LEFT
    JR SCROLL_LINE_LEFT_DONE
SCROLL_LINE_LEFT_END:
    LD [WORKSPACE_TOP],HL
    LD A,C
    LD [CURSOR_LINE_COLUMN],A
    CALL IS_SCREEN_SHOWN
    CALL NZ,DRAW_PAGE_VIEW
SCROLL_LINE_LEFT_DONE:
    CALL IS_SCREEN_SHOWN
    CALL NZ,PLACE_CURSOR
    RET
;; Finds the moving window's left edge for the cursor's column, and the cursor's column in it
;; (CURSOR_LINE_COLUMN): the left margin before column 35, the cursor's column before 44, else
;; WORKSPACE_SCROLL_LIMIT.
;; Out: HL = the edge's cell
WINDOW_LEFT_EDGE:
    XOR A
    LD [CURSOR_LINE_COLUMN],A
    LD A,[CURSOR_COLUMN]
    CP $23
    JR NC,WINDOW_LEFT_EDGE_FAR
    LD A,[LEFT_MARGIN]
    LD B,A
    LD A,[CURSOR_COLUMN]
    SUB B
    LD [CURSOR_LINE_COLUMN],A
    LD A,[LEFT_MARGIN]
    JR WINDOW_LEFT_EDGE_FROM
WINDOW_LEFT_EDGE_FAR:
    LD A,[CURSOR_COLUMN]
WINDOW_LEFT_EDGE_FROM:
    CP $2C
    JR NC,WINDOW_LEFT_EDGE_SCROLLED
    LD HL,WORKSPACE
    ADD A,A
    LD E,A
    LD D,$00
    ADD HL,DE
    RET
WINDOW_LEFT_EDGE_SCROLLED:
    LD HL,WORKSPACE_SCROLL_LIMIT
    LD A,[LEFT_MARGIN]
    LD B,A
    LD A,[CURSOR_COLUMN]
    SUB B
    ADD A,$D4
    LD [CURSOR_LINE_COLUMN],A
    RET
;; Scrolls the moving window to show the cursor's column (WINDOW_LEFT_EDGE).
SCROLL_WINDOW_TO_CURSOR:
    CALL WINDOW_LEFT_EDGE
    LD [WORKSPACE_TOP],HL
    RET
;; Types a page end ($0C).
;; Out: carry = clear
INSERT_PAGE_BREAK:
    LD A,$0C
    CALL TYPE_CHARACTER
    OR A
    RET
RULER_PATTERNS:
    .byte $08, $18, $08, $08, $08, $1C, $00, $F9, $30, $50, $90, $F8, $10, $10, $00, $FC
    .byte $09, $09, $09, $09, $09, $09, $09, $09, $09, $09, $09, $09, $09, $09, $09, $39
    .byte $09, $09, $09, $39, $09, $09, $09, $09, $20, $60, $20, $20, $20, $70, $00, $FC
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $FF, $09, $09, $09, $09, $09, $09, $09
    .byte $FC, $00, $00, $00, $00, $00, $00, $00, $09, $09, $09, $09, $09, $09, $09, $09
    .byte $09, $09, $09, $39, $09, $09, $09, $09, $09, $09, $09, $09, $09, $09, $09, $39
    .byte $09, $09, $09, $09, $09, $09, $F9, $00, $00, $00, $00, $00, $00, $00, $FC, $00
    .byte $F8, $00, $00, $00, $00, $00, $00, $00, $FC, $00, $00, $00, $00, $00, $00, $00
    .byte $09, $09, $09, $09, $09, $09, $09, $09, $10, $10, $10, $10, $10, $10, $10, $50
    .byte $10, $10, $10, $10, $10, $10, $10, $50, $50, $50, $50, $50, $50, $50, $50, $50
    .byte $50, $50, $50, $50, $50, $50, $50, $50, $50, $50, $50, $50, $50, $50, $50, $50
    .byte $10, $10, $10, $10, $10, $10, $10, $50, $00, $00, $00, $00, $00, $00, $00, $00
    .byte $50, $50, $50, $50, $50, $50, $50, $50, $50, $50, $50, $50, $50, $50, $50, $50
    .byte $50, $50, $50, $50, $50, $50, $50, $50, $50, $50, $50, $50, $50, $50, $50, $50
    .byte $50, $50, $50, $50, $50, $50, $50, $50, $50, $50, $50, $50, $50, $50, $50, $50
    .byte $50, $50, $50, $50, $50, $50, $50, $50, $50, $00, $00, $00, $00, $00, $00, $00
    .byte $50, $50, $50, $50, $50, $50, $50, $50, $50, $50, $50, $50, $50, $50, $50, $50
RULER_LEGAL_ENDS:
    .byte $21, $18, $21, $22, $41, $18, $41, $81, $61, $18, $42, $81
RULER_LETTER_ENDS:
    .byte $21, $18, $81, $81, $41, $18, $81, $81, $61, $18, $21, $62
RULER_MARKS:
    .byte $81, $18, $41, $81, $A1, $18, $61, $81, $C1, $18, $42, $81, $E1, $18, $41, $81
    .byte $01, $19, $22, $00, $21, $19, $21, $00, $41, $19, $01, $02, $61, $19, $22, $00
    .byte $81, $19, $41, $00, $A1, $19, $21, $00, $C1, $19, $22, $00
RULER_LEGAL_SIDE:
    .byte $E1, $19, $41, $00, $01, $1A, $22, $00, $20, $1A, $00, $01, $21, $1A, $01, $02
RULER_LETTER_SIDE:
    .byte $E1, $19, $21, $00, $01, $1A, $20, $21, $20, $1A, $00, $00, $21, $1A, $00, $00
;; Draws the frame of the page rulers (DRAW_LIST_RULER_FRAME).
DRAW_RULER_FRAME:
    LD IX,DRAW_LIST_RULER_FRAME
    JP RUN_DRAW_LIST
DRAW_LIST_RULER_FRAME:
    .byte $03
    .word RULER_PATTERNS, $0108
    .byte $10, $03
    .byte $03
    .word RULER_PATTERNS + $30, $0408
    .byte $08, $01
    .byte $03
    .word RULER_PATTERNS + $38, $0808
    .byte $10, $02
    .byte $03
    .word RULER_PATTERNS + $58, $0A08
    .byte $08, $01
    .byte $03
    .word RULER_PATTERNS + $60, $1008
    .byte $10, $01
    .byte $03
    .word RULER_PATTERNS + $70, $1100
    .byte $18, $01
    .byte $03
    .word RULER_PATTERNS + $88, $2108
    .byte $10, $03
    .byte $03
    .word RULER_PATTERNS + $B8, $2408
    .byte $08, $01
    .byte $03
    .word RULER_PATTERNS + $C0, $2808
    .byte $10, $02
    .byte $03
    .word RULER_PATTERNS + $E0, $2A08
    .byte $08, $01
    .byte $03
    .word RULER_PATTERNS + $E8, $3008
    .byte $10, $01
    .byte $03
    .word RULER_PATTERNS + $F8, $3100
    .byte $18, $01
    .byte 0
;; Draws the page rulers for letter or legal paper (EDIT_FLAGS bit 7).
DRAW_PAGE_RULERS:
    CALL DRAW_RULER_FRAME
    LD A,[EDIT_FLAGS]
    AND $80
    JR NZ,DRAW_PAGE_RULERS_LEGAL
    LD IX,RULER_LETTER_ENDS
    LD B,$03
    CALL WRITE_VRAM_WORDS
    LD IX,RULER_MARKS
    LD B,$0B
    CALL WRITE_VRAM_WORDS
    LD IX,RULER_LETTER_SIDE
    LD B,$04
    CALL WRITE_VRAM_WORDS
    JR DRAW_PAGE_RULERS_DONE
DRAW_PAGE_RULERS_LEGAL:
    LD IX,RULER_LEGAL_ENDS
    LD B,$03
    CALL WRITE_VRAM_WORDS
    LD IX,RULER_MARKS
    LD B,$0B
    CALL WRITE_VRAM_WORDS
    LD IX,RULER_LEGAL_SIDE
    LD B,$04
    CALL WRITE_VRAM_WORDS
DRAW_PAGE_RULERS_DONE:
    CALL COLOR_MARGIN_MARKERS
    RET
;; Writes B words to video RAM from a list of address and word pairs.
;; In: IX = the list, B = the words
WRITE_VRAM_WORDS:
    PUSH BC
    PUSH IX
    PUSH IX
    POP HL
    INC HL
    INC HL
    LD D,[IX+$01]
    LD E,[IX+$00]
    LD BC,$0002
    CALL WRITE_VRAM_SAFE
    POP IX
    LD BC,$0004
    ADD IX,BC
    POP BC
    DJNZ WRITE_VRAM_WORDS
    RET
;; The PRINT key's handler: prints the hi-lited text, the screen or the workspace.
PRINT:
    LD [PRINT_STACK],SP
    CALL PLAY_SOUND_16
    CALL INIT_PRINT
    CALL SHOW_PRINT_LABELS
PRINT_WHAT_KEY:
    LD A,$03
    CALL GET_ANSWER_KEY
    RET C
    PUSH AF
    CALL PLAY_SOUND_16
    POP AF
    CP $83
    JR Z,PRINT_HI_LITE
    CP $84
    JR Z,PRINT_SCREEN
    CP $85
    JR Z,PRINT_WORKSPACE
    JR PRINT_WHAT_KEY
PRINT_HI_LITE:
    LD HL,PRINT_FLAGS
    SET 2,[HL]
    RES 3,[HL]
    RES 4,[HL]
    CALL IS_ANYTHING_HI_LITED
    RET C
    CALL SHOW_PRINT_OPTIONS
    JP PRINT_OPTIONS_KEY
PRINT_SCREEN:
    LD HL,PRINT_FLAGS
    SET 3,[HL]
    RES 2,[HL]
    RES 4,[HL]
    CALL SHOW_PRINT_OPTIONS
    JR PRINT_OPTIONS_KEY
PRINT_WORKSPACE:
    LD HL,PRINT_FLAGS
    SET 4,[HL]
    RES 2,[HL]
    RES 3,[HL]
    CALL SHOW_PRINT_OPTIONS
PRINT_OPTIONS_KEY:
    CALL _END_RD_KBD
    JR NC,PRINT_OPTIONS_KEY
    PUSH AF
    CALL _START_RD_KBD
    POP AF
    JR NZ,PRINT_OPTIONS_KEY
    CP $1B
    RET Z
    CP $95
    JP Z,PRINT_START
    AND $F7
    CP $86
    JR Z,PRINT_OPTIONS_ERROR
    PUSH AF
    CALL PLAY_SOUND_16
    POP AF
    CP $82
    JR Z,TOGGLE_SINGLE_SHEET
    CP $83
    JR Z,NEXT_FIRST_PAGE_NUMBER
    CP $84
    JR Z,TOGGLE_AUTO_PAGE_NUMBER
    CP $85
    JP Z,PRINT_START
PRINT_OPTIONS_ERROR:
    CALL PLAY_ERROR
    JR PRINT_OPTIONS_KEY
TOGGLE_SINGLE_SHEET:
    LD HL,SINGLE_SHEET_COUNT
    INC [HL]
    BIT 0,[HL]
    JR NZ,TOGGLE_FAN_FOLD_ON
    LD HL,PRINT_FLAGS
    RES 0,[HL]
    LD A,$81
    LD HL,TEXT_SINGLE_SHEET
    CALL DRAW_HEADING
    LD A,$02
    LD HL,TEXT_FAN_FOLD_ASK
    CALL DRAW_SMART_KEY_LABEL
    JR TOGGLE_SINGLE_SHEET_DONE
TOGGLE_FAN_FOLD_ON:
    LD HL,PRINT_FLAGS
    SET 0,[HL]
    LD A,$81
    LD HL,TEXT_FAN_FOLD
    CALL DRAW_HEADING
    LD A,$02
    LD HL,TEXT_SINGLE_SHEET_ASK
    CALL DRAW_SMART_KEY_LABEL
TOGGLE_SINGLE_SHEET_DONE:
    JP PRINT_OPTIONS_KEY
NEXT_FIRST_PAGE_NUMBER:
    LD HL,FIRST_PAGE_NUMBER
    INC [HL]
    LD HL,TEXT_FIRST_PAGE_IS
    CALL COPY_LABEL
    LD A,[FIRST_PAGE_NUMBER]
    LD B,A
    CALL TWO_DIGITS
    LD HL,[LABEL_END]
    LD [HL],D
    INC HL
    LD [HL],E
    LD A,$03
    LD HL,LABEL_BUFFER
    CALL DRAW_SMART_KEY_LABEL
    JP PRINT_OPTIONS_KEY
TOGGLE_AUTO_PAGE_NUMBER:
    LD HL,AUTO_PAGE_COUNT
    INC [HL]
    BIT 0,[HL]
    JR NZ,TOGGLE_AUTO_PAGE_NUMBER_ON
    LD A,$04
    LD HL,TEXT_AUTO_PAGE_NUMBER
    CALL DRAW_SMART_KEY_LABEL
    LD HL,PRINT_FLAGS
    RES 1,[HL]
    JR TOGGLE_AUTO_PAGE_NUMBER_DONE
TOGGLE_AUTO_PAGE_NUMBER_ON:
    LD A,$04
    LD HL,TEXT_NO_PAGE_NUMBER
    CALL DRAW_SMART_KEY_LABEL
    LD HL,PRINT_FLAGS
    SET 1,[HL]
TOGGLE_AUTO_PAGE_NUMBER_DONE:
    JP PRINT_OPTIONS_KEY
PRINT_START:
    CALL PLAY_ESCAPE
    LD A,$05
    LD HL,TEXT_STOP_PRINT
    CALL DRAW_SMART_KEY_LABEL
    LD HL,PRINT_FLAGS
    BIT 2,[HL]
    JP NZ,PRINT_DOCUMENT
    BIT 3,[HL]
    JP NZ,PRINT_DOCUMENT
    JP PRINT_DOCUMENT
;; Shows the print options' heading and labels.
SHOW_PRINT_LABELS:
    LD A,$82
    LD HL,TEXT_PRINT_OPTIONS
    CALL DRAW_HEADING
    LD A,$03
    LD HL,TEXT_PRINT_HI_LITE
    CALL DRAW_SMART_KEY_LABEL
    LD A,$04
    LD HL,TEXT_PRINT_SCREEN
    CALL DRAW_SMART_KEY_LABEL
    LD A,$05
    LD HL,TEXT_PRINT_WORKSPACE
    CALL DRAW_SMART_KEY_LABEL
    LD A,$06
    LD HL,TEXT_NO_LABEL
    CALL DRAW_SMART_KEY_LABEL
    RET
;; Shows the paper's options: single sheet or fan fold, and the first page's number.
SHOW_PRINT_OPTIONS:
    LD A,$81
    LD HL,TEXT_SINGLE_SHEET
    CALL DRAW_HEADING
    LD A,$02
    LD HL,TEXT_FAN_FOLD_ASK
    CALL DRAW_SMART_KEY_LABEL
    LD HL,TEXT_FIRST_PAGE_IS
    CALL COPY_LABEL
    LD A,[FIRST_PAGE_NUMBER]
    LD B,A
    CALL TWO_DIGITS
    LD HL,[LABEL_END]
    LD [HL],D
    INC HL
    LD [HL],E
    LD A,$03
    LD HL,LABEL_BUFFER
    CALL DRAW_SMART_KEY_LABEL
    LD A,$04
    LD HL,TEXT_AUTO_PAGE_NUMBER
    CALL DRAW_SMART_KEY_LABEL
    LD A,$05
    LD HL,TEXT_PRINT
    CALL DRAW_SMART_KEY_LABEL
    LD A,$06
    LD HL,TEXT_NO_LABEL
    CALL DRAW_SMART_KEY_LABEL
    RET
;; Tells whether any of the text is hi-lited.
IS_ANYTHING_HI_LITED:
    XOR A
    CALL BACK_TO_TEXT_START
    XOR A
    LD [HI_LITE_FOUND],A
IS_ANYTHING_HI_LITED_NEXT:
    CALL NEXT_TEXT_CHAR
    JR Z,IS_ANYTHING_HI_LITED_DONE
    BIT 7,A
    JR Z,IS_ANYTHING_HI_LITED_NEXT
    LD A,$01
    LD [HI_LITE_FOUND],A
    JR IS_ANYTHING_HI_LITED_NEXT
IS_ANYTHING_HI_LITED_DONE:
    LD A,[HI_LITE_FOUND]
    OR A
    JR NZ,IS_ANYTHING_HI_LITED_YES
    SCF
    RET
IS_ANYTHING_HI_LITED_YES:
    OR A
    RET
;; Sets printing's defaults: the flags, the page's lines, the margins and the first page number.
INIT_PRINT:
    XOR A
    LD [SINGLE_SHEET_COUNT],A
    LD [AUTO_PAGE_COUNT],A
    LD [PRINT_FLAGS],A
    LD [PRINT_SCRIPT],A
    LD A,$0C
    LD [PRINT_PAGE_LINES],A
    LD A,[LEFT_MARGIN]
    INC A
    LD [PRINT_LEFT],A
    LD A,[RIGHT_MARGIN]
    INC A
    LD [PRINT_RIGHT],A
    LD A,[TOP_MARGIN]
    INC A
    LD [PRINT_TOP],A
    LD A,[BOTTOM_LINE]
    INC A
    LD [PRINT_BOTTOM],A
    LD A,$01
    LD [FIRST_PAGE_NUMBER],A
    LD B,$0A
    LD HL,PRINT_HELD_CHARACTER
INIT_PRINT_CLEAR:
    LD [HL],$20
    INC HL
    DJNZ INIT_PRINT_CLEAR
    RET
;; Prints the text, line by line and page by page.
PRINT_DOCUMENT:
    CALL START_PRINT_TEXT
    CALL START_PAGE
    CALL CLEAR_PRINT_LINES
    CALL START_PRINT_LINE
    CALL PRINT_NEXT_CHARACTER
    RET
;; Prints the text a character at a time, a line at each line's end, until the text or PRINT_ENDED ends it.
PRINT_NEXT_CHARACTER:
    CALL NEXT_PRINT_CHARACTER
    LD C,A
    JR Z,PRINT_NEXT_CHARACTER_DONE
    CALL PUT_PRINT_CHARACTER
    LD HL,PRINT_COLUMNS_LEFT
    DEC [HL]
    JR NZ,PRINT_NEXT_CHARACTER
    CALL TRIM_PRINT_LINE
    CALL PRINT_LINE_OUT
    CALL CHECK_PAGE_END
    CALL CLEAR_PRINT_LINES
    CALL START_PRINT_LINE
    LD A,[PRINT_ENDED]
    OR A
    JR NZ,PRINT_NEXT_CHARACTER_DONE
    JR PRINT_NEXT_CHARACTER
PRINT_NEXT_CHARACTER_DONE:
    RET
ABANDON_PRINT:
    CALL NEXT_PRINT_CHARACTER
    JR NZ,ABANDON_PRINT
    CALL PLAY_SOUND_16
    LD SP,[PRINT_STACK]
    RET
;; Gets the next character to print, from the screen (PRINT_FLAGS bit 3) or the whole text.
NEXT_PRINT_CHARACTER:
    LD HL,PRINT_FLAGS
    BIT 3,[HL]
    JP NZ,NEXT_LINE_CHAR
    JP NEXT_TEXT_CHAR
;; Notes that the text to print has ended.
END_PRINT:
    LD A,$01
    LD [PRINT_ENDED],A
    RET
;; Goes to the start of what is printed.
START_PRINT_TEXT:
    CALL _START_RD_KBD
    XOR A
    LD HL,PRINT_FLAGS
    BIT 3,[HL]
    JR NZ,START_PRINT_TEXT_SCREEN
    CALL BACK_TO_TEXT_START
    JR START_PRINT_TEXT_PAGE
START_PRINT_TEXT_SCREEN:
    CALL BACK_TO_SCREEN_START
START_PRINT_TEXT_PAGE:
    LD A,[FIRST_PAGE_NUMBER]
    LD [PRINT_PAGE_NUMBER],A
    XOR A
    LD [PRINT_ENDED],A
    LD [PRINT_STATE],A
    CALL CLEAR_PRINT_LINES
    RET
;; Clears the print lines: the text's, the superscripts' and the subscripts'.
CLEAR_PRINT_LINES:
    LD HL,PRINT_LINE
    LD IX,PRINT_SUPERSCRIPT_LINE
    LD DE,PRINT_SUBSCRIPT_LINE
    LD A,$20
    LD B,$FF
CLEAR_PRINT_LINES_NEXT:
    LD [HL],A
    LD [DE],A
    LD [IX+$00],A
    INC HL
    INC DE
    INC IX
    DJNZ CLEAR_PRINT_LINES_NEXT
    LD IY,PRINT_LINE
    LD IX,PRINT_SUPERSCRIPT_LINE
    LD DE,PRINT_SUBSCRIPT_LINE
    RET
;; Puts a character in the print line, acting on hi-lite, superscript and subscript codes (PRINT_CONTROLS).
;; In: C = the character
PUT_PRINT_CHARACTER:
    LD A,C
    AND $7F
    LD HL,PRINT_CONTROLS
    LD B,$0A
PUT_PRINT_CHARACTER_FIND:
    CP [HL]
    JR Z,PUT_PRINT_CHARACTER_CONTROL
    INC HL
    INC HL
    INC HL
    DJNZ PUT_PRINT_CHARACTER_FIND
    JR PUT_PRINT_CHARACTER_PLAIN
PUT_PRINT_CHARACTER_CONTROL:
    PUSH DE
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    POP DE
    JP [HL]
PUT_PRINT_CHARACTER_PLAIN:
    LD A,C
    LD HL,PRINT_FLAGS
    BIT 2,[HL]
    JR Z,PUT_PRINT_CHARACTER_STORE
    BIT 7,A
    JR Z,PUT_PRINT_CHARACTER_SKIP
    SET 7,[HL]
    JR PUT_PRINT_CHARACTER_STORE
PUT_PRINT_CHARACTER_SKIP:
    INC IY
    INC IX
    INC DE
    JR PUT_PRINT_CHARACTER_COUNT
PUT_PRINT_CHARACTER_STORE:
    AND $7F
    BIT 5,[HL]
    JR Z,PUT_PRINT_CHARACTER_MAIN
    LD HL,PRINT_HI_LITE_COUNT
    INC [HL]
PUT_PRINT_CHARACTER_MAIN:
    LD [IY+$00],A
    INC IY
    LD HL,PRINT_SCRIPT
    BIT 2,[HL]
    JR Z,PUT_PRINT_CHARACTER_SUPER
    LD [IX+$00],A
    DEC IY
    LD [IY+$00],$20
    INC IY
PUT_PRINT_CHARACTER_SUPER:
    INC IX
    BIT 3,[HL]
    JR Z,PUT_PRINT_CHARACTER_SUB
    LD [DE],A
    DEC IY
    LD [IY+$00],$20
    INC IY
PUT_PRINT_CHARACTER_SUB:
    INC DE
PUT_PRINT_CHARACTER_COUNT:
    LD HL,PRINT_COLUMN
    INC [HL]
    RET
;; Prints the print line, with its superscripts above and subscripts below.
PRINT_LINE_OUT:
    LD HL,PRINT_FLAGS
    BIT 2,[HL]
    JR Z,PRINT_LINE_OUT_SUPER
    BIT 7,[HL]
    JP Z,PRINT_LINE_OUT_DONE
PRINT_LINE_OUT_SUPER:
    LD HL,PRINT_SCRIPT
    BIT 0,[HL]
    JR Z,PRINT_LINE_OUT_MAIN
    LD HL,PRINT_SUPERSCRIPT_LINE
    LD A,[PRINT_COLUMN]
    LD [PRINT_LINE_LENGTH],A
    CALL PRINT_ONE_LINE
PRINT_LINE_OUT_MAIN:
    LD HL,PRINT_PAGE_LINES
    INC [HL]
    LD A,$0B
    CALL _PR_CH
    LD HL,PRINT_LINE
    LD A,[PRINT_COLUMN]
    LD [PRINT_LINE_LENGTH],A
    CALL PRINT_ONE_LINE
    LD HL,PRINT_PAGE_LINES
    INC [HL]
    LD A,$0B
    CALL _PR_CH
    LD HL,PRINT_SCRIPT
    BIT 1,[HL]
    JR Z,PRINT_LINE_OUT_SPACING
    LD HL,PRINT_SUBSCRIPT_LINE
    LD A,[PRINT_COLUMN]
    LD [PRINT_LINE_LENGTH],A
    CALL PRINT_ONE_LINE
PRINT_LINE_OUT_SPACING:
    LD A,[LINE_SPACING]
    SUB $02
    AND A
    JR Z,PRINT_LINE_OUT_DONE
    LD B,A
    LD A,[PRINT_PAGE_LINES]
    ADD A,B
    LD [PRINT_PAGE_LINES],A
PRINT_LINE_OUT_FEED:
    LD A,$0B
    CALL _PR_CH
    DJNZ PRINT_LINE_OUT_FEED
PRINT_LINE_OUT_DONE:
    LD HL,PRINT_FLAGS
    RES 7,[HL]
    LD HL,PRINT_SCRIPT
    RES 0,[HL]
    RES 1,[HL]
    RET
;; Starts a print line at the left margin.
START_PRINT_LINE:
    LD A,[PRINT_STATE]
    OR A
    JR Z,START_PRINT_LINE_MARGIN
    CALL SKIP_LINE_START_SPACES
START_PRINT_LINE_MARGIN:
    LD A,$01
    LD [PRINT_STATE],A
    LD A,[PRINT_LEFT]
    DEC A
    JR Z,START_PRINT_LINE_HELD
    LD B,A
START_PRINT_LINE_MARGIN_NEXT:
    INC DE
    INC IX
    INC IY
    DJNZ START_PRINT_LINE_MARGIN_NEXT
START_PRINT_LINE_HELD:
    LD [PRINT_COLUMN],A
    LD HL,PRINT_SCRIPT
    BIT 6,[HL]
    RET Z
    RES 6,[HL]
    LD HL,PRINT_HELD_CHARACTER
    LD A,[HL]
    LD [IY+$00],A
    INC IY
    LD HL,PRINT_SCRIPT
    BIT 2,[HL]
    JR Z,START_PRINT_LINE_HELD_SUPER
    LD [IX+$00],A
    DEC IY
    LD [IY+$00],$20
    INC IY
START_PRINT_LINE_HELD_SUPER:
    INC IX
    BIT 3,[HL]
    JR Z,START_PRINT_LINE_HELD_DONE
    LD [DE],A
    DEC IY
    LD [IY+$00],$20
    INC IY
START_PRINT_LINE_HELD_DONE:
    INC DE
    LD HL,PRINT_COLUMN
    INC [HL]
    LD HL,PRINT_HELD_CHARACTER
    LD [HL],$20
    RET
;; Skips the spaces at the start of a line that a wrap began.
SKIP_LINE_START_SPACES:
    LD HL,PRINT_SCRIPT
    BIT 5,[HL]
    RES 5,[HL]
    RET NZ
SKIP_LINE_START_SPACES_NEXT:
    CALL NEXT_PRINT_CHARACTER
    LD C,A
    JP Z,END_PRINT
    LD HL,PRINT_COLUMNS_LEFT
    DEC [HL]
    JR Z,SKIP_LINE_START_SPACES_LINE_END
    AND $7F
    CP $0D
    JR Z,SKIP_LINE_START_SPACES_LINE_END
    CP $0C
    JR Z,SKIP_LINE_START_SPACES_LINE_END
    CP $20
    JR Z,SKIP_LINE_START_SPACES_NEXT
    CP $00
    JR Z,SKIP_LINE_START_SPACES_NEXT
    CP $13
    JP Z,PRINT_CONTROL_HI_LITE
    CP $14
    JP Z,PRINT_CONTROL_HI_LITE_END
    CP $1D
    JP Z,PRINT_CONTROL_SUBSCRIPT_END
    CP $1C
    JP Z,PRINT_CONTROL_SUBSCRIPT
    CP $1E
    JP Z,PRINT_CONTROL_SUPERSCRIPT
    CP $1F
    JP Z,PRINT_CONTROL_SUPERSCRIPT_END
    LD A,C
    LD HL,PRINT_FLAGS
    BIT 2,[HL]
    JR Z,SKIP_LINE_START_SPACES_HOLD
    BIT 7,A
    JR NZ,SKIP_LINE_START_SPACES_HOLD
    LD A,$20
SKIP_LINE_START_SPACES_HOLD:
    LD HL,PRINT_HELD_CHARACTER
    LD [HL],A
    LD HL,PRINT_SCRIPT
    SET 6,[HL]
    RET
SKIP_LINE_START_SPACES_LINE_END:
    CALL PRINT_LINE_OUT
    POP HL
    JP START_PRINT_LINE
;; Starts a new page when the page is full or a page end was printed.
CHECK_PAGE_END:
    LD HL,PRINT_FLAGS
    BIT 6,[HL]
    RES 6,[HL]
    JR NZ,NEXT_PAGE
    LD A,[PRINT_BOTTOM]
    LD B,A
    LD A,[PRINT_PAGE_LINES]
    CP B
    RET C
NEXT_PAGE:
    LD HL,PRINT_PAGE_NUMBER
    INC [HL]
    LD HL,PRINT_FLAGS
    BIT 0,[HL]
    JR NZ,NEXT_PAGE_FEED
    CALL LABEL_V
    .word TEXT_PRINT
NEXT_PAGE_WAIT:
    PUSH DE
    PUSH IX
    PUSH IY
    CALL PLAY_BELL
    POP IY
    POP IX
    POP DE
    LD A,$05
    CALL GET_ANSWER_KEY
    JR C,NEXT_PAGE_ESCAPE
    CP $85
    JR NZ,NEXT_PAGE_WAIT
    CALL LABEL_V
    .word TEXT_STOP_PRINT
NEXT_PAGE_FEED:
    CALL START_PAGE
    RET
NEXT_PAGE_ESCAPE:
    POP HL
    JP ABANDON_PRINT
;; Starts a page: on fan fold paper feeds to the next page, prints the page number if asked, then feeds to the top
;; margin.
START_PAGE:
    XOR A
    LD [PRINT_HEAD_COLUMN],A
    LD A,$0D
    CALL _PR_CH
    LD HL,PRINT_FLAGS
    BIT 0,[HL]
    JR Z,START_PAGE_TOP
    LD A,[PRINT_PAGE_LINES]
    CP $0C
    JR Z,START_PAGE_TOP
START_PAGE_FEED_OUT:
    CP $90
    JR Z,START_PAGE_TOP
    PUSH AF
    LD A,$0B
    CALL _PR_CH
    POP AF
    INC A
    JR START_PAGE_FEED_OUT
START_PAGE_TOP:
    LD A,$0C
    LD [PRINT_PAGE_LINES],A
    BIT 1,[HL]
    CALL NZ,PRINT_PAGE_NUMBER_LINE
    LD A,[PRINT_PAGE_LINES]
    LD B,A
    LD A,[PRINT_TOP]
    DEC A
    SUB B
    JR Z,START_PAGE_DONE
    JR C,START_PAGE_DONE
    LD B,A
    LD A,[PRINT_PAGE_LINES]
    ADD A,B
    LD [PRINT_PAGE_LINES],A
START_PAGE_TOP_FEED:
    LD A,$0B
    CALL _PR_CH
    DJNZ START_PAGE_TOP_FEED
START_PAGE_DONE:
    RET
;; Prints a line with the page number at its right.
PRINT_PAGE_NUMBER_LINE:
    LD HL,PRINT_LINE
    LD A,[PRINT_RIGHT]
    SUB $03
    LD B,A
PRINT_PAGE_NUMBER_LINE_SPACES:
    LD [HL],$20
    INC HL
    DJNZ PRINT_PAGE_NUMBER_LINE_SPACES
    LD A,[PRINT_PAGE_NUMBER]
    LD B,A
    CALL TWO_DIGITS
    LD A,$20
    LD [HL],A
    INC HL
    LD [HL],D
    INC HL
    LD [HL],E
    INC HL
    LD [HL],$0D
    INC HL
    LD [HL],$0A
    INC HL
    LD [HL],$0B
    INC HL
    LD [HL],$03
    LD HL,PRINT_LINE
    CALL _PR_BUFF
    LD A,[PRINT_PAGE_LINES]
    ADD A,$03
    LD [PRINT_PAGE_LINES],A
    RET
;; Underlines the hi-lited characters just put in the print line with backspaces and underscores.
UNDERLINE_HI_LITE:
    LD A,[PRINT_HI_LITE_COUNT]
    LD B,A
UNDERLINE_HI_LITE_BACK:
    LD [IY+$00],$08
    INC IY
    DJNZ UNDERLINE_HI_LITE_BACK
    LD B,A
UNDERLINE_HI_LITE_LINE:
    LD [IY+$00],$5F
    INC IY
    DJNZ UNDERLINE_HI_LITE_LINE
    XOR A
    LD [PRINT_HI_LITE_COUNT],A
    LD HL,PRINT_FLAGS
    RES 5,[HL]
    RET
;; Pauses printing when key V is pressed, and stops it on Escape.
;; In: A = the key
CHECK_PRINT_PAUSE:
    CP $1B
    RET Z
    AND $F7
    CP $85
    PUSH AF
    CALL _START_RD_KBD
    POP AF
    RET NZ
    PUSH HL
    PUSH BC
    CALL LABEL_V
    .word TEXT_PRINT
    POP BC
    POP HL
CHECK_PRINT_PAUSE_WAIT:
    PUSH IX
    PUSH IY
    PUSH BC
    PUSH HL
    LD A,$05
    CALL GET_ANSWER_KEY
    POP HL
    POP BC
    POP IY
    POP IX
    RET C
    CP $85
    JR NZ,CHECK_PRINT_PAUSE_WAIT
    PUSH HL
    PUSH BC
    CALL LABEL_V
    .word TEXT_STOP_PRINT
    POP BC
    POP HL
    RET
;; Prints a line, or a line feed for a blank one.
PRINT_ONE_LINE:
    CALL FIND_FIRST_PRINTED
    CALL FIND_LAST_PRINTED
    LD A,[BLANK_LINES]
    CP $02
    JR NZ,PRINT_ONE_LINE_TEXT
    LD A,$0B
    CALL _PR_CH
    XOR A
    LD [BLANK_LINES],A
    RET
PRINT_ONE_LINE_TEXT:
    LD A,$0F
    CALL _PR_CH
    LD A,[FIRST_PRINTED]
    LD B,A
    LD A,[LAST_PRINTED]
    SUB B
    ADD A,$01
    LD [PRINTED_COUNT],A
    LD A,[FIRST_PRINTED]
    LD B,A
    LD A,[PRINT_HEAD_COLUMN]
    SUB B
    LD C,A
    LD A,[PRINT_LINE_LENGTH]
    LD B,A
    LD A,[PRINT_HEAD_COLUMN]
    SUB B
    LD B,A
    PUSH BC
    LD A,C
    BIT 7,A
    CALL NZ,NEGATE
    LD C,A
    LD A,B
    BIT 7,A
    CALL NZ,NEGATE
    CP C
    JR C,PRINT_BACKWARD_START
    POP BC
    LD A,C
    BIT 7,A
    JR NZ,PRINT_FORWARD_SPACE_OVER
    LD B,A
    CP $00
    JR Z,PRINT_FORWARD
PRINT_FORWARD_BACK_UP:
    LD A,$08
    CALL _PR_CH
    DJNZ PRINT_FORWARD_BACK_UP
    JR PRINT_FORWARD
PRINT_FORWARD_SPACE_OVER:
    NEG
    LD B,A
PRINT_FORWARD_SPACE_NEXT:
    LD A,$20
    CALL _PR_CH
    DJNZ PRINT_FORWARD_SPACE_NEXT
PRINT_FORWARD:
    LD A,[FIRST_PRINTED]
    DEC A
    LD E,A
    LD D,$00
    ADD HL,DE
    LD A,[PRINTED_COUNT]
    LD B,A
PRINT_FORWARD_NEXT:
    LD A,[HL]
    AND $7F
    INC HL
    CALL _PR_CH
    CALL _END_RD_KBD
    JR NC,PRINT_FORWARD_STEP
    CALL Z,CHECK_PRINT_PAUSE
    CP $1B
    JP Z,ABANDON_PRINT
    CALL NZ,_START_RD_KBD
PRINT_FORWARD_STEP:
    DJNZ PRINT_FORWARD_NEXT
    LD A,[PRINT_LINE_LENGTH]
    INC A
    JR PRINT_ONE_LINE_DONE
PRINT_BACKWARD_START:
    POP BC
    LD A,B
    BIT 7,A
    JR NZ,PRINT_BACKWARD_SPACE_OVER
    LD B,A
    CP $00
    JR Z,PRINT_BACKWARD
PRINT_BACKWARD_BACK_UP:
    LD A,$08
    CALL _PR_CH
    DJNZ PRINT_BACKWARD_BACK_UP
    JR PRINT_BACKWARD
PRINT_BACKWARD_SPACE_OVER:
    NEG
    LD B,A
PRINT_BACKWARD_SPACE_NEXT:
    LD A,$20
    CALL _PR_CH
    DJNZ PRINT_BACKWARD_SPACE_NEXT
PRINT_BACKWARD:
    LD A,[LAST_PRINTED]
    DEC A
    LD E,A
    LD D,$00
    ADD HL,DE
    LD A,$0E
    CALL _PR_CH
    LD A,[PRINTED_COUNT]
    LD B,A
PRINT_BACKWARD_NEXT:
    LD A,[HL]
    AND $7F
    DEC HL
    CALL _PR_CH
    CALL _END_RD_KBD
    JR NC,PRINT_BACKWARD_STEP
    CALL Z,CHECK_PRINT_PAUSE
    CP $1B
    JP Z,ABANDON_PRINT
    CALL NZ,_START_RD_KBD
PRINT_BACKWARD_STEP:
    DJNZ PRINT_BACKWARD_NEXT
    LD A,[FIRST_PRINTED]
    DEC A
PRINT_ONE_LINE_DONE:
    LD [PRINT_HEAD_COLUMN],A
    XOR A
    LD [BLANK_LINES],A
    RET
;; Out: A = -A
NEGATE:
    NEG
    RET
;; Finds the first character of the print line that isn't a space.
;; In: HL = the line
FIND_FIRST_PRINTED:
    PUSH HL
    LD A,$20
    LD C,$00
    LD B,$FF
FIND_FIRST_PRINTED_NEXT:
    INC C
    CP [HL]
    JR NZ,FIND_FIRST_PRINTED_FOUND
    INC HL
    DJNZ FIND_FIRST_PRINTED_NEXT
    LD HL,BLANK_LINES
    INC [HL]
    JR FIND_FIRST_PRINTED_DONE
FIND_FIRST_PRINTED_FOUND:
    LD A,C
    LD [FIRST_PRINTED],A
FIND_FIRST_PRINTED_DONE:
    POP HL
    RET
;; Finds the last character of the print line that isn't a space.
;; In: HL = the line
FIND_LAST_PRINTED:
    PUSH HL
    LD A,[PRINT_LINE_LENGTH]
    OR A
    JR Z,FIND_LAST_PRINTED_BLANK
    LD DE,$00FE
    ADD HL,DE
    LD B,$FF
    LD C,$FF
FIND_LAST_PRINTED_NEXT:
    LD A,$20
    CP [HL]
    JR NZ,FIND_LAST_PRINTED_FOUND
    DEC C
    DEC HL
    LD A,[PRINT_LINE_LENGTH]
    INC A
    CP B
    JR Z,FIND_LAST_PRINTED_FOUND
    DJNZ FIND_LAST_PRINTED_NEXT
FIND_LAST_PRINTED_BLANK:
    LD HL,BLANK_LINES
    INC [HL]
    JR FIND_LAST_PRINTED_DONE
FIND_LAST_PRINTED_FOUND:
    LD A,C
    LD [LAST_PRINTED],A
FIND_LAST_PRINTED_DONE:
    POP HL
    RET
PRINT_CONTROL_RETURN:
    LD HL,PRINT_FLAGS
    BIT 5,[HL]
    CALL NZ,UNDERLINE_HI_LITE
    LD HL,PRINT_SCRIPT
    SET 5,[HL]
    SCF
    RET
PRINT_CONTROL_HI_LITE:
    XOR A
    LD [PRINT_HI_LITE_COUNT],A
    LD HL,PRINT_FLAGS
    SET 5,[HL]
    OR A
    RET
PRINT_CONTROL_HI_LITE_END:
    CALL UNDERLINE_HI_LITE
    OR A
    RET
PRINT_CONTROL_SUBSCRIPT:
    LD HL,PRINT_SCRIPT
    SET 3,[HL]
    SET 1,[HL]
    OR A
    RET
PRINT_CONTROL_SUPERSCRIPT:
    LD HL,PRINT_SCRIPT
    SET 2,[HL]
    SET 0,[HL]
    OR A
    RET
PRINT_CONTROL_SUBSCRIPT_END:
    LD HL,PRINT_SCRIPT
    RES 3,[HL]
    SET 1,[HL]
    OR A
    RET
PRINT_CONTROL_SUPERSCRIPT_END:
    LD HL,PRINT_SCRIPT
    RES 2,[HL]
    SET 0,[HL]
    OR A
    RET
PRINT_CONTROL_PAGE_BREAK:
    LD HL,PRINT_FLAGS
    SET 6,[HL]
    BIT 5,[HL]
    CALL NZ,UNDERLINE_HI_LITE
    LD HL,PRINT_SCRIPT
    SET 5,[HL]
    RET
PRINT_CONTROL_IGNORE:
    OR A
    RET
;; Drops the spaces at the print line's end, unless it has a superscript or subscript row to print (PRINT_SCRIPT
;; bits 0 and 1).
TRIM_PRINT_LINE:
    LD A,[IY-$01]
    CP $20
    RET NZ
    LD HL,PRINT_SCRIPT
    BIT 0,[HL]
    RET NZ
    BIT 1,[HL]
    RET NZ
    LD HL,PRINT_COLUMN
    DEC [HL]
    DEC IY
    PUSH IY
    POP DE
    LD HL,PRINT_LINE
    OR A
    SBC HL,DE
    RET NC
    JR TRIM_PRINT_LINE
PRINT_CONTROLS:
    .byte $0D
    .word PRINT_CONTROL_RETURN
    .byte $13
    .word PRINT_CONTROL_HI_LITE
    .byte $14
    .word PRINT_CONTROL_HI_LITE_END
    .byte $1C
    .word PRINT_CONTROL_SUBSCRIPT
    .byte $1D
    .word PRINT_CONTROL_SUBSCRIPT_END
    .byte $1E
    .word PRINT_CONTROL_SUPERSCRIPT
    .byte $1F
    .word PRINT_CONTROL_SUPERSCRIPT_END
    .byte $0C
    .word PRINT_CONTROL_PAGE_BREAK
    .byte $00
    .word PRINT_CONTROL_IGNORE
    .byte $01
    .word PRINT_CONTROL_IGNORE
;; The DELETE key's handler: deletes the hi-lited text.
DELETE:
    CALL END_HI_LITE
    CALL PLAY_SOUND_16
    CALL SHOW_DELETE_LABELS
    CALL FIND_HI_LITE
    JR NZ,DELETE_ANYTHING
    CALL HEADING_III
    .word TEXT_HIGHLIGHT_TO_DELETE
    JP DELETE_CHOOSE
DELETE_ANYTHING:
    CALL HEADING_III
    .word TEXT_DELETE_SURE
DELETE_CHOOSE:
    CALL HI_LITE_TO_DELETE
    CP $1B
    JR Z,DELETE_ESCAPE
    CALL PLAY_SOUND_16
    CALL START_DELETE
    CALL END_HI_LITE
    CALL SAVE_VIEW
    LD HL,SAVED_TEXT_END
    CALL IS_MOVING_WINDOW
    JR Z,DELETE_REFORMAT
    LD A,[LEFT_MARGIN]
    ADD A,A
    LD D,$00
    LD E,A
    LD HL,WORKSPACE
    ADD HL,DE
    LD [WORKSPACE_TOP],HL
    LD HL,UNDO_BUFFER + $C80
DELETE_REFORMAT:
    LD DE,UNDO_BUFFER
    LD A,$01
    LD [REFORMAT_MODE],A
    XOR A
    LD [EDIT_FLAGS_2],A
    CALL RETYPE_TEXT
    XOR A
    LD [REFORMAT_MODE],A
    LD [CURSOR_ROW],A
    CALL REFORMAT_TEXT
    CALL RESTORE_VIEW
    CALL PLAY_SOUND_13
    JP DELETE_DONE
DELETE_ESCAPE:
    SCF
DELETE_DONE:
    RET
;; Shows the DELETE key's labels: HI-LITE, HI-LITE ERASE and FINAL DELETE.
SHOW_DELETE_LABELS:
    CALL HEADING_III
    .word TEXT_NO_LABEL
    CALL LABEL_IV
    .word TEXT_HI_LITE
    CALL LABEL_V
    .word TEXT_HI_LITE_ERASE
    CALL LABEL_VI
    .word TEXT_FINAL_DELETE
    RET
;; Looks for a hi-lited cell on the screen.
;; Out: zero = clear if found
FIND_HI_LITE:
    LD HL,WORKSPACE
    INC HL
    LD BC,$02D0
    CALL IS_MOVING_WINDOW
    JR Z,FIND_HI_LITE_NEXT
    LD BC,$0640
FIND_HI_LITE_NEXT:
    BIT 7,[HL]
    JR NZ,FIND_HI_LITE_DONE
    INC HL
    INC HL
    DEC BC
    LD A,B
    OR C
    JR NZ,FIND_HI_LITE_NEXT
FIND_HI_LITE_DONE:
    RET
;; Lets the user hi-lite what to delete with the arrows until FINAL DELETE or Escape.
HI_LITE_TO_DELETE:
    CALL GET_KEY
    CALL MOVE_CURSOR_KEY
    JP NC,HI_LITE_TO_DELETE_AGAIN
    CP $1B
    JR Z,HI_LITE_TO_DELETE_DONE
    CP $86
    JR Z,HI_LITE_TO_DELETE_DONE
    CP $97
    JR Z,HI_LITE_TO_DELETE_DONE
    CP $84
    JR NZ,HI_LITE_TO_DELETE_NOT_IV
    CALL SHOW_HI_LITE_LABELS
    CALL TOGGLE_HI_LITE
    JP HI_LITE_TO_DELETE_AGAIN
HI_LITE_TO_DELETE_NOT_IV:
    CP $85
    JR NZ,HI_LITE_TO_DELETE_ERROR
    CALL SHOW_ERASE_LABELS
    CALL TOGGLE_ERASE
    JP HI_LITE_TO_DELETE_AGAIN
HI_LITE_TO_DELETE_ERROR:
    CALL PLAY_ERROR
HI_LITE_TO_DELETE_AGAIN:
    JP HI_LITE_TO_DELETE
HI_LITE_TO_DELETE_DONE:
    RET
;; Shows HI-LITE when hi-lite is on (EDIT_FLAGS bit 0), else HI-LITE OFF and V's HI-LITE ERASE.
SHOW_HI_LITE_LABELS:
    LD A,[EDIT_FLAGS]
    BIT 0,A
    JR Z,SHOW_HI_LITE_LABELS_OFF
    CALL LABEL_IV
    .word TEXT_HI_LITE_LABEL
    JR SHOW_HI_LITE_LABELS_DONE
SHOW_HI_LITE_LABELS_OFF:
    CALL LABEL_V
    .word TEXT_HI_LITE_ERASE_LABEL
    CALL LABEL_IV
    .word TEXT_HI_LITE_OFF
SHOW_HI_LITE_LABELS_DONE:
    RET
;; Shows HI-LITE ERASE or ERASE OFF, as erase stands.
SHOW_ERASE_LABELS:
    LD A,[EDIT_FLAGS]
    BIT 1,A
    JR Z,SHOW_ERASE_LABELS_OFF
    CALL LABEL_V
    .word TEXT_HI_LITE_ERASE_LABEL
    JR SHOW_ERASE_LABELS_DONE
SHOW_ERASE_LABELS_OFF:
    CALL LABEL_IV
    .word TEXT_HI_LITE_LABEL
    CALL LABEL_V
    .word TEXT_ERASE_OFF
SHOW_ERASE_LABELS_DONE:
    RET
;; Starts DELETE: saves the screen's text so UNDO can undo it.
START_DELETE:
    LD HL,DELETE_UNDO
    LD [UNDO_HANDLER],HL
    CALL SAVE_CURSOR
    CALL TRIM_WINDOW_LINES
    LD HL,WORKSPACE
    LD DE,UNDO_BUFFER
    LD BC,$05A0
    CALL IS_MOVING_WINDOW
    JR Z,START_DELETE_WINDOW
    LD BC,$0C80
START_DELETE_WINDOW:
    LDIR
    CALL IS_MOVING_WINDOW
    LD BC,$0C7F
    JR NZ,START_DELETE_CLEAR
    LD BC,$059F
START_DELETE_CLEAR:
    LD HL,WORKSPACE
    LD DE,WORKSPACE + 1
    LD [HL],$00
    LDIR
    RET
DELETE_UNDO:
    LD HL,UNDO_BUFFER
    LD DE,WORKSPACE
    LD BC,$05A0
    CALL IS_MOVING_WINDOW
    JR Z,DELETE_UNDO_WINDOW
    LD BC,$0C80
DELETE_UNDO_WINDOW:
    LDIR
    LD HL,UNDO_RETURN
    LD [UNDO_HANDLER],HL
    CALL IS_MOVING_WINDOW
    JR Z,DELETE_UNDO_SCREEN
    CALL DRAW_PAGE_VIEW
    JR DELETE_UNDO_DONE
DELETE_UNDO_SCREEN:
    CALL DRAW_PAGE_VIEW_LINES
    CALL DRAW_SCREEN_LINES
DELETE_UNDO_DONE:
    CALL RESTORE_SAVED_CURSOR
    RET
TEXT_HI_LITE:
    .byte " HI-LITE", ETX
TEXT_HI_LITE_ERASE:
    .byte " HI-LITE", $0D, $7F, "ERASE", ETX, " DELETE", ETX
TEXT_FINAL_DELETE:
    .byte " FINAL", $0D, " DELETE", ETX
TEXT_HIGHLIGHT_TO_DELETE:
    .byte "   HIGHLIGHT TO DELETE", ETX
TEXT_DELETE_SURE:
    .byte "     ARE YOU SURE? ", ETX, ETX
;; The HI-LITE smart key's handler: turns hi-lite on or off (EDIT_FLAGS bit 0), and erase off.
TOGGLE_HI_LITE:
    CALL PLAY_SOUND_16
    LD HL,EDIT_FLAGS
    BIT 0,[HL]
    JR NZ,TOGGLE_HI_LITE_OFF
    SET 0,[HL]
    PUSH HL
    BIT 1,[HL]
    JR Z,TOGGLE_HI_LITE_ON
    CALL TOGGLE_ERASE
TOGGLE_HI_LITE_ON:
    POP HL
    LD A,[CURSOR_LINE_COLUMN]
    LD B,A
    LD A,[CURSOR_ROW]
    BIT 2,[HL]
    JR NZ,TOGGLE_HI_LITE_ON_ROW
    ADD A,$11
TOGGLE_HI_LITE_ON_ROW:
    LD C,A
    JP TOGGLE_HI_LITE_CURSOR
TOGGLE_HI_LITE_OFF:
    RES 0,[HL]
    LD A,[CURSOR_LINE_COLUMN]
    LD B,A
    LD A,[CURSOR_ROW]
    BIT 2,[HL]
    JR NZ,TOGGLE_HI_LITE_OFF_ROW
    ADD A,$11
TOGGLE_HI_LITE_OFF_ROW:
    LD C,A
TOGGLE_HI_LITE_CURSOR:
    CALL MOVE_CURSOR_SPRITE
    JP HI_LITE_AT_CURSOR
;; The HI-LITE ERASE smart key's handler.
TOGGLE_ERASE_KEY:
    JP TOGGLE_ERASE
;; Turns hi-lite erase on or off (EDIT_FLAGS bit 1).
TOGGLE_ERASE:
    CALL PLAY_SOUND_16
    LD HL,EDIT_FLAGS
    BIT 1,[HL]
    JR Z,TOGGLE_ERASE_ON
    RES 1,[HL]
    LD A,[CURSOR_LINE_COLUMN]
    LD B,A
    LD A,[CURSOR_ROW]
    BIT 2,[HL]
    JR NZ,TOGGLE_ERASE_OFF_ROW
    ADD A,$11
TOGGLE_ERASE_OFF_ROW:
    LD C,A
    JR TOGGLE_ERASE_CURSOR
TOGGLE_ERASE_ON:
    SET 1,[HL]
    PUSH HL
    BIT 0,[HL]
    JR Z,TOGGLE_ERASE_ON_CURSOR
    CALL TOGGLE_HI_LITE
TOGGLE_ERASE_ON_CURSOR:
    POP HL
    LD A,[CURSOR_LINE_COLUMN]
    LD B,A
    LD A,[CURSOR_ROW]
    BIT 2,[HL]
    JR NZ,TOGGLE_ERASE_ON_ROW
    ADD A,$11
TOGGLE_ERASE_ON_ROW:
    LD C,A
TOGGLE_ERASE_CURSOR:
    CALL MOVE_CURSOR_SPRITE
    JP HI_LITE_AT_CURSOR
    JP TOGGLE_ERASE
;; The SCREEN OPTIONS smart key's handler: colors, sounds and the moving window.
SCREEN_OPTIONS:
    CALL PLAY_SOUND_16
    CALL HEADING_I
    .word TEXT_NO_LABEL
    CALL LABEL_II
    .word TEXT_COLOR_SELECT
    CALL LABEL_III
    .word TEXT_NO_SOUND
    CALL LABEL_IV
    .word TEXT_PARTIAL_SOUND
    CALL LABEL_V
    .word TEXT_FULL_SOUND
    CALL IS_MOVING_WINDOW
    JR NZ,SCREEN_OPTIONS_WINDOW
    CALL LABEL_VI
    .word TEXT_MOVING_WINDOW
    JR SCREEN_OPTIONS_KEY
SCREEN_OPTIONS_WINDOW:
    CALL LABEL_VI
    .word TEXT_STANDARD_FORMAT
SCREEN_OPTIONS_KEY:
    CALL GET_KEY
    JP C,SCREEN_OPTIONS_DONE
    CP $90
    JP Z,SCREEN_OPTIONS_SECRET
    CP $82
    JP Z,CHOOSE_SCREEN_COLOR
    CP $83
    JR NZ,SCREEN_OPTIONS_NOT_III
    CALL SOUND_OFF
    JP SCREEN_OPTIONS_DONE
SCREEN_OPTIONS_NOT_III:
    CP $84
    JR NZ,SCREEN_OPTIONS_NOT_IV
    CALL SOUND_PARTIAL
    JP SCREEN_OPTIONS_DONE
SCREEN_OPTIONS_NOT_IV:
    CP $85
    JR NZ,SCREEN_OPTIONS_NOT_V
    CALL SOUND_ON
    JP SCREEN_OPTIONS_DONE
SCREEN_OPTIONS_NOT_V:
    CP $86
    JR Z,TOGGLE_MOVING_WINDOW
    CALL PLAY_ERROR
    JR SCREEN_OPTIONS_KEY
SCREEN_OPTIONS_SECRET:
    CALL PLAY_ERROR
    LD A,[SAVED_CURSOR_COLUMN]
    CP $45
    JR NZ,SCREEN_OPTIONS_KEY
    CALL HEADING_I
    .word TEXT_SECRET
    XOR A
    LD [SAVED_CURSOR_COLUMN],A
    LD B,$05
SCREEN_OPTIONS_SECRET_WAIT:
    INC HL
    LD A,H
    OR L
    JR NZ,SCREEN_OPTIONS_SECRET_WAIT
    DJNZ SCREEN_OPTIONS_SECRET_WAIT
    RET
TOGGLE_MOVING_WINDOW:
    CALL PLAY_ESCAPE
    CALL PUT_SCREEN_LINES
    LD HL,EDIT_FLAGS
    LD A,[HL]
    XOR $04
    LD [HL],A
    XOR A
    LD [CURSOR_ROW],A
    CALL REBUILD_SCREEN
    CALL IS_MOVING_WINDOW
    JR NZ,TOGGLE_MOVING_WINDOW_ON
    LD HL,WORKSPACE
    LD [WORKSPACE_TOP],HL
    JR TOGGLE_MOVING_WINDOW_REDRAW
TOGGLE_MOVING_WINDOW_ON:
    CALL SCROLL_WINDOW_TO_CURSOR
TOGGLE_MOVING_WINDOW_REDRAW:
    CALL REDRAW_ALL
SCREEN_OPTIONS_DONE:
    OR A
    RET
TEXT_SECRET:
    .byte $0D, " ", $12, $11, $13, ETX, "!", $88, $84, $11, $89, $84, "6", $00, $ED, $B0, $C9
;; The color menu: WHITE, GREEN, BLACK, GRAY or BLUE, until DONE.
CHOOSE_SCREEN_COLOR:
    CALL PLAY_SOUND_16
    CALL LABEL_I
    .word TEXT_WHITE
    CALL LABEL_II
    .word TEXT_GREEN
    CALL LABEL_III
    .word TEXT_BLACK
    CALL LABEL_IV
    .word TEXT_GRAY
    CALL LABEL_V
    .word TEXT_BLUE
    CALL LABEL_VI
    .word TEXT_DONE
CHOOSE_SCREEN_COLOR_KEY:
    CALL GET_KEY
    RET C
    CP $81
    JR Z,CHOOSE_SCREEN_COLOR_SET
    CP $82
    JR Z,CHOOSE_SCREEN_COLOR_SET
    CP $83
    JR Z,CHOOSE_SCREEN_COLOR_SET
    CP $84
    JR Z,CHOOSE_SCREEN_COLOR_SET
    CP $85
    JR Z,CHOOSE_SCREEN_COLOR_SET
    CP $86
    JR Z,CHOOSE_SCREEN_COLOR_DONE
    CALL PLAY_ERROR
    JP CHOOSE_SCREEN_COLOR_KEY
CHOOSE_SCREEN_COLOR_DONE:
    RET
CHOOSE_SCREEN_COLOR_SET:
    AND $7F
    LD [SCREEN_COLOR],A
    CALL SET_COLORS
    CALL PLACE_CURSOR
    CALL PLAY_SOUND_16
    JR CHOOSE_SCREEN_COLOR_KEY
;; The MOVE/COPY key's handler: hi-lite what to move or copy, then where it goes.
MOVE_COPY:
    CALL PLAY_SOUND_16
    CALL SET_MOVE_COPY_AREA
    CALL END_HI_LITE
    CALL CLEAR_MARKS
    CALL SHOW_MOVE_COPY_LABELS
MOVE_COPY_KEY:
    CALL GET_KEY
    JR NC,MOVE_COPY_NOT_ESCAPE
    SCF
    RET
MOVE_COPY_NOT_ESCAPE:
    CP $85
    JR NZ,MOVE_COPY_NOT_MOVE
    CALL PLAY_SOUND_16
    LD A,$4D
    LD [MOVE_COPY_KIND],A
    JR MOVE_COPY_MARK
MOVE_COPY_NOT_MOVE:
    CP $86
    JR NZ,MOVE_COPY_OTHER
    CALL PLAY_SOUND_16
    LD A,$43
    LD [MOVE_COPY_KIND],A
    JR MOVE_COPY_MARK
MOVE_COPY_OTHER:
    CALL MOVE_CURSOR_KEY
    JR NC,MOVE_COPY_KEY
    CALL PLAY_ERROR
    JR MOVE_COPY_KEY
MOVE_COPY_MARK:
    CALL SHOW_MARK_PROMPT
    XOR A
    LD [MARK_STATE],A
    LD [MARK_MOVED],A
MOVE_COPY_MARK_KEY:
    CALL GET_KEY
    LD C,A
    JR NC,MOVE_COPY_MARK_GOT_KEY
    CALL CLEAR_MARKS
    SCF
    RET
MOVE_COPY_MARK_GOT_KEY:
    CP $84
    JR NZ,MOVE_COPY_MARK_NOT_FIRST
    LD A,[MARK_STATE]
    OR A
    JP NZ,MOVE_COPY_MARK_ERROR
    CALL CURSOR_CELL
    INC HL
    XOR A
    CP [HL]
    JP Z,MOVE_COPY_MARK_ERROR
    CALL PLAY_SOUND_16
    CALL CLEAR_MARKS
    LD A,$01
    LD [MARK_STATE],A
    CALL TOGGLE_HI_LITE
    CALL TOGGLE_HI_LITE
    JR MOVE_COPY_MARK_KEY
MOVE_COPY_MARK_NOT_FIRST:
    CP $85
    JR NZ,MOVE_COPY_MARK_NOT_LAST
    CALL FIND_MARK
    JP C,MOVE_COPY_MARK_ERROR
    CALL CURSOR_CELL
    INC HL
    XOR A
    CP [HL]
    JP Z,MOVE_COPY_MARK_ERROR
    BIT 7,[HL]
    JP NZ,MOVE_COPY_MARK_ERROR
    CALL PLAY_SOUND_16
    CALL TOGGLE_HI_LITE
    CALL TOGGLE_HI_LITE
    JP MOVE_COPY_PLACE
MOVE_COPY_MARK_NOT_LAST:
    CP $86
    JR NZ,MOVE_COPY_MARK_NOT_UNDO
    CALL PLAY_SOUND_16
    CALL CLEAR_MARKS
    XOR A
    LD [MARK_STATE],A
    JR MOVE_COPY_MARK_KEY
MOVE_COPY_MARK_NOT_UNDO:
    CP $A0
    JR NZ,MOVE_COPY_MARK_NOT_UP
    LD C,A
    CALL FIND_MARK
    LD A,C
    JR C,MOVE_COPY_MARK_MOVE
    CALL IS_WINDOW
    JR Z,MOVE_COPY_MARK_UP
    LD A,[CURSOR_ROW]
    OR A
    LD A,C
    JR NZ,MOVE_COPY_MARK_MOVE
MOVE_COPY_MARK_UP:
    CALL IS_WINDOW
    EX DE,HL
    LD DE,WINDOW_FLAGS
    JR NZ,MOVE_COPY_MARK_UP_CHECK
    LD DE,SCREEN_LINE_FLAGS
MOVE_COPY_MARK_UP_CHECK:
    OR A
    SBC HL,DE
    JR NC,MOVE_COPY_MARK_ERROR
    JR MOVE_COPY_MARK_MOVE
MOVE_COPY_MARK_NOT_UP:
    CP $A2
    JR NZ,MOVE_COPY_MARK_MOVE
    LD C,A
    CALL FIND_MARK
    LD A,C
    JR C,MOVE_COPY_MARK_MOVE
    CALL IS_WINDOW
    JR Z,MOVE_COPY_MARK_DOWN
    LD A,[CURSOR_ROW]
    CP $13
    LD A,C
    JR C,MOVE_COPY_MARK_MOVE
MOVE_COPY_MARK_DOWN:
    EX DE,HL
    LD DE,WORKSPACE + $A0
    OR A
    SBC HL,DE
    JR C,MOVE_COPY_MARK_ERROR
MOVE_COPY_MARK_MOVE:
    CP $AC
    JR Z,MOVE_COPY_MARK_PAGE
    CP $AE
    JR Z,MOVE_COPY_MARK_PAGE
    CP $80
    JR NZ,MOVE_COPY_MARK_CURSOR
MOVE_COPY_MARK_PAGE:
    LD A,[MARK_STATE]
    OR A
    JR NZ,MOVE_COPY_MARK_ERROR
    LD A,$01
    LD [MARK_MOVED],A
    LD A,C
MOVE_COPY_MARK_CURSOR:
    CALL MOVE_CURSOR_KEY
    JP C,MOVE_COPY_MARK_ERROR
    LD A,[MARK_MOVED]
    OR A
    JP Z,MOVE_COPY_MARK_KEY
    XOR A
    LD [MARK_MOVED],A
    CALL CLEAR_MARKS
    JP MOVE_COPY_MARK_KEY
MOVE_COPY_MARK_ERROR:
    CALL PLAY_ERROR
    JP MOVE_COPY_MARK_KEY
MOVE_COPY_PLACE:
    CALL SHOW_PLACE_PROMPT
    CALL HI_LITE_MARKED
    CALL PAUSE
    CALL PAUSE
    CALL PAUSE
    CALL SAVE_AREA
    CALL IS_MOVING
    CALL Z,CUT_MARKED
    CALL CLEAR_MARKS
    CALL UNMARK_SAVED
MOVE_COPY_PLACE_KEY:
    CALL GET_KEY
    JR NC,MOVE_COPY_PLACE_NOT_ESCAPE
    CALL IS_MOVING
    JP Z,MOVE_ESCAPE
    CALL CLEAR_MARKS
    SCF
    RET
MOVE_COPY_PLACE_NOT_ESCAPE:
    CP $85
    JR NZ,MOVE_COPY_PLACE_NOT_V
    CALL IS_MOVING
    JR Z,MOVE_COPY_PLACE_ERROR
    CALL PLAY_SOUND_16
    CALL INSERT_SAVED
    CALL PLACE_CURSOR
    JR MOVE_COPY_PLACE_KEY
MOVE_COPY_PLACE_NOT_V:
    CP $86
    JR NZ,MOVE_COPY_PLACE_CURSOR
    CALL IS_MOVING
    CALL Z,PLAY_SOUND_16
    CALL IS_MOVING
    CALL Z,INSERT_SAVED
    CALL PLACE_CURSOR
    CALL PLAY_SOUND_13
    OR A
    RET
MOVE_COPY_PLACE_CURSOR:
    CALL MOVE_CURSOR_KEY
    JR NC,MOVE_COPY_PLACE_KEY
MOVE_COPY_PLACE_ERROR:
    CALL PLAY_ERROR
    JP MOVE_COPY_PLACE_KEY
;; Moves the cursor for an arrow, Backspace, space or HOME key.
;; In: A = the key
;; Out: carry = set if it isn't one
MOVE_CURSOR_KEY:
    CP $A1
    JP Z,KEY_RIGHT
    CP $A3
    JP Z,KEY_LEFT
    CP $08
    JP Z,KEY_LEFT
    CP $20
    JP Z,KEY_RIGHT
    CP $AD
    JP Z,KEY_HOME_RIGHT
    CP $AF
    JP Z,KEY_HOME_LEFT
    CP $A0
    JR NZ,MOVE_CURSOR_KEY_NOT_UP
    CALL KEY_UP
    JR MOVE_CURSOR_KEY_DONE
MOVE_CURSOR_KEY_NOT_UP:
    CP $A2
    JR NZ,MOVE_CURSOR_KEY_NOT_DOWN
    CALL KEY_DOWN
    JR MOVE_CURSOR_KEY_DONE
MOVE_CURSOR_KEY_NOT_DOWN:
    CP $AC
    JR NZ,MOVE_CURSOR_KEY_NOT_PAGE_UP
    CALL KEY_HOME_UP
    JR MOVE_CURSOR_KEY_DONE
MOVE_CURSOR_KEY_NOT_PAGE_UP:
    CP $AE
    JR NZ,MOVE_CURSOR_KEY_NOT_PAGE_DOWN
    CALL KEY_HOME_DOWN
    JR MOVE_CURSOR_KEY_DONE
MOVE_CURSOR_KEY_NOT_PAGE_DOWN:
    CP $80
    JR NZ,MOVE_CURSOR_KEY_OTHER
    CALL KEY_HOME
    JR MOVE_CURSOR_KEY_DONE
MOVE_CURSOR_KEY_OTHER:
    SCF
    RET
MOVE_CURSOR_KEY_DONE:
    CALL _SOFT_RES_KBD
    CALL _START_RD_KBD
    OR A
    RET
;; Sets the area MOVE/COPY works in: the screen's lines, or the moving window.
SET_MOVE_COPY_AREA:
    LD A,[EDIT_FLAGS]
    BIT 2,A
    LD HL,WINDOW_AREA_END
    LD BC,$0C80
    JR NZ,SET_MOVE_COPY_AREA_STORE
    LD HL,SCREEN_AREA_END
    LD BC,$05A0
SET_MOVE_COPY_AREA_STORE:
    LD [MOVE_COPY_AREA_END],HL
    LD [MOVE_COPY_AREA_SIZE],BC
    RET
;; Finds the first marked (bit 7) cell of the area.
;; Out: DE = the cell
FIND_MARK:
    LD DE,WORKSPACE + 1
FIND_MARK_NEXT:
    LD A,[DE]
    BIT 7,A
    RET NZ
    OR A
    LD HL,[MOVE_COPY_AREA_END]
    SBC HL,DE
    RET C
    INC DE
    INC DE
    JR FIND_MARK_NEXT
;; Finds the last marked (bit 7) cell of the area.
;; Out: DE = the cell
FIND_MARK_BACK:
    LD DE,[MOVE_COPY_AREA_END]
FIND_MARK_BACK_NEXT:
    LD A,[DE]
    BIT 7,A
    RET NZ
    OR A
    LD HL,WORKSPACE + 1
    SBC HL,DE
    RET NC
    DEC DE
    DEC DE
    JR FIND_MARK_BACK_NEXT
;; Waits a while.
PAUSE:
    LD HL,$3F7A
PAUSE_LOOP:
    DEC L
    JR NZ,PAUSE_LOOP
    DEC H
    JR NZ,PAUSE_LOOP
    RET
;; Clears the marks (bit 7) in the area and draws it again.
CLEAR_MARKS:
    LD DE,WORKSPACE + 1
CLEAR_MARKS_NEXT:
    LD A,[DE]
    RES 7,A
    LD [DE],A
    LD HL,[MOVE_COPY_AREA_END]
    SBC HL,DE
    JP C,REDRAW_VIEW
    INC DE
    INC DE
    JR CLEAR_MARKS_NEXT
;; Shows the MOVE/COPY key's labels: MOVE and COPY.
SHOW_MOVE_COPY_LABELS:
    CALL HEADING_IV
    .word TEXT_NO_LABEL
    CALL LABEL_V
    .word TEXT_MOVE
    CALL LABEL_VI
    .word TEXT_COPY
    RET
;; Shows the prompt to hi-lite what to move or copy.
SHOW_MARK_PROMPT:
    CALL IS_MOVING
    LD HL,TEXT_MOVE_MARK_PROMPT
    JR Z,SHOW_MARK_PROMPT_DRAW
    LD HL,TEXT_COPY_MARK_PROMPT
SHOW_MARK_PROMPT_DRAW:
    LD A,$83
    CALL DRAW_HEADING
    CALL LABEL_IV
    .word TEXT_HI_LITE_FIRST
    CALL LABEL_V
    .word TEXT_HI_LITE_LAST
    CALL LABEL_VI
    .word TEXT_HI_LITE_ERASE_LABEL
    RET
;; Shows the prompt to put the cursor where it goes.
SHOW_PLACE_PROMPT:
    CALL IS_MOVING
    JR Z,SHOW_PLACE_PROMPT_MOVE
    CALL HEADING_IV
    .word TEXT_COPY_PLACE_PROMPT
    CALL LABEL_V
    .word TEXT_COPY
    CALL LABEL_VI
    .word TEXT_DONE
    RET
SHOW_PLACE_PROMPT_MOVE:
    CALL HEADING_V
    .word TEXT_MOVE_PLACE_PROMPT
    CALL LABEL_VI
    .word TEXT_MOVE
    RET
;; Out: zero = set when moving, not copying
IS_MOVING:
    LD A,[MOVE_COPY_KIND]
    CP $4D
    RET
;; Out: zero = clear in the moving window
IS_WINDOW:
    LD HL,EDIT_FLAGS
    BIT 2,[HL]
    RET
;; Turns hi-lite and erase off and places the cursor.
END_HI_LITE:
    LD HL,EDIT_FLAGS
    RES 1,[HL]
    BIT 0,[HL]
    CALL NZ,TOGGLE_HI_LITE
    JP PLACE_CURSOR
;; Copies the area to UNDO_BUFFER.
SAVE_AREA:
    LD BC,[MOVE_COPY_AREA_SIZE]
    LD DE,UNDO_BUFFER
    LD HL,WORKSPACE
    LDIR
    RET
;; Cuts the marked text out, keeping it to put back.
CUT_MARKED:
    CALL SAVE_VIEW
    CALL CLEAR_OUTSIDE_MARGINS
    CALL CLEAR_AFTER_RETURNS
    LD HL,WORKSPACE
    LD DE,WORKSPACE + 1
    LD BC,[MOVE_COPY_AREA_SIZE]
    DEC BC
    LD [HL],$00
    LDIR
    LD HL,SAVED_TEXT_END
    LD A,[EDIT_FLAGS]
    BIT 2,A
    JR Z,CUT_MARKED_REFORMAT
    LD A,[LEFT_MARGIN]
    ADD A,A
    LD D,$00
    LD E,A
    LD HL,WORKSPACE
    ADD HL,DE
    LD [WORKSPACE_TOP],HL
    LD HL,UNDO_BUFFER + $C80
CUT_MARKED_REFORMAT:
    LD DE,UNDO_BUFFER
    LD A,$01
    LD [REFORMAT_MODE],A
    XOR A
    LD [EDIT_FLAGS_2],A
    CALL RETYPE_TEXT
    XOR A
    LD [CURSOR_ROW],A
    LD [REFORMAT_MODE],A
    CALL REFORMAT_TEXT
    CALL RESTORE_VIEW
    RET
;; Hi-lites the cells from the first mark to the last.
HI_LITE_MARKED:
    CALL FIND_MARK
    LD [MARK_FIRST],DE
    PUSH DE
    CALL FIND_MARK_BACK
    LD [MARK_LAST],DE
    POP DE
HI_LITE_MARKED_NEXT:
    OR A
    LD HL,[MARK_LAST]
    DEC HL
    DEC HL
    SBC HL,DE
    JP C,REDRAW_VIEW
    INC DE
    INC DE
    LD A,[DE]
    CP $00
    JR Z,HI_LITE_MARKED_NEXT
    CP $01
    JR Z,HI_LITE_MARKED_NEXT
    SET 7,A
    LD [DE],A
    JR HI_LITE_MARKED_NEXT
;; Clears the hi-lite between the two marks in the saved copy of what is moved or copied, keeping the marks.
UNMARK_SAVED:
    LD HL,[MARK_FIRST]
    INC HL
    INC HL
    LD DE,WORKSPACE
    OR A
    SBC HL,DE
    LD DE,UNDO_BUFFER
    ADD HL,DE
    PUSH HL
    LD HL,[MARK_LAST]
    LD DE,WORKSPACE
    OR A
    SBC HL,DE
    LD DE,UNDO_BUFFER
    ADD HL,DE
    DEC HL
    LD [SAVED_MARK_END],HL
    POP DE
UNMARK_SAVED_NEXT:
    LD HL,[SAVED_MARK_END]
    OR A
    SBC HL,DE
    RET C
    LD A,[DE]
    RES 7,A
    LD [DE],A
    INC DE
    INC DE
    JR UNMARK_SAVED_NEXT
MOVE_ESCAPE:
    CALL PLAY_SOUND_16
    CALL HEADING_V
    .word TEXT_MOVE_BACK_PROMPT
    CALL LABEL_VI
    .word TEXT_MOVE
MOVE_ESCAPE_KEY:
    CALL GET_KEY
    CP $86
    JR NZ,MOVE_ESCAPE_CURSOR
    CALL INSERT_SAVED
    SCF
    RET
MOVE_ESCAPE_CURSOR:
    CALL MOVE_CURSOR_KEY
    JR MOVE_ESCAPE_KEY
;; Puts the moved or copied text in at the cursor.
INSERT_SAVED:
    LD A,[EDIT_FLAGS]
    BIT 2,A
    JR NZ,INSERT_SAVED_WINDOW
    LD HL,SCREEN_LINE_FLAGS
    CALL IS_LINE_BLANK
    JP NZ,INSERT_SAVED_IN_LINE
    LD DE,$FFB8
INSERT_SAVED_FIND_LINE:
    LD BC,WORKSPACE - $48
    PUSH HL
    OR A
    SBC HL,BC
    POP HL
    JR Z,INSERT_SAVED_BREAK_LINES
    ADD HL,DE
    BIT 0,[HL]
    JR Z,INSERT_SAVED_FIND_LINE
    CALL IS_LINE_BLANK
    JR Z,INSERT_SAVED_FIND_LINE
    CALL END_LINE_AFTER_TEXT
INSERT_SAVED_BREAK_LINES:
    LD DE,$0048
INSERT_SAVED_BREAK_NEXT:
    ADD HL,DE
    LD BC,SCREEN_LINE_FLAGS
    PUSH HL
    OR A
    SBC HL,BC
    POP HL
    JR Z,INSERT_SAVED_READY
    BIT 0,[HL]
    JR Z,INSERT_SAVED_BREAK_NEXT
    INC HL
    LD [HL],$0D
    DEC HL
    JR INSERT_SAVED_BREAK_NEXT
INSERT_SAVED_READY:
    XOR A
    LD [INSERTED_IN_LINE],A
    CALL PUT_SCREEN_LINES
    JP INSERT_SAVED_TEXT
INSERT_SAVED_WINDOW:
    LD A,[CURSOR_ROW]
    LD B,A
    LD C,A
    LD HL,WORKSPACE - $A0
    LD DE,$00A0
    INC B
INSERT_SAVED_WINDOW_ROW:
    ADD HL,DE
    DJNZ INSERT_SAVED_WINDOW_ROW
    CALL IS_LINE_BLANK
    JP NZ,INSERT_SAVED_IN_LINE
    LD A,C
    OR A
    JR Z,INSERT_SAVED_READY
INSERT_SAVED_WINDOW_FIND:
    LD DE,$FF60
    ADD HL,DE
    DEC C
    JP M,INSERT_SAVED_WINDOW_BREAK
    CALL IS_LINE_BLANK
    JR Z,INSERT_SAVED_WINDOW_FIND
    CALL END_LINE_AFTER_TEXT
INSERT_SAVED_WINDOW_BREAK:
    LD DE,$00A0
    ADD HL,DE
    PUSH BC
    LD A,[LEFT_MARGIN]
    ADD A,A
    LD C,A
    LD B,$00
    ADD HL,BC
    POP BC
    LD A,[CURSOR_ROW]
    SUB C
    LD B,A
    INC HL
INSERT_SAVED_WINDOW_BREAK_NEXT:
    LD [HL],$0D
    ADD HL,DE
    DJNZ INSERT_SAVED_WINDOW_BREAK_NEXT
    JR INSERT_SAVED_READY
INSERT_SAVED_IN_LINE:
    LD A,$01
    LD [INSERTED_IN_LINE],A
    CALL PUT_SCREEN_LINES
    CALL TAKE_LINE_BEFORE
    JR C,INSERT_SAVED_TEXT
    CALL PUT_LINE_AFTER
    XOR A
    CALL DRAW_LINE_AT_ROW
    LD A,[EDIT_FLAGS]
    BIT 2,A
    LD A,[CURSOR_COLUMN]
    JR NZ,INSERT_SAVED_IN_LINE_COLUMN
    LD HL,LEFT_MARGIN
    SUB [HL]
INSERT_SAVED_IN_LINE_COLUMN:
    OR A
    JR Z,INSERT_SAVED_TEXT
    LD HL,WORKSPACE
    LD B,A
INSERT_SAVED_IN_LINE_FIND:
    INC HL
    LD A,[HL]
    INC HL
    CP $01
    JR Z,INSERT_SAVED_IN_LINE_FIND
    DJNZ INSERT_SAVED_IN_LINE_FIND
    INC HL
    PUSH HL
    LD [HL],$00
    CALL PUT_SCREEN_TOP_LINE
    CALL TAKE_LINE_AFTER
    XOR A
    CALL DRAW_LINE_AT_ROW
    POP HL
    DEC HL
    LD A,[LEFT_MARGIN]
    PUSH AF
    XOR A
    LD [LEFT_MARGIN],A
    LD A,$01
    CALL PUT_SCREEN_LINE
    POP AF
    LD [LEFT_MARGIN],A
INSERT_SAVED_TEXT:
    CALL PUT_SAVED_LINES_BEFORE
    LD C,$00
INSERT_SAVED_TEXT_NEXT:
    CALL TAKE_LINE_BEFORE
    JP C,INSERT_SAVED_DONE
    LD A,C
    CP $02
    JR Z,INSERT_SAVED_TEXT_STEP
    LD D,$50
    LD HL,LINE_BUFFER
    LD E,$00
INSERT_SAVED_COUNT_MARKS:
    BIT 7,[HL]
    JR Z,INSERT_SAVED_COUNT_NEXT
    INC E
INSERT_SAVED_COUNT_NEXT:
    INC HL
    DEC D
    JR NZ,INSERT_SAVED_COUNT_MARKS
    LD A,E
    CP $02
    JR Z,INSERT_SAVED_TWO_MARKS
    CP $01
    JR Z,INSERT_SAVED_ONE_MARK
    LD A,C
    OR A
    JR Z,INSERT_SAVED_TEXT_STEP
    PUSH BC
    CALL PUT_LINE_AFTER
    POP BC
    JR INSERT_SAVED_TEXT_STEP
INSERT_SAVED_ONE_MARK:
    PUSH BC
    XOR A
    CALL DRAW_LINE_AT_ROW
    LD HL,WORKSPACE
    POP BC
INSERT_SAVED_FIND_MARK:
    INC HL
    BIT 7,[HL]
    JR NZ,INSERT_SAVED_MARK_FOUND
    INC HL
    JR INSERT_SAVED_FIND_MARK
INSERT_SAVED_MARK_FOUND:
    LD A,C
    OR A
    PUSH BC
    JR NZ,INSERT_SAVED_CUT_END
    RES 7,[HL]
    INC HL
    INC HL
    LD A,[HL]
    CP $20
    JR NZ,INSERT_SAVED_CUT_START
    INC HL
    INC HL
INSERT_SAVED_CUT_START:
    LD [HL],$00
    LD HL,WORKSPACE
    LD A,$01
    CALL PUT_SCREEN_LINE
    POP BC
    INC C
    JR INSERT_SAVED_TEXT_STEP
INSERT_SAVED_CUT_END:
    RES 7,[HL]
    DEC HL
INSERT_SAVED_CUT_END_SPLIT:
    LD A,[LEFT_MARGIN]
    PUSH AF
    XOR A
    LD [LEFT_MARGIN],A
    LD A,$01
    CALL PUT_SCREEN_LINE
    POP AF
    LD [LEFT_MARGIN],A
    POP BC
    INC C
INSERT_SAVED_TEXT_STEP:
    DJNZ INSERT_SAVED_TEXT_NEXT
INSERT_SAVED_DONE:
    CALL SAVE_VIEW
    CALL REBUILD_SCREEN
    XOR A
    LD [CURSOR_ROW],A
    CALL REFORMAT_TEXT
    CALL RESTORE_VIEW
    LD A,[EDIT_FLAGS]
    BIT 2,A
    RET NZ
    LD A,[INSERTED_IN_LINE]
    OR A
    JP Z,SCROLL_UP_LINE
    RET
INSERT_SAVED_TWO_MARKS:
    PUSH BC
    XOR A
    CALL DRAW_LINE_AT_ROW
    LD HL,WORKSPACE
    DEC HL
INSERT_SAVED_TWO_MARKS_FIRST:
    INC HL
    INC HL
    BIT 7,[HL]
    JR Z,INSERT_SAVED_TWO_MARKS_FIRST
    RES 7,[HL]
    DEC HL
    PUSH HL
    INC HL
INSERT_SAVED_TWO_MARKS_SECOND:
    INC HL
    INC HL
    BIT 7,[HL]
    JR Z,INSERT_SAVED_TWO_MARKS_SECOND
    RES 7,[HL]
    INC HL
    INC HL
    LD [HL],$00
    POP HL
    POP BC
    INC C
    PUSH BC
    JR INSERT_SAVED_CUT_END_SPLIT
;; Puts the saved copy's lines into the text store before the cursor.
;; Out: B = the lines
PUT_SAVED_LINES_BEFORE:
    LD A,[EDIT_FLAGS]
    BIT 2,A
    JR NZ,PUT_SAVED_LINES_BEFORE_WINDOW
    LD HL,UNDO_BUFFER - $48
    LD B,$00
PUT_SAVED_LINES_BEFORE_NEXT:
    LD DE,$0048
    ADD HL,DE
    PUSH HL
    LD DE,SAVED_TEXT_END
    OR A
    SBC HL,DE
    POP HL
    RET Z
    BIT 0,[HL]
    JR Z,PUT_SAVED_LINES_BEFORE_NEXT
    PUSH HL
    PUSH BC
    XOR A
    CALL PUT_SCREEN_LINE
    POP BC
    POP HL
    INC B
    JR PUT_SAVED_LINES_BEFORE_NEXT
PUT_SAVED_LINES_BEFORE_WINDOW:
    LD HL,UNDO_BUFFER
    LD C,$14
    LD B,$00
PUT_SAVED_LINES_BEFORE_WINDOW_NEXT:
    PUSH HL
    PUSH BC
    XOR A
    CALL PUT_SCREEN_LINE
    POP BC
    POP HL
    JR Z,PUT_SAVED_LINES_BEFORE_WINDOW_STEP
    INC B
PUT_SAVED_LINES_BEFORE_WINDOW_STEP:
    LD DE,$00A0
    ADD HL,DE
    DEC C
    JR NZ,PUT_SAVED_LINES_BEFORE_WINDOW_NEXT
    RET
;; Ends a line after its last character that isn't blank.
;; In: HL = the line
END_LINE_AFTER_TEXT:
    PUSH HL
    PUSH BC
    LD BC,$009F
    ADD HL,BC
END_LINE_AFTER_TEXT_BACK:
    LD A,[HL]
    CALL IS_BLANK
    JR NZ,END_LINE_AFTER_TEXT_FOUND
    DEC HL
    DEC HL
    JR END_LINE_AFTER_TEXT_BACK
END_LINE_AFTER_TEXT_FOUND:
    CALL IS_LINE_END
    JR Z,END_LINE_AFTER_TEXT_DONE
    INC HL
    INC HL
    LD [HL],$0D
END_LINE_AFTER_TEXT_DONE:
    POP BC
    POP HL
    RET
;; Out: zero = set for 0, a space or a hi-lited space
IS_BLANK:
    OR A
    RET Z
    CP $20
    RET Z
    CP $A0
    RET
;; Tells whether the 80 cells from HL are blank: a window row, or the start of the screen line.
;; In: HL = the cells
;; Out: zero = set if blank
;; Keeps: HL
IS_LINE_BLANK:
    PUSH HL
    LD B,$50
IS_LINE_BLANK_NEXT:
    INC HL
    LD A,[HL]
    CALL IS_BLANK
    JR NZ,IS_LINE_BLANK_DONE
    INC HL
    DJNZ IS_LINE_BLANK_NEXT
IS_LINE_BLANK_DONE:
    POP HL
    RET
TEXT_HI_LITE_FIRST:
    .byte " HI-LITE ", $0D, $7F, "FIRST", ETX
TEXT_HI_LITE_LAST:
    .byte " HI-LITE ", $0D, $7F, "LAST", ETX
TEXT_MOVE_MARK_PROMPT:
    .byte " HI-LITE FIRST AND LAST", $0D, " CHARACTER OF TEXT TO ", $0D, " BE MOVED", ETX
TEXT_COPY_MARK_PROMPT:
    .byte " HI-LITE FIRST AND LAST", $0D, " CHARACTER OF TEXT TO ", $0D, " BE COPIED", ETX
TEXT_MOVE_PLACE_PROMPT:
    .byte "    MOVE:", $0D, "  MOVE"
TEXT_CURSOR_TO_NEW_LOCATION:
    .byte " CURSOR TO NEW LOCATION", ETX
TEXT_COPY_PLACE_PROMPT:
    .byte "    COPY:", $0D, "  MOVE CURSOR TO NEW", $0D, "  LOCATION", ETX
TEXT_MOVE_BACK_PROMPT:
    .byte "    MOVE:", $0D, "  MOVE CURSOR TO ORIGINAL LOCATION", ETX
;; The INSERT key's handler: opens a gap for typing at the cursor.
INSERT:
    CALL PLAY_SOUND_16
    CALL SHOW_INSERT_LABELS
    LD HL,[FRONT_POINTER]
    LD [SAVED_FRONT_POINTER],HL
    CALL END_HI_LITE
    CALL SAVE_VIEW
    CALL IS_MOVING_WINDOW
    JP NZ,INSERT_WINDOW
    LD DE,UNDO_BUFFER
    LD HL,WORKSPACE
    LD BC,$05A0
    LDIR
    CALL OPEN_INSERT
    CALL DRAW_SCREEN_LINES
    LD A,$01
    LD [REFORMAT_MODE],A
INSERT_KEY:
    CALL GET_KEY
    JP C,INSERT_ESCAPE
    CP $08
    JR NZ,INSERT_NOT_BACKSPACE
    CALL INSERT_BACKSPACE
    JR INSERT_KEY
INSERT_NOT_BACKSPACE:
    CP $86
    JP Z,INSERT_DONE
    CP $84
    JR NZ,INSERT_NOT_PAGE_BREAK
    CALL INSERT_PAGE_BREAK
    JR INSERT_KEY
INSERT_NOT_PAGE_BREAK:
    CP $85
    JR NZ,INSERT_NOT_SCRIPT
    CALL SUPER_SUBSCRIPT
    JR C,INSERT_ESCAPE
    CALL PLAY_SOUND_13
    CALL SHOW_INSERT_LABELS
    JR INSERT_KEY
INSERT_NOT_SCRIPT:
    CALL INSERT_CURSOR_KEY
    JP NC,INSERT_KEY
    CP $81
    JR Z,INSERT_ERROR
    CP $82
    JR Z,INSERT_ERROR
    CP $83
    JR Z,INSERT_ERROR
    CALL TYPE_CHARACTER
    JP INSERT_KEY
INSERT_ERROR:
    CALL PLAY_ERROR
    JP INSERT_KEY
INSERT_ESCAPE:
    XOR A
    LD [REFORMAT_MODE],A
    LD HL,UNDO_BUFFER
    LD DE,WORKSPACE
    LD BC,$05A0
    LDIR
    LD HL,[SAVED_FRONT_POINTER]
    LD [FRONT_POINTER],HL
    CALL RESTORE_VIEW
    SCF
    RET
INSERT_DONE:
    CALL SAVE_VIEW
    CALL CLOSE_INSERT
    XOR A
    LD [REFORMAT_MODE],A
    LD [CURSOR_ROW],A
    CALL REFORMAT_TEXT
    CALL RESTORE_VIEW
    CALL PLAY_SOUND_13
    OR A
    RET
INSERT_WINDOW:
    CALL TRIM_WINDOW_LINES
    LD HL,WORKSPACE
    LD DE,UNDO_BUFFER
    LD BC,$0C80
    LDIR
    CALL OPEN_INSERT
    CALL DRAW_PAGE_VIEW
    LD A,$01
    LD [REFORMAT_MODE],A
INSERT_WINDOW_KEY:
    CALL GET_KEY
    JP C,INSERT_WINDOW_ESCAPE
    CP $08
    JR NZ,INSERT_WINDOW_NOT_BACKSPACE
    CALL INSERT_BACKSPACE
    JR INSERT_WINDOW_KEY
INSERT_WINDOW_NOT_BACKSPACE:
    CP $86
    JP Z,INSERT_WINDOW_DONE
    CP $84
    JR NZ,INSERT_WINDOW_NOT_PAGE_BREAK
    CALL INSERT_PAGE_BREAK
    JR INSERT_WINDOW_KEY
INSERT_WINDOW_NOT_PAGE_BREAK:
    CP $85
    JR NZ,INSERT_WINDOW_NOT_SCRIPT
    CALL SUPER_SUBSCRIPT
    JR C,INSERT_WINDOW_ESCAPE
    CALL PLAY_SOUND_13
    CALL SHOW_INSERT_LABELS
    JR INSERT_WINDOW_KEY
INSERT_WINDOW_NOT_SCRIPT:
    CALL INSERT_CURSOR_KEY
    JR NC,INSERT_WINDOW_KEY
    CP $81
    JR Z,INSERT_WINDOW_ERROR
    CP $82
    JR Z,INSERT_WINDOW_ERROR
    CP $83
    JR Z,INSERT_WINDOW_ERROR
    CALL TYPE_CHARACTER
    JR INSERT_WINDOW_KEY
INSERT_WINDOW_ERROR:
    CALL PLAY_ERROR
    JP INSERT_WINDOW_KEY
INSERT_WINDOW_ESCAPE:
    XOR A
    LD [REFORMAT_MODE],A
    LD HL,[SAVED_FRONT_POINTER]
    LD [FRONT_POINTER],HL
    LD DE,WORKSPACE
    LD HL,UNDO_BUFFER
    LD BC,$0C80
    LDIR
    CALL RESTORE_VIEW
    SCF
    RET
INSERT_WINDOW_DONE:
    CALL SAVE_VIEW
    CALL CLOSE_INSERT
    XOR A
    LD [REFORMAT_MODE],A
    LD [CURSOR_ROW],A
    CALL REFORMAT_TEXT
    CALL RESTORE_VIEW
    CALL PLAY_SOUND_13
    OR A
    RET
;; Shows the INSERT key's prompt and labels.
SHOW_INSERT_LABELS:
    CALL HEADING_III
    .word TEXT_INSERT_PROMPT
    CALL LABEL_VI
    .word TEXT_DONE
    CALL LABEL_V
    .word TEXT_SUPER_SUBSCRIPT
    CALL LABEL_IV
    .word TEXT_END_PAGE
    RET
;; Saves the cursor's place.
SAVE_CURSOR:
    LD A,[CURSOR_COLUMN]
    LD [SAVED_CURSOR_COLUMN],A
    LD A,[CURSOR_LINE_COLUMN]
    LD [SAVED_LINE_COLUMN],A
    LD A,[CURSOR_ROW]
    LD [SAVED_CURSOR_ROW],A
    RET
;; Puts back the cursor's saved place and moves its markers.
RESTORE_SAVED_CURSOR:
    LD A,[SAVED_CURSOR_COLUMN]
    LD [CURSOR_COLUMN],A
    CALL MOVE_COLUMN_MARKER
    LD A,[SAVED_LINE_COLUMN]
    LD [CURSOR_LINE_COLUMN],A
    LD A,[SAVED_CURSOR_ROW]
    LD [CURSOR_ROW],A
    JP PLACE_CURSOR
;; Moves the cursor for the right or left arrow while text is inserted, not left past where the insert started.
;; In: A = the key
;; Out: carry = set if it is neither
INSERT_CURSOR_KEY:
    CP $A1
    JR NZ,INSERT_CURSOR_NOT_RIGHT
    CALL KEY_RIGHT
    JR INSERT_CURSOR_DONE
INSERT_CURSOR_NOT_RIGHT:
    CP $A3
    JR NZ,INSERT_CURSOR_OTHER
    CALL IS_PAST_INSERT_START
    CALL C,KEY_LEFT
INSERT_CURSOR_DONE:
    OR A
    RET
INSERT_CURSOR_OTHER:
    SCF
    RET
;; Tells whether the cursor is past where the insert started.
;; Out: carry = set if it is
IS_PAST_INSERT_START:
    LD A,[SAVED_LINE_COLUMN]
    LD B,A
    LD A,[CURSOR_LINE_COLUMN]
    CP B
    JR NZ,IS_PAST_INSERT_START_YES
    LD A,[SAVED_CURSOR_ROW]
    LD B,A
    LD A,[CURSOR_ROW]
    CP B
    JR NZ,IS_PAST_INSERT_START_YES
    OR A
    RET
IS_PAST_INSERT_START_YES:
    SCF
    RET
;; Deletes a character back while inserting, not past where the insert started.
INSERT_BACKSPACE:
    CALL IS_PAST_INSERT_START
    CALL C,BACKSPACE_AGAIN
    RET
;; Starts an insert: empties the cells from the cursor to the end of the screen line (of the window's workspace in
;; the moving window), and sets INSERT_REST to where the rest of the line is in the copy saved before.
OPEN_INSERT:
    CALL CURSOR_CELL
    PUSH HL
    CALL IS_MOVING_WINDOW
    JR Z,OPEN_INSERT_SCREEN
    OR A
    LD DE,WORKSPACE
    SBC HL,DE
    LD DE,UNDO_BUFFER
    ADD HL,DE
    LD [INSERT_REST],HL
    LD HL,WORKSPACE + $C80
    JR OPEN_INSERT_CLEAR
OPEN_INSERT_SCREEN:
    LD DE,SCREEN_LINE_FLAGS
    OR A
    SBC HL,DE
    LD DE,SAVED_SCREEN_LINES
    ADD HL,DE
    LD [INSERT_REST],HL
    LD HL,SCREEN_AREA_LIMIT
OPEN_INSERT_CLEAR:
    POP DE
    OR A
    SBC HL,DE
    PUSH HL
    POP BC
    PUSH DE
    POP HL
    INC DE
    DEC BC
    LD [HL],$00
    LDIR
    RET
;; Closes an insert: puts the rest of the line back after it and wraps.
CLOSE_INSERT:
    CALL IS_MOVING_WINDOW
    JR Z,CLOSE_INSERT_SCREEN
    LD DE,[INSERT_REST]
    LD HL,UNDO_BUFFER + $C80
    LD A,$0B
    LD [EDIT_FLAGS_2],A
    JR CLOSE_INSERT_REFORMAT
CLOSE_INSERT_SCREEN:
    LD DE,[INSERT_REST]
    LD HL,SAVED_TEXT_END
    LD A,$0B
    LD [EDIT_FLAGS_2],A
CLOSE_INSERT_REFORMAT:
    JP RETYPE_TEXT
TEXT_INSERT_PROMPT:
    .byte "  INSERT", $0D, "  TYPE TEXT", ETX
;; Saves WORKSPACE_TOP and the cursor.
SAVE_VIEW:
    LD HL,[WORKSPACE_TOP]
    LD [SAVED_WORKSPACE_TOP],HL
    JP SAVE_CURSOR
;; Puts back WORKSPACE_TOP and the cursor, and draws the text again.
RESTORE_VIEW:
    LD HL,[SAVED_WORKSPACE_TOP]
    LD [WORKSPACE_TOP],HL
    CALL RESTORE_SAVED_CURSOR
    JP REDRAW_VIEW
;; Draws the text again: the page view in the moving window, else its rows and the screen's lines.
REDRAW_VIEW:
    LD A,[EDIT_FLAGS]
    BIT 2,A
    JP NZ,DRAW_PAGE_VIEW
    CALL DRAW_PAGE_VIEW_LINES
    JP DRAW_SCREEN_LINES
;; In the moving window, clears what is outside the margins, the blanks at the rows' ends and what follows Returns.
TRIM_WINDOW_LINES:
    LD A,[EDIT_FLAGS]
    BIT 2,A
    RET Z
    CALL CLEAR_OUTSIDE_MARGINS
    CALL TRIM_LINES
    JP CLEAR_AFTER_RETURNS
;; Clears the blanks at the end of each of the moving window's 20 rows.
TRIM_LINES:
    LD HL,WORKSPACE
    LD DE,$00A0
    LD C,$14
TRIM_LINES_NEXT:
    ADD HL,DE
    PUSH HL
    LD B,$50
TRIM_LINES_BACK:
    DEC HL
    LD A,[HL]
    OR A
    JR Z,TRIM_LINES_BLANK
    CP $20
    JR Z,TRIM_LINES_BLANK
    INC HL
    INC HL
    LD [HL],$20
    POP HL
    DEC C
    JR NZ,TRIM_LINES_NEXT
    RET
TRIM_LINES_BLANK:
    LD [HL],$00
    DEC HL
    DJNZ TRIM_LINES_BACK
    POP HL
    DEC C
    JR NZ,TRIM_LINES_NEXT
    RET
;; The CLEAR key's handler: clears the screen or the workspace.
CLEAR:
    CALL PLAY_SOUND_16
    XOR A
    LD [CLEARED_WORKSPACE],A
    CALL HEADING_IV
    .word TEXT_NO_LABEL
    CALL LABEL_V
    .word TEXT_CLEAR_SCREEN
    CALL LABEL_VI
    .word TEXT_CLEAR_WK_SPACE
    CALL SAVE_VIEW
    LD A,[PAGE_LINE]
    LD [SAVED_PAGE_LINE],A
CLEAR_KEY:
    CALL GET_KEY
    RET C
    CP $85
    JR Z,CLEAR_SCREEN_ASK
    CP $86
    JR Z,CLEAR_WORKSPACE_ASK
    CALL PLAY_ERROR
    JR CLEAR_KEY
CLEAR_SCREEN_ASK:
    CALL PLAY_SOUND_16
    CALL HEADING_V
    .word TEXT_CLEAR_SCREEN_SURE
    CALL LABEL_VI
    .word TEXT_FINAL_CLEAR
CLEAR_SCREEN_ASK_KEY:
    CALL GET_KEY
    RET C
    CP $86
    JP Z,CLEAR_SCREEN_YES
    CP $96
    JP Z,CLEAR_SCREEN_YES
    CALL PLAY_ERROR
    JR CLEAR_SCREEN_ASK_KEY
CLEAR_WORKSPACE_ASK:
    CALL PLAY_SOUND_16
    CALL HEADING_V
    .word TEXT_CLEAR_WORKSPACE_SURE
    CALL LABEL_VI
    .word TEXT_FINAL_CLEAR
CLEAR_WORKSPACE_ASK_KEY:
    CALL GET_KEY
    RET C
    CP $86
    JP Z,CLEAR_WORKSPACE_YES
    CP $96
    JP Z,CLEAR_WORKSPACE_YES
    CALL PLAY_ERROR
    JR CLEAR_WORKSPACE_ASK_KEY
CLEAR_WORKSPACE_YES:
    LD A,$01
    LD [CLEARED_WORKSPACE],A
    LD A,[FILE_TYPE]
    LD [SAVED_CLEAR_FILE_TYPE],A
    LD A,$48
    LD [FILE_TYPE],A
    LD A,[DOCUMENT_NAME]
    LD [SAVED_DOCUMENT_NAME],A
    SUB A
    LD [DOCUMENT_NAME],A
    LD HL,[BACK_POINTER]
    LD BC,[FRONT_POINTER]
    LD [SAVED_BACK_POINTER],HL
    LD [SAVED_FRONT_POINTER],BC
    CALL INIT_TEXT_STORE
CLEAR_SCREEN_YES:
    LD HL,WORKSPACE
    LD DE,UNDO_BUFFER
    LD BC,$0C80
    CALL IS_MOVING_WINDOW
    JR NZ,CLEAR_SCREEN_SAVE
    LD BC,$05A0
CLEAR_SCREEN_SAVE:
    LDIR
    LD HL,WORKSPACE
    LD DE,WORKSPACE + 1
    LD BC,$0C7F
    CALL IS_MOVING_WINDOW
    JR NZ,CLEAR_SCREEN_ERASE
    LD BC,$059F
CLEAR_SCREEN_ERASE:
    LD [HL],$00
    LDIR
    LD HL,EDIT_FLAGS
    BIT 2,[HL]
    JR Z,CLEAR_SCREEN_HOME
    LD A,[LEFT_MARGIN]
    ADD A,A
    LD E,A
    LD D,$00
    LD HL,WORKSPACE
    ADD HL,DE
    LD [WORKSPACE_TOP],HL
CLEAR_SCREEN_HOME:
    XOR A
    LD [CURSOR_ROW],A
    LD [CURSOR_LINE_COLUMN],A
    CALL REBUILD_SCREEN
    CALL REDRAW_VIEW
    CALL PLACE_CURSOR
    LD A,[LEFT_MARGIN]
    LD [CURSOR_COLUMN],A
    CALL MOVE_COLUMN_MARKER
    CALL PAGE_LINE_TOP
    LD HL,UNDO_CLEAR
    LD [UNDO_HANDLER],HL
    JP PLAY_SOUND_13
UNDO_CLEAR:
    CALL PUT_SCREEN_LINES
    LD DE,WORKSPACE
    LD HL,UNDO_BUFFER
    LD BC,$0C80
    LD A,[EDIT_FLAGS]
    BIT 2,A
    JR NZ,UNDO_CLEAR_RESTORE
    LD BC,$05A0
UNDO_CLEAR_RESTORE:
    LDIR
    LD HL,UNDO_RETURN
    LD [UNDO_HANDLER],HL
    LD A,[CLEARED_WORKSPACE]
    OR A
    JR Z,UNDO_CLEAR_DONE
    LD HL,[SAVED_BACK_POINTER]
    LD BC,[SAVED_FRONT_POINTER]
    LD [BACK_POINTER],HL
    LD [FRONT_POINTER],BC
UNDO_CLEAR_DONE:
    LD A,[SAVED_CLEAR_FILE_TYPE]
    LD [FILE_TYPE],A
    LD A,[SAVED_DOCUMENT_NAME]
    LD [DOCUMENT_NAME],A
    LD A,[SAVED_PAGE_LINE]
    LD [PAGE_LINE],A
    CALL MOVE_PAGE_LINE_MARKER
    CALL RESTORE_VIEW
    JP REDRAW_VIEW
;; Types a saved text back in, a character at a time, wrapping it in the new place.
;; In: HL = its end, DE = its start
RETYPE_TEXT:
    LD [RETYPE_END],HL
    LD [RETYPE_FROM],DE
    LD A,[EDIT_FLAGS_2]
    BIT 0,A
    JR NZ,RETYPE_TEXT_START
    XOR A
    LD [CURSOR_LINE_COLUMN],A
    LD [CURSOR_ROW],A
    LD A,[LEFT_MARGIN]
    LD [CURSOR_COLUMN],A
RETYPE_TEXT_START:
    LD DE,[RETYPE_FROM]
    INC DE
RETYPE_TEXT_NEXT:
    OR A
    LD HL,[RETYPE_END]
    SBC HL,DE
    JR C,RETYPE_TEXT_DONE
    LD A,[DE]
    OR A
    JR Z,RETYPE_TEXT_STEP
    CP $01
    JR Z,RETYPE_TEXT_STEP
    LD HL,EDIT_FLAGS_2
    BIT 1,[HL]
    JR NZ,RETYPE_TEXT_SELECTED
    BIT 7,A
    JR NZ,RETYPE_TEXT_STEP
    JR RETYPE_TEXT_CHARACTER
RETYPE_TEXT_SELECTED:
    BIT 2,[HL]
    JR Z,RETYPE_TEXT_WINDOW
    BIT 7,A
    JR Z,RETYPE_TEXT_STEP
    JR RETYPE_TEXT_CHARACTER
RETYPE_TEXT_WINDOW:
    CALL IS_MOVING_WINDOW
    SET 0,[HL]
    JR NZ,RETYPE_TEXT_CHARACTER
    RES 0,[HL]
RETYPE_TEXT_CHARACTER:
    PUSH DE
    PUSH AF
    DEC DE
    PUSH DE
    CALL CURSOR_CELL
    POP DE
    LD A,[DE]
    LD [HL],A
    POP AF
    AND $7F
    CALL TYPE_CHARACTER_QUIET
    POP DE
RETYPE_TEXT_STEP:
    INC DE
    INC DE
    JR RETYPE_TEXT_NEXT
RETYPE_TEXT_DONE:
    CALL END_HI_LITE
    LD HL,EDIT_FLAGS_2
    SET 3,[HL]
    RET
REDRAW_AT_CURSOR:
    LD A,[CURSOR_COLUMN]
    CALL MOVE_COLUMN_MARKER
    CALL PLACE_CURSOR
    CALL IS_MOVING_WINDOW
    JP NZ,DRAW_PAGE_VIEW
    CALL DRAW_PAGE_VIEW_LINES
    JP DRAW_SCREEN_LINES
;; Draws a tab stop's mark on the ruler.
;; In: A = the column
DRAW_TAB_MARK:
    EXX
    LD B,A
    EXX
    SRA A
    SRA A
    SRA A
    LD B,A
    ADD A,A
    ADD A,B
    ADD A,$01
    ADD A,A
    ADD A,A
    ADD A,A
    LD B,$00
    LD C,A
    LD HL,$0000
    ADD HL,BC
    PUSH HL
    EX DE,HL
    LD HL,TAB_MARK_PATTERNS
    LD BC,$0018
    CALL READ_VRAM_SAFE
    EXX
    LD A,B
    EXX
    AND $07
    CP $03
    JP NC,DRAW_TAB_MARK_MIDDLE
    LD IX,TAB_MARK_PATTERNS
    JP DRAW_TAB_MARK_BITS
DRAW_TAB_MARK_MIDDLE:
    CP $06
    JP NC,DRAW_TAB_MARK_LAST
    LD IX,TAB_MARK_PATTERNS_2
    JP DRAW_TAB_MARK_BITS
DRAW_TAB_MARK_LAST:
    LD IX,TAB_MARK_PATTERNS_3
DRAW_TAB_MARK_BITS:
    ADD A,A
    LD B,$00
    LD C,A
    LD HL,TAB_MARK_BITS
    ADD HL,BC
    LD D,[HL]
    INC HL
    LD E,[HL]
    EXX
    LD D,$00
    LD E,B
    LD HL,TAB_STOPS
    ADD HL,DE
    LD A,[HL]
    EXX
    OR A
    JP NZ,DRAW_TAB_MARK_SET
    LD A,D
    CPL
    AND [IX+$00]
    LD [IX+$00],A
    AND [IX+$01]
    LD [IX+$01],A
    LD A,E
    CPL
    AND [IX+$08]
    LD [IX+$08],A
    AND [IX+$09]
    LD [IX+$09],A
    JP DRAW_TAB_MARK_WRITE
DRAW_TAB_MARK_SET:
    LD A,D
    OR [IX+$00]
    LD [IX+$00],A
    OR [IX+$01]
    LD [IX+$01],A
    LD A,E
    OR [IX+$08]
    LD [IX+$08],A
    OR [IX+$09]
    LD [IX+$09],A
DRAW_TAB_MARK_WRITE:
    POP DE
    LD HL,TAB_MARK_PATTERNS
    LD BC,$0018
    JP WRITE_VRAM_SAFE
TAB_MARK_BITS:
    .byte $C0, $00, $18, $00, $03, $00, $60, $00, $0C, $00, $01, $80, $30, $00, $06, $00
;; The tab menu: the arrows choose a column to set or clear a tab stop.
TABS:
    LD HL,TAB_STOPS
    LD BC,$0050
    LD DE,SAVED_TAB_STOPS
    LDIR
    LD HL,TEXT_TAB_POINTER
    CALL COPY_LABEL
    LD A,[LEFT_MARGIN]
    LD B,A
    INC B
    CALL TWO_DIGITS
    LD HL,[LABEL_END]
    LD [HL],D
    INC HL
    LD [HL],E
    CALL HEADING_II
    .word LABEL_BUFFER
    CALL LABEL_III
    .word TEXT_TAB_SET
    CALL LABEL_IV
    .word TEXT_TAB_CLEAR
    CALL LABEL_V
    .word TEXT_ALL_CLEAR
    CALL LABEL_VI
    .word TEXT_DONE
    LD A,[LEFT_MARGIN]
    CALL MOVE_MARKER_0
    LD A,[LEFT_MARGIN]
    LD [TAB_COLUMN],A
TABS_KEY:
    CALL GET_KEY
    JP C,TABS_ESCAPE
    PUSH AF
    LD A,[LEFT_MARGIN]
    LD HL,TAB_COLUMN
    CP [HL]
    JR NZ,TABS_NOT_AT_LEFT
    POP AF
    CP $A3
    JR Z,TABS_ERROR
    CP $08
    JR Z,TABS_ERROR
    CP $83
    JR NZ,TABS_NOT_SET
    CALL SET_TAB
    JR TABS_MOVE
TABS_NOT_SET:
    CP $84
    JR NZ,TABS_MOVE
    CALL CLEAR_TAB
    JR TABS_MOVE
TABS_ERROR:
    CALL PLAY_ERROR
    JR TABS_KEY
TABS_NOT_AT_LEFT:
    LD A,[RIGHT_MARGIN]
    CP [HL]
    POP DE
    LD A,D
    JR NZ,TABS_MOVE
    CP $A1
    JR Z,TABS_ERROR
    CP $20
    JR Z,TABS_ERROR
    CP $09
    JR Z,TABS_ERROR
    CP $83
    JR NZ,TABS_NOT_SET_AT_RIGHT
    CALL SET_TAB
    JR TABS_NOT_TAB
TABS_NOT_SET_AT_RIGHT:
    CP $84
    JR NZ,TABS_NOT_TAB
    CALL CLEAR_TAB
    JR TABS_NOT_TAB
TABS_MOVE:
    CP $A1
    JR Z,TABS_RIGHT
    CP $20
    JR NZ,TABS_NOT_RIGHT
TABS_RIGHT:
    INC [HL]
    LD A,[TAB_COLUMN]
    CALL MOVE_MARKER_0
TABS_SHOW_COLUMN:
    LD A,[TAB_COLUMN]
    LD B,A
    INC B
    CALL TWO_DIGITS
    LD HL,[LABEL_END]
    LD [HL],D
    INC HL
    LD [HL],E
    CALL HEADING_II
    .word LABEL_BUFFER
    JP TABS_KEY
TABS_NOT_RIGHT:
    CP $09
    JR NZ,TABS_NOT_TAB
    LD A,[TAB_COLUMN]
    LD B,A
    CALL NEXT_TAB_STOP
    LD A,B
    LD [TAB_COLUMN],A
    CALL MOVE_MARKER_0
    JR TABS_SHOW_COLUMN
TABS_NOT_TAB:
    CP $A3
    JR Z,TABS_LEFT
    CP $08
    JR NZ,TABS_NOT_LEFT
TABS_LEFT:
    LD A,[HL]
    DEC A
    LD [HL],A
    CALL MOVE_MARKER_0
    JR TABS_SHOW_COLUMN
TABS_NOT_LEFT:
    CP $83
    JR NZ,TABS_NOT_SET_KEY
    CALL SET_TAB
    JP TABS_KEY
TABS_NOT_SET_KEY:
    CP $84
    JR NZ,TABS_NOT_CLEAR
    CALL CLEAR_TAB
    JP TABS_KEY
TABS_NOT_CLEAR:
    CP $85
    JR NZ,TABS_NOT_CLEAR_ALL
    CALL CLEAR_TABS
    JP TABS_KEY
TABS_NOT_CLEAR_ALL:
    CP $86
    JR Z,TABS_DONE
    CALL PLAY_ERROR
    JP TABS_KEY
TABS_ESCAPE:
    LD HL,SAVED_TAB_STOPS
    LD BC,$0050
    LD DE,TAB_STOPS
    LDIR
    CALL DRAW_TABS
TABS_DONE:
    LD A,$FF
    CALL MOVE_MARKER_0
    OR A
    RET
;; Sets a tab stop at TAB_COLUMN.
SET_TAB:
    CALL PLAY_SOUND_16
    PUSH AF
    LD A,[TAB_COLUMN]
    LD C,A
    LD B,$00
    LD HL,TAB_STOPS
    ADD HL,BC
    LD A,[HL]
    CP $01
    JR Z,SET_TAB_DONE
    LD [HL],$01
    CALL DRAW_TABS
SET_TAB_DONE:
    POP AF
    RET
;; Clears the tab stop at TAB_COLUMN.
CLEAR_TAB:
    CALL PLAY_SOUND_16
    PUSH AF
    LD A,[TAB_COLUMN]
    LD C,A
    LD B,$00
    LD HL,TAB_STOPS
    ADD HL,BC
    LD A,[HL]
    CP $00
    JR Z,CLEAR_TAB_DONE
    LD [HL],$00
    CALL DRAW_TABS
CLEAR_TAB_DONE:
    POP AF
    RET
;; Clears the tab stops of the first 79 columns.
CLEAR_TABS:
    CALL PLAY_SOUND_16
    PUSH AF
    LD HL,TAB_STOPS
    LD B,$4F
CLEAR_TABS_NEXT:
    LD [HL],$00
    INC HL
    DJNZ CLEAR_TABS_NEXT
    CALL DRAW_TABS
    POP AF
    RET
;; Draws the ruler with its tab stops' marks.
DRAW_TABS:
    CALL DRAW_RULER
    LD C,$00
DRAW_TABS_NEXT:
    LD B,$00
    LD HL,TAB_STOPS
    ADD HL,BC
    LD A,[HL]
    CP $01
    JR NZ,DRAW_TABS_STEP
    LD A,C
    PUSH BC
    CALL DRAW_TAB_MARK
    POP BC
DRAW_TABS_STEP:
    INC C
    LD A,C
    CP $50
    JR C,DRAW_TABS_NEXT
    RET
;; Scrolls the page view's names a cell left as the moving window moves right.
SCROLL_PAGE_VIEW_LEFT:
    LD A,$14
    LD IX,ROW_EDGES
    LD HL,NAME_ROW_BUFFER_3
    LD DE,NAME_ROW_BUFFER
SCROLL_PAGE_VIEW_LEFT_ROW:
    EX AF,AF'
    LD A,[DE]
    LD [IX+$00],A
    EX AF,AF'
    LD BC,$0018
    LDIR
    LD H,D
    LD L,E
    INC DE
    LD BC,$0002
    LD [HL],$3F
    LDIR
    INC IX
    LD BC,$0004
    ADD HL,BC
    DEC A
    JP NZ,SCROLL_PAGE_VIEW_LEFT_ROW
    CALL WRITE_PAGE_VIEW_NAMES
    LD A,$14
    LD IX,ROW_EDGES
    LD HL,NAME_ROW_BUFFER_24
SCROLL_PAGE_VIEW_LEFT_NAMES:
    LD B,$03
    LD C,[IX+$00]
SCROLL_PAGE_VIEW_LEFT_NAME:
    LD [HL],C
    INC HL
    INC C
    DJNZ SCROLL_PAGE_VIEW_LEFT_NAME
    INC IX
    LD BC,$0018
    ADD HL,BC
    DEC A
    JP NZ,SCROLL_PAGE_VIEW_LEFT_NAMES
    LD B,$14
SCROLL_PAGE_VIEW_LEFT_DRAW:
    PUSH AF
    PUSH BC
    EX AF,AF'
    LD A,$14
    SUB B
    LD B,A
    EX AF,AF'
    LD C,$20
    PUSH BC
    CALL CELL_ADDRESS
    CALL PACK_FOUR_CHARACTERS
    POP BC
    CALL DRAW_PACKED_CELL
    POP BC
    POP AF
    DJNZ SCROLL_PAGE_VIEW_LEFT_DRAW
    JP START_NAME_TABLE_DELAY
;; Scrolls the page view's names a cell right as the moving window moves left.
SCROLL_PAGE_VIEW_RIGHT:
    LD A,$14
    LD IX,ROW_EDGES
    LD HL,NAME_ROW_BUFFER_23
    LD DE,NAME_ROW_BUFFER_26
SCROLL_PAGE_VIEW_RIGHT_ROW:
    EX AF,AF'
    LD A,[DE]
    LD [IX+$00],A
    EX AF,AF'
    LD BC,$0018
    LDDR
    LD H,D
    LD L,E
    DEC DE
    LD BC,$0002
    LD [HL],$3F
    LDDR
    INC IX
    LD BC,$0032
    ADD HL,BC
    EX DE,HL
    LD HL,$0003
    ADD HL,DE
    EX DE,HL
    DEC A
    JP NZ,SCROLL_PAGE_VIEW_RIGHT_ROW
    CALL WRITE_PAGE_VIEW_NAMES
    LD A,$14
    LD IX,ROW_EDGES
    LD HL,NAME_ROW_BUFFER_2
SCROLL_PAGE_VIEW_RIGHT_NAMES:
    LD B,$03
    LD C,[IX+$00]
SCROLL_PAGE_VIEW_RIGHT_NAME:
    LD [HL],C
    DEC HL
    DEC C
    DJNZ SCROLL_PAGE_VIEW_RIGHT_NAME
    INC IX
    LD BC,$001E
    ADD HL,BC
    DEC A
    JP NZ,SCROLL_PAGE_VIEW_RIGHT_NAMES
    LD B,$14
SCROLL_PAGE_VIEW_RIGHT_DRAW:
    PUSH AF
    PUSH BC
    EX AF,AF'
    LD A,$14
    SUB B
    LD B,A
    EX AF,AF'
    LD C,$00
    PUSH BC
    CALL CELL_ADDRESS
    CALL PACK_FOUR_CHARACTERS
    POP BC
    CALL DRAW_PACKED_CELL
    POP BC
    POP AF
    DJNZ SCROLL_PAGE_VIEW_RIGHT_DRAW
    JP START_NAME_TABLE_DELAY
;; Draws a cell of the page view again.
;; In: B = the column, C = the row
REDRAW_CELL:
    LD HL,[WORKSPACE_TOP]
    LD DE,WORKSPACE
    OR A
    SBC HL,DE
    LD A,B
    AND $FC
    LD B,C
    LD C,A
    PUSH BC
    LD A,L
    SRA A
    CALL CELL_ADDRESS
    CALL PACK_FOUR_CHARACTERS
    POP BC
    JP DRAW_PACKED_CELL
;; The HOME key's handler: to the top left of the screen, or of the moving window.
KEY_HOME:
    CALL IS_MOVING_WINDOW
    JR NZ,KEY_HOME_WINDOW
    XOR A
    LD HL,CURSOR_LINE_COLUMN
    CP [HL]
    JR NZ,KEY_HOME_PAGE_TOP
    LD HL,CURSOR_ROW
    CP [HL]
    JP Z,KEY_HOME_UP
KEY_HOME_PAGE_TOP:
    CALL KEY_HOME_UP
    CALL HOME_TO_FIRST_LINE
    XOR A
    LD [CURSOR_LINE_COLUMN],A
    LD B,A
    LD [CURSOR_ROW],A
    CALL PLACE_CURSOR
    LD A,[LEFT_MARGIN]
    LD [CURSOR_COLUMN],A
    JP MOVE_COLUMN_MARKER
KEY_HOME_WINDOW:
    LD A,[LEFT_MARGIN]
    CP $2C
    JR NC,KEY_HOME_WINDOW_MARGIN
    CALL VIEW_TO_LEFT_MARGIN
KEY_HOME_WINDOW_MARGIN:
    LD HL,CURSOR_COLUMN
    LD A,[LEFT_MARGIN]
    LD [HL],A
    CALL MOVE_COLUMN_MARKER
    CALL CURSOR_CELL
    INC HL
    LD [HOME_CELL],HL
    LD A,[LEFT_MARGIN]
    CP $2C
    JR NC,KEY_HOME_WINDOW_FAR
    LD HL,CURSOR_LINE_COLUMN
    XOR A
    LD [HL],A
    JR KEY_HOME_WINDOW_DRAW
KEY_HOME_WINDOW_FAR:
    LD A,[CURSOR_COLUMN]
    ADD A,$D4
    LD [CURSOR_LINE_COLUMN],A
KEY_HOME_WINDOW_DRAW:
    CALL PLACE_CURSOR
    CALL MARK_TO_HOME_CELL
    LD A,$00
    LD [WINDOW_SHIFT],A
    CALL WINDOW_HOME_UP
    JP DRAW_PAGE_VIEW
;; The up arrow key's handler.
KEY_UP:
    CALL IS_MOVING_WINDOW
    JP NZ,WINDOW_CURSOR_UP
    LD A,[CURSOR_ROW]
    OR $00
    JR NZ,KEY_UP_ROW
    CALL BACK_LINE_AND_REDRAW
    JR C,KEY_UP_DONE
    CALL PAGE_LINE_UP
    LD B,$02
KEY_UP_FIND_LINE:
    LD A,B
    LD [CURSOR_ROW],A
    CALL CURSOR_CELL
    INC HL
    LD A,[HL]
    CP $01
    JR NC,KEY_UP_SNAP
    LD A,[CURSOR_LINE_COLUMN]
    PUSH AF
    XOR A
    LD [CURSOR_LINE_COLUMN],A
    CALL CURSOR_CELL
    INC HL
    POP AF
    LD [CURSOR_LINE_COLUMN],A
    LD A,[HL]
    OR A
    JR NZ,KEY_UP_SNAP
    DJNZ KEY_UP_FIND_LINE
    LD A,B
    LD [CURSOR_ROW],A
    JR KEY_UP_SNAP
KEY_UP_ROW:
    DEC A
    LD [CURSOR_ROW],A
KEY_UP_SNAP:
    CALL SNAP_TO_TEXT
KEY_UP_DONE:
    RET
;; Moves the cursor back onto the text when it is past the end of its line.
SNAP_TO_TEXT:
    CALL CURSOR_CELL
    INC HL
    LD A,[HL]
    AND $7F
    CP $20
    JR NC,SNAP_TO_TEXT_DONE
    LD A,[CURSOR_LINE_COLUMN]
    OR A
    JR Z,SNAP_TO_TEXT_DONE
    DEC A
    LD [CURSOR_LINE_COLUMN],A
    JR SNAP_TO_TEXT
SNAP_TO_TEXT_DONE:
    CALL PLACE_CURSOR
    JP SET_COLUMN_FROM_CELL
;; The right arrow key's handler.
KEY_RIGHT:
    CALL IS_MOVING_WINDOW
    JP NZ,WINDOW_CURSOR_RIGHT
    LD A,[CURSOR_COLUMN]
    LD HL,RIGHT_MARGIN
    CP [HL]
    JR Z,KEY_RIGHT_DONE
    CALL HI_LITE_AT_CURSOR
    CALL CURSOR_CELL
    LD A,$1B
    INC HL
    CP [HL]
    JR C,KEY_RIGHT_MOVE
    LD A,$20
    CALL TYPE_CHARACTER
    JR KEY_RIGHT_DONE
;; Moves the cursor right, to the next row past a row's end.
KEY_RIGHT_MOVE:
    CALL CURSOR_RIGHT
    CALL CURSOR_CELL
    INC HL
    LD A,[CURSOR_LINE_COLUMN]
    CP $23
    JR Z,KEY_RIGHT_NEXT_ROW
    INC HL
    INC HL
    LD A,[HL]
    CP $01
    JR Z,KEY_RIGHT_NEXT_ROW
    CALL CURSOR_COLUMN_RIGHT
    JR KEY_RIGHT_PLACE
KEY_RIGHT_NEXT_ROW:
    LD A,[CURSOR_ROW]
    CP $02
    JR Z,KEY_RIGHT_DONE
    INC A
    LD [CURSOR_ROW],A
    XOR A
    LD [CURSOR_LINE_COLUMN],A
KEY_RIGHT_PLACE:
    CALL PLACE_CURSOR
KEY_RIGHT_DONE:
    RET
;; The down arrow key's handler.
KEY_DOWN:
    CALL IS_MOVING_WINDOW
    JP NZ,WINDOW_CURSOR_DOWN
    LD A,[CURSOR_ROW]
    CP $02
    JR Z,KEY_DOWN_SCROLL
    INC A
    LD [CURSOR_ROW],A
    LD A,[CURSOR_LINE_COLUMN]
    PUSH AF
    XOR A
    LD [CURSOR_LINE_COLUMN],A
    CALL CURSOR_CELL
    INC HL
    POP AF
    LD [CURSOR_LINE_COLUMN],A
    LD A,[HL]
    OR A
    JR Z,KEY_DOWN_SCROLL
    CALL PLACE_CURSOR
    JR KEY_DOWN_SNAP
KEY_DOWN_SCROLL:
    CALL PAGE_LINE_DOWN
    CALL SCROLL_UP_LINE
    XOR A
    LD [CURSOR_ROW],A
KEY_DOWN_SNAP:
    JP SNAP_TO_TEXT
;; The left arrow key's handler.
KEY_LEFT:
    CALL IS_MOVING_WINDOW
    JP NZ,WINDOW_CURSOR_LEFT
    LD A,[CURSOR_COLUMN]
    LD B,A
    LD A,[LEFT_MARGIN]
    CP B
    JP Z,KEY_LEFT_DONE
    CALL HI_LITE_AT_CURSOR
    LD HL,CURSOR_ROW
    LD A,[CURSOR_LINE_COLUMN]
    OR A
    JR Z,KEY_LEFT_LINE_START
    DEC A
    LD [CURSOR_LINE_COLUMN],A
    JR KEY_LEFT_MOVE
KEY_LEFT_LINE_START:
    XOR A
    CP [HL]
    JR NZ,KEY_LEFT_PREVIOUS_ROW
    CALL FIND_SCREEN_END
    LD A,B
    LD [CURSOR_LINE_COLUMN],A
    LD A,C
    LD [CURSOR_ROW],A
    JR KEY_LEFT_MOVE
KEY_LEFT_PREVIOUS_ROW:
    CALL CURSOR_CELL
    LD A,$23
    LD [CURSOR_LINE_COLUMN],A
    LD A,[CURSOR_ROW]
    DEC A
    LD [CURSOR_ROW],A
    INC HL
KEY_LEFT_SKIP_FILL:
    DEC HL
    DEC HL
    LD A,$01
    CP [HL]
    JR NZ,KEY_LEFT_MOVE
    LD A,[CURSOR_LINE_COLUMN]
    DEC A
    LD [CURSOR_LINE_COLUMN],A
    JR KEY_LEFT_SKIP_FILL
KEY_LEFT_MOVE:
    LD A,[CURSOR_COLUMN]
    DEC A
    LD [CURSOR_COLUMN],A
    CALL MOVE_COLUMN_MARKER
    CALL PLACE_CURSOR
KEY_LEFT_DONE:
    RET
;; Finds the end of the text in the screen line.
;; Out: END_COLUMN, END_ROW
FIND_SCREEN_END:
    XOR A
    LD [END_COLUMN],A
    LD [END_ROW],A
    LD IX,SCREEN_LINE_FLAGS
    INC IX
FIND_SCREEN_END_NEXT:
    LD A,$00
    CP [IX+$00]
    JP Z,FIND_SCREEN_END_DONE
    LD A,[END_COLUMN]
    CP $23
    JP Z,FIND_SCREEN_END_ROW
    INC A
    LD [END_COLUMN],A
    INC IX
    INC IX
    JR FIND_SCREEN_END_NEXT
FIND_SCREEN_END_ROW:
    XOR A
    LD [END_COLUMN],A
    LD A,[END_ROW]
    INC A
    LD [END_ROW],A
    INC IX
    INC IX
    JR FIND_SCREEN_END_NEXT
FIND_SCREEN_END_DONE:
    LD A,[END_COLUMN]
    LD B,A
    LD A,[END_ROW]
    LD C,A
    RET
;; Hi-lites the cell at the cursor while hi-lite is on, or clears its hi-lite while erase is on.
HI_LITE_AT_CURSOR:
    CALL CURSOR_CELL
    INC HL
    LD A,[HL]
    CP $02
    RET C
    LD A,[EDIT_FLAGS]
    BIT 0,A
    JR Z,HI_LITE_AT_CURSOR_ERASE
    LD A,[HL]
    BIT 7,A
    RET NZ
    OR $80
    LD [HL],A
    JR REDRAW_CURSOR_CELL
HI_LITE_AT_CURSOR_ERASE:
    BIT 1,A
    JR Z,REDRAW_CURSOR_CELL
    LD A,[HL]
    BIT 7,A
    RET Z
    AND $7F
    LD [HL],A
;; Draws the cell at the cursor again, if the screen is shown.
REDRAW_CURSOR_CELL:
    LD A,[CURSOR_LINE_COLUMN]
    LD B,A
    LD A,[CURSOR_ROW]
    LD C,A
    LD HL,EDIT_FLAGS_2
    BIT 3,[HL]
    RET Z
    CALL IS_MOVING_WINDOW
    JP Z,DRAW_SCREEN_CELL
    JP REDRAW_CELL
;; Sets CURSOR_COLUMN from the cursor's cell and moves the column marker.
SET_COLUMN_FROM_CELL:
    CALL COUNT_CELL_COLUMN
    LD A,B
    LD [CURSOR_COLUMN],A
    JP MOVE_COLUMN_MARKER
;; Counts the columns from the screen line's start to the cursor's cell.
;; Out: B = the column
COUNT_CELL_COLUMN:
    CALL CURSOR_CELL
    INC HL
    EX DE,HL
    LD HL,SCREEN_TEXT
    LD A,[LEFT_MARGIN]
    LD B,A
COUNT_CELL_COLUMN_NEXT:
    LD A,H
    CP D
    JR NZ,COUNT_CELL_COLUMN_STEP
    LD A,L
    CP E
    JR Z,COUNT_CELL_COLUMN_DONE
COUNT_CELL_COLUMN_STEP:
    INC HL
    INC HL
    LD A,[HL]
    CP $02
    JR C,COUNT_CELL_COLUMN_NEXT
    INC B
    JR COUNT_CELL_COLUMN_NEXT
COUNT_CELL_COLUMN_DONE:
    RET
;; The HOME + up arrow key's handler: to the top of the screen's text.
KEY_HOME_UP:
    LD A,$01
    LD [WINDOW_SHIFT],A
    CALL IS_MOVING_WINDOW
    JP NZ,WINDOW_HOME_UP
    LD HL,WORKSPACE + 1
    LD DE,SCREEN_LINE
KEY_HOME_UP_FIND:
    LD A,[HL]
    CP $02
    JR NC,KEY_HOME_UP_SCROLL
    INC HL
    INC HL
    OR A
    PUSH HL
    SBC HL,DE
    JR Z,KEY_HOME_UP_AT_TOP
    POP HL
    JR KEY_HOME_UP_FIND
KEY_HOME_UP_AT_TOP:
    POP HL
    JP PAGE_LINE_TOP
KEY_HOME_UP_SCROLL:
    DEC HL
    SET 1,[HL]
    XOR A
    LD [PAGE_MOVED],A
    LD B,$14
KEY_HOME_UP_LINE:
    LD HL,SCREEN_LINE_FLAGS
    BIT 1,[HL]
    JR NZ,KEY_HOME_UP_FOUND
    PUSH BC
    CALL FIRST_PAGE_MOVE_UP
    CALL BACK_LINE
    CALL PAGE_LINE_UP
    POP BC
    DJNZ KEY_HOME_UP_LINE
    JR KEY_HOME_UP_DONE
KEY_HOME_UP_FOUND:
    RES 1,[HL]
    CALL SNAP_TO_TEXT
    CALL HOME_TO_LAST_LINE
KEY_HOME_UP_DONE:
    JP REDRAW_EDIT_TEXT
;; The HOME + right arrow key's handler: to the end of the cursor's row.
KEY_HOME_RIGHT:
    CALL IS_MOVING_WINDOW
    JP NZ,WINDOW_LINE_END
    CALL CURSOR_CELL
    INC HL
    LD [HOME_CELL],HL
    LD A,$23
    LD [CURSOR_LINE_COLUMN],A
    CALL SNAP_TO_TEXT
    JP MARK_FROM_HOME_CELL
;; The HOME + down arrow key's handler: to the bottom of the screen's text.
KEY_HOME_DOWN:
    CALL IS_MOVING_WINDOW
    JP NZ,WINDOW_HOME_DOWN
    LD HL,SCREEN_LINE_FLAGS
    SET 1,[HL]
    XOR A
    LD [PAGE_MOVED],A
    LD C,$06
KEY_HOME_DOWN_LINE:
    LD B,$03
    LD DE,$0048
    LD HL,WORKSPACE
KEY_HOME_DOWN_FIND:
    BIT 1,[HL]
    JR NZ,KEY_HOME_DOWN_FOUND
    ADD HL,DE
    DJNZ KEY_HOME_DOWN_FIND
    PUSH BC
    CALL FIRST_PAGE_MOVE_DOWN
    CALL ADVANCE_LINE
    CALL PAGE_LINE_DOWN
    POP BC
    DEC C
    JR NZ,KEY_HOME_DOWN_LINE
KEY_HOME_DOWN_FOUND:
    RES 1,[HL]
    CALL SNAP_TO_TEXT
    CALL HOME_TO_FIRST_LINE
    JP REDRAW_EDIT_TEXT
;; The HOME + left arrow key's handler: to the start of the cursor's row.
KEY_HOME_LEFT:
    CALL IS_MOVING_WINDOW
    JP NZ,WINDOW_LINE_START
    CALL CURSOR_CELL
    INC HL
    LD [HOME_CELL],HL
    LD A,[CURSOR_LINE_COLUMN]
    OR A
    JR Z,KEY_HOME_LEFT_DONE
    XOR A
    LD [CURSOR_LINE_COLUMN],A
    CALL PLACE_CURSOR
    CALL SET_COLUMN_FROM_CELL
KEY_HOME_LEFT_DONE:
    JP MARK_TO_HOME_CELL
;; The first time after PAGE_MOVED clears, hi-lites from the screen line's first cell; after it, hi-lites (or
;; erases) the whole screen line (MARK_SCREEN_CELLS).
FIRST_PAGE_MOVE_UP:
    XOR A
    LD HL,PAGE_MOVED
    CP [HL]
    JR Z,FIRST_PAGE_MOVE_UP_SET
    JP MARK_SCREEN_CELLS
FIRST_PAGE_MOVE_UP_SET:
    LD A,$01
    LD [HL],A
    JP HOME_TO_FIRST_LINE
;; The first time after PAGE_MOVED clears, hi-lites to the screen line's last cell; after it, hi-lites (or
;; erases) the whole screen line (MARK_SCREEN_CELLS).
FIRST_PAGE_MOVE_DOWN:
    XOR A
    LD HL,PAGE_MOVED
    CP [HL]
    JR Z,FIRST_PAGE_MOVE_DOWN_SET
    JP MARK_SCREEN_CELLS
FIRST_PAGE_MOVE_DOWN_SET:
    LD A,$01
    LD [HL],A
    JP HOME_TO_LAST_LINE
;; Hi-lites (or erases) from the cursor to the screen line's last cell.
HOME_TO_LAST_LINE:
    LD HL,SCREEN_AREA_END
    LD [HOME_CELL],HL
    JP MARK_TO_HOME_CELL
;; Hi-lites (or erases) from the screen line's first cell to the cursor.
HOME_TO_FIRST_LINE:
    LD HL,SCREEN_TEXT
    LD [HOME_CELL],HL
    JP MARK_FROM_HOME_CELL
;; Hi-lites (or erases) each of the screen line's 108 cells (MARK_CELL).
MARK_SCREEN_CELLS:
    LD HL,SCREEN_TEXT
    LD B,$6C
MARK_SCREEN_CELLS_NEXT:
    CALL MARK_CELL
    INC HL
    INC HL
    DJNZ MARK_SCREEN_CELLS_NEXT
    RET
;; HOME + left arrow in the moving window.
WINDOW_LINE_START:
    CALL CURSOR_CELL
    INC HL
    LD [HOME_CELL],HL
    LD A,[CURSOR_LINE_COLUMN]
    OR A
    JR NZ,WINDOW_LINE_START_IN_LINE
    LD A,[CURSOR_COLUMN]
    LD HL,LEFT_MARGIN
    CP [HL]
    RET Z
    OR A
    LD HL,[WORKSPACE_TOP]
    LD DE,$0040
    SBC HL,DE
    LD [WORKSPACE_TOP],HL
    LD A,[CURSOR_COLUMN]
    SUB $20
    LD [CURSOR_COLUMN],A
    LD HL,WORKSPACE
    LD A,[LEFT_MARGIN]
    LD E,A
    LD D,$00
    ADD HL,DE
    ADD HL,DE
    LD DE,[WORKSPACE_TOP]
    PUSH HL
    POP BC
    OR A
    SBC HL,DE
    JR C,WINDOW_LINE_START_DRAW
    LD [WORKSPACE_TOP],BC
    LD A,[LEFT_MARGIN]
    LD [CURSOR_COLUMN],A
    XOR A
    LD [CURSOR_LINE_COLUMN],A
WINDOW_LINE_START_DRAW:
    CALL DRAW_PAGE_VIEW
    JR WINDOW_LINE_START_PLACE
WINDOW_LINE_START_IN_LINE:
    LD A,[CURSOR_COLUMN]
    LD HL,LEFT_MARGIN
    CP [HL]
    JR Z,WINDOW_LINE_START_SHIFT
    LD HL,LEFT_MARGIN
    LD A,[CURSOR_COLUMN]
    SUB [HL]
    LD HL,CURSOR_LINE_COLUMN
    CP [HL]
    JR C,WINDOW_LINE_START_TO_MARGIN
    LD A,[CURSOR_LINE_COLUMN]
    LD B,A
    LD A,[CURSOR_COLUMN]
    SUB B
    LD [CURSOR_COLUMN],A
    XOR A
    LD [CURSOR_LINE_COLUMN],A
    JR WINDOW_LINE_START_PLACE
WINDOW_LINE_START_TO_MARGIN:
    LD B,A
    LD A,[CURSOR_LINE_COLUMN]
    SUB B
    LD [CURSOR_LINE_COLUMN],A
    LD A,[LEFT_MARGIN]
    LD [CURSOR_COLUMN],A
    JR WINDOW_LINE_START_PLACE
WINDOW_LINE_START_SHIFT:
    LD A,[LEFT_MARGIN]
    CP $2C
    JR NC,MARK_TO_HOME_CELL
    CALL VIEW_TO_LEFT_MARGIN
    CALL DRAW_PAGE_VIEW
    XOR A
    LD [CURSOR_LINE_COLUMN],A
    LD A,[LEFT_MARGIN]
    LD [CURSOR_COLUMN],A
WINDOW_LINE_START_PLACE:
    LD A,[CURSOR_COLUMN]
    CALL MOVE_COLUMN_MARKER
    LD A,[CURSOR_LINE_COLUMN]
    LD B,A
    LD A,[CURSOR_ROW]
    LD C,A
    CALL MOVE_CURSOR_SPRITE
;; Hi-lites (or erases) from the cursor to HOME_CELL.
MARK_TO_HOME_CELL:
    CALL CURSOR_CELL
    INC HL
    LD DE,[HOME_CELL]
    EX DE,HL
    JP MARK_CELL_RANGE
;; HOME + right arrow in the moving window.
WINDOW_LINE_END:
    CALL CURSOR_CELL
    INC HL
    LD [HOME_CELL],HL
    LD A,[CURSOR_LINE_COLUMN]
    CP $23
    JR NZ,WINDOW_LINE_END_IN_LINE
    LD A,[CURSOR_COLUMN]
    LD HL,RIGHT_MARGIN
    CP [HL]
    RET Z
    LD HL,[WORKSPACE_TOP]
    LD DE,$0040
    ADD HL,DE
    LD [WORKSPACE_TOP],HL
    LD A,[CURSOR_COLUMN]
    ADD A,$20
    LD [CURSOR_COLUMN],A
    LD HL,WORKSPACE - $48
    LD A,[RIGHT_MARGIN]
    INC A
    LD E,A
    LD D,$00
    ADD HL,DE
    ADD HL,DE
    LD DE,[WORKSPACE_TOP]
    PUSH HL
    POP BC
    OR A
    SBC HL,DE
    JR NC,WINDOW_LINE_END_DRAW
    LD [WORKSPACE_TOP],BC
    LD A,[RIGHT_MARGIN]
    LD [CURSOR_COLUMN],A
    LD A,$23
    LD [CURSOR_LINE_COLUMN],A
WINDOW_LINE_END_DRAW:
    CALL DRAW_PAGE_VIEW
    JR WINDOW_LINE_END_PLACE
WINDOW_LINE_END_IN_LINE:
    LD A,[CURSOR_COLUMN]
    LD HL,RIGHT_MARGIN
    CP [HL]
    JR Z,MARK_FROM_HOME_CELL
    LD HL,CURSOR_COLUMN
    LD A,[RIGHT_MARGIN]
    SUB [HL]
    LD B,A
    LD A,[CURSOR_LINE_COLUMN]
    LD C,A
    LD A,$23
    SUB C
    CP B
    JR C,WINDOW_LINE_END_TO_EDGE
    LD A,[CURSOR_LINE_COLUMN]
    ADD A,B
    LD [CURSOR_LINE_COLUMN],A
    LD A,[RIGHT_MARGIN]
    LD [CURSOR_COLUMN],A
    JR WINDOW_LINE_END_PLACE
WINDOW_LINE_END_TO_EDGE:
    LD B,A
    LD A,[CURSOR_COLUMN]
    ADD A,B
    LD [CURSOR_COLUMN],A
    LD A,$23
    LD [CURSOR_LINE_COLUMN],A
    JR WINDOW_LINE_END_PLACE
WINDOW_LINE_END_PLACE:
    LD A,[CURSOR_COLUMN]
    CALL MOVE_COLUMN_MARKER
    LD A,[CURSOR_LINE_COLUMN]
    LD B,A
    LD A,[CURSOR_ROW]
    LD C,A
    CALL MOVE_CURSOR_SPRITE
;; Hi-lites (or erases) from HOME_CELL to the cursor.
MARK_FROM_HOME_CELL:
    CALL CURSOR_CELL
    INC HL
    LD DE,[HOME_CELL]
    JP MARK_CELL_RANGE
;; HOME + up arrow in the moving window.
WINDOW_HOME_UP:
    CALL CURSOR_CELL
    INC HL
    LD [HOME_CELL],HL
    LD A,[CURSOR_ROW]
    LD [HOME_CURSOR_ROW],A
    LD HL,CURSOR_ROW
    XOR A
    CP [HL]
    JR Z,WINDOW_HOME_UP_SCROLL
    LD [CURSOR_ROW],A
    LD C,A
    LD A,[CURSOR_LINE_COLUMN]
    LD B,A
    CALL MOVE_CURSOR_SPRITE
    CALL MARK_TO_HOME_CELL
    LD A,[HOME_CURSOR_ROW]
    LD HL,CURSOR_ROW
    SUB [HL]
    JP PAGE_LINES_UP
WINDOW_HOME_UP_SCROLL:
    LD B,$13
WINDOW_HOME_UP_LINE:
    PUSH BC
    CALL BACK_LINE
    POP BC
    JR C,WINDOW_HOME_UP_DONE
    DJNZ WINDOW_HOME_UP_LINE
WINDOW_HOME_UP_DONE:
    LD A,$13
    SUB B
    PUSH AF
    CALL MARK_ROWS_FORWARD
    POP AF
    CALL PAGE_LINES_UP
    LD A,[WINDOW_SHIFT]
    OR A
    CALL NZ,DRAW_PAGE_VIEW
    RET
;; Hi-lites (or erases) A rows of 80 cells from the cursor on.
;; In: A = the rows
MARK_ROWS_FORWARD:
    CALL CURSOR_CELL
    INC HL
    OR A
    RET Z
    LD B,A
MARK_ROWS_FORWARD_ROW:
    PUSH BC
    LD B,$50
MARK_ROWS_FORWARD_CELL:
    CALL MARK_CELL
    INC HL
    INC HL
    DJNZ MARK_ROWS_FORWARD_CELL
    POP BC
    DJNZ MARK_ROWS_FORWARD_ROW
    LD A,[EDIT_FLAGS]
    AND $03
    CALL NZ,DRAW_PAGE_VIEW
    RET
;; Moves the page line A lines up, or to the top margin for 0.
;; In: A = the lines
PAGE_LINES_UP:
    OR A
    JP Z,PAGE_LINE_TOP
    LD B,A
PAGE_LINES_UP_NEXT:
    PUSH BC
    CALL PAGE_LINE_UP
    POP BC
    DJNZ PAGE_LINES_UP_NEXT
    RET
;; HOME + down arrow in the moving window.
WINDOW_HOME_DOWN:
    CALL CURSOR_CELL
    INC HL
    LD [HOME_CELL],HL
    LD A,[CURSOR_ROW]
    LD [HOME_CURSOR_ROW],A
    LD HL,CURSOR_ROW
    LD A,$13
    CP [HL]
    JR Z,WINDOW_HOME_DOWN_SCROLL
    LD [CURSOR_ROW],A
    LD C,A
    LD A,[CURSOR_LINE_COLUMN]
    LD B,A
    CALL MOVE_CURSOR_SPRITE
    CALL FILL_EMPTY_FROM_HOME
    CALL CLEAR_OUTSIDE_MARGINS
    CALL CLEAR_AFTER_RETURNS
    CALL MARK_FROM_HOME_CELL
    JP WINDOW_HOME_DOWN_LINES
WINDOW_HOME_DOWN_SCROLL:
    LD B,$13
WINDOW_HOME_DOWN_LINE:
    PUSH BC
    CALL ADVANCE_LINE
    POP BC
    DJNZ WINDOW_HOME_DOWN_LINE
    CALL DRAW_PAGE_VIEW
    CALL CURSOR_CELL
    INC HL
    LD B,$13
WINDOW_HOME_DOWN_ROW:
    PUSH BC
    LD B,$50
WINDOW_HOME_DOWN_CELL:
    CALL FILL_EMPTY_CELL
    DEC HL
    DEC HL
    DJNZ WINDOW_HOME_DOWN_CELL
    POP BC
    DJNZ WINDOW_HOME_DOWN_ROW
    CALL CLEAR_OUTSIDE_MARGINS
    CALL CLEAR_AFTER_RETURNS
    CALL MARK_ROWS_BACK
WINDOW_HOME_DOWN_LINES:
    LD HL,HOME_CURSOR_ROW
    LD A,[CURSOR_ROW]
    SUB [HL]
    LD B,A
    OR A
    JR NZ,WINDOW_HOME_DOWN_LINE_DOWN
    LD B,$13
WINDOW_HOME_DOWN_LINE_DOWN:
    PUSH BC
    CALL PAGE_LINE_DOWN
    POP BC
    DJNZ WINDOW_HOME_DOWN_LINE_DOWN
    RET
;; Hi-lites (or erases) 19 rows back from the cursor.
MARK_ROWS_BACK:
    CALL CURSOR_CELL
    INC HL
    LD B,$13
MARK_ROWS_BACK_ROW:
    PUSH BC
    LD B,$50
    CALL IS_MOVING_WINDOW
    JR NZ,MARK_ROWS_BACK_CELL
    LD B,$24
MARK_ROWS_BACK_CELL:
    CALL MARK_CELL
    DEC HL
    DEC HL
    DJNZ MARK_ROWS_BACK_CELL
    POP BC
    DJNZ MARK_ROWS_BACK_ROW
    LD A,[EDIT_FLAGS]
    AND $03
    CALL NZ,REDRAW_EDIT_TEXT
    RET
;; Fills the empty cells from the cursor to HOME_CELL with spaces.
FILL_EMPTY_FROM_HOME:
    CALL CURSOR_CELL
    INC HL
    LD DE,[HOME_CELL]
    OR A
    SBC HL,DE
    EX DE,HL
FILL_EMPTY_FROM_HOME_NEXT:
    CALL FILL_EMPTY_CELL
    INC HL
    INC HL
    DEC DE
    DEC DE
    XOR A
    CP D
    JR NZ,FILL_EMPTY_FROM_HOME_NEXT
    CP E
    JR NZ,FILL_EMPTY_FROM_HOME_NEXT
    RET
;; Sets WORKSPACE_TOP to the left margin's cell.
VIEW_TO_LEFT_MARGIN:
    LD HL,WORKSPACE
    LD A,[LEFT_MARGIN]
    LD E,A
    LD D,$00
    ADD HL,DE
    ADD HL,DE
    LD [WORKSPACE_TOP],HL
    RET
;; Hi-lites (or erases) the cells between HL and DE.
MARK_CELL_RANGE:
    PUSH HL
    POP BC
    OR A
    SBC HL,DE
    JR NC,MARK_CELL_RANGE_COUNT
    PUSH BC
    POP HL
    EX DE,HL
    OR A
    SBC HL,DE
MARK_CELL_RANGE_COUNT:
    EX DE,HL
MARK_CELL_RANGE_NEXT:
    CALL MARK_CELL
    XOR A
    CP D
    JR NZ,MARK_CELL_RANGE_STEP
    CP E
    JR Z,MARK_CELL_RANGE_DONE
MARK_CELL_RANGE_STEP:
    INC HL
    INC HL
    DEC DE
    DEC DE
    JR MARK_CELL_RANGE_NEXT
MARK_CELL_RANGE_DONE:
    LD A,[EDIT_FLAGS]
    AND $03
    CALL NZ,REDRAW_EDIT_TEXT
    RET
;; The left arrow in the moving window.
WINDOW_CURSOR_LEFT:
    LD A,[CURSOR_COLUMN]
    LD HL,LEFT_MARGIN
    CP [HL]
    JP Z,WINDOW_CURSOR_LEFT_PLACE
    LD A,[CURSOR_LINE_COLUMN]
    OR A
    JR NZ,WINDOW_CURSOR_LEFT_IN_VIEW
    LD HL,[WORKSPACE_TOP]
    LD DE,$0008
    OR A
    SBC HL,DE
    LD [WORKSPACE_TOP],HL
    LD DE,WORKSPACE
    OR A
    SBC HL,DE
    JR NC,WINDOW_CURSOR_LEFT_SCROLL
    EX DE,HL
    LD A,[LEFT_MARGIN]
    LD C,A
    LD B,$00
    ADD HL,BC
    ADD HL,BC
    LD [WORKSPACE_TOP],HL
    PUSH DE
    CALL DRAW_PAGE_VIEW
    POP DE
    LD HL,CURSOR_COLUMN
    DEC [HL]
    LD HL,LEFT_MARGIN
    LD A,[CURSOR_COLUMN]
    SUB [HL]
    LD [CURSOR_LINE_COLUMN],A
    JR WINDOW_CURSOR_LEFT_PLACE
WINDOW_CURSOR_LEFT_SCROLL:
    CALL SCROLL_PAGE_VIEW_RIGHT
    LD HL,CURSOR_COLUMN
    DEC [HL]
    LD A,[CURSOR_LINE_COLUMN]
    ADD A,$03
    LD [CURSOR_LINE_COLUMN],A
    JR WINDOW_CURSOR_LEFT_PLACE
WINDOW_CURSOR_LEFT_IN_VIEW:
    LD HL,CURSOR_LINE_COLUMN
    DEC [HL]
    LD HL,CURSOR_COLUMN
    DEC [HL]
WINDOW_CURSOR_LEFT_PLACE:
    LD A,[CURSOR_COLUMN]
    CALL MOVE_COLUMN_MARKER
    LD A,[CURSOR_LINE_COLUMN]
    LD B,A
    LD A,[CURSOR_ROW]
    LD C,A
    CALL MOVE_CURSOR_SPRITE
    JP HI_LITE_AT_CURSOR
;; The right arrow in the moving window.
WINDOW_CURSOR_RIGHT:
    CALL CURSOR_CELL
    INC HL
    LD A,[HL]
    CP $02
    JR NC,WINDOW_CURSOR_RIGHT_TEXT
    LD A,$20
    CALL TYPE_CHARACTER
    JP CLEAR_AFTER_RETURNS
WINDOW_CURSOR_RIGHT_TEXT:
    LD A,[CURSOR_COLUMN]
    LD HL,RIGHT_MARGIN
    CP [HL]
    JR NZ,WINDOW_CURSOR_RIGHT_IN_LINE
    CALL MARGIN_WIDTH
    JR C,WINDOW_CURSOR_RIGHT_WRAP
    CALL VIEW_TO_LEFT_MARGIN
    CALL DRAW_PAGE_VIEW
    XOR A
    LD [CURSOR_LINE_COLUMN],A
    JR WINDOW_CURSOR_RIGHT_ROW
WINDOW_CURSOR_RIGHT_WRAP:
    LD A,[CURSOR_LINE_COLUMN]
    SUB B
    LD [CURSOR_LINE_COLUMN],A
WINDOW_CURSOR_RIGHT_ROW:
    LD A,[CURSOR_ROW]
    CP $13
    JR NZ,WINDOW_CURSOR_RIGHT_ROW_DOWN
    CALL SCROLL_UP_LINE
    JR WINDOW_CURSOR_RIGHT_NEXT_LINE
WINDOW_CURSOR_RIGHT_ROW_DOWN:
    LD HL,CURSOR_ROW
    INC [HL]
WINDOW_CURSOR_RIGHT_NEXT_LINE:
    LD A,[LEFT_MARGIN]
    LD [CURSOR_COLUMN],A
    CALL PAGE_LINE_DOWN
    JR WINDOW_CURSOR_RIGHT_PLACE
WINDOW_CURSOR_RIGHT_IN_LINE:
    LD A,[CURSOR_LINE_COLUMN]
    CP $23
    JR NZ,WINDOW_CURSOR_RIGHT_IN_VIEW
    LD HL,[WORKSPACE_TOP]
    LD DE,$0008
    ADD HL,DE
    LD [WORKSPACE_TOP],HL
    CALL SCROLL_PAGE_VIEW_LEFT
    LD HL,CURSOR_COLUMN
    INC [HL]
    LD A,[CURSOR_LINE_COLUMN]
    SUB $03
    LD [CURSOR_LINE_COLUMN],A
    JR WINDOW_CURSOR_RIGHT_PLACE
WINDOW_CURSOR_RIGHT_IN_VIEW:
    LD HL,CURSOR_LINE_COLUMN
    INC [HL]
    LD HL,CURSOR_COLUMN
    INC [HL]
WINDOW_CURSOR_RIGHT_PLACE:
    LD A,[CURSOR_COLUMN]
    CALL MOVE_COLUMN_MARKER
    LD A,[CURSOR_LINE_COLUMN]
    LD B,A
    LD A,[CURSOR_ROW]
    LD C,A
    CALL MOVE_CURSOR_SPRITE
    JP HI_LITE_AT_CURSOR
;; The up arrow in the moving window.
WINDOW_CURSOR_UP:
    LD A,[CURSOR_ROW]
    OR A
    JR NZ,WINDOW_CURSOR_UP_ROW
    CALL BACK_LINE_AND_REDRAW
    CALL NC,PAGE_LINE_UP
    JR WINDOW_CURSOR_UP_PLACE
WINDOW_CURSOR_UP_ROW:
    LD HL,CURSOR_ROW
    DEC [HL]
    CALL PAGE_LINE_UP
WINDOW_CURSOR_UP_PLACE:
    LD A,[CURSOR_LINE_COLUMN]
    LD B,A
    LD A,[CURSOR_ROW]
    LD C,A
    CALL MOVE_CURSOR_SPRITE
    JP HI_LITE_AT_CURSOR
;; The down arrow in the moving window.
WINDOW_CURSOR_DOWN:
    LD A,[CURSOR_ROW]
    CP $13
    JR NZ,WINDOW_CURSOR_DOWN_ROW
    CALL SCROLL_UP_LINE
    CALL PAGE_LINE_DOWN
    JR WINDOW_CURSOR_DOWN_PLACE
WINDOW_CURSOR_DOWN_ROW:
    LD HL,CURSOR_ROW
    INC [HL]
    CALL PAGE_LINE_DOWN
WINDOW_CURSOR_DOWN_PLACE:
    LD A,[CURSOR_LINE_COLUMN]
    LD B,A
    LD A,[CURSOR_ROW]
    LD C,A
    CALL MOVE_CURSOR_SPRITE
    CALL FILL_EMPTY_ROW
    CALL HI_LITE_AT_CURSOR
    CALL CLEAR_OUTSIDE_MARGINS
    JP CLEAR_AFTER_RETURNS
;; Not used: hi-lites (or erases) the cursor's cell and the 80 before it.
MARK_ROW_BACK:
    CALL CURSOR_CELL
    INC HL
    LD B,$51
MARK_ROW_BACK_NEXT:
    CALL MARK_CELL
    DEC HL
    DEC HL
    DJNZ MARK_ROW_BACK_NEXT
    LD A,[EDIT_FLAGS]
    AND $03
    CALL NZ,DRAW_PAGE_VIEW
    RET
;; Hi-lites a cell of text while hi-lite is on, or clears its hi-lite while erase is on.
;; In: HL = the cell
MARK_CELL:
    LD A,[HL]
    CP $02
    RET C
    LD A,[EDIT_FLAGS]
    BIT 0,A
    JR Z,MARK_CELL_ERASE
    LD A,[HL]
    BIT 7,A
    RET NZ
    OR $80
    LD [HL],A
    RET
MARK_CELL_ERASE:
    BIT 1,A
    RET Z
    LD A,[HL]
    BIT 7,A
    RET Z
    AND $7F
    LD [HL],A
    RET
;; Fills the empty cells among the cursor's and the 80 before it with spaces.
FILL_EMPTY_ROW:
    CALL CURSOR_CELL
    INC HL
    LD B,$51
FILL_EMPTY_ROW_NEXT:
    CALL FILL_EMPTY_CELL
    DEC HL
    DEC HL
    DJNZ FILL_EMPTY_ROW_NEXT
    RET
;; Puts a space in an empty cell (0 or 1).
;; In: HL = the cell
FILL_EMPTY_CELL:
    LD A,[HL]
    CP $02
    RET NC
    LD A,$20
    LD [HL],A
    RET
;; Out: B = the right margin less the left, carry = set if under 35
MARGIN_WIDTH:
    LD A,[LEFT_MARGIN]
    LD B,A
    LD A,[RIGHT_MARGIN]
    SUB B
    LD B,A
    CP $23
    RET
;; Clears the moving window's cells outside the margins.
CLEAR_OUTSIDE_MARGINS:
    LD HL,WORKSPACE
    LD A,[LEFT_MARGIN]
    OR A
    JR Z,CLEAR_OUTSIDE_MARGINS_RIGHT
    ADD A,A
    LD C,A
    LD B,$00
    PUSH AF
    LD DE,WORKSPACE + 1
    LD [HL],$00
    LDIR
CLEAR_OUTSIDE_MARGINS_RIGHT:
    LD A,[RIGHT_MARGIN]
    CP $4F
    JR NZ,CLEAR_OUTSIDE_MARGINS_ROWS
    LD C,A
    LD A,[LEFT_MARGIN]
    OR A
    RET Z
    LD A,C
CLEAR_OUTSIDE_MARGINS_ROWS:
    INC A
    ADD A,A
    LD HL,WORKSPACE
    LD E,A
    LD D,$00
    LD A,$A0
    SUB E
    LD C,A
    POP AF
    PUSH BC
    ADD A,C
    LD C,A
    ADD HL,DE
    PUSH HL
    POP DE
    INC DE
    LD B,$13
CLEAR_OUTSIDE_MARGINS_ROW:
    PUSH BC
    PUSH HL
    LD [HL],$00
    LD B,$00
    LDIR
    POP HL
    LD DE,$00A0
    ADD HL,DE
    PUSH HL
    POP DE
    INC DE
    POP BC
    DJNZ CLEAR_OUTSIDE_MARGINS_ROW
    POP BC
    LD A,[RIGHT_MARGIN]
    CP $4F
    RET NC
    LD B,$00
    LD [HL],$00
    LDIR
    RET
;; Clears each row's cells after a Return.
CLEAR_AFTER_RETURNS:
    LD HL,WORKSPACE + 1
    LD BC,$14A0
CLEAR_AFTER_RETURNS_ROW:
    PUSH BC
    PUSH HL
CLEAR_AFTER_RETURNS_CELL:
    LD A,[HL]
    AND $7F
    CP $0D
    JR Z,CLEAR_AFTER_RETURNS_CLEAR
    DEC C
    DEC C
    JR Z,CLEAR_AFTER_RETURNS_NEXT
    INC HL
    INC HL
    JR CLEAR_AFTER_RETURNS_CELL
CLEAR_AFTER_RETURNS_CLEAR:
    LD B,$00
    INC HL
    INC HL
    PUSH HL
    POP DE
    INC DE
    DEC BC
    LD [HL],$00
    LDIR
CLEAR_AFTER_RETURNS_NEXT:
    POP HL
    LD DE,$00A0
    ADD HL,DE
    POP BC
    DJNZ CLEAR_AFTER_RETURNS_ROW
    RET
;; Takes the line before the cursor out of the text store into LINE_BUFFER.
;; Out: carry = set if there is none
TAKE_LINE_BEFORE:
    XOR A
    JR TAKE_LINE
;; Takes the line after the cursor out of the text store into LINE_BUFFER.
;; Out: carry = set if there is none
TAKE_LINE_AFTER:
    LD A,$01
TAKE_LINE:
    LD [LINE_DIRECTION],A
    PUSH BC
    CALL EMPTY_LINE_BUFFER
    LD B,A
    LD C,$00
    LD HL,LINE_BUFFER
TAKE_LINE_NEXT:
    CALL TAKE_LINE_CHAR
    JR C,TAKE_LINE_EMPTY
    INC C
    LD [HL],A
    CALL IS_LINE_END
    JR Z,TAKE_LINE_DONE
    INC HL
    CP $13
    JR NZ,TAKE_LINE_STEP
    INC B
    INC B
TAKE_LINE_STEP:
    DJNZ TAKE_LINE_NEXT
TAKE_LINE_DONE:
    LD [IY+$01],C
    LD A,C
    LD [PRINT_COLUMNS_LEFT],A
    POP BC
    OR A
    RET
TAKE_LINE_EMPTY:
    LD [IY+$01],C
    LD A,C
    LD [PRINT_COLUMNS_LEFT],A
    POP BC
    SCF
    RET
;; Takes a character from before or after the cursor, as LINE_DIRECTION says.
TAKE_LINE_CHAR:
    BIT 0,[IY+$00]
    JP Z,TAKE_BEFORE
    JP TAKE_AFTER
;; Puts the screen's top line back into the text store, before the cursor.
;; Out: zero = clear if there was one
PUT_SCREEN_TOP_LINE:
    LD HL,WORKSPACE
    LD A,[EDIT_FLAGS]
    BIT 2,A
    JR NZ,PUT_SCREEN_LINE_BEFORE
    LD B,$01
    LD A,[LINE_WIDTH]
    CP $25
    JR C,PUT_SCREEN_TOP_LINE_ROWS
    LD B,$03
PUT_SCREEN_TOP_LINE_ROWS:
    LD DE,$0048
PUT_SCREEN_TOP_LINE_FIND:
    BIT 0,[HL]
    JR NZ,PUT_SCREEN_LINE_BEFORE
    ADD HL,DE
    DJNZ PUT_SCREEN_TOP_LINE_FIND
    RET
PUT_SCREEN_LINE_BEFORE:
    XOR A
    JR PUT_SCREEN_LINE
;; Puts the screen's bottom line back into the text store, after the cursor.
PUT_SCREEN_BOTTOM_LINE:
    LD HL,SCREEN_LINE_FLAGS
    LD A,[EDIT_FLAGS]
    BIT 2,A
    JR Z,PUT_SCREEN_LINE_AFTER
    LD HL,WINDOW_FLAGS
PUT_SCREEN_LINE_AFTER:
    LD A,$01
;; Puts a line of the screen into the text store, with hi-lite codes ($13 on, $14 off) for its hi-lited parts.
;; In: A = 0 before the cursor, 1 after, HL = the line
PUT_SCREEN_LINE:
    LD [LINE_DIRECTION],A
    XOR A
    LD [LINE_MARK_STATE],A
    LD [MARK_CODES],A
    LD B,$00
    LD A,[EDIT_FLAGS]
    BIT 2,A
    JR Z,PUT_SCREEN_LINE_START
    LD A,[LEFT_MARGIN]
    ADD A,A
    LD C,A
    LD B,$00
    ADD HL,BC
PUT_SCREEN_LINE_START:
    INC HL
    LD A,[HL]
    DEC HL
    OR A
    RET Z
    LD DE,LINE_BUFFER
    LD C,$01
    CALL GET_LINE_WIDTH
PUT_SCREEN_LINE_NEXT:
    LD A,[LINE_MARK_STATE]
    ADD A,[HL]
    JP P,PUT_SCREEN_LINE_CHAR
    LD A,[HL]
    AND $80
    LD [LINE_MARK_STATE],A
    PUSH HL
    LD HL,MARK_CODES
    INC [HL]
    POP HL
    BIT 7,A
    LD A,$13
    JR NZ,PUT_SCREEN_LINE_MARK
    LD A,$14
PUT_SCREEN_LINE_MARK:
    LD [DE],A
    INC DE
    INC C
PUT_SCREEN_LINE_CHAR:
    INC HL
    LD A,[HL]
    LD [DE],A
    CALL IS_LINE_END
    JR Z,PUT_SCREEN_LINE_RETURN
    INC HL
    CP $01
    JR Z,PUT_SCREEN_LINE_NEXT
    OR A
    JR Z,PUT_SCREEN_LINE_END
    INC C
    INC DE
    DJNZ PUT_SCREEN_LINE_NEXT
    DEC DE
    DEC C
    CALL IS_MARK_ON
    CALL NZ,ADD_MARK_OFF_AFTER
    JR PUT_SCREEN_LINE_DONE
PUT_SCREEN_LINE_END:
    CALL IS_MARK_ON
    CALL NZ,ADD_MARK_OFF
    EX DE,HL
    CALL GET_LINE_WIDTH
    LD A,[MARK_CODES]
    ADD A,B
    LD B,A
PUT_SCREEN_LINE_PAD:
    LD [HL],$20
    LD A,C
    CP B
    JR NC,PUT_SCREEN_LINE_STORE
    INC HL
    INC C
    JR PUT_SCREEN_LINE_PAD
PUT_SCREEN_LINE_RETURN:
    CALL IS_MARK_ON
    JR Z,PUT_SCREEN_LINE_DONE
    CALL ADD_MARK_OFF
    LD A,$0D
    LD [DE],A
    INC C
PUT_SCREEN_LINE_DONE:
    EX DE,HL
PUT_SCREEN_LINE_STORE:
    LD B,C
    LD A,B
    LD [LINE_LENGTH],A
    LD IY,LINE_DIRECTION
    PUSH BC
    PUSH HL
    LD HL,LINE_BUFFER
    CALL LINE_IS_BLANK
    POP HL
    POP BC
    RET Z
PUT_LINE_BACKWARD:
    LD A,[HL]
    CALL PUT_LINE_CHAR
    JR C,PUT_LINE_RETURN
    DEC HL
    DJNZ PUT_LINE_BACKWARD
    XOR A
    INC A
    RET
PUT_LINE_RETURN:
    PUSH AF
    CALL TAKE_LINE_CHAR
    LD A,$0D
    CALL PUT_LINE_CHAR
    POP AF
    RET
;; Puts a character before or after the cursor, as LINE_DIRECTION says.
PUT_LINE_CHAR:
    BIT 0,[IY+$00]
    JP Z,PUT_BEFORE
    JP PUT_AFTER
;; Out: zero = clear while the line's hi-lite is on
IS_MARK_ON:
    PUSH HL
    LD HL,LINE_MARK_STATE
    BIT 7,[HL]
    POP HL
    RET
;; Adds a hi-lite off code ($14) after the line's character and counts it.
ADD_MARK_OFF_AFTER:
    LD A,$14
    INC DE
    LD [DE],A
COUNT_MARK_CODE:
    LD A,[MARK_CODES]
    INC A
    LD [MARK_CODES],A
    INC C
    RET
;; Adds a hi-lite off code ($14) to the line and counts it.
ADD_MARK_OFF:
    LD A,$14
    LD [DE],A
    INC DE
    JR COUNT_MARK_CODE
;; Empties LINE_BUFFER.
EMPTY_LINE_BUFFER:
    LD HL,LINE_BUFFER
    LD [LINE_READ_POINTER],HL
    LD DE,LINE_BUFFER_1
    LD BC,$0059
    LD [HL],$00
    LDIR
;; Sets the line's count to LINE_WIDTH.
;; Out: IY = LINE_DIRECTION
SET_LINE_COUNT:
    LD IY,LINE_DIRECTION
    CALL GET_LINE_WIDTH
    LD [IY+$01],A
    RET
;; Out: A, B = LINE_WIDTH
GET_LINE_WIDTH:
    LD A,[LINE_WIDTH]
    LD B,A
    RET
;; Puts LINE_BUFFER back into the text store before the cursor.
PUT_LINE_BEFORE:
    XOR A
PUT_LINE:
    LD IY,LINE_DIRECTION
    LD [IY+$00],A
    LD HL,LINE_BUFFER
    LD B,[IY+$01]
    CALL LINE_IS_BLANK
    LD HL,LINE_BUFFER
    LD C,[IY+$01]
    JR NZ,PUT_LINE_FROM_END
    LD [HL],$0D
    LD C,$01
PUT_LINE_FROM_END:
    LD B,$00
    ADD HL,BC
    DEC HL
    LD B,C
    JP PUT_LINE_BACKWARD
;; Tells whether a line is all spaces.
;; In: HL = the line, B = its length
;; Out: zero = set if it is
LINE_IS_BLANK:
    LD A,[HL]
    CP $20
    RET NZ
    INC HL
    DJNZ LINE_IS_BLANK
    RET
;; Puts LINE_BUFFER back into the text store after the cursor.
PUT_LINE_AFTER:
    LD A,$01
    JR PUT_LINE
;; Out: zero = set for a Return or page end, hi-lited or not
IS_LINE_END:
    CP $0D
    RET Z
    CP $8D
    RET Z
    CP $0C
    RET Z
    CP $8C
    RET Z
    RET
;; Puts the screen's lines away and moves to the text's start, counting the lines.
;; Out: LINES_MOVED = the lines
BACK_TO_TEXT_START:
    LD [LINE_SAVED_A],A
    PUSH IY
    PUSH IX
    PUSH DE
    CALL PUT_SCREEN_LINES
    XOR A
    LD [LINE_POSITION],A
    LD BC,$0000
BACK_TO_TEXT_START_LINE:
    CALL TAKE_LINE_BEFORE
    JR C,BACK_TO_TEXT_START_DONE
    PUSH BC
    CALL PUT_LINE_AFTER
    POP BC
    INC BC
    JR BACK_TO_TEXT_START_LINE
BACK_TO_TEXT_START_DONE:
    LD [LINES_MOVED],BC
    LD A,B
    OR C
    POP DE
    POP IX
    POP IY
    RET
;; Puts the screen's lines into the text store and backs the cursor up over them, so that NEXT_LINE_CHAR reads
;; just those lines (BACK_TO_TEXT_START does this for the whole text).
;; Out: zero = set if there are none
BACK_TO_SCREEN_START:
    CALL PUT_SCREEN_LINES_BEFORE
    XOR A
    LD [LINE_POSITION],A
    LD A,B
    LD [LINES_MOVED],A
    OR A
    RET Z
BACK_TO_SCREEN_START_NEXT:
    CALL TAKE_LINE_BEFORE
    PUSH BC
    CALL PUT_LINE_AFTER
    POP BC
    DJNZ BACK_TO_SCREEN_START_NEXT
    XOR A
    INC A
    RET
;; Reads the next character of the lines BACK_TO_TEXT_START or BACK_TO_SCREEN_START counted.
;; Out: A = the character, zero = set at their end
NEXT_LINE_CHAR:
    LD A,[LINES_MOVED]
    OR A
    RET Z
    PUSH IY
    PUSH IX
    PUSH DE
    LD A,[LINE_POSITION]
    OR A
    JR NZ,NEXT_LINE_CHAR_READ
    CALL TAKE_LINE_AFTER
    JR NC,NEXT_LINE_CHAR_READ
    XOR A
    JR NEXT_LINE_CHAR_DONE
NEXT_LINE_CHAR_READ:
    LD HL,LINE_BUFFER
    LD A,[LINE_POSITION]
    LD C,A
    LD B,$00
    ADD HL,BC
    LD A,[HL]
    CALL IS_LINE_END
    JR Z,NEXT_LINE_CHAR_END
    LD A,[LINE_LENGTH]
    DEC A
    CP C
    JR Z,NEXT_LINE_CHAR_END
    LD A,C
    INC A
NEXT_LINE_CHAR_STEP:
    LD [LINE_POSITION],A
    XOR A
    INC A
    LD A,[HL]
NEXT_LINE_CHAR_DONE:
    POP DE
    POP IX
    POP IY
    RET
NEXT_LINE_CHAR_END:
    LD A,[LINES_MOVED]
    DEC A
    LD [LINES_MOVED],A
    XOR A
    JR NEXT_LINE_CHAR_STEP
;; Reads the next character of the text, line by line.
;; Out: A = the character, zero = set at the text's end
NEXT_TEXT_CHAR:
    PUSH IY
    PUSH IX
    PUSH DE
NEXT_TEXT_CHAR_LINE:
    LD A,[LINE_POSITION]
    OR A
    LD C,A
    JR NZ,NEXT_TEXT_CHAR_READ
    CALL TAKE_LINE_AFTER
    JR C,NEXT_TEXT_CHAR_END
    LD A,[LINE_SAVED_A]
    OR A
    JR Z,NEXT_TEXT_CHAR_READ
    CALL IS_LINE_MARKED
    JR NZ,NEXT_TEXT_CHAR_READ
    LD BC,[LINES_MOVED]
    DEC BC
    LD [LINES_MOVED],BC
    CALL PUT_LINE_BEFORE
    JR NEXT_TEXT_CHAR_LINE
NEXT_TEXT_CHAR_READ:
    LD B,$00
    LD HL,LINE_BUFFER
    ADD HL,BC
    LD A,[HL]
    CALL IS_LINE_END
    JR Z,NEXT_TEXT_CHAR_LINE_END
    LD A,[LINE_LENGTH]
    DEC A
    CP C
    JR Z,NEXT_TEXT_CHAR_LINE_END
    LD A,C
    INC A
NEXT_TEXT_CHAR_STEP:
    LD [LINE_POSITION],A
    XOR A
    INC A
    LD A,[HL]
    JR NEXT_TEXT_CHAR_DONE
NEXT_TEXT_CHAR_LINE_END:
    LD BC,[LINES_MOVED]
    DEC BC
    LD [LINES_MOVED],BC
    PUSH HL
    CALL PUT_LINE_BEFORE
    POP HL
    XOR A
    JR NEXT_TEXT_CHAR_STEP
NEXT_TEXT_CHAR_END:
    LD BC,[LINES_MOVED]
NEXT_TEXT_CHAR_BACK:
    LD A,B
    OR C
    JR Z,NEXT_TEXT_CHAR_REBUILD
    CALL TAKE_LINE_BEFORE
    PUSH BC
    CALL PUT_LINE_AFTER
    POP BC
    INC BC
    JR NEXT_TEXT_CHAR_BACK
NEXT_TEXT_CHAR_REBUILD:
    CALL REBUILD_SCREEN
    XOR A
NEXT_TEXT_CHAR_DONE:
    POP DE
    POP IX
    POP IY
    RET
;; Out: zero = clear if any character of LINE_BUFFER is hi-lited
IS_LINE_MARKED:
    LD B,[IY+$01]
    LD HL,LINE_BUFFER
IS_LINE_MARKED_NEXT:
    BIT 7,[HL]
    RET NZ
    INC HL
    DJNZ IS_LINE_MARKED_NEXT
    RET
;; Puts all the screen's lines into the text store, before the cursor.
;; Out: B = the lines
PUT_SCREEN_LINES_BEFORE:
    LD HL,WORKSPACE - $48
    LD B,$00
    LD DE,SCREEN_AREA_LIMIT
    LD A,[EDIT_FLAGS]
    BIT 2,A
    JR NZ,PUT_WINDOW_LINES_BEFORE
PUT_SCREEN_LINES_BEFORE_ROW:
    PUSH BC
    LD BC,$0048
    ADD HL,BC
    POP BC
    PUSH HL
    OR A
    SBC HL,DE
    POP HL
    JR Z,PUT_SCREEN_LINES_NONE_AFTER
    BIT 0,[HL]
    JR Z,PUT_SCREEN_LINES_BEFORE_ROW
    PUSH HL
    PUSH DE
    PUSH BC
    XOR A
    CALL PUT_SCREEN_LINE
    POP BC
    POP DE
    POP HL
    JR Z,PUT_SCREEN_LINES_BEFORE_ROW
    INC B
    JR PUT_SCREEN_LINES_BEFORE_ROW
PUT_WINDOW_LINES_BEFORE:
    LD BC,$0048
    ADD HL,BC
    LD B,$00
    LD C,$14
PUT_WINDOW_LINES_BEFORE_ROW:
    PUSH HL
    PUSH BC
    XOR A
    CALL PUT_SCREEN_LINE
    POP BC
    POP HL
    JR Z,PUT_WINDOW_LINES_BEFORE_NEXT
    INC B
PUT_WINDOW_LINES_BEFORE_NEXT:
    LD DE,$00A0
    ADD HL,DE
    DEC C
    JR NZ,PUT_WINDOW_LINES_BEFORE_ROW
    RET
;; Puts all of the screen's lines back into the text store.
;; Out: LINES_BEFORE, LINES_AFTER
PUT_SCREEN_LINES:
    LD A,[EDIT_FLAGS]
    BIT 2,A
    JR NZ,PUT_WINDOW_LINES
    CALL PUT_SCREEN_LINES_BEFORE
PUT_SCREEN_LINES_NONE_AFTER:
    LD C,$00
PUT_SCREEN_LINES_COUNTS:
    LD A,B
    LD [LINES_BEFORE],A
    LD A,C
    LD [LINES_AFTER],A
    RET
PUT_WINDOW_LINES:
    LD B,$00
    LD HL,WORKSPACE
PUT_WINDOW_LINES_ABOVE:
    PUSH HL
    PUSH BC
    XOR A
    CALL PUT_SCREEN_LINE
    POP BC
    POP HL
    JR Z,PUT_SCREEN_LINES_NONE_AFTER
    INC B
    LD DE,$00A0
    ADD HL,DE
    LD A,[CURSOR_ROW]
    INC A
    CP B
    JR NZ,PUT_WINDOW_LINES_ABOVE
    LD C,$14
    LD HL,WINDOW_FLAGS
PUT_WINDOW_LINES_AFTER:
    LD A,[CURSOR_ROW]
    INC A
    CP C
    JR Z,PUT_SCREEN_LINES_COUNTS
    PUSH HL
    PUSH BC
    LD A,$01
    CALL PUT_SCREEN_LINE
    POP BC
    POP HL
    LD DE,$00A0
    OR A
    SBC HL,DE
    DEC C
    JR PUT_WINDOW_LINES_AFTER
;; Takes lines from the text store to fill the screen again.
REBUILD_SCREEN:
    CALL CLEAR_WORKSPACE
    LD A,[EDIT_FLAGS]
    BIT 2,A
    JR NZ,REBUILD_WINDOW
    CALL LINE_ROWS
    LD A,B
    LD B,$12
    DEC A
    JR Z,REBUILD_SCREEN_BACK
    LD B,$09
    DEC A
    JR Z,REBUILD_SCREEN_BACK
    LD B,$06
REBUILD_SCREEN_BACK:
    LD C,$00
    CALL TAKE_LINES_BACK
    LD B,C
    LD A,B
    OR A
    JR NZ,REBUILD_SCREEN_LINE
    INC B
REBUILD_SCREEN_LINE:
    PUSH BC
    LD A,$01
    CALL ADVANCE_LINE_WITH
    POP BC
    DJNZ REBUILD_SCREEN_LINE
    JP REDRAW_EDIT_TEXT
REBUILD_WINDOW:
    LD A,[CURSOR_ROW]
    LD B,A
    INC B
    CALL TAKE_LINES_BACK
    LD B,$14
    LD C,$00
REBUILD_WINDOW_ROW:
    CALL TAKE_LINE_AFTER
    JP C,DRAW_PAGE_VIEW
    PUSH BC
    LD A,C
    CALL DRAW_LINE_AT_ROW
    POP BC
    INC C
    DJNZ REBUILD_WINDOW_ROW
    JP DRAW_PAGE_VIEW
;; Moves B lines from before the cursor to after it.
;; Out: C = the lines moved
TAKE_LINES_BACK:
    CALL TAKE_LINE_BEFORE
    RET C
    PUSH BC
    CALL PUT_LINE_AFTER
    POP BC
    INC C
    DJNZ TAKE_LINES_BACK
    RET
;; Scrolls the text a line: the top line goes into the store and the next line comes in at the bottom.
ADVANCE_LINE:
    XOR A
;; ADVANCE_LINE, with A in ADVANCE_FLAG.
ADVANCE_LINE_WITH:
    LD [ADVANCE_FLAG],A
    CALL DROP_TOP_LINE
    JR ADD_BOTTOM_LINE
;; Puts the screen's top line into the text store and moves the rest up.
DROP_TOP_LINE:
    LD A,[EDIT_FLAGS]
    BIT 2,A
    JR NZ,DROP_TOP_WINDOW_LINE
    CALL PUT_SCREEN_TOP_LINE
    CALL NZ,CLEAR_TOP_LINE
    CALL COUNT_SCREEN_LINE_ROWS
    LD A,B
    OR A
    JR Z,DROP_TOP_LINE_DONE
    CP $02
    LD HL,WORKSPACE + $48
    LD BC,$0558
    JR C,DROP_TOP_LINE_SHIFT
    LD HL,WORKSPACE + $90
    LD BC,$0510
    JR Z,DROP_TOP_LINE_SHIFT
    LD HL,WORKSPACE + $D8
    LD BC,$04C8
DROP_TOP_LINE_SHIFT:
    LD DE,WORKSPACE
    LDIR
DROP_TOP_LINE_DONE:
    JP CLEAR_BOTTOM_LINE
DROP_TOP_WINDOW_LINE:
    CALL PUT_SCREEN_TOP_LINE
    LD DE,WORKSPACE
    LD HL,WORKSPACE + $A0
    LD BC,$0BE0
    LDIR
    LD B,$A0
    LD HL,WINDOW_FLAGS
DROP_TOP_WINDOW_LINE_CLEAR:
    LD [HL],$00
    INC HL
    DJNZ DROP_TOP_WINDOW_LINE_CLEAR
    RET
ADD_BOTTOM_LINE:
    CALL TAKE_LINE_AFTER
    RET C
    LD A,[EDIT_FLAGS]
    BIT 2,A
    LD A,$13
    JP NZ,DRAW_LINE_AT_ROW
    LD A,$11
;; Draws LINE_BUFFER at a row.
;; In: A = the row
ADD_BOTTOM_LINE_DRAW:
    CALL DRAW_LINE_AT_ROW
    RET
;; Draws the text again: the page view in the moving window, else its rows and the screen's lines.
REDRAW_EDIT_TEXT:
    LD A,[EDIT_FLAGS]
    BIT 2,A
    JP NZ,DRAW_PAGE_VIEW
    CALL DRAW_PAGE_VIEW_LINES
    JP DRAW_SCREEN_LINES
;; Clears the screen's top line of text.
CLEAR_TOP_LINE:
    LD HL,WORKSPACE
    LD B,$03
CLEAR_TOP_LINE_FIND:
    BIT 0,[HL]
    JR NZ,CLEAR_TOP_LINE_CELLS
    LD BC,$0048
    ADD HL,BC
    DJNZ CLEAR_TOP_LINE_FIND
    RET
CLEAR_TOP_LINE_CELLS:
    LD A,[LINE_LENGTH]
    LD B,A
CLEAR_TOP_LINE_CELL:
    LD [HL],$00
    INC HL
    LD A,[HL]
    LD [HL],$00
    INC HL
    CP $01
    JR Z,CLEAR_TOP_LINE_CELL
    DJNZ CLEAR_TOP_LINE_CELL
    RET
;; Counts the screen line's rows that hold text, or the rows a line of LINE_WIDTH takes, whichever is more.
;; Out: B = the rows
COUNT_SCREEN_LINE_ROWS:
    LD B,$03
    LD A,[SCREEN_ROW_3_TEXT]
    CP $02
    JR NC,COUNT_SCREEN_LINE_ROWS_WIDTH
    DEC B
    LD A,[SCREEN_ROW_2_TEXT]
    CP $02
    JR NC,COUNT_SCREEN_LINE_ROWS_WIDTH
    DEC B
    LD A,[SCREEN_TEXT]
    CP $02
    JR NC,COUNT_SCREEN_LINE_ROWS_WIDTH
    DEC B
COUNT_SCREEN_LINE_ROWS_WIDTH:
    LD A,[LINE_WIDTH]
    LD C,$03
    CP $48
    JR NC,COUNT_SCREEN_LINE_ROWS_LIMIT
    DEC C
    CP $24
    JR NC,COUNT_SCREEN_LINE_ROWS_LIMIT
    DEC C
COUNT_SCREEN_LINE_ROWS_LIMIT:
    LD A,C
    CP B
    RET C
    LD B,C
    RET
;; Puts the screen's lines in the text store and a marker ($FF) at the cursor.
PUT_SCREEN_AND_MARKER:
    CALL PUT_SCREEN_LINES
    LD A,$FF
    JP PUT_BEFORE
;; Puts the bytes of the file buffer that aren't 0 into the text before the cursor.
;; In: BC = the bytes
PUT_BUFFER_BEFORE:
    LD HL,FILE_BUFFER
PUT_BUFFER_BEFORE_NEXT:
    LD A,[HL]
    OR A
    CALL NZ,PUT_BEFORE
    INC HL
    DEC BC
    LD A,B
    OR C
    JR NZ,PUT_BUFFER_BEFORE_NEXT
    RET
;; Moves back to the marker ($FF) PUT_SCREEN_AND_MARKER put in and fills the screen again.
BACK_TO_MARKER:
    CALL TAKE_BEFORE
    CP $FF
    JR Z,BACK_TO_MARKER_DONE
    CALL PUT_AFTER
    JR BACK_TO_MARKER
BACK_TO_MARKER_DONE:
    CALL REBUILD_SCREEN
    LD A,[LINES_BEFORE]
    OR A
    JP NZ,SCROLL_UP_LINE
    RET
;; Wraps the whole text again for the margins.
REFORMAT_TEXT:
    LD A,[LEFT_MARGIN]
    LD [NEW_LEFT_MARGIN],A
    LD A,[LINE_WIDTH]
    LD [NEW_LINE_WIDTH],A
;; Wraps the whole text again for NEW_LEFT_MARGIN and NEW_LINE_WIDTH, keeping the cursor at its character.
REFORMAT_WITH_NEW_MARGINS:
    CALL CURSOR_CELL
    INC HL
    LD DE,SCREEN_TEXT
    CALL IS_MOVING_WINDOW
    JR Z,REFORMAT_FIND_CELL
    PUSH HL
    LD HL,WORKSPACE + 1
    LD A,[LEFT_MARGIN]
    ADD A,A
    LD E,A
    LD D,$00
    ADD HL,DE
    EX DE,HL
    POP HL
REFORMAT_FIND_CELL:
    LD A,[HL]
    CP $02
    JR NC,REFORMAT_MARK_CURSOR
    LD A,D
    CP H
    JR NZ,REFORMAT_FIND_CELL_BACK
    LD A,E
    CP L
    LD A,$00
    JR Z,REFORMAT_MARK_CURSOR
REFORMAT_FIND_CELL_BACK:
    DEC HL
    DEC HL
    JR REFORMAT_FIND_CELL
REFORMAT_MARK_CURSOR:
    LD [CURSOR_CELL_CHAR],A
    LD A,$FF
    LD [HL],A
    PUSH HL
    XOR A
    CALL BACK_TO_TEXT_START
    POP HL
    JR NZ,REFORMAT_LINES
    LD A,[NEW_LINE_WIDTH]
    LD [LINE_WIDTH],A
    LD A,[NEW_LEFT_MARGIN]
    LD [LEFT_MARGIN],A
    LD [CURSOR_COLUMN],A
    LD A,[CURSOR_CELL_CHAR]
    LD [HL],A
    JP REFORMAT_FIND_CURSOR
REFORMAT_LINES:
    CALL PAGE_LINE_TOP
    XOR A
    LD [FORMAT_MARKS_OPEN],A
    LD [FORMAT_MARK_CODES],A
    LD [FORMAT_LENGTH],A
    LD [FORMAT_WRAPPED],A
    LD [FORMAT_CURSOR_PLACED],A
    LD BC,$0000
    LD [FORMAT_LINES],BC
REFORMAT_NEXT_CHAR:
    CALL NEXT_FORMAT_CHAR
    JR C,REFORMAT_END
    CALL REFORMAT_CHAR
    JR REFORMAT_NEXT_CHAR
REFORMAT_PAD:
    LD A,$20
    CALL REFORMAT_CHAR
REFORMAT_END:
    LD A,[FORMAT_LENGTH]
    CP $00
    JR NZ,REFORMAT_PAD
    LD A,[NEW_LINE_WIDTH]
    LD [LINE_WIDTH],A
    LD A,[NEW_LEFT_MARGIN]
    LD [LEFT_MARGIN],A
    LD BC,[FORMAT_LINES]
    INC BC
REFORMAT_BACK:
    LD A,B
    OR C
    JR Z,REFORMAT_DONE
    CALL TAKE_LINE_BEFORE
    JR C,REFORMAT_DONE
    PUSH BC
    CALL PUT_LINE_AFTER
    POP BC
    INC BC
    JR REFORMAT_BACK
REFORMAT_DONE:
    CALL REFORMAT_FIND_CURSOR
    CALL REBUILD_SCREEN
    CALL RESTART_KEYBOARD
    RET
;; Finds the cursor again after wrapping.
REFORMAT_FIND_CURSOR:
    CALL IS_MOVING_WINDOW
    JR NZ,REFORMAT_FIND_CURSOR_WINDOW
    JP FIND_CURSOR_CELL
REFORMAT_FIND_CURSOR_WINDOW:
    XOR A
    LD [CURSOR_ROW],A
    JP SCROLL_WINDOW_TO_CURSOR
;; Adds a character to the line being wrapped, starting a new line at a word's start when it is full.
;; In: A = the character
REFORMAT_CHAR:
    LD HL,FORMAT_WRAPPED
    BIT 0,[HL]
    JR Z,REFORMAT_CHAR_ADD
    CALL IS_SPACE
    JP Z,REFORMAT_CHAR_DONE
    PUSH AF
    XOR A
    LD [FORMAT_WRAPPED],A
    POP AF
REFORMAT_CHAR_ADD:
    CALL ADD_FORMAT_CHAR
    CP $FF
    JR NZ,REFORMAT_CHAR_CODE
    LD A,[CURSOR_CELL_CHAR]
REFORMAT_CHAR_CODE:
    LD B,A
    CP $13
    JR Z,REFORMAT_CHAR_COUNT_MARK
    CP $14
    JR NZ,REFORMAT_CHAR_KIND
REFORMAT_CHAR_COUNT_MARK:
    LD A,[FORMAT_MARK_CODES]
    INC A
    LD [FORMAT_MARK_CODES],A
    LD A,B
REFORMAT_CHAR_KIND:
    AND $7F
    CP $0D
    JP Z,REFORMAT_LINE_END
    CP $0C
    JR NZ,REFORMAT_CHAR_FULL
    CALL PAGE_LINE_TOP
    CALL PAGE_LINE_UP
    JP REFORMAT_LINE_END
REFORMAT_CHAR_FULL:
    LD A,[NEW_LINE_WIDTH]
    LD B,A
    LD A,[FORMAT_MARK_CODES]
    ADD A,B
    LD B,A
    LD A,[FORMAT_LENGTH]
    CP B
    JP NZ,REFORMAT_CHAR_DONE
    LD A,$01
    LD [FORMAT_WRAPPED],A
    LD A,[HL]
    CP $FF
    JR NZ,REFORMAT_CHAR_WRAP
    LD A,[CURSOR_CELL_CHAR]
REFORMAT_CHAR_WRAP:
    CALL IS_WORD_BREAK
    JP Z,REFORMAT_LINE_END
    LD C,$01
    LD A,[FORMAT_LENGTH]
    LD B,A
    DEC B
    JR Z,REFORMAT_LINE_END
    XOR A
    LD [FORMAT_MARK_CODES],A
REFORMAT_WORD_START:
    DEC HL
    LD A,[HL]
    CP $FF
    JR NZ,REFORMAT_WORD_START_CHAR
    LD A,[CURSOR_CELL_CHAR]
REFORMAT_WORD_START_CHAR:
    CALL IS_WORD_BREAK
    JR Z,REFORMAT_WORD_MOVE
    CP $13
    JR Z,REFORMAT_WORD_START_MARK
    CP $14
    JR NZ,REFORMAT_WORD_START_STEP
REFORMAT_WORD_START_MARK:
    LD A,[FORMAT_MARK_CODES]
    INC A
    LD [FORMAT_MARK_CODES],A
REFORMAT_WORD_START_STEP:
    INC C
    DJNZ REFORMAT_WORD_START
    JR REFORMAT_LINE_END
REFORMAT_WORD_MOVE:
    LD A,[FORMAT_MARK_CODES]
    PUSH AF
    LD B,A
    LD A,[FORMAT_LENGTH]
    SUB B
    LD [FORMAT_LENGTH],A
    LD B,C
    INC B
    PUSH BC
    LD DE,WORD_BUFFER
    PUSH HL
REFORMAT_WORD_COPY:
    INC HL
    LD A,[HL]
    LD [DE],A
    INC DE
    LD A,$20
    LD [HL],A
    DJNZ REFORMAT_WORD_COPY
    CALL SCAN_FORMAT_LINE
    POP HL
    JR Z,REFORMAT_WORD_NEW_LINE
    INC HL
    LD A,$14
    LD [HL],A
    LD HL,FORMAT_LENGTH
    INC [HL]
REFORMAT_WORD_NEW_LINE:
    CALL REFORMAT_LINE_PUT
    POP BC
    XOR A
    LD [FORMAT_WRAPPED],A
    LD HL,WORD_BUFFER
    LD DE,FORMAT_LINE
    LD A,[FORMAT_LENGTH]
    OR A
    JR Z,REFORMAT_WORD_START_LINE
    INC DE
    INC C
REFORMAT_WORD_START_LINE:
    LD A,C
    LD [FORMAT_LENGTH],A
    LD BC,$0050
    LDIR
    POP BC
    LD A,[FORMAT_MARK_CODES]
    ADD A,B
    LD [FORMAT_MARK_CODES],A
    JR REFORMAT_CHAR_DONE
REFORMAT_LINE_END:
    CALL SCAN_FORMAT_LINE
    JR Z,REFORMAT_LINE_PUT
    LD A,$14
    CALL ADD_FORMAT_CHAR
;; Puts the wrapped line into the text store and starts the next.
REFORMAT_LINE_PUT:
    CALL PUT_FORMAT_LINE
    CALL PAGE_LINE_DOWN
    XOR A
    LD [FORMAT_MARK_CODES],A
    LD [FORMAT_LENGTH],A
    LD A,[FORMAT_MARKS_OPEN]
    OR A
    JR Z,REFORMAT_LINE_COUNT
    LD A,$01
    LD [FORMAT_MARK_CODES],A
    LD A,$13
    CALL ADD_FORMAT_CHAR
REFORMAT_LINE_COUNT:
    XOR A
    LD [FORMAT_MARKS_OPEN],A
    LD A,[FORMAT_CURSOR_PLACED]
    BIT 0,A
    JR Z,REFORMAT_CHAR_DONE
    LD BC,[FORMAT_LINES]
    DEC BC
    LD [FORMAT_LINES],BC
REFORMAT_CHAR_DONE:
    RET
;; Looks through the wrapped line for the cursor's marker and the hi-lite codes.
;; Out: zero = clear while hi-lite is open
SCAN_FORMAT_LINE:
    LD C,$00
    LD HL,FORMAT_LINE
    LD A,[FORMAT_LENGTH]
    OR A
    JR Z,SCAN_FORMAT_LINE_DONE
    LD B,A
SCAN_FORMAT_LINE_NEXT:
    LD A,[HL]
    CP $FF
    JR NZ,SCAN_FORMAT_LINE_MARK
    LD A,[CURSOR_CELL_CHAR]
    LD [HL],A
    LD A,$01
    LD [FORMAT_CURSOR_PLACED],A
    LD A,[NEW_LEFT_MARGIN]
    LD B,A
    LD A,C
    ADD A,B
    LD [CURSOR_COLUMN],A
    INC HL
    JR SCAN_FORMAT_LINE_STEP
SCAN_FORMAT_LINE_MARK:
    INC HL
    CP $13
    JR NZ,SCAN_FORMAT_LINE_MARK_OFF
    LD A,[FORMAT_MARKS_OPEN]
    INC A
    LD [FORMAT_MARKS_OPEN],A
    JR SCAN_FORMAT_LINE_STEP
SCAN_FORMAT_LINE_MARK_OFF:
    CP $14
    JR NZ,SCAN_FORMAT_LINE_STEP
    LD A,[FORMAT_MARKS_OPEN]
    DEC A
    LD [FORMAT_MARKS_OPEN],A
    DEC C
SCAN_FORMAT_LINE_STEP:
    INC C
    DJNZ SCAN_FORMAT_LINE_NEXT
SCAN_FORMAT_LINE_DONE:
    LD A,[FORMAT_MARKS_OPEN]
    OR A
    RET
;; Adds a character to FORMAT_LINE.
;; In: A = the character
ADD_FORMAT_CHAR:
    PUSH AF
    LD A,[FORMAT_LENGTH]
    LD C,A
    INC A
    LD [FORMAT_LENGTH],A
    LD B,$00
    LD HL,FORMAT_LINE
    ADD HL,BC
    POP AF
    LD [HL],A
    RET
;; Sets CURSOR_COLUMN to where the wrapped line is now.
SET_FORMAT_CURSOR:
    LD A,$01
    LD [FORMAT_CURSOR_PLACED],A
    LD A,[FORMAT_MARK_CODES]
    LD C,A
    LD A,[NEW_LEFT_MARGIN]
    LD B,A
    LD A,[FORMAT_LENGTH]
    ADD A,B
    SUB C
    LD [CURSOR_COLUMN],A
    RET
;; Reads the next character for wrapping, dropping the spaces at each old line's end.
;; Out: A = the character, carry = set at the text's end
NEXT_FORMAT_CHAR:
    LD A,[LINE_POSITION]
    OR A
    LD C,A
    JR NZ,NEXT_FORMAT_CHAR_READ
NEXT_FORMAT_CHAR_LINE:
    CALL TAKE_LINE_AFTER
    RET C
    LD A,[LINE_BUFFER]
    CP $FF
    JR NZ,NEXT_FORMAT_CHAR_TRIM
    LD A,[CURSOR_CELL_CHAR]
    OR A
    JR NZ,NEXT_FORMAT_CHAR_TRIM
    CALL SET_FORMAT_CURSOR
    JR NEXT_FORMAT_CHAR_LINE
NEXT_FORMAT_CHAR_TRIM:
    LD A,[IY+$01]
    DEC A
    LD C,A
    LD B,$00
    LD HL,LINE_BUFFER
    ADD HL,BC
NEXT_FORMAT_CHAR_TRIM_BACK:
    LD A,[HL]
    CALL IS_LINE_END
    JR Z,NEXT_FORMAT_CHAR_LENGTH
    CP $13
    JR Z,NEXT_FORMAT_CHAR_LENGTH
    CP $14
    JR Z,NEXT_FORMAT_CHAR_LENGTH
    CP $FF
    JR NZ,NEXT_FORMAT_CHAR_TRIM_CHAR
    LD A,[CURSOR_CELL_CHAR]
NEXT_FORMAT_CHAR_TRIM_CHAR:
    CALL IS_SPACE
    JR NZ,NEXT_FORMAT_CHAR_TRIM_END
    DEC HL
    DEC C
    JR NEXT_FORMAT_CHAR_TRIM_BACK
NEXT_FORMAT_CHAR_TRIM_END:
    LD A,[LINE_WIDTH]
    DEC A
    CP C
    JR Z,NEXT_FORMAT_CHAR_LENGTH
    INC C
    INC HL
    LD A,[HL]
    CP $FF
    JR Z,NEXT_FORMAT_CHAR_LENGTH
    LD [HL],$20
NEXT_FORMAT_CHAR_LENGTH:
    LD A,C
    LD [FORMAT_LINE_END],A
    LD C,$00
NEXT_FORMAT_CHAR_READ:
    LD B,$00
    LD HL,LINE_BUFFER
    ADD HL,BC
    LD A,[HL]
    CALL IS_LINE_END
    JR Z,NEXT_FORMAT_CHAR_LINE_END
    LD A,[FORMAT_LINE_END]
    CP C
    JR Z,NEXT_FORMAT_CHAR_LINE_END
    LD A,C
    INC A
    JR NEXT_FORMAT_CHAR_DONE
NEXT_FORMAT_CHAR_LINE_END:
    LD BC,[LINES_MOVED]
    DEC BC
    LD [LINES_MOVED],BC
    XOR A
NEXT_FORMAT_CHAR_DONE:
    LD [LINE_POSITION],A
    OR A
    LD A,[HL]
    RET
;; Puts FORMAT_LINE into the text store before the cursor.
PUT_FORMAT_LINE:
    LD HL,FORMAT_LINE
    LD A,[FORMAT_LENGTH]
    LD C,A
    LD B,$00
    ADD HL,BC
    DEC HL
    LD B,C
PUT_FORMAT_LINE_NEXT:
    LD A,[HL]
    CALL PUT_BEFORE
    DEC HL
    DJNZ PUT_FORMAT_LINE_NEXT
    RET
;; Out: zero = set for a space, hi-lited or not
IS_SPACE:
    CP $20
    RET Z
    CP $A0
    RET
;; BACK_LINE, then draws the text again.
BACK_LINE_AND_REDRAW:
    CALL BACK_LINE
    PUSH AF
    CALL REDRAW_EDIT_TEXT
    POP AF
    RET
BACK_LINE_AT_START:
    SCF
    RET
;; Scrolls the text back a line: the bottom line goes into the store and the line before comes in at the top.
;; Out: carry = set at the text's start
BACK_LINE:
    LD A,[EDIT_FLAGS]
    BIT 2,A
    JP NZ,BACK_WINDOW_LINE
    CALL SET_LINE_COUNT
    CALL COUNT_LINE_ABOVE
    JR Z,BACK_LINE_AT_START
    LD [IY+$06],A
    LD HL,WORKSPACE
    LD B,$11
    CALL FIND_TEXT_ROW
    CP $FF
    JP Z,BACK_LINE_EMPTY_TOP
    LD [IY+$07],A
    CALL PUT_SCREEN_BOTTOM_LINE
    CALL CLEAR_BOTTOM_LINE
    LD A,[IY+$06]
    CP $02
    LD DE,SCREEN_TEXT + $46
    LD BC,$0558
    JR C,BACK_LINE_SHIFT
    LD DE,SCREEN_ROW_2_TEXT + $46
    LD BC,$0510
    JR Z,BACK_LINE_SHIFT
    LD DE,SCREEN_AREA_END
    LD BC,$04C8
BACK_LINE_SHIFT:
    LD HL,SCREEN_LINE
    LDDR
    LD A,[IY+$07]
    ADD A,[IY+$06]
    LD B,A
    LD C,$24
    CALL CLEAR_SCREEN_ROWS
BACK_LINE_TAKE:
    CALL TAKE_LINE_BEFORE
    JR C,BACK_LINE_DONE
    CALL SPLIT_LINE
    LD A,[IY+$06]
    CP [IY+$02]
    JR NC,BACK_LINE_DRAW
    DEC [IY+$07]
BACK_LINE_DRAW:
    LD A,[IY+$07]
    BIT 7,A
    JR NZ,BACK_LINE_PUT_BACK
    CALL DRAW_LINE_AT_ROW
    OR A
    RET
BACK_LINE_PUT_BACK:
    CALL PUT_LINE_BEFORE
BACK_LINE_DONE:
    OR A
    RET
BACK_LINE_EMPTY_TOP:
    CALL LINE_ROWS
    DEC B
    LD [IY+$07],B
    JR BACK_LINE_TAKE
;; Scrolls the moving window's text back a line.
;; Out: carry = set at the text's start
BACK_WINDOW_LINE:
    CALL TAKE_BEFORE
    RET C
    CALL PUT_BEFORE
    CALL PUT_SCREEN_BOTTOM_LINE
    LD HL,WINDOW_FLAGS - 1
    LD DE,WINDOW_AREA_END
    LD BC,$0BE0
    LDDR
    CALL TAKE_LINE_BEFORE
    RET C
    XOR A
    CALL DRAW_LINE_AT_ROW
    RET
;; Clears B rows of C cells from WORKSPACE.
CLEAR_SCREEN_ROWS:
    LD HL,WORKSPACE
CLEAR_SCREEN_ROWS_ROW:
    PUSH BC
    LD B,C
CLEAR_SCREEN_ROWS_CELL:
    LD [HL],$00
    INC HL
    LD [HL],$00
    INC HL
    DJNZ CLEAR_SCREEN_ROWS_CELL
    POP BC
    DJNZ CLEAR_SCREEN_ROWS_ROW
    RET
;; Counts the rows the line just above the screen line takes, from the workspace's rows 14 to 16.
;; Out: A = the rows, zero = set for none
COUNT_LINE_ABOVE:
    LD HL,SCREEN_LINE_FLAGS
    LD DE,$0048
    CP A
    LD B,$03
COUNT_LINE_ABOVE_NEXT:
    SBC HL,DE
    BIT 0,[HL]
    JR NZ,COUNT_LINE_ABOVE_DONE
    DJNZ COUNT_LINE_ABOVE_NEXT
    XOR A
    RET
COUNT_LINE_ABOVE_DONE:
    LD A,$04
    SUB B
    RET
;; Finds the first row that isn't empty in B rows.
;; In: HL = the first row, B = the rows
;; Out: A = its place, or $FF for none
FIND_TEXT_ROW:
    LD C,B
    INC HL
    LD DE,$0048
FIND_TEXT_ROW_NEXT:
    LD A,[HL]
    OR A
    JR NZ,FIND_TEXT_ROW_FOUND
    ADD HL,DE
    DJNZ FIND_TEXT_ROW_NEXT
    LD A,$FF
    JR FIND_TEXT_ROW_DONE
FIND_TEXT_ROW_FOUND:
    LD A,C
    SUB B
FIND_TEXT_ROW_DONE:
    RET
;; Draws LINE_BUFFER into the screen's rows of text from a row, hi-liting what its codes say.
;; In: A = the row
DRAW_LINE_AT_ROW:
    LD [DRAW_ROW],A
    LD [DRAW_FIRST_ROW],A
    XOR A
    LD [ROW_START_MARKED],A
    LD [LINE_MARK_STATE],A
    LD HL,LINE_BUFFER
    LD [LINE_READ_POINTER],HL
    CALL TRIM_LINE_BUFFER
    CALL SPLIT_LINE
    LD A,[IY+$03]
    OR A
    RET Z
    LD A,[DRAW_FIRST_ROW]
    ADD A,[IY+$02]
    DEC A
    LD [DRAW_LAST_ROW],A
    LD B,[IY+$02]
    LD A,[DRAW_FIRST_ROW]
    LD IX,ROW_LENGTHS
    LD A,$01
    LD [ROW_FILL],A
DRAW_LINE_ROW:
    PUSH BC
    CALL DRAW_ROW_ADDRESS
    CALL CLEAR_DRAW_ROW
    CALL MARK_ROW_START
    EX DE,HL
    LD A,[IX+$00]
    OR A
    JP Z,DRAW_LINE_NEXT_ROW
    LD B,A
    LD A,[EDIT_FLAGS]
    BIT 2,A
    LD A,$00
    JR NZ,DRAW_LINE_ROW_START
    LD A,$23
    SUB B
    INC A
DRAW_LINE_ROW_START:
    LD [IY+$06],A
    LD C,$FF
    LD HL,[LINE_READ_POINTER]
DRAW_LINE_CHAR:
    LD A,[HL]
    CP $13
    JR NZ,DRAW_LINE_NOT_MARK_ON
    LD A,$80
DRAW_LINE_SET_MARK:
    LD [LINE_MARK_STATE],A
    INC HL
    JR DRAW_LINE_CHAR
DRAW_LINE_NOT_MARK_ON:
    CP $14
    LD A,$00
    JR Z,DRAW_LINE_SET_MARK
    LD A,[LINE_MARK_STATE]
    EX DE,HL
    OR [HL]
    LD [HL],A
    EX DE,HL
    INC DE
    LDI
    DJNZ DRAW_LINE_CHAR
    LD A,[EDIT_FLAGS]
    BIT 2,A
    JR NZ,DRAW_LINE_NEXT_ROW
    LD [LINE_READ_POINTER],HL
    DEC [IY+$02]
    JR NZ,DRAW_LINE_ROW_END
    XOR A
    LD [ROW_FILL],A
DRAW_LINE_ROW_END:
    PUSH DE
    DEC DE
    LD A,[DE]
    CALL IS_LINE_END
    POP DE
    JR NZ,DRAW_LINE_FILL
    XOR A
    LD [ROW_FILL],A
DRAW_LINE_FILL:
    LD A,[IY+$06]
    CP $01
    JR C,DRAW_LINE_NEXT_ROW
    LD B,A
    EX DE,HL
    INC HL
    LD A,[ROW_FILL]
DRAW_LINE_FILL_NEXT:
    LD [HL],A
    INC HL
    INC HL
    DJNZ DRAW_LINE_FILL_NEXT
DRAW_LINE_NEXT_ROW:
    LD HL,DRAW_ROW
    INC [HL]
    INC IX
    POP BC
    DEC B
    JP NZ,DRAW_LINE_ROW
    RET
;; Splits LINE_BUFFER into rows of 35 cells at word breaks (80 in the moving window).
;; Out: ROW_LENGTHS
SPLIT_LINE:
    LD IX,ROW_LENGTHS
    LD IY,LINE_DIRECTION
    LD A,[LINE_WIDTH]
    LD [IY+$01],A
    LD HL,[LINE_READ_POINTER]
    LD [IY+$02],$01
    LD [IY+$03],$00
    LD [IY+$04],$00
    LD [IY+$05],$00
    LD A,[EDIT_FLAGS]
    BIT 2,A
    JR NZ,SPLIT_LINE_WINDOW
    LD B,$23
    CALL SPLIT_ROW
    RET C
    INC IX
    INC [IY+$02]
    LD B,$23
    CALL SPLIT_ROW
    RET C
    INC [IY+$02]
    LD A,[IY+$03]
    ADD A,[IY+$04]
    SUB [IY+$01]
    NEG
    LD [IY+$05],A
    RET
SPLIT_LINE_WINDOW:
    LD B,$50
    JP SPLIT_ROW
;; Finds a row of the screen's text.
;; In: DRAW_ROW = the row
;; Out: HL = the row
DRAW_ROW_ADDRESS:
    LD A,[EDIT_FLAGS]
    LD DE,$00A0
    BIT 2,A
    LD A,[DRAW_ROW]
    JR NZ,DRAW_ROW_ADDRESS_ROWS
    LD DE,$0048
DRAW_ROW_ADDRESS_ROWS:
    LD HL,WORKSPACE
    OR A
    JR Z,DRAW_ROW_ADDRESS_MARGIN
DRAW_ROW_ADDRESS_NEXT:
    ADD HL,DE
    DEC A
    JR NZ,DRAW_ROW_ADDRESS_NEXT
DRAW_ROW_ADDRESS_MARGIN:
    LD A,[EDIT_FLAGS]
    BIT 2,A
    JR Z,DRAW_ROW_ADDRESS_DONE
    LD A,[LEFT_MARGIN]
    LD E,A
    ADD HL,DE
    ADD HL,DE
DRAW_ROW_ADDRESS_DONE:
    RET
;; Not used: clears B cells.
;; In: HL = the first
;; Keeps: HL
CLEAR_CELLS:
    PUSH HL
CLEAR_CELLS_NEXT:
    LD [HL],$00
    INC HL
    LD [HL],$00
    INC HL
    DJNZ CLEAR_CELLS_NEXT
    POP HL
    RET
;; Finds how much of LINE_BUFFER fits in a row of B cells.
SPLIT_ROW:
    LD [IX+$00],$00
    LD [IY+$00],$00
SPLIT_ROW_NEXT:
    LD A,[HL]
    CP $13
    JR Z,SPLIT_ROW_SKIP_MARK
    CP $14
    JR NZ,SPLIT_ROW_CHAR
SPLIT_ROW_SKIP_MARK:
    INC HL
    JR SPLIT_ROW_NEXT
SPLIT_ROW_CHAR:
    CALL CHECK_ROW_CHAR
    RET C
    CALL Z,NOTE_ROW_SPACE
    INC [IX+$00]
    INC HL
    DJNZ SPLIT_ROW_NEXT
    CALL IS_SPACE_CHAR
    CALL IS_SPACE_CHAR
    JR Z,SPLIT_ROW_FITS
    LD A,[IY+$00]
    OR A
    JR Z,SPLIT_ROW_FITS
    LD [IX+$00],A
    SUB $23
    NEG
    LD E,A
    LD D,$00
    CP A
    SBC HL,DE
    RET
    CP A
    RET
;; Counts the rows of 36 cells a line of LINE_WIDTH + 1 takes.
;; Out: B = the rows (1-3)
LINE_ROWS:
    CALL SET_LINE_COUNT
    INC [IY+$01]
    LD A,[IY+$01]
    LD B,$01
    CP $25
    JR C,LINE_ROWS_DONE
    LD B,$02
    CP $49
    JR C,LINE_ROWS_DONE
    LD B,$03
LINE_ROWS_DONE:
    RET
SPLIT_ROW_FITS:
    INC [IX+$00]
    RET
;; Notes the last space found while splitting a row.
NOTE_ROW_SPACE:
    PUSH AF
    LD A,$23
    SUB B
    INC A
    LD [IY+$00],A
    POP AF
    RET
;; Looks at a character while splitting a row.
;; Out: carry = set at a line's end or an empty cell
CHECK_ROW_CHAR:
    CALL IS_LINE_END
    JR Z,CHECK_ROW_CHAR_END
    CP $02
    JR C,CHECK_ROW_CHAR_STOP
    CALL IS_SPACE_CHAR
    SCF
    CCF
    RET
CHECK_ROW_CHAR_END:
    INC [IX+$00]
    INC HL
CHECK_ROW_CHAR_STOP:
    SCF
    RET
;; Marks the first row of a line (bit 0), once.
MARK_ROW_START:
    LD A,[ROW_START_MARKED]
    OR A
    RET NZ
    LD A,$01
    LD [ROW_START_MARKED],A
    SET 0,[HL]
    RET
;; Clears a row of the screen's text: 36 cells, or the moving window's right of the left margin.
;; In: HL = the row
CLEAR_DRAW_ROW:
    PUSH HL
    LD A,[EDIT_FLAGS]
    BIT 2,A
    LD B,$24
    JR Z,CLEAR_DRAW_ROW_NEXT
    LD A,[LEFT_MARGIN]
    LD B,A
    LD A,$50
    SUB B
    LD B,A
CLEAR_DRAW_ROW_NEXT:
    LD [HL],$00
    INC HL
    LD [HL],$00
    INC HL
    DJNZ CLEAR_DRAW_ROW_NEXT
    POP HL
    RET
;; Out: zero = set for a space, hi-lited or not
IS_SPACE_CHAR:
    CP $20
    RET Z
    CP $A0
    RET
;; Clears the 0s and spaces at the end of LINE_BUFFER, then puts a space after its last character unless that is a
;; Return or page end.
TRIM_LINE_BUFFER:
    LD HL,LINE_BUFFER
    LD A,$59
    LD C,A
    LD B,$00
    ADD HL,BC
TRIM_LINE_BUFFER_BACK:
    LD A,[HL]
    CALL IS_LINE_END
    RET Z
    OR A
    JR Z,TRIM_LINE_BUFFER_CLEAR
    CP $20
    JR Z,TRIM_LINE_BUFFER_CLEAR
    INC HL
    LD [HL],$20
    RET
TRIM_LINE_BUFFER_CLEAR:
    LD [HL],$00
    DEC HL
    JR TRIM_LINE_BUFFER_BACK
;; SCROLL_UP_LINE, then wrapping the last word of the row above the screen line into it (WRAP_WORD_ABOVE). In the
;; moving window it doesn't wrap, and WRAP_AFTER_SCROLL stays set until the next scroll outside it.
SCROLL_UP_AND_WRAP:
    LD A,$01
    LD [WRAP_AFTER_SCROLL],A
;; Scrolls the screen's text up a line as the cursor moves past the bottom.
SCROLL_UP_LINE:
    LD A,[EDIT_FLAGS]
    BIT 2,A
    JP NZ,SCROLL_UP_WINDOW_LINE
    CALL PUT_SCREEN_TOP_LINE
    CALL NZ,CLEAR_TOP_LINE
    CALL SCREEN_LINE_ROWS
    CP $02
    LD HL,WORKSPACE + $48
    LD BC,$0558
    JR C,SCROLL_UP_LINE_SHIFT
    LD HL,WORKSPACE + $90
    LD BC,$0510
    JR Z,SCROLL_UP_LINE_SHIFT
    LD HL,WORKSPACE + $D8
    LD BC,$04C8
SCROLL_UP_LINE_SHIFT:
    LD DE,WORKSPACE
    LDIR
    CALL CLEAR_BOTTOM_LINE
    CALL TAKE_LINE_AFTER
    LD A,$11
    CALL NC,ADD_BOTTOM_LINE_DRAW
    LD A,[WRAP_AFTER_SCROLL]
    OR A
    CALL NZ,WRAP_WORD_ABOVE
    CALL REDRAW_EDIT_TEXT
    XOR A
    LD [WRAP_AFTER_SCROLL],A
    RET
SCROLL_UP_WINDOW_LINE:
    CALL PUT_SCREEN_TOP_LINE
    CALL NZ,CLEAR_TOP_WINDOW_ROW
    CALL TAKE_LINE_AFTER
    JR NC,SCROLL_UP_WINDOW_SHIFT
    LD A,[LEFT_MARGIN]
    LD E,A
    SLA E
    LD D,$00
    LD HL,WINDOW_TEXT
    ADD HL,DE
    LD A,[HL]
    RET Z
    DEC HL
    SET 0,[HL]
SCROLL_UP_WINDOW_SHIFT:
    LD DE,WORKSPACE
    LD HL,WORKSPACE + $A0
    LD BC,$0BE0
    LDIR
    LD B,$A0
    LD HL,WINDOW_FLAGS
    CALL CLEAR_BYTES
    LD A,$13
    CALL DRAW_LINE_AT_ROW
    CALL DRAW_PAGE_VIEW
    CP A
    RET
;; Clears the moving window's top row, 160 bytes.
CLEAR_TOP_WINDOW_ROW:
    LD HL,WORKSPACE
    LD B,$A0
;; Clears B bytes.
;; In: HL = the first, B = the count
CLEAR_BYTES:
    LD [HL],$00
    INC HL
    DJNZ CLEAR_BYTES
    RET
;; Clears the screen's bottom line of text and marks it a line's start.
CLEAR_BOTTOM_LINE:
    LD HL,SCREEN_LINE_FLAGS
    LD DE,SCREEN_TEXT
    LD BC,$00D7
    LD [HL],$00
    LDIR
    LD HL,SCREEN_LINE_FLAGS
    SET 0,[HL]
    RET
;; Counts the rows a line of LINE_WIDTH + 1 takes (LINE_ROWS) and the rows of the screen line that hold text.
;; Out: A = the larger
SCREEN_LINE_ROWS:
    LD IY,LINE_DIRECTION
    CALL LINE_ROWS
    LD [IY+$06],B
    LD B,$03
    LD HL,SCREEN_LINE_FLAGS
    LD DE,$0048
    INC HL
SCREEN_LINE_ROWS_NEXT:
    LD A,[HL]
    OR A
    JR Z,SCREEN_LINE_ROWS_DONE
    ADD HL,DE
    DJNZ SCREEN_LINE_ROWS_NEXT
SCREEN_LINE_ROWS_DONE:
    LD A,$03
    SUB B
    CP [IY+$06]
    RET NC
    LD A,[IY+$06]
    RET
;; Moves the last word of the row above the screen line (the workspace's row 16) to the screen line's start, if
;; the word goes on there.
WRAP_WORD_ABOVE:
    LD HL,SCREEN_LINE_FLAGS
    DEC HL
    LD B,$24
    CALL FIND_LAST_TEXT_CELL
    RET NC
    CALL IS_WORD_BREAK
    RET Z
    CALL IS_LINE_END
    RET Z
    LD C,$01
    PUSH HL
    LD A,[LINE_WIDTH]
    LD B,A
    DEC B
    JR Z,WRAP_WORD_ABOVE_DONE
WRAP_WORD_ABOVE_START:
    DEC HL
    DEC HL
    LD A,[HL]
    CALL IS_WORD_BREAK
    JR Z,WRAP_WORD_ABOVE_MOVE
    INC C
    DJNZ WRAP_WORD_ABOVE_START
    JR WRAP_WORD_ABOVE_DONE
WRAP_WORD_ABOVE_MOVE:
    LD B,$00
    PUSH BC
    SLA C
    LD DE,SCREEN_LINE_FLAGS
    INC HL
    LDIR
    POP BC
    POP HL
    LD B,C
WRAP_WORD_ABOVE_CLEAR:
    LD [HL],$00
    DEC HL
    DEC HL
    DJNZ WRAP_WORD_ABOVE_CLEAR
    RET
WRAP_WORD_ABOVE_DONE:
    POP HL
    RET
;; Finds the last cell with text among B cells, going back.
;; In: HL = the last cell
;; Out: carry = set if found
FIND_LAST_TEXT_CELL:
    LD A,[HL]
    CP $20
    CP $02
    JR NC,FIND_LAST_TEXT_CELL_FOUND
    DEC HL
    DEC HL
    DJNZ FIND_LAST_TEXT_CELL
    CP A
    RET
FIND_LAST_TEXT_CELL_FOUND:
    SCF
    RET
;; Smart key VI's REPLACE ALL: replaces each match to the text's end.
REPLACE_ALL:
    LD A,$01
    LD [REPLACING_ALL],A
;; Smart key V's REPLACE: asks for the replace text the first time, then puts it in place of the match.
REPLACE:
    CALL PLAY_SOUND_16
    CALL SHOW_REPLACE_PROMPT
    LD A,[REPLACE_FLAGS]
    CP $01
    JR Z,REPLACE_CHECK_TEXT
    LD A,$01
    LD [REPLACE_FLAGS],A
    LD HL,SEARCH_FLAGS
    BIT 4,[HL]
    JP NZ,REPLACE_MATCH
REPLACE_ASK:
    CALL SAVE_SCREEN_LINES
    CALL WIDEN_MARGINS
    CALL SAVE_CURSOR
    CALL CLEAR_SCREEN_FOR_SEARCH
    LD HL,SEARCH_FLAGS
    SET 1,[HL]
    SET 4,[HL]
    LD HL,REPLACE_TEXT
    LD [SEARCH_TEXT_END],HL
REPLACE_ASK_KEY:
    CALL GET_KEY
    JR NC,REPLACE_ASK_NOT_ESCAPE
    CALL RESTORE_SCREEN_LINES
    CALL RESTORE_MARGINS
    CALL RESTORE_SAVED_CURSOR
    JP REPLACE_ESCAPE
REPLACE_ASK_NOT_ESCAPE:
    CP $85
    JP Z,REPLACE_ASK_DONE
    CP $86
    JP Z,REPLACE_ASK_DONE
    CALL SEARCH_EDIT_KEY
    JP REPLACE_ASK_KEY
REPLACE_ASK_DONE:
    PUSH AF
    CALL RESTORE_SCREEN_LINES
    CALL RESTORE_MARGINS
    CALL RESTORE_SAVED_CURSOR
    POP AF
    CP $85
    JP Z,REPLACE
    JP REPLACE_ALL
REPLACE_CHECK_TEXT:
    LD HL,REPLACE_LENGTH
    LD DE,REPLACE_TEXT
    CALL TRIM_SEARCH_TEXT
    PUSH AF
    CALL Z,PLAY_ERROR
    POP AF
    JP Z,REPLACE_ASK
REPLACE_MATCH:
    CALL CURSOR_CELL
    CALL IS_MOVING_WINDOW
    JR NZ,REPLACE_MATCH_WINDOW
    LD DE,SAVED_SCREEN_LINES
    LD HL,SCREEN_LINE_FLAGS
    LD BC,$00D8
    LDIR
    JR REPLACE_MATCH_TYPE
REPLACE_MATCH_WINDOW:
    LD DE,UNDO_BUFFER
    LD HL,WORKSPACE
    LD BC,$0C80
    LDIR
REPLACE_MATCH_TYPE:
    CALL OPEN_INSERT
    LD A,$01
    LD [REFORMAT_MODE],A
    LD DE,REPLACE_TEXT
    LD A,[REPLACE_LENGTH]
    LD B,A
REPLACE_MATCH_CHAR:
    PUSH BC
    PUSH DE
    CALL CURSOR_CELL
    POP DE
    LD [HL],$00
    LD A,[DE]
    PUSH DE
    CALL TYPE_CHARACTER_QUIET
    POP DE
    POP BC
    INC DE
    DJNZ REPLACE_MATCH_CHAR
    CALL CURSOR_CELL
    DEC HL
    DEC HL
    SET 5,[HL]
    CALL SAVE_CURSOR
    LD HL,[WORKSPACE_TOP]
    LD [REPLACE_WORKSPACE_TOP],HL
    CALL IS_MOVING_WINDOW
    JR Z,REPLACE_MATCH_SCREEN
    LD HL,[FOUND_AT]
    LD DE,WORKSPACE
    OR A
    SBC HL,DE
    LD DE,UNDO_BUFFER
    JR REPLACE_MATCH_CLOSE
REPLACE_MATCH_SCREEN:
    LD HL,SEARCH_FLAGS
    BIT 6,[HL]
    JR Z,REPLACE_MATCH_SAME_LINE
    RES 6,[HL]
    CALL ADVANCE_LINE
    CALL PAGE_LINE_DOWN
    LD HL,SCREEN_LINE_FLAGS
    LD DE,SAVED_SCREEN_LINES
    LD BC,$00D8
    LDIR
    LD HL,SCREEN_LINE_FLAGS
    LD DE,SCREEN_TEXT
    LD BC,$00D7
    LD [HL],$00
    LDIR
    LD HL,[FOUND_AT]
    LD DE,SCREEN_LINE_FLAGS
    OR A
    SBC HL,DE
    LD DE,SAVED_SCREEN_LINES
    ADD HL,DE
    EX DE,HL
    LD HL,SAVED_TEXT_END
    LD A,$0A
    LD [EDIT_FLAGS_2],A
    CALL RETYPE_TEXT
    CALL BACK_LINE
    CALL PAGE_LINE_UP
    JR REPLACE_MATCH_DONE
REPLACE_MATCH_SAME_LINE:
    LD HL,[FOUND_AT]
    LD DE,SCREEN_LINE_FLAGS
    OR A
    SBC HL,DE
    LD DE,SAVED_SCREEN_LINES
REPLACE_MATCH_CLOSE:
    ADD HL,DE
    LD [INSERT_REST],HL
    CALL CLOSE_INSERT
REPLACE_MATCH_DONE:
    CALL RESTORE_SAVED_CURSOR
    LD HL,[REPLACE_WORKSPACE_TOP]
    LD [WORKSPACE_TOP],HL
    XOR A
    LD [REFORMAT_MODE],A
    LD A,[REPLACING_ALL]
    CP $01
    JR NZ,REPLACE_DONE
    CALL BACK_TO_MATCH
    CALL RESTORE_SAVED_CURSOR
    LD HL,SEARCH_LENGTH
    LD DE,SEARCH_TEXT
    CALL FIND_TEXT
    JP NC,REPLACE_MATCH
REPLACE_DONE:
    CALL REDRAW_VIEW
    OR A
    RET
REPLACE_ESCAPE:
    SCF
    RET
;; Shows the replace prompt: REPLACE WITH : and the replace text, with the REPLACE labels.
SHOW_REPLACE_PROMPT:
    LD HL,TEXT_REPLACE_WITH
    LD DE,HEADING_TEXT + $2D
    LD BC,$0010
    LDIR
    LD HL,REPLACE_TEXT
    LD DE,HEADING_TEXT + $3D
    LD B,$20
    CALL COPY_UPPER_CASE
    LD HL,TEXT_TYPE_TEXT
    LD DE,HEADING_TEXT + $5D
    LD BC,$000D
    LDIR
    CALL LABEL_V
    .word TEXT_REPLACE
    CALL LABEL_VI
    .word TEXT_REPLACE_ALL
    CALL HEADING_IV
    .word HEADING_TEXT
    RET
TEXT_REPLACE_WITH:
    .byte $0D, " REPLACE WITH :"
TEXT_TYPE_TEXT:
    .byte $0D, "  TYPE TEXT", ETX
TEXT_REPLACE:
    .byte " REPLACE ", ETX
TEXT_REPLACE_ALL:
    .byte " REPLACE ", $0D, " ALL", ETX
;; Moves on a line of text after the screen's last.
;; Out: carry = set at the text's end
NEXT_SCREEN_LINE:
    CALL TAKE_AFTER
    RET C
    CALL PUT_AFTER
    CALL ADVANCE_LINE
    CALL IS_MOVING_WINDOW
    JR NZ,NEXT_SCREEN_LINE_DONE
    XOR A
    LD [CURSOR_LINE_COLUMN],A
    LD [CURSOR_ROW],A
    LD A,[LEFT_MARGIN]
    LD [CURSOR_COLUMN],A
NEXT_SCREEN_LINE_DONE:
    OR A
    RET
;; Shows the frame of the FILE DIRECTORY screen.
SHOW_DIRECTORY_FRAME:
    LD A,$06
    LD [SCREEN_COLOR],A
    JP SHOW_FRAME
;; Shows the frame of the BACKUP DIRECTORY screen.
SHOW_BACKUP_DIRECTORY_FRAME:
    LD A,$07
    LD [SCREEN_COLOR],A
SHOW_FRAME:
    CALL BLANK_SCREEN
    CALL CLEAR_SCREEN
    LD A,[EDIT_FLAGS]
    PUSH AF
    SET 2,A
    LD [EDIT_FLAGS],A
    CALL APPLY_SCREEN_COLOR
    POP AF
    LD [EDIT_FLAGS],A
    LD A,$1F
    LD HL,$2000
    LD DE,$1500
    CALL FILL_VRAM_SAFE
    LD IX,DIRECTORY_FRAME_LIST
    CALL RUN_DRAW_LIST
    JP SHOW_SCREEN
DIRECTORY_FRAME_LIST:
    .byte $03
    .word DIRECTORY_FRAME_LIST_PATTERNS, $0000
    .byte $18, $02
    .byte $01
    .word DIRECTORY_FRAME_LIST_PATTERNS + $B8, $0018
    .byte $08, $0C
    .byte $01
    .word DIRECTORY_FRAME_LIST_PATTERNS + $30, $0078
    .byte $08, $01
    .byte $02
    .word DIRECTORY_FRAME_LIST_PATTERNS + $38, $0200
    .byte $18, $11
    .byte $01
    .word DIRECTORY_FRAME_LIST_PATTERNS + $50, $02F0
    .byte $08, $01
    .byte $02
    .word DIRECTORY_FRAME_LIST_PATTERNS + $58, $03F0
    .byte $08, $10
    .byte $03
    .word DIRECTORY_FRAME_LIST_PATTERNS + $60, $1300
    .byte $18, $02
    .byte $01
    .word DIRECTORY_FRAME_LIST_PATTERNS + $90, $13F0
    .byte $08, $01
    .byte $01
    .word DIRECTORY_FRAME_LIST_PATTERNS + $88, $1418
    .byte $08, $16
    .byte $01
    .word DIRECTORY_FRAME_LIST_PATTERNS + $98, $14C8
    .byte $20, $01
    .byte $03
    .word DIRECTORY_FRAME_LIST_PATTERNS + $C0, $2000
    .byte $18, $02
    .byte $01
    .word DIRECTORY_FRAME_LIST_PATTERNS + $F0, $2018
    .byte $08, $1D
    .byte $01
    .word DIRECTORY_FRAME_LIST_PATTERNS + $F0, $2180
    .byte $08, $10
    .byte $02
    .word DIRECTORY_FRAME_LIST_PATTERNS + $F8, $2200
    .byte $18, $12
    .byte $02
    .word DIRECTORY_FRAME_LIST_PATTERNS + $110, $22F0
    .byte $10, $13
    .byte $01
    .word DIRECTORY_FRAME_LIST_PATTERNS + $F8, $3400
    .byte $10, $01
    .byte $01
    .word DIRECTORY_FRAME_LIST_PATTERNS + $120, $3410
    .byte $08, $1C
    .byte $01
    .word DIRECTORY_FRAME_LIST_PATTERNS + $128, $2330
    .byte $08, $09
    .byte $01
    .word DIRECTORY_FRAME_LIST_PATTERNS + $128, $2388
    .byte $08, $09
    .byte $01
    .word DIRECTORY_FRAME_LIST_PATTERNS + $128, $2530
    .byte $08, $09
    .byte $01
    .word DIRECTORY_FRAME_LIST_PATTERNS + $128, $2588
    .byte $08, $09
    .byte $01
    .word DIRECTORY_FRAME_LIST_PATTERNS + $128, $2730
    .byte $08, $09
    .byte $01
    .word DIRECTORY_FRAME_LIST_PATTERNS + $128, $2788
    .byte $08, $09
    .byte $01
    .word DIRECTORY_FRAME_LIST_PATTERNS + $128, $2930
    .byte $08, $09
    .byte $01
    .word DIRECTORY_FRAME_LIST_PATTERNS + $128, $2988
    .byte $08, $09
    .byte $01
    .word DIRECTORY_FRAME_LIST_PATTERNS + $128, $2B30
    .byte $08, $09
    .byte $01
    .word DIRECTORY_FRAME_LIST_PATTERNS + $128, $2B88
    .byte $08, $09
    .byte $01
    .word DIRECTORY_FRAME_LIST_PATTERNS + $128, $2D30
    .byte $08, $09
    .byte $01
    .word DIRECTORY_FRAME_LIST_PATTERNS + $128, $2D88
    .byte $08, $09
    .byte $01
    .word DIRECTORY_FRAME_LIST_PATTERNS + $128, $2F30
    .byte $08, $09
    .byte $01
    .word DIRECTORY_FRAME_LIST_PATTERNS + $128, $2F88
    .byte $08, $09
    .byte $01
    .word DIRECTORY_FRAME_LIST_PATTERNS + $128, $3130
    .byte $08, $09
    .byte $01
    .word DIRECTORY_FRAME_LIST_PATTERNS + $128, $3188
    .byte $08, $09
    .byte 0
DIRECTORY_FRAME_LIST_PATTERNS:
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $03, $07
    .byte $00, $00, $00, $00, $00, $01, $03, $07, $07, $0F, $0F, $0F, $0F, $0F, $0F, $0F
    .byte $F0, $F0, $F0, $F0, $F0, $F0, $F0, $F0, $0F, $0F, $0F, $0F, $0F, $0F, $0F, $0F
    .byte $00, $00, $00, $00, $F0, $F8, $FC, $FE, $0F, $0F, $0F, $0F, $0F, $0F, $0F, $0F
    .byte $F0, $F0, $F0, $F0, $F0, $F0, $F0, $F0, $0F, $0F, $0F, $0F, $0F, $0F, $0F, $0F
    .byte $80, $C0, $C0, $C0, $C0, $C0, $C0, $C0, $C0, $C0, $C0, $C0, $C0, $C0, $C0, $C0
    .byte $0F, $0F, $0F, $0F, $0F, $0F, $0F, $0F, $F0, $F0, $F0, $F0, $F0, $F0, $F0, $F0
    .byte $0F, $0F, $0F, $0F, $0F, $0F, $07, $03, $0F, $0F, $07, $03, $00, $00, $FF, $FF
    .byte $F8, $FC, $FF, $FF, $00, $00, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF
    .byte $C0, $C0, $C0, $C0, $C0, $C0, $C0, $80, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FE
    .byte $FF, $FF, $FF, $FF, $FF, $FE, $00, $00, $FF, $FF, $FF, $FE, $00, $00, $00, $00
    .byte $FF, $FE, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $FF, $FF, $FF, $FF
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $E0, $E0
    .byte $00, $00, $00, $00, $00, $F0, $FE, $FE, $10, $10, $1E, $1E, $1E, $1E, $1E, $1E
    .byte $1E, $1E, $1E, $1E, $1E, $1E, $1E, $1E, $FE, $FE, $FE, $FE, $FE, $FE, $FE, $FE
    .byte $F0, $F0, $F0, $F0, $F0, $F0, $F0, $F0, $1E, $1E, $1E, $1E, $1E, $1E, $1E, $1E
    .byte $1E, $1E, $1E, $1E, $1E, $1E, $1E, $1E, $FE, $FE, $FE, $FE, $FE, $FE, $FE, $FE
    .byte $F0, $F0, $F0, $F0, $F0, $F0, $F0, $F0, $00, $00, $00, $00, $00, $00, $00, $00
    .byte $E0, $E0, $10, $10, $E0, $E0, $10, $10, $10, $10, $10, $10, $10, $10, $10, $10
;; Draws a list of 7-byte entries into video RAM, up to a 0: a kind, the source, the video RAM address, the length
;; and the count. Kind 1 writes the source again each length on, kind 2 again each $100 on, and kind 3 writes the
;; source's next bytes each $100 on.
;; In: IX = the list
RUN_DRAW_LIST:
    LD A,[IX+$00]
    OR A
    JP Z,RUN_DRAW_LIST_DONE
    LD H,[IX+$02]
    LD L,[IX+$01]
    LD D,[IX+$04]
    LD E,[IX+$03]
    LD B,$00
    LD C,[IX+$05]
    EXX
    LD B,[IX+$06]
    EXX
    DEC A
    JP Z,RUN_DRAW_LIST_ROWS
    DEC A
    JP Z,RUN_DRAW_LIST_PAGE
    DEC A
    JP Z,RUN_DRAW_LIST_RUN_ON
    JP RUN_DRAW_LIST_NEXT
RUN_DRAW_LIST_ROWS:
    PUSH HL
    PUSH DE
    PUSH BC
    CALL WRITE_VRAM_SAFE
    POP BC
    POP HL
    ADD HL,BC
    EX DE,HL
    POP HL
    EXX
    DEC B
    EXX
    JP NZ,RUN_DRAW_LIST_ROWS
    JP RUN_DRAW_LIST_NEXT
RUN_DRAW_LIST_PAGE:
    PUSH HL
    PUSH DE
    PUSH BC
    CALL WRITE_VRAM_SAFE
    POP BC
    POP HL
    LD DE,$0100
    ADD HL,DE
    EX DE,HL
    POP HL
    EXX
    DEC B
    EXX
    JP NZ,RUN_DRAW_LIST_PAGE
    JP RUN_DRAW_LIST_NEXT
RUN_DRAW_LIST_RUN_ON:
    PUSH BC
    PUSH DE
    CALL WRITE_VRAM_SAFE
    POP DE
    EX DE,HL
    LD BC,$0100
    ADD HL,BC
    EX DE,HL
    POP BC
    EXX
    DEC B
    EXX
    JP NZ,RUN_DRAW_LIST_RUN_ON
    JP RUN_DRAW_LIST_NEXT
RUN_DRAW_LIST_NEXT:
    LD DE,$0007
    ADD IX,DE
    JP RUN_DRAW_LIST
RUN_DRAW_LIST_DONE:
    RET
    .res 2521,$FF
