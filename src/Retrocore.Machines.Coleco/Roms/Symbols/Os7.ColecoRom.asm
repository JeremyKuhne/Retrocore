; rom: $0000-$1FFF sha256=990bf1956f10207d8781b619eb74f89b00d921c8d45c95c334c16c8cceca09ad
; rom: $0000-$1FFF sha256=fb4a898eb93b19b36773d87a6c70eb28f981b2686bebdd2d431b05dcdf9cffd4
; data: $0006-$0007
; data: $000B-$000F
; data: $0013-$0017
; data: $001B-$001F
; data: $0023-$0027
; data: $002B-$002F
; data: $0033-$0037
; data: $0059-$0065
; data: $0069-$006D
; data: $01FD-$0202
; data: $024C-$0250
; data: $0482-$0487
; data: $0587-$0587
; data: $064F-$0654
; data: $06C1-$06C6
; data: $0F94-$0F99
; data: $0FB4-$0FB7
; data: $103E-$1043
; data: $10BB-$10BE
; data: $10F5-$1104
; data: $143B-$18D3
; data: $1A7C-$1AC9
; data: $1B08-$1B0D
; data: $1B76-$1B8B
; data: $1BFF-$1C0F
; data: $1C56-$1C59
; data: $1C72-$1C75
; data: $1CB6-$1CBB
; data: $1CE5-$1CEC
; data: $1D22-$1D29
; data: $1F5D-$1F60
;; The names of the ColecoVision's OS7, $0000-$1FFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu Z80

;; The Z80 starts here: the stack goes under OS7's RAM, and POWER_UP decides between the cartridge and the title.
RESET = $00

;; The restarts RST $08 to RST $30 go to the cartridge's jumps at RST_8H_RAM to RST_30H_RAM.
RST_8H = $08

RST_10H = $10

RST_18H = $18

RST_20H = $20

RST_28H = $28

RST_30H = $30

;; The maskable interrupt (mode 1) goes to the cartridge's IRQ_INT_VECT.
IRQ = $38

;; RAND_GEN's code: steps RAND_NUM, a 16-bit shift register whose new bit 0 is bit 15 XOR bit 8 of the old.
;; Out: A = the low byte of the new RAND_NUM, HL = RAND_NUM
DO_RAND_GEN = $3B

RAND_GEN_BIT_15_CLEAR = $48

RAND_GEN_FEEDBACK_1 = $4C

RAND_GEN_FEEDBACK_0 = $4F

RAND_GEN_SHIFT = $50

;; The video display processor's interrupt, the Z80's NMI, goes to the cartridge's NMI_INT_VECT.
NMI = $66

;; 60 for the NTSC OS7 (50 in the PAL one), the frames in a second.
AMERICA = $69

;; The address of the letter A's pattern in the font, for a cartridge's own copies of letters.
ASCII_TABLE = $6A

;; The address of the digit 0's pattern in the font.
NUMBER_TABLE = $6C

;; After a reset: a test cartridge (its first bytes $55, $AA) starts at once at START_GAME. Otherwise OS7 turns the
;; sound off, seeds RAND_NUM, clears the controllers' state, DEFER_WRITES and MUX_SPRITES and shows the title screen,
;; which starts a cartridge whose first bytes are $AA, $55.
POWER_UP = $6E

POWER_UP_TITLE = $81

;; Copies a Pascal program's parameters into PARAM_AREA (or wherever DE points), for the jump table's P entries.
;; The Pascal program calls the P entry with its parameters as words after the CALL; GET_PARAMETERS sets the
;; return address past them. The descriptor at BC is a word giving the number of parameters, then a word for each:
;; its size in bytes, whose bytes are copied from the address the parameter's word gives, or a negative size, for a
;; parameter whose word is itself the value (an address) and is stored as it is. A parameter word of 0 is followed
;; by the address of a word that holds the parameter's address.
;; In: BC = the descriptor, DE = where the parameters go, the stack as the P entry was called
;; Out: DE = past the stored parameters
GET_PARAMETERS = $98

GET_PARAMETERS_NEXT = $A3

GET_PARAMETERS_SIZE = $B7

GET_PARAMETERS_COUNT = $C4

GET_PARAMETERS_MORE = $D0

GET_PARAMETERS_DONE = $D6

GET_PARAMETERS_COPY = $DA

GET_PARAMETERS_BYTE = $E5

GET_PARAMETERS_BYTES_LEFT = $F4

GET_PARAMETERS_COPIED = $F8

;; Steps a note's frequency sweep, for the sound area at IX: counts down the steps' timer and, when it runs out,
;; adds the step to the frequency and counts down the steps left.
;; In: IX = the sound area
;; Out: zero = set when the note is over (no steps left, or no sweep and its time ran out)
FREQ_SWEEP = $FC

FREQ_SWEEP_STEP = $010C

FREQ_SWEEP_DONE = $012E

;; Steps a note's attenuation sweep, for the sound area at IX: when the steps' timer runs out, adds the step to the
;; attenuation and counts down the steps left.
;; In: IX = the sound area
;; Out: zero = set when the sweep is over
ATN_SWEEP = $012F

ATN_SWEEP_OVER = $0161

ATN_SWEEP_DONE = $0163

;; Sends a sound area's byte 4 to the sound chip with C's command bits: its high nibble, the attenuation, when bit 4
;; of C is set, as the attenuation commands have it, or its low nibble, the noise's control, when it is clear.
;; In: IX = the sound area, C = the command bits
OUT_ATTENUATION = $0164

OUT_ATTENUATION_NIBBLE = $016F

;; Sends a sound area's 10-bit frequency to the sound chip: the low 4 bits with D's register bits, then the high 6.
;; In: IX = the sound area, D = the register's command bits
OUT_FREQUENCY = $0175

;; Decrements the low nibble of the byte at HL, keeping the high nibble.
;; In: HL = the byte
;; Out: zero = set when the nibble was 1 (it is now 0); carry = set when it was 0
DECLSN = $0190

;; Decrements the high nibble of the byte at HL, keeping the low nibble.
;; In: HL = the byte
;; Out: zero = set when the nibble was 1; carry = set when it was 0
DECMSN = $019B

;; Copies the high nibble of the byte at HL into its low nibble (reloading a sweep's timer).
;; In: HL = the byte
MSNTOLSN = $01A6

;; Adds the signed byte in A to the 16-bit word at HL.
;; In: A = the signed byte, HL = the word
;; Out: HL = unchanged
ADD816 = $01B1

ADD816_ADD = $01B9

;; Finds a song's sound area: the list at PTR_TO_LST_OF_SND_ADDRS gives each song's area.
;; In: B = the song's number, from 1
;; Out: IX = its area, HL = the high byte of its entry's area word (its notes' address is the word before)
AREA_OF_SONG = $01C1

;; Ends a special effect: stores the effect's next note address and gives the area back its song number.
;; In: IX = the sound area, HL = the next note's address, DE = the song number's byte
LEAVE_EFFECT = $01D5

;; Says whether a sound area is playing a special effect (song number $3E), and where its routine is.
;; In: IX = the sound area
;; Out: A = $FF for an inactive area, $3E for an effect (with HL = its routine), else its song number bits
AREA_EFFECT = $01E9

;; SOUND_INITP's parameters: the number of areas (a byte) and the list of songs' addresses (a word).
SOUND_INIT_PARAMETERS = $01FD

;; SOUND_INITP's code: SOUND_INIT for a Pascal program.
DO_SOUND_INITP = $0203

;; SOUND_INIT's code: keeps the list of songs at HL, marks the B sound areas the list's first entry points at as
;; inactive ($FF) with an end mark (0) after them, points every channel at INACTIVE_AREA, and turns the sound off.
;; In: B = the number of sound areas, HL = the list of songs (each a word: the song's notes, then its area)
DO_SOUND_INIT = $0213

SOUND_INIT_CLEAR_AREAS = $0220

;; TURN_OFF_SOUND's code: sets all four of the sound chip's channels to silence.
DO_TURN_OFF_SOUND = $023B

;; A sound area that is always inactive, which a silent channel points at: its one byte, $FF, marks it inactive.
;; The bytes after it are PLAY_ITP's parameters, never read as the area.
INACTIVE_AREA = $024C

;; PLAY_ITP's parameters: the song's number (a byte).
PLAY_IT_PARAMETERS = $024D

;; PLAY_ITP's code: PLAY_IT for a Pascal program.
DO_PLAY_ITP = $0251

;; PLAY_IT's code: starts song B in its area, unless it is already playing there.
;; In: B = the song's number
DO_PLAY_IT = $025E

;; SOUND_MAN's code: steps every sound area's note: its sweeps, its time, and the next note when it ends.
DO_SOUND_MAN = $027F

SOUND_MAN_NEXT = $0284

;; Points each channel's PTR_TO_S_ON_ word at the area playing on it (the area's channel bits pick it), or at
;; INACTIVE_AREA.
UPDATE_CHANNELS = $0295

UPDATE_CHANNELS_NEXT = $02AB

UPDATE_CHANNELS_SKIP = $02CB

UPDATE_CHANNELS_DONE = $02D3

;; Steps one sound area, for SOUND_MAN: runs a special effect's routine, or steps the note's sweeps and, when the
;; note is over, loads the next.
;; In: IX = the sound area
PROCESS_AREA = $02D6

PROCESS_AREA_SWEEP = $02E6

;; Ends the note in the sound area at IX and loads the next, updating the channels if the area's header byte
;; changed (as when the song ended).
EFXOVER = $02EE

PROCESS_AREA_DONE = $02FF

;; PLAY_SONGS's code: sends each channel's note (from the areas the PTR_TO_S_ON_ words point at) to the sound chip:
;; the three tones' frequencies and attenuations, and the noise's attenuation, and its control when it changed
;; (SAVE_CTRL keeps the last).
DO_PLAY_SONGS = $0300

PLAY_SONGS_NOISE = $0339

PLAY_SONGS_DONE = $034D

;; Sends one tone channel's note, or silence for an inactive area.
;; In: IX = the area, A = the channel's silence command, C = its attenuation bits, D = its frequency bits
OUT_TONE = $034E

OUT_TONE_ON = $0358

OUT_TONE_DONE = $035E

;; Loads the next note of the song in the sound area at IX: a rest, the song's end (which may repeat it), a special
;; effect, or a note of one of four types, copying its frequency, attenuation, duration and sweeps into the area.
;; In: IX = the sound area
NEXT_NOTE = $035F

NEXT_NOTE_NOT_REST = $0391

NEXT_NOTE_END = $039E

NEXT_NOTE_NOT_REPEAT = $03A4

NEXT_NOTE_EFFECT_RETURN = $03C6

NEXT_NOTE_TYPE = $03D2

NEXT_NOTE_NOT_TYPE_0 = $03FA

NEXT_NOTE_NOT_TYPE_1 = $0419

NEXT_NOTE_TYPE_2 = $0429

NEXT_NOTE_TYPE_3 = $0445

NEXT_NOTE_SET_HEADER = $0461

NEXT_NOTE_STORE_HEADER = $0472

;; Adds DE to IX.
;; In: IX, DE
;; Out: DE = IX + DE
AREA_PLUS_DE = $0478

;; ACTIVATEP's parameters: the object (by reference) and whether to move its generators (a byte).
ACTIVATE_PARAMETERS = $0482

;; ACTIVATEP's code: ACTIVATE for a Pascal program, with carry set from its second parameter.
DO_ACTIVATEP = $0488

ACTIVATEP_NO_GENERATORS = $04A2

;; ACTIVATE's code: readies an object to be shown: clears its status's frame and its saved screen, and with carry
;; set moves its pattern and color generators into video RAM. A complex object activates each of its parts.
;; In: HL = the object's high level definition, carry = set to move the generators
DO_ACTIVATE = $04A3

ACTIVATE_COMPLEX = $04C6

ACTIVATE_COMPLEX_NEXT = $04D5

ACTIVATE_COMPLEX_DONE = $04E5

;; Activates a semi-mobile object: marks its saved screen empty and, with carry set, moves its generators to the
;; thirds of the pattern tables its type picks (graphics mode II) or to the tables (graphics mode I).
ACTIVATE_SEMI_MOBILE = $04E7

ACTIVATE_SEMI_MOBILE_MIDDLE = $051B

ACTIVATE_SEMI_MOBILE_LOWER = $0525

ACTIVATE_SEMI_MOBILE_DONE = $052F

;; Moves a semi-mobile object's generators in graphics mode I: the patterns, then the color bytes for the groups of
;; eight patterns they fall in.
ACTIVATE_MODE_1 = $0530

;; Marks an object's saved screen empty (its first byte $80), in RAM or in video RAM (an address below $7000).
;; In: HL = the object's definition, past its graphics and status pointers (at its saved screen's pointer);
;; BC = the status area; DE = the graphics
;; Out: IY = BC, DE = the graphics' second byte
INIT_OLD_SCREEN = $0572

;; The $80 INIT_OLD_SCREEN writes into video RAM.
NO_SAVED_SCREEN = $0587

INIT_OLD_SCREEN_VRAM = $0588

INIT_OLD_SCREEN_DONE = $0591

;; Moves an object's pattern generators and their color generators (eight bytes each, or one byte each, repeated
;; eight times, when bit 4 of A is set) into one third of the tables.
MOVE_GENERATORS = $0594

MOVE_GENERATORS_DONE = $05B5

MOVE_GENERATORS_ONE_COLOR = $05BC

MOVE_GENERATORS_NEXT = $05C2

MOVE_GENERATORS_FILL = $05CE

;; Steps DE to the next third of the pattern tables (256 names).
NEXT_THIRD = $05E8

;; Activates a mobile object: marks its saved screen empty and copies its graphics' bytes 2 and 3 (counting from
;; 0) into its status's bytes 5 and 6.
ACTIVATE_MOBILE = $05F1

;; Activates a sprite: stores its first generator's name plus its generator count in its status's sixth byte and,
;; with carry set, moves its generators to the sprite generator table.
ACTIVATE_SPRITE = $0600

;; Adds a PUTOBJ to the write queue while DEFER_WRITES is set: the object's address and B, at HEAD_ADDRESS,
;; which steps on, back to BUFFER after QUEUE_SIZE entries.
;; In: IX = the object, B = PUTOBJ's B
QUEUE_PUTOBJ = $0623

QUEUE_PUTOBJ_STEP = $0647

QUEUE_PUTOBJ_DONE = $064E

;; INIT_WRITERP's parameters: the queue's size in entries (a byte) and its buffer (a word, by reference).
INIT_WRITER_PARAMETERS = $064F

;; INIT_WRITERP's code: INIT_WRITER for a Pascal program.
DO_INIT_WRITERP = $0655

;; INIT_WRITER's code: sets up the write queue: QUEUE_SIZE entries of three bytes at HL, empty.
;; In: A = the number of entries, HL = the buffer
DO_INIT_WRITER = $0664

;; WRITER's code: does each PUTOBJ the write queue holds, oldest first, with DEFER_WRITES off meanwhile.
DO_WRITER = $0679

WRITER_NEXT = $0682

WRITER_STEP = $06B3

WRITER_LOOP = $06BA

WRITER_DONE = $06BC

;; PUTOBJP's parameters: the object's address (a word) and PUTOBJ's B (a byte).
PUTOBJ_PARAMETERS = $06C1

;; PUTOBJP's code: PUTOBJ for a Pascal program.
DO_PUTOBJP = $06C7

;; PUTOBJ's code: shows an object at its status's place and frame, or queues it while DEFER_WRITES is set.
;; In: IX = the object's high level definition, B = for a mobile object, how it goes over the background: bit 0 set
;; for its bits to replace the background's rather than OR with them, bit 1 set for its color to replace both of the
;; background's colors rather than only color 1; a complex object passes B on to its parts
DO_PUTOBJ = $06D8

;; Shows an object now, by its graphics' type: semi-mobile, mobile, sprite (8 or 32 pixels off the edges) or
;; complex.
;; In: IX = the object's high level definition, B = as PUTOBJ takes it
PUT_OBJECT = $06E3

;; Shows a semi-mobile object: its frame's names at the pattern position its status's pixel position falls in,
;; clipped to the screen. With a saved screen (its address below $8000), it first puts back the names the object
;; covered last time, then saves those it will cover now; with a saved screen at $7000-$70FF, those go to
;; WORK_BUFFER instead.
PUT_SEMI_MOBILE = $06FF

PUT_SEMI_MOBILE_SAVE = $073B

PUT_SEMI_MOBILE_IN_RAM = $0744

PUT_SEMI_MOBILE_IN_VRAM = $074B

PUT_SEMI_MOBILE_READ_SAVED = $0766

PUT_SEMI_MOBILE_DOUBLE = $0771

PUT_SEMI_MOBILE_SIZE = $0772

PUT_SEMI_MOBILE_HAVE_SAVED = $077F

PUT_SEMI_MOBILE_RESTORE = $0780

PUT_SEMI_MOBILE_NEW = $0794

PUT_SEMI_MOBILE_HEADER = $07A8

PUT_SEMI_MOBILE_WRITE_DOUBLE = $07DD

PUT_SEMI_MOBILE_WRITE_SIZE = $07DE

PUT_SEMI_MOBILE_DONE = $07E7

;; Turns a signed pixel position into a pattern position, clamped to a signed byte.
;; In: DE = the pixels
;; Out: E = DE / 8, clamped to -128..127
PIXELS_TO_PATTERNS = $07E8

PIXELS_TO_PATTERNS_NEGATIVE = $0802

;; Writes a block of names to the pattern name table, clipped to the screen's 32 columns and 24 rows.
;; In: HL = the names, row by row; E = the left column, D = the top row (signed); C = the columns, B = the rows
PUT_FRAME = $080B

PUT_FRAME_RIGHT_EDGE = $081E

PUT_FRAME_LEFT_WIDTH = $0831

PUT_FRAME_ON_LEFT = $0848

PUT_FRAME_WHOLE_WIDTH = $085D

PUT_FRAME_ROWS = $0864

PUT_FRAME_ROW = $0866

PUT_FRAME_NEXT_ROW = $0885

;; Reads a block of names from the pattern name table.
;; In: HL = where they go; E = the left column, D = the top row; C = the columns, B = the rows
GET_SCREEN = $0898

GET_SCREEN_ROW = $08A2

;; Gives a pattern position's offset in the name table.
;; In: E = the column, D = the row (signed)
;; Out: DE = D * 32 + E
NAME_OFFSET = $08C0

NAME_OFFSET_ROW_POSITIVE = $08C9

NAME_OFFSET_ROW = $08CB

NAME_OFFSET_COLUMN_POSITIVE = $08D9

NAME_OFFSET_ADD = $08DB

;; Shows a sprite whose position may be 8 pixels off the top or left (type 2): its attributes into the sprite
;; table, with the early clock bit for a position left of the edge, or hidden when it is off the screen.
PUT_SPRITE_8 = $08DF

PUT_SPRITE_8_Y = $0900

PUT_SPRITE_8_ON_SCREEN = $0914

;; Shows a sprite whose position may be 32 pixels off the top or left (type 3), as PUT_SPRITE_8 does.
PUT_SPRITE_32 = $0955

PUT_SPRITE_32_Y = $0976

PUT_SPRITE_32_ON_SCREEN = $098A

PUT_SPRITE_RIGHT_OF_LEFT_EDGE = $09CA

PUT_SPRITE_ATTRIBUTES = $0A00

;; Hides a sprite: its horizontal position 0 with the early clock bit set.
HIDE_SPRITE = $0A54

PUT_SPRITE_DONE = $0A86

;; Shows a mobile object, which moves by the pixel over a background: puts back the names its last place covered,
;; builds its frame's four generators shifted to its pixel position and merged with the 3 by 3 patterns of
;; background under it into nine new generators (in its own generators' place), with their colors, and writes their
;; names over the screen.
PUT_MOBILE = $0A87

PUT_MOBILE_MODE_2 = $0A96

PUT_MOBILE_STATUS = $0A98

PUT_MOBILE_OLD_IN_RAM = $0B07

PUT_MOBILE_HAVE_OLD = $0B0A

PUT_MOBILE_RESTORE_NAME = $0B25

PUT_MOBILE_OLD_NAME = $0B31

PUT_MOBILE_NEXT_OLD = $0B39

PUT_MOBILE_SAVE_IN_RAM = $0B51

PUT_MOBILE_BACKGROUND = $0B53

PUT_MOBILE_BACKGROUND_NAME = $0B64

PUT_MOBILE_BACKGROUND_ROW = $0B76

PUT_MOBILE_BACKGROUND_GET = $0B7D

PUT_MOBILE_BACKGROUND_MODE_2 = $0BB8

PUT_MOBILE_BACKGROUND_NEXT = $0BD9

PUT_MOBILE_FRAME_IN_RAM = $0C1A

PUT_MOBILE_HAVE_FRAME = $0C1D

PUT_MOBILE_GENERATOR = $0C38

PUT_MOBILE_NEW_GENERATOR = $0C55

PUT_MOBILE_NEW_IN_RAM = $0C7C

PUT_MOBILE_NEXT_GENERATOR = $0C85

PUT_MOBILE_SHIFT_ROW = $0CA6

PUT_MOBILE_SHIFT = $0CB4

PUT_MOBILE_MERGE = $0CBC

PUT_MOBILE_NEXT_COLUMN = $0CCF

PUT_MOBILE_NEXT_ROW = $0CD4

PUT_MOBILE_COLOR = $0CDD

PUT_MOBILE_COLOR_MASK = $0CF8

PUT_MOBILE_COLOR_SET = $0CFA

PUT_MOBILE_COLOR_NEXT = $0CFC

PUT_MOBILE_NAMES = $0D03

PUT_MOBILE_NAMES_FROM = $0D0E

PUT_MOBILE_NAME = $0D18

PUT_MOBILE_COLOR_GROUP = $0D4C

PUT_MOBILE_COLOR_ROW = $0D60

PUT_MOBILE_COLOR_PLACE = $0D69

PUT_MOBILE_COLOR_NEXT_GROUP = $0D87

PUT_MOBILE_MODE_2_GENERATORS = $0D96

PUT_MOBILE_MODE_2_ROW = $0D98

PUT_MOBILE_MODE_2_OFFSET = $0DA5

PUT_MOBILE_MODE_2_THIRD = $0DAC

PUT_MOBILE_MODE_2_NEXT = $0DE3

PUT_MOBILE_RESTORE_OLD = $0DEA

PUT_MOBILE_WRITE_NAMES = $0E17

;; Merges one row of a mobile object's shifted pattern into three background generators' bytes, ORed in or
;; replacing them as bit 0 of PUTOBJ's B says, and sets their colors in graphics mode II.
;; In: A, H, L = the row's three bytes, left to right, and E = A; IX = the first generator's byte; IY = the work
;; buffer
MERGE_GENERATOR_ROW = $0E2F

MERGE_GENERATOR_ROW_REPLACE = $0E4B

MERGE_GENERATOR_ROW_MIDDLE = $0E51

MERGE_GENERATOR_ROW_RIGHT = $0E58

MERGE_GENERATOR_ROW_COLOR = $0E5F

MERGE_GENERATOR_ROW_MASK = $0E79

MERGE_GENERATOR_ROW_COLOR_LEFT = $0E7B

MERGE_GENERATOR_ROW_COLOR_MIDDLE = $0E87

MERGE_GENERATOR_ROW_COLOR_RIGHT = $0E93

MERGE_GENERATOR_ROW_COLORED = $0E9F

MERGE_GENERATOR_ROW_DONE = $0EA1

;; Shows a complex object: places each of its parts at the complex object's position plus the part's offset for
;; the frame, with the part's own frame, then shows each part with PUTOBJ.
;; In: IX = the object's high level definition, HL = its graphics, C = the graphics' first byte (its high nibble the
;; number of parts), B = as PUTOBJ takes it
PUT_COMPLEX = $0EA2

PUT_COMPLEX_PLACE = $0ED3

PUT_COMPLEX_FRAME = $0EF2

PUT_COMPLEX_PUT = $0F1C

;; TIME_MGR's code: counts down every timer in use in the timer table, once a frame; a timer that runs out is
;; marked done (bit 7), and a repeating one starts again.
DO_TIME_MGR = $0F37

TIME_MGR_NEXT = $0F3A

TIME_MGR_DONE = $0F48

;; Counts down one timer: its count is in the entry, except a long repeating timer's, which is in its data block;
;; when it runs out, it marks it done and, for a repeating timer, reloads its count.
;; In: HL = the timer's entry
UPDATE_TIMER = $0F49

UPDATE_TIMER_REPEATING_LONG = $0F5F

UPDATE_TIMER_SHORT = $0F79

UPDATE_TIMER_DONE = $0F8B

UPDATE_TIMER_RETURN = $0F8D

UPDATE_TIMER_STORE = $0F8F

;; INIT_TIMERP's parameters: the timer table's and the data blocks' addresses (words).
INIT_TIMER_PARAMETERS = $0F94

;; INIT_TIMERP's code: INIT_TIMER for a Pascal program.
DO_INIT_TIMERP = $0F9A

;; INIT_TIMER's code: sets up an empty timer table at HL (its first entry the table's end) and the long timers'
;; data blocks at DE.
;; In: HL = the timer table, DE = the data blocks' area
DO_INIT_TIMER = $0FAA

;; FREE_SIGNALP's parameters: the signal (a byte).
FREE_SIGNAL_PARAMETERS = $0FB4

;; FREE_SIGNALP's code: FREE_SIGNAL for a Pascal program.
DO_FREE_SIGNALP = $0FB8

;; FREE_SIGNAL's code: frees signal A's timer; a repeating long timer's data block is given back, the blocks
;; after it moving down.
;; In: A = the signal
DO_FREE_SIGNAL = $0FC4

FREE_SIGNAL_FIND = $0FCF

FREE_SIGNAL_FOUND = $0FD7

FREE_SIGNAL_MOVE_POINTERS = $0FEE

FREE_SIGNAL_MOVE_POINTER = $100D

FREE_SIGNAL_NEXT_POINTER = $1019

FREE_SIGNAL_MOVE_DATA = $1020

FREE_SIGNAL_DONE = $103D

;; REQUEST_SIGNALP's parameters: whether the timer repeats (a byte) and its length (a word).
REQUEST_SIGNAL_PARAMETERS = $103E

;; REQUEST_SIGNALP's code: REQUEST_SIGNAL for a Pascal program.
DO_REQUEST_SIGNALP = $1044

;; REQUEST_SIGNAL's code: starts a timer of HL frames in the first free entry of the timer table (extending the
;; table when none is free), repeating when A is not 0. A repeating timer of over 255 frames keeps its count and
;; length in a data block at NEXT_TIMER_DATA.
;; In: HL = the frames, A = not 0 for a repeating timer
;; Out: A = the signal, the timer's number
DO_REQUEST_SIGNAL = $1053

REQUEST_SIGNAL_FIND = $105A

REQUEST_SIGNAL_SHORT = $106E

REQUEST_SIGNAL_LONG = $1074

REQUEST_SIGNAL_LONG_ONCE = $1095

REQUEST_SIGNAL_IN_USE = $109C

REQUEST_SIGNAL_EXTEND = $10A6

REQUEST_SIGNAL_DONE = $10B6

;; TEST_SIGNALP's parameters: the signal (a byte).
TEST_SIGNAL_PARAMETERS = $10BB

;; TEST_SIGNALP's code: TEST_SIGNAL for a Pascal program.
DO_TEST_SIGNALP = $10BF

;; TEST_SIGNAL's code: says whether signal A's timer has run out, and clears its done bit (freeing a one-shot
;; timer).
;; In: A = the signal
;; Out: A = 1 when it ran out, else 0; zero = set when A = 0
DO_TEST_SIGNAL = $10CB

TEST_SIGNAL_FIND = $10D6

TEST_SIGNAL_FOUND = $10DE

TEST_SIGNAL_NOT_YET = $10E6

TEST_SIGNAL_DONE = $10E9

TEST_SIGNAL_CLEAR = $10EF

TEST_SIGNAL_RETURN = $10F3

;; The keypad's numbers by the code its controller reads in the low four bits: 0-9, 10 for *, 11 for #, and 15 for
;; no key.
KEYPAD_TABLE = $10F5

;; Readies the controllers: joystick mode, and CONTROLLER_MAP's values, the debounce buffer, the spinners' counts
;; and the last readings all 0.
CONTROLLER_INIT = $1105

CONTROLLER_INIT_CLEAR = $1116

;; Gives the controllers time to settle after a mode change.
CONTROLLER_SETTLE = $113B

;; Reads a controller's port in the mode set, with its bits made active high.
;; In: H = 0 for controller 0, else controller 1
;; Out: A = the reading
READ_CONTROLLER = $113D

READ_CONTROLLER_1 = $1146

READ_CONTROLLER_INVERT = $1148

;; CONTROLLER_SCAN's code: reads both controllers' joystick segments into S0_C0 and S0_C1 and their keypad
;; segments into S1_C0 and S1_C1, active high, leaving them in joystick mode.
DO_CONTROLLER_SCAN = $114A

;; UPDATE_SPINNER's code: counts each spinner's pulse into SPIN_SW0_CT or SPIN_SW1_CT, up or down as its direction
;; bit says. The cartridge's handler of the spinners' interrupt (IRQ_INT_VECT) calls it.
DO_UPDATE_SPINNER = $116A

UPDATE_SPINNER_0_UP = $117A

UPDATE_SPINNER_1 = $117B

UPDATE_SPINNER_1_UP = $1189

UPDATE_SPINNER_DONE = $118A

;; DECODER's code: reads one segment of a controller, without debouncing.
;; In: H = the controller (0 or 1), L = the segment: 0 for the joystick, 1 for the keypad
;; Out: for the joystick, L = its directions (bits 0-3), H = the fire button (bit 6), E = the spinner's count, which
;; is cleared; for the keypad, L = the key's number (15 for none), H = the arm button (bit 6)
DO_DECODER = $118B

DECODER_JOYSTICK = $1199

DECODER_KEYPAD = $11AA

DECODER_DONE = $11C0

;; POLLER's code: reads both controllers into CONTROLLER_MAP's five bytes for each controller whose byte has bit 7
;; set, as its bits ask: the fire button (bit 0), the joystick (bit 1), the arm button (bit 3) and the keypad (bit
;; 4), each value reported once two readings agree, and the spinner's count since the last call (bit 2), added in.
DO_POLLER = $11C1

POLLER_0_KEYPAD = $11E8

POLLER_1 = $11F3

POLLER_1_KEYPAD = $1214

POLLER_DONE = $121F

;; Debounces a controller's joystick segment: the fire button and the directions, and adds the spinner's count.
;; In: A = the segment, B = the controller's map byte, HL = its spinner count, IX = its values, IY = its debounce
;; bytes
POLL_JOYSTICK_SEGMENT = $1220

POLL_FIRE = $1229

POLL_SPINNER = $1231

POLL_JOYSTICK_SEGMENT_DONE = $123E

;; Debounces a controller's keypad segment: the arm button and the key.
;; In: A = the segment, B = the controller's map byte, IX = its values, IY = its debounce bytes
POLL_KEYPAD_SEGMENT = $123F

POLL_KEYPAD = $1248

POLL_KEYPAD_SEGMENT_DONE = $124F

;; Debounces the keypad: a key's number is stored once two readings agree.
;; In: A = the keypad segment, IX = the controller's values, IY = its debounce bytes
DEBOUNCE_KEYPAD = $1250

DEBOUNCE_KEYPAD_STEADY = $1269

DEBOUNCE_KEYPAD_STABLE = $127A

DEBOUNCE_KEYPAD_DONE = $1285

;; Debounces the fire button.
;; In: A = the joystick segment, IX = the controller's values, IY = its debounce bytes
DEBOUNCE_FIRE = $1289

DEBOUNCE_FIRE_STEADY = $12A1

DEBOUNCE_FIRE_STABLE = $12AB

DEBOUNCE_FIRE_DONE = $12B6

;; Debounces the joystick's directions.
;; In: A = the joystick segment, IX = the controller's values, IY = its debounce bytes
DEBOUNCE_JOYSTICK = $12B9

DEBOUNCE_JOYSTICK_STEADY = $12D1

DEBOUNCE_JOYSTICK_STABLE = $12DB

DEBOUNCE_JOYSTICK_DONE = $12E6

;; Debounces the arm button.
;; In: A = the keypad segment, IX = the controller's values, IY = its debounce bytes
DEBOUNCE_ARM = $12E9

DEBOUNCE_ARM_STEADY = $1301

DEBOUNCE_ARM_STABLE = $130B

DEBOUNCE_ARM_DONE = $1316

;; The title screen: the COLECOVISION logo and the copyright in graphics mode I. With a cartridge, its name lines
;; from GAME_NAME, a delay of about 11 seconds (3 in the PAL OS7), and the game starts at START_GAME; without one, a
;; notice to turn the power off before inserting one, for about 66 seconds, then a blank screen for good.
TITLE_SCREEN = $1319

TITLE_LOGO_PATTERN = $1330

TITLE_LOGO_FIND = $133F

TITLE_LOGO_DONE = $1352

TITLE_LOGO_STEP = $1356

TITLE_TEXT = $1359

TITLE_NO_CARTRIDGE = $13FF

TITLE_HANG = $1439

;; The title's color table, a byte for each group of eight names: transparent for the first three, white on
;; transparent for the font's, and a color for each of the logo's.
TITLE_COLORS = $143B

;; The logo's two rows of names.
TITLE_LOGO_TOP = $144D

TITLE_LOGO_BOTTOM = $1463

TITLE_TURN_GAME_OFF = $1479

TITLE_BEFORE_INSERTING = $1486

TITLE_OR_EXPANSION = $14A0

TITLE_COPYRIGHT = $14B4

TITLE_TRADEMARK = $14C1

;; The logo's patterns, which LOGO_NAMES puts at names $60 on.
LOGO_PATTERNS = $14C3

;; The font: patterns for characters $1D to $7F ($1D the copyright sign, $1E and $1F a trademark sign), from
;; which LOAD_ASCII loads $1D-$7C.
FONT = $158B

FONT_SPACE = $15A3

FONT_DIGITS = $1623

FONT_LETTERS = $16AB

;; Which logo pattern goes at each name from $60; $FF ends the list.
LOGO_NAMES = $18A3

;; FILL_VRAM's code: writes A into DE bytes of video RAM from HL.
;; In: HL = the address, DE = the count, A = the byte
DO_FILL_VRAM = $18D4

FILL_VRAM_NEXT = $18DD

;; MODE_1's code: graphics mode I with the display off, and OS7's places for the tables: patterns at $0000, sprite
;; attributes at $1B00, names at $1800, colors at $2000, sprite patterns at $3800; register 7 0, a transparent
;; backdrop.
DO_MODE_1 = $18E9

;; LOAD_ASCII's code: the font's characters $1D-$7C into the pattern generator table at their codes, and a blank
;; pattern at its entry 0.
DO_LOAD_ASCII = $1927

;; Counts a GAME_NAME line's characters, up to its '/'.
;; In: HL = the line
;; Out: BC = its length, HL = its '/'
;;
NAME_LENGTH = $1946

NAME_LENGTH_NEXT = $1949

;; Writes a line of the title, centered in a row.
;; In: DE = the line, BC = its length, HL = the row's name address (column 1)
PUT_CENTERED = $1951

;; The title's delay before the game starts: shorter in the PAL OS7.
TITLE_DELAY = $1968

;; Waits HL times about 255 loops.
;; In: HL = the count
DELAY = $196B

DELAY_INNER = $196E

;; GAME_OPT's code: the screen of game options: "1 = SKILL 1/ONE PLAYER" to "8 = SKILL 4/TWO PLAYERS".
DO_GAME_OPT = $1979

OPTION_SELECT = $1A7C

OPTION_PRESS = $1A92

OPTION_LINE = $1AA9

OPTION_DIGITS = $1ABF

OPTION_TWO = $1AC6

OPTION_PLURAL = $1AC9

;; Writes an option's line at DE, as for option 1.
PUT_OPTION_LINE = $1ACA

PUT_OPTION_2 = $1AD7

PUT_OPTION_3 = $1ADC

PUT_OPTION_4 = $1AE1

;; Writes the character at HL to the name at DE.
PUT_OPTION_CHARACTER = $1AE4

PUT_OPTION_TWO = $1AEE

PUT_OPTION_PLURAL = $1AFB

;; INIT_TABLEP's parameters: the table (a byte) and its address (a word).
INIT_TABLE_PARAMETERS = $1B08

;; INIT_TABLEP's code: INIT_TABLE for a Pascal program.
DO_INIT_TABLEP = $1B0E

;; INIT_TABLE's code: keeps table A's address in VRAM_ADDR_TABLE and sets its register. In graphics mode II the
;; pattern and color tables may be at $0000 or $2000 only, with their address masks set.
;; In: A = the table: 0 sprite attributes, 1 sprite patterns, 2 names, 3 patterns, 4 colors; HL = its address
DO_INIT_TABLE = $1B1D

INIT_TABLE_MODE_2_PATTERNS = $1B40

INIT_TABLE_PATTERNS_HIGH = $1B4A

INIT_TABLE_MODE_2_COLORS = $1B4E

INIT_TABLE_COLORS_HIGH = $1B58

INIT_TABLE_SHIFT = $1B5C

INIT_TABLE_SHIFT_NEXT = $1B6A

INIT_TABLE_WRITE = $1B72

;; For each table, how far its address shifts for its register, and the register.
TABLE_REGISTERS = $1B76

;; GET_VRAMP's parameters: the table (a byte), the first item (two bytes), the buffer (by reference) and the
;; count (a word).
GET_VRAM_PARAMETERS = $1B80

;; GET_VRAMP's code: GET_VRAM for a Pascal program.
DO_GET_VRAMP = $1B8C

;; GET_VRAM's code: reads IY items of table A from item DE into HL.
;; In: A = the table, DE = the first item, HL = the buffer, IY = the count
DO_GET_VRAM = $1BA3

;; Gives an item's address in a table and the bytes in a count of them: four bytes a sprite's attributes, eight a
;; pattern, one a name, eight a color in graphics mode II and one in mode I.
;; In: A = the table, DE = the item, IY = the count
;; Out: DE = its address, BC = the bytes (also in SAVED_COUNT)
TABLE_ITEM_ADDRESS = $1BAA

TABLE_ITEM_SHIFT = $1BC0

TABLE_ITEM_SHIFT_INDEX = $1BCD

TABLE_ITEM_SHIFT_COUNT = $1BE0

TABLE_ITEM_SHIFTED = $1BEB

TABLE_ITEM_ADD = $1BEC

;; For each table, the shift that turns an item number into its offset.
TABLE_ITEM_SHIFTS = $1BFF

;; PUT_VRAMP's parameters, as GET_VRAMP's.
PUT_VRAM_PARAMETERS = $1C04

;; PUT_VRAMP's code: PUT_VRAM for a Pascal program.
DO_PUT_VRAMP = $1C10

;; PUT_VRAM's code: writes IY items of table A from HL to item DE. Sprite attributes go to LOCAL_SPR_TBL in RAM
;; while MUX_SPRITES is set.
;; In: A = the table, DE = the first item, HL = the buffer, IY = the count
DO_PUT_VRAM = $1C27

PUT_VRAM_TO_VRAM = $1C4E

PUT_VRAM_DONE = $1C55

;; INIT_SPR_ORDERP's parameters: the number of sprites (a byte).
INIT_SPR_ORDER_PARAMETERS = $1C56

;; INIT_SPR_ORDERP's code: INIT_SPR_ORDER for a Pascal program.
DO_INIT_SPR_ORDERP = $1C5A

;; INIT_SPR_ORDER's code: sets SPRITE_ORDER's list to 0, 1, 2 and on, A entries.
;; In: A = the number of sprites
DO_INIT_SPR_ORDER = $1C66

INIT_SPR_ORDER_NEXT = $1C6B

;; WR_SPR_NM_TBLP's parameters: the number of sprites (a byte).
WR_SPR_NM_TBL_PARAMETERS = $1C72

;; WR_SPR_NM_TBLP's code: WR_SPR_NM_TBL for a Pascal program.
DO_WR_SPR_NM_TBLP = $1C76

;; WR_SPR_NM_TBL's code: writes A sprites' attributes from LOCAL_SPR_TBL to the sprite attribute table, in
;; SPRITE_ORDER's order, so sprites can take turns at the front.
;; In: A = the number of sprites
DO_WR_SPR_NM_TBL = $1C82

WR_SPR_NM_TBL_SPRITE = $1C9A

WR_SPR_NM_TBL_BYTE = $1CAC

;; WRITE_REGISTERP's parameters: the register and the value (bytes).
WRITE_REGISTER_PARAMETERS = $1CB6

;; WRITE_REGISTERP's code: WRITE_REGISTER for a Pascal program.
DO_WRITE_REGISTERP = $1CBC

;; WRITE_REGISTER's code: writes C to the video display processor's register B, keeping registers 0 and 1 in
;; VDP_MODE_WORD.
;; In: B = the register, C = the value
DO_WRITE_REGISTER = $1CCA

WRITE_REGISTER_NOT_0 = $1CDB

WRITE_REGISTER_DONE = $1CE4

;; WRITE_VRAMP's parameters: the buffer (by reference), the address and the count (words).
WRITE_VRAM_PARAMETERS = $1CE5

;; WRITE_VRAMP's code: WRITE_VRAM for a Pascal program.
DO_WRITE_VRAMP = $1CED

;; WRITE_VRAM's code: writes BC bytes from HL to video RAM at DE; but when B and C are both not 0, 256 fewer (C,
;; then 256 for each of B - 1), and a count of 0 writes 256.
;; In: HL = the bytes, DE = the address, BC = the count
DO_WRITE_VRAM = $1D01

WRITE_VRAM_BYTE = $1D14

WRITE_VRAM_DONE = $1D21

;; READ_VRAMP's parameters, as WRITE_VRAMP's.
READ_VRAM_PARAMETERS = $1D22

;; READ_VRAMP's code: READ_VRAM for a Pascal program.
DO_READ_VRAMP = $1D2A

;; READ_VRAM's code: reads BC bytes of video RAM at DE into HL; but when B and C are both not 0, 256 fewer (C,
;; then 256 for each of B - 1), and a count of 0 reads 256.
;; In: HL = the buffer, DE = the address, BC = the count
DO_READ_VRAM = $1D3E

READ_VRAM_BYTE = $1D49

READ_VRAM_DONE = $1D56

;; READ_REGISTER's code: reads the video display processor's status, which also clears its interrupt.
;; Out: A = the status
DO_READ_REGISTER = $1D57

;; REFLECT_VERTICAL's code: each of BC generators from DE, mirrored left to right, into the generators from HL,
;; in table A.
;; In: A = the table, DE = the first source, HL = the first destination, BC = the count
DO_REFLECT_VERTICAL = $1D5A

;; REFLECT_HORIZONTAL's code: as REFLECT_VERTICAL, flipped top to bottom.
DO_REFLECT_HORIZONTAL = $1D60

;; ROTATE_90's code: as REFLECT_VERTICAL, turned a quarter.
DO_ROTATE_90 = $1D66

;; ENLARGE's code, by Coleco's name for it: as REFLECT_VERTICAL, each generator doubled into four, left column first.
ENLRG = $1D6C

;; Transforms BC generators from DE into the generators from HL with the routine at IX, in table A: reads each
;; into WORK_BUFFER and runs the routine, which writes the result and steps HL, and goes on at TRANSFORM_STEP.
TRANSFORM = $1D70

TRANSFORM_NEXT = $1D74

TRANSFORM_STEP = $1D8C

TRANSFORM_REFLECT_VERTICAL = $1D96

REFLECT_VERTICAL_DONE = $1DB3

TRANSFORM_REFLECT_HORIZONTAL = $1DB7

REFLECT_HORIZONTAL_DONE = $1DE1

TRANSFORM_ROTATE_90 = $1DE5

ROTATE_90_DONE = $1E02

TRANSFORM_ENLARGE = $1E07

ENLARGE_DONE = $1E55

;; Says whether the transform moves colors too: for the pattern table in graphics mode II.
;; Out: A = 1 when it does, else 0
TRANSFORM_COLORS = $1E5D

TRANSFORM_NO_COLORS = $1E6F

;; Writes the transformed generator from WORK_BUFFER + 8 to the destination.
PUT_TRANSFORMED = $1E72

GET_TRANSFORM_COLOR = $1E89

PUT_TRANSFORM_COLOR = $1E9A

;; Doubles a pattern into four: each bit into two, each row into two.
;; In: HL = the pattern, DE = where the four go
ENLARGE_PATTERN = $1EAB

ENLARGE_PATTERN_ROW = $1EB4

ENLARGE_PATTERN_LEFT = $1EBC

ENLARGE_PATTERN_RIGHT = $1EC9

;; Doubles a color generator's rows into the four generators ENLARGE makes.
;; In: HL = the color generator's eight bytes, DE = where the 32 go
ENLARGE_COLOR = $1EEA

ENLARGE_COLOR_NEXT = $1EEE

ENLARGE_COLOR_STEP = $1EFB

;; Mirrors a pattern left to right.
;; In: HL = the pattern, DE = where it goes
MIRROR_PATTERN = $1F00

MIRROR_PATTERN_ROW = $1F03

MIRROR_PATTERN_BIT = $1F06

;; Turns a pattern a quarter.
;; In: HL = the pattern, DE = where it goes
ROTATE_PATTERN = $1F12

ROTATE_PATTERN_ROW = $1F19

;; Flips a pattern top to bottom.
;; In: HL = the pattern, DE = where it goes
FLIP_PATTERN = $1F4E

FLIP_PATTERN_ROW = $1F53

;; OS7's jump table: the entries cartridges call, whose addresses stay put. The entries ending in P take their
;; parameters as a Pascal program passes them.
PLAY_SONGS = $1F61

ACTIVATEP = $1F64

PUTOBJP = $1F67

REFLECT_VERTICAL = $1F6A

REFLECT_HORIZONTAL = $1F6D

ROTATE_90 = $1F70

ENLARGE = $1F73

CONTROLLER_SCAN = $1F76

DECODER = $1F79

GAME_OPT = $1F7C

LOAD_ASCII = $1F7F

FILL_VRAM = $1F82

MODE_1 = $1F85

UPDATE_SPINNER = $1F88

INIT_TABLEP = $1F8B

GET_VRAMP = $1F8E

PUT_VRAMP = $1F91

INIT_SPR_ORDERP = $1F94

WR_SPR_NM_TBLP = $1F97

INIT_TIMERP = $1F9A

FREE_SIGNALP = $1F9D

REQUEST_SIGNALP = $1FA0

TEST_SIGNALP = $1FA3

WRITE_REGISTERP = $1FA6

WRITE_VRAMP = $1FA9

READ_VRAMP = $1FAC

INIT_WRITERP = $1FAF

SOUND_INITP = $1FB2

PLAY_ITP = $1FB5

INIT_TABLE = $1FB8

GET_VRAM = $1FBB

PUT_VRAM = $1FBE

INIT_SPR_ORDER = $1FC1

WR_SPR_NM_TBL = $1FC4

INIT_TIMER = $1FC7

FREE_SIGNAL = $1FCA

REQUEST_SIGNAL = $1FCD

TEST_SIGNAL = $1FD0

TIME_MGR = $1FD3

TURN_OFF_SOUND = $1FD6

WRITE_REGISTER = $1FD9

READ_REGISTER = $1FDC

WRITE_VRAM = $1FDF

READ_VRAM = $1FE2

INIT_WRITER = $1FE5

WRITER = $1FE8

POLLER = $1FEB

SOUND_INIT = $1FEE

PLAY_IT = $1FF1

SOUND_MAN = $1FF4

ACTIVATE = $1FF7

PUTOBJ = $1FFA

RAND_GEN = $1FFD

PTR_TO_LST_OF_SND_ADDRS = $7020

PTR_TO_S_ON_0 = $7022

PTR_TO_S_ON_1 = $7024

PTR_TO_S_ON_2 = $7026

PTR_TO_S_ON_3 = $7028

SAVE_CTRL = $702A

STACK = $73B9

PARAM_AREA = $73BA

VDP_MODE_WORD = $73C3

;; Where a cartridge keeps the status READ_REGISTER returns, as the manual asks; OS7 itself doesn't use it.
VDP_STATUS_BYTE = $73C5

DEFER_WRITES = $73C6

MUX_SPRITES = $73C7

RAND_NUM = $73C8

QUEUE_SIZE = $73CA

QUEUE_HEAD = $73CB

QUEUE_TAIL = $73CC

HEAD_ADDRESS = $73CD

TAIL_ADDRESS = $73CF

BUFFER = $73D1

TIMER_TABLE_BASE = $73D3

NEXT_TIMER_DATA = $73D5

DBNCE_BUFF = $73D7

SPIN_SW0_CT = $73EB

SPIN_SW1_CT = $73EC

S0_C0 = $73EE

S0_C1 = $73EF

S1_C0 = $73F0

S1_C1 = $73F1

;; The video display processor's five tables' addresses, a word each, in the order of INIT_TABLE's codes; the color
;; table's is COLORTABLE.
VRAM_ADDR_TABLE = $73F2

COLORTABLE = $73FA

SAVED_COUNT = $73FE

CARTRIDGE = $8000

LOCAL_SPR_TBL = $8002

SPRITE_ORDER = $8004

WORK_BUFFER = $8006

CONTROLLER_MAP = $8008

START_GAME = $800A

RST_8H_RAM = $800C

RST_10H_RAM = $800F

RST_18H_RAM = $8012

RST_20H_RAM = $8015

RST_28H_RAM = $8018

RST_30H_RAM = $801B

IRQ_INT_VECT = $801E

NMI_INT_VECT = $8021

GAME_NAME = $8024

