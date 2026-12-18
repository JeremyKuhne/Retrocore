;; COLECOVISION OPERATING SYSTEM 7 (OS7) ($0000-$1FFF)
;;
;; The ColecoVision's 8K ROM, which the Coleco Adam also has, mapped at $0000 when it plays a cartridge. At reset it
;; starts a test cartridge at once, or shows the title screen (the COLECOVISION logo and the cartridge's name) and
;; starts the cartridge's game; with no cartridge it asks for the power to be turned off first.
;;
;; Cartridges call it through the jump table at $1F61, whose addresses stay put, for the sound (songs and special
;; effects played on the SN76489A's three tones and noise), the graphics (objects shown on the TMS9918A's screen:
;; semi-mobile and mobile objects of patterns, sprites, and complex objects made of others), the video display
;; processor's tables and registers, the timers (signals counted down once a frame), the hand controllers (read,
;; decoded and debounced), random numbers and the font. The entries ending in P are the same routines for Pascal
;; programs, which pass their parameters after the call. OS7 keeps its own variables at the top of the console's
;; 1K of RAM ($7000-$73FF), and its sound variables at $7020; a cartridge's header at $8000 holds its vectors.
;;
;; The names of the jump table's entries, OS7's variables, the cartridge header's fields and the routines and
;; addresses Coleco listed are Coleco's, from the ColecoVision Programmers' Manual (CVPG): Appendix E (the jump
;; table), Appendix F (OS7's symbols), Table 10-1 (OS7's RAM) and Figure 10-3 (the cartridge's ROM map). Where a
;; routine's code has no name of Coleco's, its code is DO_ and its entry's name (DO_PLAY_SONGS); the other labels
;; are our own, named after what each routine does.
;;
;; Assembles byte-identically to the NTSC OS7 (MAME's coleco set) or, with PAL set to 1, the PAL one (its colecop
;; set's r72114a_8317.u2). The PAL chip differs in 49 bytes: AMERICA (50 frames a second), TITLE_DELAY's count, and
;; the unused gaps, which hold other bytes than the NTSC chip's $FF; each difference is an .if PAL block.
;;
;; Maintained by hand. ColecoRomSourceTests check that it assembles byte-identically to the ROMs.

.cpu Z80

.ifndef PAL
;; 1 assembles the PAL OS7, 0 (the default) the NTSC one.
PAL = 0
.endif
.assert (PAL = 0) | (PAL = 1), "PAL is 0 or 1."

; Ports.
KEYPAD_MODE = $80                   ;; any write sets the controllers to read their keypads
VDP_DATA = $BE                      ;; the video display processor's video RAM data
VDP_CONTROL = $BF                   ;; its registers and address when written, its status when read
JOYSTICK_MODE = $C0                 ;; any write sets the controllers to read their joysticks
CONTROLLER_0 = $FC                  ;; the first controller, read
CONTROLLER_1 = $FF                  ;; the second controller, read
SOUND = $FF                         ;; the SN76489A, written

; Characters of the font.
COPYRIGHT_SIGN = $1D
TRADEMARK_SIGN = $1E                ;; and $1F, its right half

; A parameter's size in a Pascal entry's parameters (see GET_PARAMETERS): its word is the value, an address.
BY_REFERENCE = $FFFE

; The top of the stack, under OS7's variables.
STACK = $73B9

; OS7's RAM, CVPG Table 10-1 and Appendix F.
PTR_TO_LST_OF_SND_ADDRS = $7020
PTR_TO_S_ON_0 = $7022
PTR_TO_S_ON_1 = $7024
PTR_TO_S_ON_2 = $7026
PTR_TO_S_ON_3 = $7028
SAVE_CTRL = $702A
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
SPIN_SW0_CT = $73EB
SPIN_SW1_CT = $73EC
S0_C0 = $73EE
S0_C1 = $73EF
S1_C0 = $73F0
S1_C1 = $73F1
DBNCE_BUFF = $73D7
;; The video display processor's five tables' addresses, a word each, in the order of INIT_TABLE's codes; the color
;; table's is COLORTABLE.
VRAM_ADDR_TABLE = $73F2
COLORTABLE = $73FA
SAVED_COUNT = $73FE

; Each controller's ten debounce bytes from DBNCE_BUFF (player 0's at $73D7, player 1's at $73E1), by Coleco's
; names for them in CVPG Table 10-1: each control's last reading (_OLD) and the value it settled on (_STATE).
FIRE_OLD = 0
FIRE_STATE = 1
JOY_OLD = 2
JOY_STATE = 3
SPIN_OLD = 4
SPIN_STATE = 5
ARM_OLD = 6
ARM_STATE = 7
KBD_OLD = 8
KBD_STATE = 9

; The cartridge's header, CVPG Figure 10-3 and Appendix F.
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

.org $0000
;; The Z80 starts here: the stack goes under OS7's RAM, and POWER_UP decides between the cartridge and the title.
RESET:
    LD SP,STACK
    JP POWER_UP
.if PAL
    .byte $11, $83 ; unused
.else
    .res 2,$FF                      ; unused
.endif
;; The restarts RST $08 to RST $30 go to the cartridge's jumps at RST_8H_RAM to RST_30H_RAM.
RST_8H:
    JP RST_8H_RAM
.if PAL
    .byte $C1, $EB, $39, $00, $94 ; unused
.else
    .res 5,$FF                      ; unused
.endif
RST_10H:
    JP RST_10H_RAM
.if PAL
    .byte $10, $EF, $39, $11, $53 ; unused
.else
    .res 5,$FF                      ; unused
.endif
RST_18H:
    JP RST_18H_RAM
.if PAL
    .byte $CC, $BF, $CE, $21, $D1 ; unused
.else
    .res 5,$FF                      ; unused
.endif
RST_20H:
    JP RST_20H_RAM
.if PAL
    .byte $E9, $EF, $BA, $84, $82 ; unused
.else
    .res 5,$FF                      ; unused
.endif
RST_28H:
    JP RST_28H_RAM
.if PAL
    .byte $20, $FE, $AE, $B1, $D1 ; unused
.else
    .res 5,$FF                      ; unused
.endif
RST_30H:
    JP RST_30H_RAM
.if PAL
    .byte $56, $BA, $76, $80, $F3 ; unused
.else
    .res 5,$FF                      ; unused
.endif
;; The maskable interrupt (mode 1) goes to the cartridge's IRQ_INT_VECT.
IRQ:
    JP IRQ_INT_VECT
;; RAND_GEN's code: steps RAND_NUM, a 16-bit shift register whose new bit 0 is bit 15 XOR bit 8 of the old.
;; Out: A = the low byte of the new RAND_NUM, HL = RAND_NUM
DO_RAND_GEN:
    LD HL,[RAND_NUM]
    BIT 7,H
    JR Z,RAND_GEN_BIT_15_CLEAR
    BIT 0,H
    JR Z,RAND_GEN_FEEDBACK_1
    JR RAND_GEN_FEEDBACK_0
RAND_GEN_BIT_15_CLEAR:
    BIT 0,H
    JR Z,RAND_GEN_FEEDBACK_0
RAND_GEN_FEEDBACK_1:
    SCF
    JR RAND_GEN_SHIFT
RAND_GEN_FEEDBACK_0:
    OR A
RAND_GEN_SHIFT:
    RL L
    RL H
    LD [RAND_NUM],HL
    LD A,L
    RET
.if PAL
    .byte $4C, $20, $B8, $FF, $D5, $2C, $18, $81, $D6, $49, $39, $FE, $F0 ; unused
.else
    .res 13,$FF                      ; unused
.endif
;; The video display processor's interrupt, the Z80's NMI, goes to the cartridge's NMI_INT_VECT.
NMI:
    JP NMI_INT_VECT
;; 60 for the NTSC OS7 (50 in the PAL one), the frames in a second.
AMERICA:
.if PAL
    .byte 50
.else
    .byte 60
.endif
;; The address of the letter A's pattern in the font, for a cartridge's own copies of letters.
ASCII_TABLE:
    .word FONT_LETTERS
;; The address of the digit 0's pattern in the font.
NUMBER_TABLE:
    .word FONT_DIGITS
;; After a reset: a test cartridge (its first bytes $55, $AA) starts at once at START_GAME. Otherwise OS7 turns the
;; sound off, seeds RAND_NUM, clears the controllers' state, DEFER_WRITES and MUX_SPRITES and shows the title screen,
;; which starts a cartridge whose first bytes are $AA, $55.
POWER_UP:
    LD HL,[CARTRIDGE]
    LD A,L
    CP $55
    JP NZ,POWER_UP_TITLE
    LD A,H
    CP $AA
    JP NZ,POWER_UP_TITLE
    LD HL,[START_GAME]
    JP [HL]
POWER_UP_TITLE:
    CALL TURN_OFF_SOUND
    LD HL,$0033
    LD [RAND_NUM],HL
    CALL CONTROLLER_INIT
    LD A,$00
    LD [DEFER_WRITES],A
    LD [MUX_SPRITES],A
    JP TITLE_SCREEN
;; Copies a Pascal program's parameters into PARAM_AREA (or wherever DE points), for the jump table's P entries.
;; The Pascal program calls the P entry with its parameters as words after the CALL; GET_PARAMETERS sets the
;; return address past them. The descriptor at BC is a word giving the number of parameters, then a word for each:
;; its size in bytes, whose bytes are copied from the address the parameter's word gives, or a negative size, for a
;; parameter whose word is itself the value (an address) and is stored as it is. A parameter word of 0 is followed
;; by the address of a word that holds the parameter's address.
;; In: BC = the descriptor, DE = where the parameters go, the stack as the P entry was called
;; Out: DE = past the stored parameters
GET_PARAMETERS:
    POP HL
    EX [SP],HL
    PUSH HL
    LD A,[BC]
    LD L,A
    INC BC
    LD A,[BC]
    INC BC
    LD H,A
    EX [SP],HL
    PUSH DE
GET_PARAMETERS_NEXT:
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    PUSH HL
    LD A,E
    OR D
    JP NZ,GET_PARAMETERS_SIZE
    POP HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    PUSH HL
    EX DE,HL
    LD E,[HL]
    INC HL
    LD D,[HL]
GET_PARAMETERS_SIZE:
    INC BC
    LD A,[BC]
    RLCA
    JP NC,GET_PARAMETERS_COPY
    INC BC
    POP HL
    EX [SP],HL
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
GET_PARAMETERS_COUNT:
    POP DE
    EX [SP],HL
    DEC HL
    XOR A
    CP H
    JP NZ,GET_PARAMETERS_MORE
    CP L
    JP Z,GET_PARAMETERS_DONE
GET_PARAMETERS_MORE:
    EX [SP],HL
    PUSH HL
    EX DE,HL
    JP GET_PARAMETERS_NEXT
GET_PARAMETERS_DONE:
    POP HL
    EX DE,HL
    EX [SP],HL
    JP [HL]
GET_PARAMETERS_COPY:
    POP HL
    EX [SP],HL
    PUSH HL
    RRCA
    LD H,A
    DEC BC
    LD A,[BC]
    LD L,A
    EX [SP],HL
    INC BC
    INC BC
GET_PARAMETERS_BYTE:
    LD A,[DE]
    LD [HL],A
    INC HL
    INC DE
    EX [SP],HL
    DEC HL
    XOR A
    CP L
    JP NZ,GET_PARAMETERS_BYTES_LEFT
    CP H
    JP Z,GET_PARAMETERS_COPIED
GET_PARAMETERS_BYTES_LEFT:
    EX [SP],HL
    JP GET_PARAMETERS_BYTE
GET_PARAMETERS_COPIED:
    POP HL
    JP GET_PARAMETERS_COUNT
;; Steps a note's frequency sweep, for the sound area at IX: counts down the steps' timer and, when it runs out,
;; adds the step to the frequency and counts down the steps left.
;; In: IX = the sound area
;; Out: zero = set when the note is over (no steps left, or no sweep and its time ran out)
FREQ_SWEEP:
    LD A,[IX+$07]
    CP $00
    JR NZ,FREQ_SWEEP_STEP
    LD A,[IX+$05]
    DEC A
    RET Z
    LD [IX+$05],A
    RET
FREQ_SWEEP_STEP:
    PUSH IX
    POP HL
    LD E,$06
    LD D,$00
    ADD HL,DE
    CALL DECLSN
    JR NZ,FREQ_SWEEP_DONE
    CALL MSNTOLSN
    DEC HL
    LD A,[HL]
    DEC A
    RET Z
    LD [HL],A
    DEC HL
    DEC HL
    LD A,[IX+$07]
    CALL ADD816
    INC HL
    RES 2,[HL]
    OR $FF
FREQ_SWEEP_DONE:
    RET
;; Steps a note's attenuation sweep, for the sound area at IX: when the steps' timer runs out, adds the step to the
;; attenuation and counts down the steps left.
;; In: IX = the sound area
;; Out: zero = set when the sweep is over
ATN_SWEEP:
    LD A,[IX+$08]
    CP $00
    RET Z
    PUSH IX
    POP HL
    LD D,$00
    LD E,$09
    ADD HL,DE
    CALL DECLSN
    JR NZ,ATN_SWEEP_DONE
    CALL MSNTOLSN
    DEC HL
    CALL DECLSN
    JR Z,ATN_SWEEP_OVER
    LD A,[HL]
    AND $F0
    LD E,A
    DEC HL
    DEC HL
    DEC HL
    DEC HL
    LD A,[HL]
    AND $F0
    ADD A,E
    LD E,A
    LD A,[HL]
    AND $0F
    OR E
    LD [HL],A
    OR $FF
    JR ATN_SWEEP_DONE
ATN_SWEEP_OVER:
    LD [HL],$00
ATN_SWEEP_DONE:
    RET
;; Sends a sound area's byte 4 to the sound chip with C's command bits: its high nibble, the attenuation, when bit 4
;; of C is set, as the attenuation commands have it, or its low nibble, the noise's control, when it is clear.
;; In: IX = the sound area, C = the command bits
OUT_ATTENUATION:
    LD A,[IX+$04]
    BIT 4,C
    JR Z,OUT_ATTENUATION_NIBBLE
    RRCA
    RRCA
    RRCA
    RRCA
OUT_ATTENUATION_NIBBLE:
    AND $0F
    OR C
    OUT [SOUND],A
    RET
;; Sends a sound area's 10-bit frequency to the sound chip: the low 4 bits with D's register bits, then the high 6.
;; In: IX = the sound area, D = the register's command bits
OUT_FREQUENCY:
    LD A,[IX+$03]
    AND $0F
    OR D
    OUT [SOUND],A
    LD A,[IX+$03]
    AND $F0
    LD D,A
    LD A,[IX+$04]
    AND $0F
    OR D
    RRCA
    RRCA
    RRCA
    RRCA
    OUT [SOUND],A
    RET
;; Decrements the low nibble of the byte at HL, keeping the high nibble.
;; In: HL = the byte
;; Out: zero = set when the nibble was 1 (it is now 0); carry = set when it was 0
DECLSN:
    LD A,$00
    RRD
    SUB $01
    PUSH AF
    RLD
    POP AF
    RET
;; Decrements the high nibble of the byte at HL, keeping the low nibble.
;; In: HL = the byte
;; Out: zero = set when the nibble was 1; carry = set when it was 0
DECMSN:
    LD A,$00
    RLD
    SUB $01
    PUSH AF
    RRD
    POP AF
    RET
;; Copies the high nibble of the byte at HL into its low nibble (reloading a sweep's timer).
;; In: HL = the byte
MSNTOLSN:
    LD A,[HL]
    AND $F0
    LD B,A
    RRCA
    RRCA
    RRCA
    RRCA
    OR B
    LD [HL],A
    RET
;; Adds the signed byte in A to the 16-bit word at HL.
;; In: A = the signed byte, HL = the word
;; Out: HL = unchanged
ADD816:
    LD B,$00
    BIT 7,A
    JR Z,ADD816_ADD
    LD B,$FF
ADD816_ADD:
    ADD A,[HL]
    LD [HL],A
    INC HL
    LD A,[HL]
    ADC A,B
    LD [HL],A
    DEC HL
    RET
;; Finds a song's sound area: the list at PTR_TO_LST_OF_SND_ADDRS gives each song's area.
;; In: B = the song's number, from 1
;; Out: IX = its area, HL = the high byte of its entry's area word (its notes' address is the word before)
AREA_OF_SONG:
    LD HL,[PTR_TO_LST_OF_SND_ADDRS]
    DEC HL
    DEC HL
    LD C,B
    LD B,$00
    RLC C
    RLC C
    ADD HL,BC
    LD E,[HL]
    INC HL
    LD D,[HL]
    PUSH DE
    POP IX
    RET
;; Ends a special effect: stores the effect's next note address and gives the area back its song number.
;; In: IX = the sound area, HL = the next note's address, DE = the song number's byte
LEAVE_EFFECT:
    LD [IX+$01],L
    LD [IX+$02],H
    LD A,[DE]
    AND $3F
    LD B,A
    LD A,[IX+$00]
    AND $C0
    OR B
    LD [IX+$00],A
    RET
;; Says whether a sound area is playing a special effect (song number $3E), and where its routine is.
;; In: IX = the sound area
;; Out: A = $FF for an inactive area, $3E for an effect (with HL = its routine), else its song number bits
AREA_EFFECT:
    LD A,[IX+$00]
    CP $FF
    RET Z
    AND $3F
    CP $3E
    RET NZ
    PUSH IX
    POP HL
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    RET
;; SOUND_INITP's parameters: the number of areas (a byte) and the list of songs' addresses (a word).
SOUND_INIT_PARAMETERS:
    .word 2, 1, 2
;; SOUND_INITP's code: SOUND_INIT for a Pascal program.
DO_SOUND_INITP:
    LD BC,SOUND_INIT_PARAMETERS
    LD DE,PARAM_AREA
    CALL GET_PARAMETERS
    LD A,[PARAM_AREA]
    LD B,A
    LD HL,[PARAM_AREA + 1]
;; SOUND_INIT's code: keeps the list of songs at HL, marks the B sound areas the list's first entry points at as
;; inactive ($FF) with an end mark (0) after them, points every channel at INACTIVE_AREA, and turns the sound off.
;; In: B = the number of sound areas, HL = the list of songs (each a word: the song's notes, then its area)
DO_SOUND_INIT:
    LD [PTR_TO_LST_OF_SND_ADDRS],HL
    INC HL
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    LD E,$0A
    LD D,$00
SOUND_INIT_CLEAR_AREAS:
    LD [HL],$FF
    ADD HL,DE
    DJNZ SOUND_INIT_CLEAR_AREAS
    LD [HL],$00
    LD HL,INACTIVE_AREA
    LD [PTR_TO_S_ON_0],HL
    LD [PTR_TO_S_ON_1],HL
    LD [PTR_TO_S_ON_2],HL
    LD [PTR_TO_S_ON_3],HL
    LD A,$FF
    LD [SAVE_CTRL],A
;; TURN_OFF_SOUND's code: sets all four of the sound chip's channels to silence.
DO_TURN_OFF_SOUND:
    LD A,$9F
    OUT [SOUND],A
    LD A,$BF
    OUT [SOUND],A
    LD A,$DF
    OUT [SOUND],A
    LD A,$FF
    OUT [SOUND],A
    RET
;; A sound area that is always inactive, which a silent channel points at: its one byte, $FF, marks it inactive.
;; The bytes after it are PLAY_ITP's parameters, never read as the area.
INACTIVE_AREA:
    .byte $FF
;; PLAY_ITP's parameters: the song's number (a byte).
PLAY_IT_PARAMETERS:
    .word 1, 1
;; PLAY_ITP's code: PLAY_IT for a Pascal program.
DO_PLAY_ITP:
    LD BC,PLAY_IT_PARAMETERS
    LD DE,PARAM_AREA
    CALL GET_PARAMETERS
    LD A,[PARAM_AREA]
    LD B,A
;; PLAY_IT's code: starts song B in its area, unless it is already playing there.
;; In: B = the song's number
DO_PLAY_IT:
    PUSH BC
    CALL AREA_OF_SONG
    LD A,[IX+$00]
    AND $3F
    POP BC
    CP B
    RET Z
    LD [IX+$00],B
    DEC HL
    DEC HL
    LD D,[HL]
    DEC HL
    LD E,[HL]
    LD [IX+$01],E
    LD [IX+$02],D
    CALL NEXT_NOTE
    CALL UPDATE_CHANNELS
    RET
;; SOUND_MAN's code: steps every sound area's note: its sweeps, its time, and the next note when it ends.
DO_SOUND_MAN:
    LD B,$01
    CALL AREA_OF_SONG
SOUND_MAN_NEXT:
    LD A,$00
    CP [IX+$00]
    RET Z
    CALL PROCESS_AREA
    LD E,$0A
    LD D,$00
    ADD IX,DE
    JR SOUND_MAN_NEXT
;; Points each channel's PTR_TO_S_ON_ word at the area playing on it (the area's channel bits pick it), or at
;; INACTIVE_AREA.
UPDATE_CHANNELS:
    PUSH IX
    LD HL,INACTIVE_AREA
    LD [PTR_TO_S_ON_0],HL
    LD [PTR_TO_S_ON_1],HL
    LD [PTR_TO_S_ON_2],HL
    LD [PTR_TO_S_ON_3],HL
    LD B,$01
    CALL AREA_OF_SONG
UPDATE_CHANNELS_NEXT:
    LD A,[IX+$00]
    CP $00
    JR Z,UPDATE_CHANNELS_DONE
    CP $FF
    JR Z,UPDATE_CHANNELS_SKIP
    LD A,[IX+$00]
    AND $C0
    RLCA
    RLCA
    RLCA
    LD E,A
    LD D,$00
    LD HL,PTR_TO_S_ON_0
    ADD HL,DE
    PUSH IX
    POP DE
    LD [HL],E
    INC HL
    LD [HL],D
UPDATE_CHANNELS_SKIP:
    LD E,$0A
    LD D,$00
    ADD IX,DE
    JR UPDATE_CHANNELS_NEXT
UPDATE_CHANNELS_DONE:
    POP IX
    RET
;; Steps one sound area, for SOUND_MAN: runs a special effect's routine, or steps the note's sweeps and, when the
;; note is over, loads the next.
;; In: IX = the sound area
PROCESS_AREA:
    CALL AREA_EFFECT
    CP $FF
    RET Z
    CP $3E
    JR NZ,PROCESS_AREA_SWEEP
    LD E,$07
    LD D,$00
    ADD HL,DE
    JP [HL]
PROCESS_AREA_SWEEP:
    CALL ATN_SWEEP
    CALL FREQ_SWEEP
    JR NZ,PROCESS_AREA_DONE
;; Ends the note in the sound area at IX and loads the next, updating the channels if the area's header byte
;; changed (as when the song ended).
EFXOVER:
    LD A,[IX+$00]
    PUSH AF
    CALL NEXT_NOTE
    POP BC
    LD A,[IX+$00]
    CP B
    JR Z,PROCESS_AREA_DONE
    CALL UPDATE_CHANNELS
PROCESS_AREA_DONE:
    RET
;; PLAY_SONGS's code: sends each channel's note (from the areas the PTR_TO_S_ON_ words point at) to the sound chip:
;; the three tones' frequencies and attenuations, and the noise's attenuation, and its control when it changed
;; (SAVE_CTRL keeps the last).
DO_PLAY_SONGS:
    LD A,$9F
    LD C,$90
    LD D,$80
    LD IX,[PTR_TO_S_ON_1]
    CALL OUT_TONE
    LD A,$BF
    LD C,$B0
    LD D,$A0
    LD IX,[PTR_TO_S_ON_2]
    CALL OUT_TONE
    LD A,$DF
    LD C,$D0
    LD D,$C0
    LD IX,[PTR_TO_S_ON_3]
    CALL OUT_TONE
    LD A,$FF
    LD C,$F0
    LD IX,[PTR_TO_S_ON_0]
    LD E,[IX+$00]
    INC E
    JR NZ,PLAY_SONGS_NOISE
    OUT [SOUND],A
    JR PLAY_SONGS_DONE
PLAY_SONGS_NOISE:
    CALL OUT_ATTENUATION
    LD A,[IX+$04]
    AND $0F
    LD HL,SAVE_CTRL
    CP [HL]
    JR Z,PLAY_SONGS_DONE
    LD [HL],A
    LD C,$E0
    CALL OUT_ATTENUATION
PLAY_SONGS_DONE:
    RET
;; Sends one tone channel's note, or silence for an inactive area.
;; In: IX = the area, A = the channel's silence command, C = its attenuation bits, D = its frequency bits
OUT_TONE:
    LD E,[IX+$00]
    INC E
    JR NZ,OUT_TONE_ON
    OUT [SOUND],A
    JR OUT_TONE_DONE
OUT_TONE_ON:
    CALL OUT_ATTENUATION
    CALL OUT_FREQUENCY
OUT_TONE_DONE:
    RET
;; Loads the next note of the song in the sound area at IX: a rest, the song's end (which may repeat it), a special
;; effect, or a note of one of four types, copying its frequency, attenuation, duration and sweeps into the area.
;; In: IX = the sound area
NEXT_NOTE:
    LD A,[IX+$00]
    AND $3F
    PUSH AF
    LD [IX+$00],$FF
    LD L,[IX+$01]
    LD H,[IX+$02]
    LD A,[HL]
    LD B,A
    BIT 5,A
    JR Z,NEXT_NOTE_NOT_REST
    PUSH BC
    AND $1F
    INC HL
    LD [IX+$01],L
    LD [IX+$02],H
    LD [IX+$04],$F0
    LD [IX+$05],A
    LD [IX+$07],$00
    LD [IX+$08],$00
    JP NEXT_NOTE_SET_HEADER
NEXT_NOTE_NOT_REST:
    BIT 4,A
    JR Z,NEXT_NOTE_NOT_REPEAT
    BIT 3,A
    JR Z,NEXT_NOTE_END
    POP BC
    CALL DO_PLAY_IT
    RET
NEXT_NOTE_END:
    LD A,$FF
    PUSH AF
    JP NEXT_NOTE_SET_HEADER
NEXT_NOTE_NOT_REPEAT:
    AND $3C
    CP $04
    JR NZ,NEXT_NOTE_TYPE
    POP IY
    PUSH IY
    PUSH BC
    INC HL
    LD E,[HL]
    LD [IX+$01],E
    INC HL
    LD D,[HL]
    LD [IX+$02],D
    INC HL
    PUSH IY
    POP AF
    PUSH DE
    POP IY
    LD DE,NEXT_NOTE_EFFECT_RETURN
    PUSH DE
    JP [IY]
NEXT_NOTE_EFFECT_RETURN:
    LD D,$00
    LD E,$07
    ADD IY,DE
    LD DE,NEXT_NOTE_SET_HEADER
    PUSH DE
    JP [IY]
NEXT_NOTE_TYPE:
    PUSH BC
    LD A,B
    AND $03
    CP $00
    JR NZ,NEXT_NOTE_NOT_TYPE_0
    INC HL
    INC HL
    INC HL
    INC HL
    LD [IX+$01],L
    LD [IX+$02],H
    DEC HL
    LD DE,$0005
    CALL AREA_PLUS_DE
    LD BC,$0003
    LDDR
    LD [IX+$07],$00
    LD [IX+$08],$00
    JR NEXT_NOTE_SET_HEADER
NEXT_NOTE_NOT_TYPE_0:
    CP $01
    JR NZ,NEXT_NOTE_NOT_TYPE_1
    LD E,$06
    LD D,$00
    ADD HL,DE
    LD [IX+$01],L
    LD [IX+$02],H
    DEC HL
    INC E
    CALL AREA_PLUS_DE
    LD BC,$0005
    LDDR
    LD [IX+$08],$00
    JR NEXT_NOTE_SET_HEADER
NEXT_NOTE_NOT_TYPE_1:
    CP $02
    JR NZ,NEXT_NOTE_TYPE_3
    LD E,$06
    LD D,$00
    ADD HL,DE
    POP AF
    PUSH AF
    AND $C0
    JR NZ,NEXT_NOTE_TYPE_2
    DEC HL
NEXT_NOTE_TYPE_2:
    LD [IX+$01],L
    LD [IX+$02],H
    DEC HL
    LD E,$09
    CALL AREA_PLUS_DE
    LD BC,$0002
    LDDR
    LD A,$00
    LD [DE],A
    DEC DE
    DEC DE
    LD C,$03
    LDDR
    JR NEXT_NOTE_SET_HEADER
NEXT_NOTE_TYPE_3:
    LD E,$08
    LD D,$00
    ADD HL,DE
    LD [IX+$01],L
    LD [IX+$02],H
    DEC HL
    PUSH IX
    POP IY
    LD E,$09
    ADD IY,DE
    PUSH IY
    POP DE
    LD BC,$0007
    LDDR
NEXT_NOTE_SET_HEADER:
    PUSH IX
    POP HL
    POP AF
    POP BC
    CP $FF
    RET Z
    LD D,A
    AND $3F
    CP $04
    JR NZ,NEXT_NOTE_STORE_HEADER
    LD B,$3E
NEXT_NOTE_STORE_HEADER:
    LD A,D
    AND $C0
    OR B
    LD [HL],A
    RET
;; Adds DE to IX.
;; In: IX, DE
;; Out: DE = IX + DE
AREA_PLUS_DE:
    PUSH IX
    POP IY
    ADD IY,DE
    PUSH IY
    POP DE
    RET
;; ACTIVATEP's parameters: the object (by reference) and whether to move its generators (a byte).
ACTIVATE_PARAMETERS:
    .word 2, BY_REFERENCE, 1
;; ACTIVATEP's code: ACTIVATE for a Pascal program, with carry set from its second parameter.
DO_ACTIVATEP:
    LD BC,ACTIVATE_PARAMETERS
    LD DE,PARAM_AREA
    CALL GET_PARAMETERS
    LD HL,[PARAM_AREA]
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    LD A,[PARAM_AREA + 2]
    CP $00
    JR Z,ACTIVATEP_NO_GENERATORS
    SCF
    JR DO_ACTIVATE
ACTIVATEP_NO_GENERATORS:
    OR A
;; ACTIVATE's code: readies an object to be shown: clears its status's frame and its saved screen, and with carry
;; set moves its pattern and color generators into video RAM. A complex object activates each of its parts.
;; In: HL = the object's high level definition, carry = set to move the generators
DO_ACTIVATE:
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LD C,[HL]
    INC HL
    LD B,[HL]
    INC HL
    LD A,$00
    LD [BC],A
    LD A,[DE]
    PUSH AF
    AND $0F
    JP Z,ACTIVATE_SEMI_MOBILE
    DEC A
    JP Z,ACTIVATE_MOBILE
    DEC A
    JP Z,ACTIVATE_SPRITE
    DEC A
    JP Z,ACTIVATE_SPRITE
    DEC A
    JR Z,ACTIVATE_COMPLEX
    POP AF
    RET
ACTIVATE_COMPLEX:
    LD A,[DE]
    RRA
    RRA
    RRA
    RRA
    AND $0F
    LD B,A
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    OR A
    JR Z,ACTIVATE_COMPLEX_DONE
ACTIVATE_COMPLEX_NEXT:
    POP AF
    PUSH AF
    PUSH HL
    PUSH BC
    EX DE,HL
    CALL DO_ACTIVATE
    POP BC
    POP HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    DJNZ ACTIVATE_COMPLEX_NEXT
ACTIVATE_COMPLEX_DONE:
    POP AF
    RET
;; Activates a semi-mobile object: marks its saved screen empty and, with carry set, moves its generators to the
;; thirds of the pattern tables its type picks (graphics mode II) or to the tables (graphics mode I).
ACTIVATE_SEMI_MOBILE:
    CALL INIT_OLD_SCREEN
    LD A,[DE]
    LD L,A
    INC DE
    LD A,[DE]
    ADD A,L
    LD [IY+$05],A
    LD H,$00
    POP AF
    JR NC,ACTIVATE_SEMI_MOBILE_DONE
    PUSH AF
    LD A,[VDP_MODE_WORD]
    BIT 1,A
    JR Z,ACTIVATE_MODE_1
    EX DE,HL
    LD B,H
    LD C,L
    LD L,[HL]
    LD H,$00
    PUSH HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    PUSH HL
    INC BC
    LD A,[BC]
    LD L,A
    INC BC
    LD A,[BC]
    LD H,A
    POP BC
    POP IY
    POP AF
    BIT 7,A
    JR Z,ACTIVATE_SEMI_MOBILE_MIDDLE
    CALL MOVE_GENERATORS
ACTIVATE_SEMI_MOBILE_MIDDLE:
    CALL NEXT_THIRD
    BIT 6,A
    JR Z,ACTIVATE_SEMI_MOBILE_LOWER
    CALL MOVE_GENERATORS
ACTIVATE_SEMI_MOBILE_LOWER:
    CALL NEXT_THIRD
    BIT 5,A
    JR Z,ACTIVATE_SEMI_MOBILE_DONE
    CALL MOVE_GENERATORS
ACTIVATE_SEMI_MOBILE_DONE:
    RET
;; Moves a semi-mobile object's generators in graphics mode I: the patterns, then the color bytes for the groups of
;; eight patterns they fall in.
ACTIVATE_MODE_1:
    EX DE,HL
    LD C,[HL]
    LD B,$00
    PUSH BC
    POP IY
    INC HL
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    PUSH HL
    PUSH BC
    PUSH DE
    PUSH IY
    LD A,$03
    CALL DO_PUT_VRAM
    POP BC
    POP HL
    LD E,L
    LD D,H
    ADD HL,BC
    DEC HL
    SRL H
    RR L
    SRL H
    RR L
    SRL H
    RR L
    SRA E
    SRA E
    SRA E
    OR A
    SBC HL,DE
    INC HL
    PUSH HL
    POP IY
    POP HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    POP BC
    ADD HL,BC
    LD A,$04
    CALL DO_PUT_VRAM
    POP AF
    RET
;; Marks an object's saved screen empty (its first byte $80), in RAM or in video RAM (an address below $7000).
;; In: HL = the object's definition, past its graphics and status pointers (at its saved screen's pointer);
;; BC = the status area; DE = the graphics
;; Out: IY = BC, DE = the graphics' second byte
INIT_OLD_SCREEN:
    PUSH BC
    POP IY
    PUSH DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    BIT 7,D
    JR NZ,INIT_OLD_SCREEN_DONE
    LD A,D
    CP $70
    JR C,INIT_OLD_SCREEN_VRAM
    LD A,$80
    LD [DE],A
    JR INIT_OLD_SCREEN_DONE
;; The $80 INIT_OLD_SCREEN writes into video RAM.
NO_SAVED_SCREEN:
    .byte $80
INIT_OLD_SCREEN_VRAM:
    LD HL,NO_SAVED_SCREEN
    LD BC,$0001
    CALL DO_WRITE_VRAM
INIT_OLD_SCREEN_DONE:
    POP DE
    INC DE
    RET
;; Moves an object's pattern generators and their color generators (eight bytes each, or one byte each, repeated
;; eight times, when bit 4 of A is set) into one third of the tables.
MOVE_GENERATORS:
    PUSH AF
    PUSH BC
    PUSH IY
    PUSH DE
    PUSH HL
    LD A,$03
    CALL DO_PUT_VRAM
    POP HL
    POP DE
    POP IY
    POP BC
    POP AF
    PUSH AF
    PUSH BC
    PUSH IY
    PUSH DE
    PUSH HL
    BIT 4,A
    JR NZ,MOVE_GENERATORS_ONE_COLOR
    ADD HL,BC
    LD A,$04
    CALL DO_PUT_VRAM
MOVE_GENERATORS_DONE:
    POP HL
    POP DE
    POP IY
    POP BC
    POP AF
    RET
MOVE_GENERATORS_ONE_COLOR:
    ADD HL,BC
    LD C,L
    LD B,H
    PUSH IY
    POP HL
MOVE_GENERATORS_NEXT:
    PUSH HL
    LD A,[BC]
    PUSH BC
    LD BC,$0008
    LD HL,[WORK_BUFFER]
    ADD HL,BC
    LD B,$08
MOVE_GENERATORS_FILL:
    DEC HL
    LD [HL],A
    DJNZ MOVE_GENERATORS_FILL
    PUSH DE
    LD IY,$0001
    LD A,$04
    CALL DO_PUT_VRAM
    POP DE
    POP BC
    INC DE
    INC BC
    POP HL
    DEC HL
    LD A,H
    OR L
    JR NZ,MOVE_GENERATORS_NEXT
    JR MOVE_GENERATORS_DONE
;; Steps DE to the next third of the pattern tables (256 names).
NEXT_THIRD:
    PUSH BC
    LD BC,$0100
    EX DE,HL
    ADD HL,BC
    EX DE,HL
    POP BC
    RET
;; Activates a mobile object: marks its saved screen empty and copies its graphics' bytes 2 and 3 (counting from
;; 0) into its status's bytes 5 and 6.
ACTIVATE_MOBILE:
    CALL INIT_OLD_SCREEN
    INC DE
    LD A,[DE]
    LD [IY+$05],A
    INC DE
    LD A,[DE]
    LD [IY+$06],A
    POP AF
    RET
;; Activates a sprite: stores its first generator's name plus its generator count in its status's sixth byte and,
;; with carry set, moves its generators to the sprite generator table.
ACTIVATE_SPRITE:
    INC BC
    INC BC
    INC BC
    INC BC
    INC BC
    EX DE,HL
    INC HL
    LD A,[HL]
    LD E,A
    LD D,$00
    PUSH DE
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    ADD A,[HL]
    LD [BC],A
    LD C,[HL]
    LD B,$00
    PUSH BC
    POP IY
    EX DE,HL
    POP DE
    POP AF
    RET NC
    LD A,$01
    CALL DO_PUT_VRAM
    RET
;; Adds a PUTOBJ to the write queue while DEFER_WRITES is set: the object's address and B, at HEAD_ADDRESS,
;; which steps on, back to BUFFER after QUEUE_SIZE entries.
;; In: IX = the object, B = PUTOBJ's B
QUEUE_PUTOBJ:
    PUSH IX
    LD HL,[HEAD_ADDRESS]
    POP DE
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    LD [HL],B
    INC HL
    EX DE,HL
    LD A,[QUEUE_HEAD]
    INC A
    LD HL,QUEUE_SIZE
    CP [HL]
    JR NZ,QUEUE_PUTOBJ_STEP
    LD A,$00
    LD [QUEUE_HEAD],A
    LD HL,[BUFFER]
    LD [HEAD_ADDRESS],HL
    JR QUEUE_PUTOBJ_DONE
QUEUE_PUTOBJ_STEP:
    LD [QUEUE_HEAD],A
    LD [HEAD_ADDRESS],DE
QUEUE_PUTOBJ_DONE:
    RET
;; INIT_WRITERP's parameters: the queue's size in entries (a byte) and its buffer (a word, by reference).
INIT_WRITER_PARAMETERS:
    .word 2, 1, BY_REFERENCE
;; INIT_WRITERP's code: INIT_WRITER for a Pascal program.
DO_INIT_WRITERP:
    LD BC,INIT_WRITER_PARAMETERS
    LD DE,PARAM_AREA
    CALL GET_PARAMETERS
    LD A,[PARAM_AREA]
    LD HL,[PARAM_AREA + 1]
;; INIT_WRITER's code: sets up the write queue: QUEUE_SIZE entries of three bytes at HL, empty.
;; In: A = the number of entries, HL = the buffer
DO_INIT_WRITER:
    LD [QUEUE_SIZE],A
    LD A,$00
    LD [QUEUE_HEAD],A
    LD [QUEUE_TAIL],A
    LD [BUFFER],HL
    LD [HEAD_ADDRESS],HL
    LD [TAIL_ADDRESS],HL
    RET
;; WRITER's code: does each PUTOBJ the write queue holds, oldest first, with DEFER_WRITES off meanwhile.
DO_WRITER:
    LD A,[DEFER_WRITES]
    PUSH AF
    LD A,$00
    LD [DEFER_WRITES],A
WRITER_NEXT:
    LD A,[QUEUE_TAIL]
    LD HL,QUEUE_HEAD
    CP [HL]
    JR Z,WRITER_DONE
    LD HL,[TAIL_ADDRESS]
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LD B,[HL]
    INC HL
    PUSH DE
    POP IX
    PUSH HL
    CALL PUT_OBJECT
    LD A,[QUEUE_TAIL]
    INC A
    LD HL,QUEUE_SIZE
    CP [HL]
    JR NZ,WRITER_STEP
    LD A,$00
    LD [QUEUE_TAIL],A
    LD HL,[BUFFER]
    LD [TAIL_ADDRESS],HL
    POP HL
    JR WRITER_LOOP
WRITER_STEP:
    LD [QUEUE_TAIL],A
    POP HL
    LD [TAIL_ADDRESS],HL
WRITER_LOOP:
    JR WRITER_NEXT
WRITER_DONE:
    POP AF
    LD [DEFER_WRITES],A
    RET
;; PUTOBJP's parameters: the object's address (a word) and PUTOBJ's B (a byte).
PUTOBJ_PARAMETERS:
    .word 2, 2, 1
;; PUTOBJP's code: PUTOBJ for a Pascal program.
DO_PUTOBJP:
    LD BC,PUTOBJ_PARAMETERS
    LD DE,PARAM_AREA
    CALL GET_PARAMETERS
    LD IX,[PARAM_AREA]
    LD A,[PARAM_AREA + 2]
    LD B,A
;; PUTOBJ's code: shows an object at its status's place and frame, or queues it while DEFER_WRITES is set.
;; In: IX = the object's high level definition, B = for a mobile object, how it goes over the background: bit 0 set
;; for its bits to replace the background's rather than OR with them, bit 1 set for its color to replace both of the
;; background's colors rather than only color 1; a complex object passes B on to its parts
DO_PUTOBJ:
    LD A,[DEFER_WRITES]
    CP $01
    JR NZ,PUT_OBJECT
    CALL QUEUE_PUTOBJ
    RET
;; Shows an object now, by its graphics' type: semi-mobile, mobile, sprite (8 or 32 pixels off the edges) or
;; complex.
;; In: IX = the object's high level definition, B = as PUTOBJ takes it
PUT_OBJECT:
    LD H,[IX+$01]
    LD L,[IX+$00]
    LD A,[HL]
    LD C,A
    AND $0F
    JP Z,PUT_SEMI_MOBILE
    DEC A
    JP Z,PUT_MOBILE
    DEC A
    JP Z,PUT_SPRITE_8
    DEC A
    JP Z,PUT_SPRITE_32
    JP PUT_COMPLEX
;; Shows a semi-mobile object: its frame's names at the pattern position its status's pixel position falls in,
;; clipped to the screen. With a saved screen (its address below $8000), it first puts back the names the object
;; covered last time, then saves those it will cover now; with a saved screen at $7000-$70FF, those go to
;; WORK_BUFFER instead.
PUT_SEMI_MOBILE:
    LD D,[IX+$03]
    LD E,[IX+$02]
    PUSH DE
    POP IY
    LD D,[IY+$02]
    LD E,[IY+$01]
    CALL PIXELS_TO_PATTERNS
    LD C,E
    LD D,[IY+$04]
    LD E,[IY+$03]
    CALL PIXELS_TO_PATTERNS
    LD B,E
    LD E,[IY+$00]
    LD D,$00
    ADD HL,DE
    ADD HL,DE
    LD E,$05
    ADD HL,DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    PUSH BC
    POP DE
    LD C,[HL]
    INC HL
    LD B,[HL]
    INC HL
    LD A,[IX+$05]
    BIT 7,A
    JR Z,PUT_SEMI_MOBILE_SAVE
    CALL PUT_FRAME
    RET
PUT_SEMI_MOBILE_SAVE:
    PUSH BC
    PUSH DE
    PUSH HL
    CP $70
    JR Z,PUT_SEMI_MOBILE_IN_RAM
    JR C,PUT_SEMI_MOBILE_IN_VRAM
PUT_SEMI_MOBILE_IN_RAM:
    LD H,A
    LD L,[IX+$04]
    LD A,[HL]
    JR PUT_SEMI_MOBILE_RESTORE
PUT_SEMI_MOBILE_IN_VRAM:
    LD HL,[WORK_BUFFER]
    LD D,[IX+$05]
    LD E,[IX+$04]
    PUSH HL
    PUSH DE
    PUSH HL
    LD BC,$0004
    CALL DO_READ_VRAM
    POP HL
    LD A,[HL]
    CP $80
    JR NZ,PUT_SEMI_MOBILE_READ_SAVED
    POP DE
    JR PUT_SEMI_MOBILE_HAVE_SAVED
PUT_SEMI_MOBILE_READ_SAVED:
    INC HL
    INC HL
    LD B,[HL]
    INC HL
    LD E,[HL]
    LD D,$00
    INC HL
    EX DE,HL
    JR PUT_SEMI_MOBILE_SIZE
PUT_SEMI_MOBILE_DOUBLE:
    ADD HL,HL
PUT_SEMI_MOBILE_SIZE:
    DJNZ PUT_SEMI_MOBILE_DOUBLE
    PUSH HL
    POP BC
    EX DE,HL
    POP DE
    INC DE
    INC DE
    INC DE
    INC DE
    CALL DO_READ_VRAM
PUT_SEMI_MOBILE_HAVE_SAVED:
    POP HL
PUT_SEMI_MOBILE_RESTORE:
    LD A,[HL]
    CP $80
    JR Z,PUT_SEMI_MOBILE_NEW
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LD C,[HL]
    INC HL
    LD B,[HL]
    INC HL
    PUSH IX
    CALL PUT_FRAME
    POP IX
PUT_SEMI_MOBILE_NEW:
    POP HL
    POP DE
    POP BC
    PUSH BC
    PUSH DE
    PUSH HL
    LD H,[IX+$05]
    LD L,[IX+$04]
    LD A,$70
    CP H
    JR C,PUT_SEMI_MOBILE_HEADER
    LD HL,[WORK_BUFFER]
PUT_SEMI_MOBILE_HEADER:
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    LD [HL],C
    INC HL
    LD [HL],B
    INC HL
    PUSH IX
    CALL GET_SCREEN
    POP IX
    POP HL
    POP DE
    POP BC
    PUSH IX
    CALL PUT_FRAME
    POP IX
    LD D,[IX+$05]
    LD A,$70
    CP D
    JR Z,PUT_SEMI_MOBILE_DONE
    JR C,PUT_SEMI_MOBILE_DONE
    LD E,[IX+$04]
    EXX
    LD HL,[WORK_BUFFER]
    PUSH HL
    INC HL
    INC HL
    LD E,[HL]
    LD D,$00
    INC HL
    LD B,[HL]
    EX DE,HL
    JR PUT_SEMI_MOBILE_WRITE_SIZE
PUT_SEMI_MOBILE_WRITE_DOUBLE:
    ADD HL,HL
PUT_SEMI_MOBILE_WRITE_SIZE:
    DJNZ PUT_SEMI_MOBILE_WRITE_DOUBLE
    PUSH HL
    EXX
    POP BC
    POP HL
    CALL DO_WRITE_VRAM
PUT_SEMI_MOBILE_DONE:
    RET
;; Turns a signed pixel position into a pattern position, clamped to a signed byte.
;; In: DE = the pixels
;; Out: E = DE / 8, clamped to -128..127
PIXELS_TO_PATTERNS:
    PUSH HL
    SRA D
    RR E
    SRA D
    RR E
    SRA D
    RR E
    BIT 7,D
    JR NZ,PIXELS_TO_PATTERNS_NEGATIVE
    LD HL,$FF80
    ADD HL,DE
    POP HL
    RET NC
    LD E,$7F
    RET
PIXELS_TO_PATTERNS_NEGATIVE:
    LD HL,$0080
    ADD HL,DE
    POP HL
    RET C
    LD E,$80
    RET
;; Writes a block of names to the pattern name table, clipped to the screen's 32 columns and 24 rows.
;; In: HL = the names, row by row; E = the left column, D = the top row (signed); C = the columns, B = the rows
PUT_FRAME:
    PUSH BC
    PUSH DE
    PUSH HL
    EXX
    POP HL
    POP DE
    POP BC
    CALL NAME_OFFSET
    EXX
    LD A,E
    BIT 7,A
    JR NZ,PUT_FRAME_RIGHT_EDGE
    CP $20
    RET NC
PUT_FRAME_RIGHT_EDGE:
    ADD A,C
    BIT 7,A
    RET NZ
    OR A
    RET Z
    BIT 7,E
    JR Z,PUT_FRAME_ON_LEFT
    LD A,C
    ADD A,E
    PUSH DE
    CP $21
    JR C,PUT_FRAME_LEFT_WIDTH
    LD A,$20
PUT_FRAME_LEFT_WIDTH:
    LD E,A
    LD D,$00
    PUSH DE
    POP IY
    POP DE
    LD A,E
    EXX
    PUSH BC
    NEG
    LD C,A
    LD B,$00
    ADD HL,BC
    EX DE,HL
    ADD HL,BC
    EX DE,HL
    POP BC
    EXX
    JR PUT_FRAME_ROWS
PUT_FRAME_ON_LEFT:
    LD A,E
    ADD A,C
    CP $1F
    JR Z,PUT_FRAME_WHOLE_WIDTH
    JR C,PUT_FRAME_WHOLE_WIDTH
    LD A,$20
    SUB E
    PUSH DE
    LD E,A
    LD D,$00
    PUSH DE
    POP IY
    POP DE
    JR PUT_FRAME_ROWS
PUT_FRAME_WHOLE_WIDTH:
    PUSH BC
    LD B,$00
    PUSH BC
    POP IY
    POP BC
PUT_FRAME_ROWS:
    LD E,$00
PUT_FRAME_ROW:
    LD A,D
    ADD A,E
    BIT 7,A
    JR NZ,PUT_FRAME_NEXT_ROW
    CP $18
    JR NC,PUT_FRAME_NEXT_ROW
    PUSH BC
    PUSH DE
    EXX
    PUSH BC
    PUSH DE
    PUSH HL
    PUSH IY
    LD A,$02
    CALL DO_PUT_VRAM
    POP IY
    POP HL
    POP DE
    POP BC
    EXX
    POP DE
    POP BC
PUT_FRAME_NEXT_ROW:
    EXX
    PUSH BC
    LD B,$00
    ADD HL,BC
    EX DE,HL
    LD BC,$0020
    ADD HL,BC
    EX DE,HL
    POP BC
    EXX
    INC E
    LD A,E
    CP B
    JR NZ,PUT_FRAME_ROW
    RET
;; Reads a block of names from the pattern name table.
;; In: HL = where they go; E = the left column, D = the top row; C = the columns, B = the rows
GET_SCREEN:
    CALL NAME_OFFSET
    PUSH BC
    LD B,$00
    PUSH BC
    POP IY
    POP BC
GET_SCREEN_ROW:
    PUSH BC
    PUSH DE
    PUSH HL
    PUSH IY
    LD A,$02
    CALL DO_GET_VRAM
    POP IY
    POP HL
    POP DE
    POP BC
    PUSH BC
    LD B,$00
    ADD HL,BC
    LD BC,$0020
    EX DE,HL
    ADD HL,BC
    EX DE,HL
    POP BC
    DEC B
    JR NZ,GET_SCREEN_ROW
    RET
;; Gives a pattern position's offset in the name table.
;; In: E = the column, D = the row (signed)
;; Out: DE = D * 32 + E
NAME_OFFSET:
    PUSH HL
    BIT 7,D
    JR Z,NAME_OFFSET_ROW_POSITIVE
    LD H,$FF
    JR NAME_OFFSET_ROW
NAME_OFFSET_ROW_POSITIVE:
    LD H,$00
NAME_OFFSET_ROW:
    LD L,D
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    BIT 7,E
    JR Z,NAME_OFFSET_COLUMN_POSITIVE
    LD D,$FF
    JR NAME_OFFSET_ADD
NAME_OFFSET_COLUMN_POSITIVE:
    LD D,$00
NAME_OFFSET_ADD:
    ADD HL,DE
    EX DE,HL
    POP HL
    RET
;; Shows a sprite whose position may be 8 pixels off the top or left (type 2): its attributes into the sprite
;; table, with the early clock bit for a position left of the edge, or hidden when it is off the screen.
PUT_SPRITE_8:
    LD IY,[WORK_BUFFER]
    LD L,[IX+$02]
    LD H,[IX+$03]
    LD DE,$0001
    ADD HL,DE
    LD C,[HL]
    INC HL
    LD B,[HL]
    LD A,B
    CP $00
    JR Z,PUT_SPRITE_8_Y
    CP $FF
    JP NZ,HIDE_SPRITE
    LD A,C
    CP $F9
    JP M,HIDE_SPRITE
PUT_SPRITE_8_Y:
    INC HL
    LD C,[HL]
    INC HL
    LD B,[HL]
    LD A,B
    CP $00
    JR Z,PUT_SPRITE_8_ON_SCREEN
    CP $FF
    JP NZ,HIDE_SPRITE
    LD A,C
    CP $F9
    JP M,HIDE_SPRITE
PUT_SPRITE_8_ON_SCREEN:
    DEC HL
    DEC HL
    LD A,[HL]
    CP $00
    JP Z,PUT_SPRITE_RIGHT_OF_LEFT_EDGE
    DEC HL
    LD C,[HL]
    INC HL
    LD B,[HL]
    LD HL,$0008
    ADD HL,BC
    LD A,L
    LD [IY+$01],A
    LD L,[IX+$00]
    LD H,[IX+$01]
    LD DE,$0005
    ADD HL,DE
    EX DE,HL
    LD A,[DE]
    LD L,A
    INC DE
    LD A,[DE]
    LD H,A
    PUSH HL
    LD L,[IX+$02]
    LD H,[IX+$03]
    LD DE,$0000
    ADD HL,DE
    LD A,[HL]
    SLA A
    LD BC,$0000
    LD C,A
    POP HL
    ADD HL,BC
    LD A,[HL]
    OR $80
    LD [IY+$03],A
    JP PUT_SPRITE_ATTRIBUTES
;; Shows a sprite whose position may be 32 pixels off the top or left (type 3), as PUT_SPRITE_8 does.
PUT_SPRITE_32:
    LD IY,[WORK_BUFFER]
    LD L,[IX+$02]
    LD H,[IX+$03]
    LD DE,$0001
    ADD HL,DE
    LD C,[HL]
    INC HL
    LD B,[HL]
    LD A,B
    CP $00
    JR Z,PUT_SPRITE_32_Y
    CP $FF
    JP NZ,HIDE_SPRITE
    LD A,C
    CP $E1
    JP M,HIDE_SPRITE
PUT_SPRITE_32_Y:
    INC HL
    LD C,[HL]
    INC HL
    LD B,[HL]
    LD A,B
    CP $00
    JR Z,PUT_SPRITE_32_ON_SCREEN
    CP $FF
    JP NZ,HIDE_SPRITE
    LD A,C
    CP $E1
    JP M,HIDE_SPRITE
PUT_SPRITE_32_ON_SCREEN:
    DEC HL
    DEC HL
    LD A,[HL]
    CP $00
    JP Z,PUT_SPRITE_RIGHT_OF_LEFT_EDGE
    DEC HL
    LD C,[HL]
    INC HL
    LD B,[HL]
    LD HL,$0020
    ADD HL,BC
    LD A,L
    LD [IY+$01],A
    LD L,[IX+$00]
    LD H,[IX+$01]
    LD DE,$0005
    ADD HL,DE
    EX DE,HL
    LD A,[DE]
    LD L,A
    INC DE
    LD A,[DE]
    LD H,A
    PUSH HL
    LD L,[IX+$02]
    LD H,[IX+$03]
    LD DE,$0000
    ADD HL,DE
    LD A,[HL]
    SLA A
    LD BC,$0000
    LD C,A
    POP HL
    ADD HL,BC
    LD A,[HL]
    OR $80
    LD [IY+$03],A
    JR PUT_SPRITE_ATTRIBUTES
PUT_SPRITE_RIGHT_OF_LEFT_EDGE:
    LD L,[IX+$02]
    LD H,[IX+$03]
    LD DE,$0001
    ADD HL,DE
    LD A,[HL]
    LD [IY+$01],A
    LD L,[IX+$00]
    LD H,[IX+$01]
    LD DE,$0005
    ADD HL,DE
    EX DE,HL
    LD A,[DE]
    LD L,A
    INC DE
    LD A,[DE]
    LD H,A
    PUSH HL
    LD L,[IX+$02]
    LD H,[IX+$03]
    LD DE,$0000
    ADD HL,DE
    LD A,[HL]
    SLA A
    LD BC,$0000
    LD C,A
    POP HL
    ADD HL,BC
    LD A,[HL]
    LD [IY+$03],A
PUT_SPRITE_ATTRIBUTES:
    LD L,[IX+$02]
    LD H,[IX+$03]
    LD DE,$0003
    ADD HL,DE
    LD A,[HL]
    LD [IY+$00],A
    LD L,[IX+$00]
    LD H,[IX+$01]
    LD DE,$0005
    ADD HL,DE
    EX DE,HL
    LD A,[DE]
    LD L,A
    INC DE
    LD A,[DE]
    LD H,A
    PUSH HL
    LD L,[IX+$02]
    LD H,[IX+$03]
    LD DE,$0000
    ADD HL,DE
    LD A,[HL]
    SLA A
    LD BC,$0000
    LD C,A
    POP HL
    ADD HL,BC
    INC HL
    LD A,[HL]
    LD L,[IX+$00]
    LD H,[IX+$01]
    LD DE,$0001
    ADD HL,DE
    ADD A,[HL]
    LD [IY+$02],A
    XOR A
    LD D,$00
    LD E,[IX+$04]
    PUSH IY
    POP HL
    LD IY,$0001
    CALL PUT_VRAM
    JR PUT_SPRITE_DONE
;; Hides a sprite: its horizontal position 0 with the early clock bit set.
HIDE_SPRITE:
    PUSH IY
    PUSH IX
    PUSH IY
    PUSH IY
    XOR A
    LD D,$00
    LD E,[IX+$04]
    POP HL
    LD IY,$0001
    CALL GET_VRAM
    LD A,$00
    POP IY
    LD [IY+$01],A
    LD A,$80
    LD [IY+$03],A
    XOR A
    LD D,$00
    POP IX
    LD E,[IX+$04]
    POP HL
    LD IY,$0001
    CALL PUT_VRAM
PUT_SPRITE_DONE:
    RET
;; Shows a mobile object, which moves by the pixel over a background: puts back the names its last place covered,
;; builds its frame's four generators shifted to its pixel position and merged with the 3 by 3 patterns of
;; background under it into nine new generators (in its own generators' place), with their colors, and writes their
;; names over the screen.
PUT_MOBILE:
    LD IY,[WORK_BUFFER]
    LD A,[VDP_MODE_WORD]
    BIT 1,A
    JR NZ,PUT_MOBILE_MODE_2
    RES 7,B
    JR PUT_MOBILE_STATUS
PUT_MOBILE_MODE_2:
    SET 7,B
PUT_MOBILE_STATUS:
    LD [IY+$03],B
    PUSH HL
    LD H,[IX+$03]
    LD L,[IX+$02]
    LD A,[HL]
    LD [IY+$04],A
    XOR $80
    LD [HL],A
    INC HL
    LD E,[HL]
    LD A,E
    AND $07
    NEG
    ADD A,$08
    LD [IY+$01],A
    INC HL
    LD D,[HL]
    CALL PIXELS_TO_PATTERNS
    LD [IY+$11],E
    INC HL
    LD E,[HL]
    LD A,E
    AND $07
    LD [IY+$00],A
    INC HL
    LD D,[HL]
    CALL PIXELS_TO_PATTERNS
    LD [IY+$12],E
    LD HL,[WORK_BUFFER]
    LD DE,$0013
    ADD HL,DE
    LD D,[IY+$12]
    LD E,[IY+$11]
    LD BC,$0303
    CALL GET_SCREEN
    LD D,[IX+$05]
    LD E,[IX+$04]
    LD A,[IX+$06]
    POP IX
    LD IY,[WORK_BUFFER]
    LD [IY+$05],A
    PUSH DE
    LD HL,[WORK_BUFFER]
    LD BC,$0006
    ADD HL,BC
    LD BC,$000B
    LD A,D
    CP $70
    JR NC,PUT_MOBILE_OLD_IN_RAM
    CALL READ_VRAM
    JR PUT_MOBILE_HAVE_OLD
PUT_MOBILE_OLD_IN_RAM:
    EX DE,HL
    LDIR
PUT_MOBILE_HAVE_OLD:
    LD HL,[WORK_BUFFER]
    LD DE,$0013
    ADD HL,DE
    EXX
    LD DE,[WORK_BUFFER]
    LD HL,$0008
    ADD HL,DE
    EX DE,HL
    EXX
    LD IY,[WORK_BUFFER]
    LD C,[IY+$05]
    LD B,$09
PUT_MOBILE_RESTORE_NAME:
    LD A,[HL]
    SUB C
    CP $12
    JR NC,PUT_MOBILE_NEXT_OLD
    CP $09
    JR C,PUT_MOBILE_OLD_NAME
    SUB $09
PUT_MOBILE_OLD_NAME:
    EXX
    LD L,A
    LD H,$00
    ADD HL,DE
    LD A,[HL]
    EXX
    LD [HL],A
PUT_MOBILE_NEXT_OLD:
    INC HL
    DJNZ PUT_MOBILE_RESTORE_NAME
    POP DE
    LD HL,[WORK_BUFFER]
    LD BC,$0011
    ADD HL,BC
    LD BC,$000B
    LD A,D
    CP $70
    JR NC,PUT_MOBILE_SAVE_IN_RAM
    CALL WRITE_VRAM
    JR PUT_MOBILE_BACKGROUND
PUT_MOBILE_SAVE_IN_RAM:
    LDIR
PUT_MOBILE_BACKGROUND:
    PUSH IX
    LD DE,[WORK_BUFFER]
    LD HL,$0013
    ADD HL,DE
    EX DE,HL
    LD BC,$0014
    ADD HL,BC
    LD B,$09
PUT_MOBILE_BACKGROUND_NAME:
    LD A,[DE]
    INC DE
    PUSH DE
    LD DE,$0008
    ADD HL,DE
    PUSH HL
    LD E,A
    LD D,$00
    LD C,A
    PUSH BC
    LD A,$09
    SUB B
    LD B,$00
PUT_MOBILE_BACKGROUND_ROW:
    SUB $03
    JR C,PUT_MOBILE_BACKGROUND_GET
    INC B
    JR PUT_MOBILE_BACKGROUND_ROW
PUT_MOBILE_BACKGROUND_GET:
    LD A,B
    LD IY,[WORK_BUFFER]
    ADD A,[IY+$12]
    BIT 7,[IY+$03]
    LD IY,$0001
    JR NZ,PUT_MOBILE_BACKGROUND_MODE_2
    LD A,$03
    CALL GET_VRAM
    POP BC
    LD HL,[WORK_BUFFER]
    PUSH BC
    LD DE,$0084
    ADD HL,DE
    LD E,C
    SRL E
    SRL E
    SRL E
    LD D,$00
    LD A,$09
    SUB B
    LD C,A
    LD B,$00
    ADD HL,BC
    LD IY,$0001
    LD A,$04
    CALL GET_VRAM
    JR PUT_MOBILE_BACKGROUND_NEXT
PUT_MOBILE_BACKGROUND_MODE_2:
    SRA A
    SRA A
    SRA A
    CP $03
    JR NC,PUT_MOBILE_BACKGROUND_NEXT
    LD D,A
    PUSH DE
    PUSH HL
    LD A,$03
    CALL GET_VRAM
    POP HL
    LD DE,$0068
    ADD HL,DE
    POP DE
    LD IY,$0001
    LD A,$04
    CALL GET_VRAM
PUT_MOBILE_BACKGROUND_NEXT:
    POP BC
    POP HL
    POP DE
    DJNZ PUT_MOBILE_BACKGROUND_NAME
    POP IX
    EXX
    LD D,[IX+$03]
    LD E,[IX+$02]
    LD B,[IX+$05]
    LD C,[IX+$04]
    EXX
    PUSH IX
    POP HL
    LD IY,[WORK_BUFFER]
    LD A,[IY+$04]
    ADD A,A
    LD C,A
    LD B,$00
    LD DE,$0006
    ADD HL,DE
    ADD HL,BC
    LD E,[HL]
    INC HL
    LD D,[HL]
    LD HL,[WORK_BUFFER]
    LD BC,$007C
    ADD HL,BC
    PUSH HL
    PUSH BC
    LD BC,$0005
    LD A,D
    CP $70
    JR NC,PUT_MOBILE_FRAME_IN_RAM
    CALL READ_VRAM
    JR PUT_MOBILE_HAVE_FRAME
PUT_MOBILE_FRAME_IN_RAM:
    EX DE,HL
    LDIR
PUT_MOBILE_HAVE_FRAME:
    LD IY,[WORK_BUFFER]
    POP BC
    ADD IY,BC
    LD A,[IY+$04]
    LD IY,[WORK_BUFFER]
    LD [IY+$02],A
    POP DE
    LD HL,[WORK_BUFFER]
    LD BC,$0064
    ADD HL,BC
    LD B,$04
PUT_MOBILE_GENERATOR:
    LD A,[DE]
    CP [IX+$01]
    PUSH DE
    JR NC,PUT_MOBILE_NEW_GENERATOR
    EXX
    ADD A,A
    ADD A,A
    ADD A,A
    LD L,A
    LD H,$00
    ADD HL,BC
    PUSH HL
    EXX
    POP DE
    EX DE,HL
    PUSH BC
    LD BC,$0008
    LDIR
    POP BC
    EX DE,HL
    JR PUT_MOBILE_NEXT_GENERATOR
PUT_MOBILE_NEW_GENERATOR:
    SUB [IX+$01]
    EXX
    ADD A,A
    ADD A,A
    ADD A,A
    LD L,A
    LD H,$00
    ADD HL,DE
    PUSH HL
    EXX
    POP DE
    LD A,D
    CP $70
    JR NC,PUT_MOBILE_NEW_IN_RAM
    PUSH BC
    PUSH HL
    PUSH DE
    LD BC,$0008
    CALL READ_VRAM
    LD BC,$0008
    POP HL
    ADD HL,BC
    EX DE,HL
    POP HL
    ADD HL,BC
    POP BC
    JR PUT_MOBILE_NEXT_GENERATOR
PUT_MOBILE_NEW_IN_RAM:
    EX DE,HL
    PUSH BC
    LD BC,$0008
    LDIR
    POP BC
    EX DE,HL
PUT_MOBILE_NEXT_GENERATOR:
    POP DE
    INC DE
    DJNZ PUT_MOBILE_GENERATOR
    LD IY,[WORK_BUFFER]
    LD DE,[WORK_BUFFER]
    LD HL,$001C
    ADD HL,DE
    LD C,[IY+$00]
    LD B,$00
    ADD HL,BC
    PUSH HL
    POP IX
    LD HL,$0064
    ADD HL,DE
    PUSH HL
    LD A,$10
    EX AF,AF'
PUT_MOBILE_SHIFT_ROW:
    POP HL
    LD D,[HL]
    INC HL
    PUSH HL
    LD BC,$000F
    ADD HL,BC
    LD E,[HL]
    EX DE,HL
    LD B,[IY+$01]
    XOR A
PUT_MOBILE_SHIFT:
    DEC B
    JP M,PUT_MOBILE_MERGE
    ADD HL,HL
    RLA
    JR PUT_MOBILE_SHIFT
PUT_MOBILE_MERGE:
    LD E,A
    CALL MERGE_GENERATOR_ROW
    LD A,[IY+$00]
    INC A
    LD [IY+$00],A
    CP $08
    JR Z,PUT_MOBILE_NEXT_COLUMN
    CP $10
    JR NZ,PUT_MOBILE_NEXT_ROW
PUT_MOBILE_NEXT_COLUMN:
    LD BC,$0010
    ADD IX,BC
PUT_MOBILE_NEXT_ROW:
    INC IX
    EX AF,AF'
    DEC A
    JR Z,PUT_MOBILE_COLOR
    EX AF,AF'
    JR PUT_MOBILE_SHIFT_ROW
PUT_MOBILE_COLOR:
    POP HL
    BIT 7,[IY+$03]
    JR NZ,PUT_MOBILE_NAMES
    LD HL,[WORK_BUFFER]
    LD BC,$0084
    ADD HL,BC
    LD D,[IY+$02]
    BIT 1,[IY+$03]
    JR NZ,PUT_MOBILE_COLOR_MASK
    LD C,$0F
    JR PUT_MOBILE_COLOR_SET
PUT_MOBILE_COLOR_MASK:
    LD C,$00
PUT_MOBILE_COLOR_SET:
    LD B,$09
PUT_MOBILE_COLOR_NEXT:
    LD A,[HL]
    AND C
    OR D
    LD [HL],A
    INC HL
    DJNZ PUT_MOBILE_COLOR_NEXT
PUT_MOBILE_NAMES:
    LD A,[IY+$05]
    BIT 7,[IY+$04]
    JR Z,PUT_MOBILE_NAMES_FROM
    ADD A,$09
PUT_MOBILE_NAMES_FROM:
    LD C,A
    LD HL,[WORK_BUFFER]
    LD DE,$0013
    ADD HL,DE
    LD B,$09
PUT_MOBILE_NAME:
    LD [HL],A
    INC A
    INC HL
    DJNZ PUT_MOBILE_NAME
    BIT 7,[IY+$03]
    JR NZ,PUT_MOBILE_MODE_2_GENERATORS
    LD E,C
    LD D,$00
    LD HL,[WORK_BUFFER]
    LD BC,$001C
    ADD HL,BC
    LD IY,$0009
    LD A,$03
    CALL PUT_VRAM
    LD IY,[WORK_BUFFER]
    LD HL,[WORK_BUFFER]
    LD BC,$0084
    ADD HL,BC
    LD IX,[WORK_BUFFER]
    LD BC,$0013
    ADD IX,BC
    LD B,$09
PUT_MOBILE_COLOR_GROUP:
    LD A,[IX+$00]
    INC IX
    SRL A
    SRL A
    SRL A
    LD E,A
    LD D,$00
    PUSH BC
    LD A,$09
    SUB B
    LD B,$00
PUT_MOBILE_COLOR_ROW:
    CP $03
    JR C,PUT_MOBILE_COLOR_PLACE
    SUB $03
    INC B
    JR PUT_MOBILE_COLOR_ROW
PUT_MOBILE_COLOR_PLACE:
    ADD A,[IY+$11]
    CP $20
    JR NC,PUT_MOBILE_COLOR_NEXT_GROUP
    LD A,B
    ADD A,[IY+$12]
    CP $18
    JR NC,PUT_MOBILE_COLOR_NEXT_GROUP
    PUSH IX
    PUSH HL
    LD A,$04
    LD IY,$0001
    CALL PUT_VRAM
    POP HL
    POP IX
PUT_MOBILE_COLOR_NEXT_GROUP:
    POP BC
    INC HL
    INC DE
    DEC B
    LD A,B
    CP $00
    JR NZ,PUT_MOBILE_COLOR_GROUP
    LD IY,[WORK_BUFFER]
    JR PUT_MOBILE_RESTORE_OLD
PUT_MOBILE_MODE_2_GENERATORS:
    LD B,$00
PUT_MOBILE_MODE_2_ROW:
    PUSH BC
    LD A,C
    ADD A,B
    ADD A,B
    ADD A,B
    LD C,A
    LD HL,$0000
    LD DE,$0018
    LD A,B
PUT_MOBILE_MODE_2_OFFSET:
    DEC A
    JP M,PUT_MOBILE_MODE_2_THIRD
    ADD HL,DE
    JR PUT_MOBILE_MODE_2_OFFSET
PUT_MOBILE_MODE_2_THIRD:
    LD IY,[WORK_BUFFER]
    LD A,[IY+$12]
    ADD A,B
    CP $18
    JR NC,PUT_MOBILE_MODE_2_NEXT
    SRL A
    SRL A
    SRL A
    LD D,A
    LD E,C
    PUSH DE
    LD BC,$001C
    ADD HL,BC
    LD BC,[WORK_BUFFER]
    ADD HL,BC
    PUSH HL
    LD IY,$0003
    LD A,$03
    CALL PUT_VRAM
    POP HL
    LD DE,$0068
    ADD HL,DE
    POP DE
    LD IY,$0003
    LD A,$04
    CALL PUT_VRAM
PUT_MOBILE_MODE_2_NEXT:
    POP BC
    INC B
    LD A,B
    CP $03
    JR NZ,PUT_MOBILE_MODE_2_ROW
PUT_MOBILE_RESTORE_OLD:
    LD IY,[WORK_BUFFER]
    LD B,[IY+$06]
    LD A,B
    CP $80
    JR Z,PUT_MOBILE_WRITE_NAMES
    LD C,[IY+$07]
    LD H,[IY+$11]
    LD L,[IY+$12]
    OR A
    SBC HL,BC
    JR Z,PUT_MOBILE_WRITE_NAMES
    LD HL,[WORK_BUFFER]
    LD DE,$0008
    ADD HL,DE
    LD E,[IY+$06]
    LD D,[IY+$07]
    LD BC,$0303
    CALL PUT_FRAME
PUT_MOBILE_WRITE_NAMES:
    LD IY,[WORK_BUFFER]
    LD HL,[WORK_BUFFER]
    LD DE,$0013
    ADD HL,DE
    LD E,[IY+$11]
    LD D,[IY+$12]
    LD BC,$0303
    CALL PUT_FRAME
    RET
;; Merges one row of a mobile object's shifted pattern into three background generators' bytes, ORed in or
;; replacing them as bit 0 of PUTOBJ's B says, and sets their colors in graphics mode II.
;; In: A, H, L = the row's three bytes, left to right, and E = A; IX = the first generator's byte; IY = the work
;; buffer
MERGE_GENERATOR_ROW:
    BIT 0,[IY+$03]
    JR NZ,MERGE_GENERATOR_ROW_REPLACE
    OR [IX+$00]
    LD [IX+$00],A
    LD A,H
    OR [IX+$08]
    LD [IX+$08],A
    LD A,L
    OR [IX+$10]
    LD [IX+$10],A
    JR MERGE_GENERATOR_ROW_COLOR
MERGE_GENERATOR_ROW_REPLACE:
    OR A
    JR Z,MERGE_GENERATOR_ROW_MIDDLE
    LD [IX+$00],A
MERGE_GENERATOR_ROW_MIDDLE:
    LD A,H
    OR A
    JR Z,MERGE_GENERATOR_ROW_RIGHT
    LD [IX+$08],A
MERGE_GENERATOR_ROW_RIGHT:
    LD A,L
    OR A
    JR Z,MERGE_GENERATOR_ROW_COLOR
    LD [IX+$10],A
MERGE_GENERATOR_ROW_COLOR:
    BIT 7,[IY+$03]
    JR Z,MERGE_GENERATOR_ROW_DONE
    PUSH IX
    LD BC,$0068
    ADD IX,BC
    LD B,[IY+$02]
    BIT 1,[IY+$03]
    JR NZ,MERGE_GENERATOR_ROW_MASK
    LD C,$0F
    JR MERGE_GENERATOR_ROW_COLOR_LEFT
MERGE_GENERATOR_ROW_MASK:
    LD C,$00
MERGE_GENERATOR_ROW_COLOR_LEFT:
    LD A,E
    OR A
    JR Z,MERGE_GENERATOR_ROW_COLOR_MIDDLE
    LD A,[IX+$00]
    AND C
    OR B
    LD [IX+$00],A
MERGE_GENERATOR_ROW_COLOR_MIDDLE:
    LD A,H
    OR A
    JR Z,MERGE_GENERATOR_ROW_COLOR_RIGHT
    LD A,[IX+$08]
    AND C
    OR B
    LD [IX+$08],A
MERGE_GENERATOR_ROW_COLOR_RIGHT:
    LD A,L
    OR A
    JR Z,MERGE_GENERATOR_ROW_COLORED
    LD A,[IX+$10]
    AND C
    OR B
    LD [IX+$10],A
MERGE_GENERATOR_ROW_COLORED:
    POP IX
MERGE_GENERATOR_ROW_DONE:
    RET
;; Shows a complex object: places each of its parts at the complex object's position plus the part's offset for
;; the frame, with the part's own frame, then shows each part with PUTOBJ.
;; In: IX = the object's high level definition, HL = its graphics, C = the graphics' first byte (its high nibble the
;; number of parts), B = as PUTOBJ takes it
PUT_COMPLEX:
    PUSH BC
    EXX
    LD H,[IX+$03]
    LD L,[IX+$02]
    LD A,[HL]
    INC HL
    LD C,[HL]
    INC HL
    LD B,[HL]
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    EXX
    ADD A,A
    ADD A,A
    LD E,A
    LD D,$00
    INC HL
    ADD HL,DE
    LD C,[HL]
    INC HL
    LD B,[HL]
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    LD H,B
    LD L,C
    POP BC
    LD A,C
    LD C,B
    SRL A
    SRL A
    SRL A
    SRL A
    LD B,A
    PUSH BC
    PUSH IX
PUT_COMPLEX_PLACE:
    PUSH HL
    PUSH DE
    LD L,[IX+$04]
    LD H,[IX+$05]
    INC IX
    INC IX
    INC HL
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    PUSH DE
    POP IY
    POP DE
    POP HL
    LD A,[HL]
    BIT 7,[IY+$00]
    JR Z,PUT_COMPLEX_FRAME
    SET 7,A
PUT_COMPLEX_FRAME:
    LD [IY+$00],A
    INC HL
    LD A,[DE]
    EXX
    LD L,A
    LD H,$00
    ADD HL,BC
    LD [IY+$01],L
    LD [IY+$02],H
    EXX
    INC DE
    LD A,[DE]
    EXX
    LD L,A
    LD H,$00
    ADD HL,DE
    LD [IY+$03],L
    LD [IY+$04],H
    EXX
    INC DE
    DJNZ PUT_COMPLEX_PLACE
    POP IY
    LD BC,$0004
    ADD IY,BC
    POP DE
PUT_COMPLEX_PUT:
    LD L,[IY+$00]
    LD H,[IY+$01]
    INC IY
    INC IY
    PUSH HL
    POP IX
    PUSH IY
    PUSH DE
    LD B,E
    CALL PUTOBJ
    POP DE
    POP IY
    DEC D
    JR NZ,PUT_COMPLEX_PUT
    RET
;; TIME_MGR's code: counts down every timer in use in the timer table, once a frame; a timer that runs out is
;; marked done (bit 7), and a repeating one starts again.
DO_TIME_MGR:
    LD HL,[TIMER_TABLE_BASE]
TIME_MGR_NEXT:
    BIT 5,[HL]
    CALL Z,UPDATE_TIMER
    BIT 4,[HL]
    JR NZ,TIME_MGR_DONE
    INC HL
    INC HL
    INC HL
    JR TIME_MGR_NEXT
TIME_MGR_DONE:
    RET
;; Counts down one timer: its count is in the entry, except a long repeating timer's, which is in its data block;
;; when it runs out, it marks it done and, for a repeating timer, reloads its count.
;; In: HL = the timer's entry
UPDATE_TIMER:
    PUSH HL
    BIT 3,[HL]
    JR Z,UPDATE_TIMER_SHORT
    BIT 6,[HL]
    JR NZ,UPDATE_TIMER_REPEATING_LONG
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    DEC DE
    LD A,E
    OR D
    JR NZ,UPDATE_TIMER_STORE
    POP HL
    PUSH HL
    JR UPDATE_TIMER_DONE
UPDATE_TIMER_REPEATING_LONG:
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    DEC DE
    LD A,E
    OR D
    JR NZ,UPDATE_TIMER_STORE
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    DEC HL
    DEC HL
    LD [HL],D
    DEC HL
    LD [HL],E
    POP HL
    PUSH HL
    JR UPDATE_TIMER_DONE
UPDATE_TIMER_SHORT:
    INC HL
    DEC [HL]
    JR NZ,UPDATE_TIMER_RETURN
    POP HL
    PUSH HL
    BIT 6,[HL]
    JR Z,UPDATE_TIMER_DONE
    INC HL
    INC HL
    LD A,[HL]
    DEC HL
    LD [HL],A
    DEC HL
    POP HL
    PUSH HL
UPDATE_TIMER_DONE:
    SET 7,[HL]
UPDATE_TIMER_RETURN:
    POP HL
    RET
UPDATE_TIMER_STORE:
    LD [HL],D
    DEC HL
    LD [HL],E
    JR UPDATE_TIMER_RETURN
;; INIT_TIMERP's parameters: the timer table's and the data blocks' addresses (words).
INIT_TIMER_PARAMETERS:
    .word 2, 2, 2
;; INIT_TIMERP's code: INIT_TIMER for a Pascal program.
DO_INIT_TIMERP:
    LD BC,INIT_TIMER_PARAMETERS
    LD DE,PARAM_AREA
    CALL GET_PARAMETERS
    LD HL,[PARAM_AREA]
    LD DE,[PARAM_AREA + 2]
;; INIT_TIMER's code: sets up an empty timer table at HL (its first entry the table's end) and the long timers'
;; data blocks at DE.
;; In: HL = the timer table, DE = the data blocks' area
DO_INIT_TIMER:
    LD [TIMER_TABLE_BASE],HL
    LD [HL],$30
    EX DE,HL
    LD [NEXT_TIMER_DATA],HL
    RET
;; FREE_SIGNALP's parameters: the signal (a byte).
FREE_SIGNAL_PARAMETERS:
    .word 1, 1
;; FREE_SIGNALP's code: FREE_SIGNAL for a Pascal program.
DO_FREE_SIGNALP:
    LD BC,FREE_SIGNAL_PARAMETERS
    LD DE,PARAM_AREA + 4
    CALL GET_PARAMETERS
    LD A,[PARAM_AREA + 4]
;; FREE_SIGNAL's code: frees signal A's timer; a repeating long timer's data block is given back, the blocks
;; after it moving down.
;; In: A = the signal
DO_FREE_SIGNAL:
    LD C,A
    LD HL,[TIMER_TABLE_BASE]
    LD B,A
    LD DE,$0003
    OR A
    JR Z,FREE_SIGNAL_FOUND
FREE_SIGNAL_FIND:
    BIT 4,[HL]
    JR NZ,FREE_SIGNAL_DONE
    ADD HL,DE
    DEC C
    JR NZ,FREE_SIGNAL_FIND
FREE_SIGNAL_FOUND:
    BIT 5,[HL]
    JR NZ,FREE_SIGNAL_DONE
    SET 5,[HL]
    BIT 6,[HL]
    JR Z,FREE_SIGNAL_DONE
    BIT 3,[HL]
    JR Z,FREE_SIGNAL_DONE
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    PUSH DE
    LD HL,[TIMER_TABLE_BASE]
    PUSH HL
FREE_SIGNAL_MOVE_POINTERS:
    BIT 4,[HL]
    JR NZ,FREE_SIGNAL_MOVE_DATA
    BIT 5,[HL]
    JR NZ,FREE_SIGNAL_NEXT_POINTER
    LD A,[HL]
    AND $48
    CP $48
    JR NZ,FREE_SIGNAL_NEXT_POINTER
    INC HL
    INC HL
    LD A,[HL]
    CP D
    JR C,FREE_SIGNAL_NEXT_POINTER
    JR NZ,FREE_SIGNAL_MOVE_POINTER
    DEC HL
    LD A,[HL]
    CP E
    JR C,FREE_SIGNAL_NEXT_POINTER
    JR Z,FREE_SIGNAL_DONE
    INC HL
FREE_SIGNAL_MOVE_POINTER:
    LD D,[HL]
    DEC HL
    LD E,[HL]
    DEC DE
    DEC DE
    DEC DE
    DEC DE
    LD [HL],E
    INC HL
    LD [HL],D
    JR FREE_SIGNAL_NEXT_POINTER
FREE_SIGNAL_NEXT_POINTER:
    POP HL
    INC HL
    INC HL
    INC HL
    PUSH HL
    JR FREE_SIGNAL_MOVE_POINTERS
FREE_SIGNAL_MOVE_DATA:
    LD B,$00
    OR A
    POP HL
    POP DE
    PUSH HL
    LD HL,[NEXT_TIMER_DATA]
    SBC HL,DE
    LD C,L
    LD L,E
    LD H,D
    INC HL
    INC HL
    INC HL
    INC HL
    LDIR
    LD BC,$0008
    SBC HL,BC
    LD [NEXT_TIMER_DATA],HL
    POP HL
FREE_SIGNAL_DONE:
    RET
;; REQUEST_SIGNALP's parameters: whether the timer repeats (a byte) and its length (a word).
REQUEST_SIGNAL_PARAMETERS:
    .word 2, 1, 2
;; REQUEST_SIGNALP's code: REQUEST_SIGNAL for a Pascal program.
DO_REQUEST_SIGNALP:
    LD BC,REQUEST_SIGNAL_PARAMETERS
    LD DE,PARAM_AREA + 5
    CALL GET_PARAMETERS
    LD HL,[PARAM_AREA + 6]
    LD A,[PARAM_AREA + 5]
;; REQUEST_SIGNAL's code: starts a timer of HL frames in the first free entry of the timer table (extending the
;; table when none is free), repeating when A is not 0. A repeating timer of over 255 frames keeps its count and
;; length in a data block at NEXT_TIMER_DATA.
;; In: HL = the frames, A = not 0 for a repeating timer
;; Out: A = the signal, the timer's number
DO_REQUEST_SIGNAL:
    LD C,A
    EX DE,HL
    LD HL,[TIMER_TABLE_BASE]
    XOR A
    LD B,A
REQUEST_SIGNAL_FIND:
    BIT 5,[HL]
    JR Z,REQUEST_SIGNAL_IN_USE
    PUSH HL
    LD A,[HL]
    AND $10
    OR $20
    LD [HL],A
    XOR A
    OR D
    JR NZ,REQUEST_SIGNAL_LONG
    OR C
    JR Z,REQUEST_SIGNAL_SHORT
    SET 6,[HL]
REQUEST_SIGNAL_SHORT:
    INC HL
    LD [HL],E
    INC HL
    LD [HL],E
    JR REQUEST_SIGNAL_DONE
REQUEST_SIGNAL_LONG:
    SET 3,[HL]
    LD A,C
    OR A
    JR Z,REQUEST_SIGNAL_LONG_ONCE
    PUSH DE
    EX DE,HL
    LD HL,[NEXT_TIMER_DATA]
    EX DE,HL
    SET 6,[HL]
    INC HL
    LD [HL],E
    INC HL
    LD [HL],D
    EX DE,HL
    POP DE
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    LD [NEXT_TIMER_DATA],HL
    JR REQUEST_SIGNAL_DONE
REQUEST_SIGNAL_LONG_ONCE:
    INC HL
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    JR REQUEST_SIGNAL_DONE
REQUEST_SIGNAL_IN_USE:
    BIT 4,[HL]
    JR NZ,REQUEST_SIGNAL_EXTEND
    INC HL
    INC HL
    INC HL
    INC B
    JR REQUEST_SIGNAL_FIND
REQUEST_SIGNAL_EXTEND:
    PUSH DE
    PUSH HL
    INC HL
    INC HL
    INC HL
    INC B
    LD [HL],$30
    EX DE,HL
    POP HL
    RES 4,[HL]
    EX DE,HL
    POP DE
    JR REQUEST_SIGNAL_FIND
REQUEST_SIGNAL_DONE:
    POP HL
    RES 5,[HL]
    LD A,B
    RET
;; TEST_SIGNALP's parameters: the signal (a byte).
TEST_SIGNAL_PARAMETERS:
    .word 1, 1
;; TEST_SIGNALP's code: TEST_SIGNAL for a Pascal program.
DO_TEST_SIGNALP:
    LD BC,TEST_SIGNAL_PARAMETERS
    LD DE,PARAM_AREA + 8
    CALL GET_PARAMETERS
    LD A,[PARAM_AREA + 8]
;; TEST_SIGNAL's code: says whether signal A's timer has run out, and clears its done bit (freeing a one-shot
;; timer).
;; In: A = the signal
;; Out: A = 1 when it ran out, else 0; zero = set when A = 0
DO_TEST_SIGNAL:
    LD C,A
    LD HL,[TIMER_TABLE_BASE]
    LD B,A
    LD DE,$0003
    OR A
    JR Z,TEST_SIGNAL_FOUND
TEST_SIGNAL_FIND:
    BIT 4,[HL]
    JR NZ,TEST_SIGNAL_NOT_YET
    ADD HL,DE
    DEC C
    JR NZ,TEST_SIGNAL_FIND
TEST_SIGNAL_FOUND:
    BIT 5,[HL]
    JR NZ,TEST_SIGNAL_NOT_YET
    BIT 7,[HL]
    JR NZ,TEST_SIGNAL_DONE
TEST_SIGNAL_NOT_YET:
    XOR A
    JR TEST_SIGNAL_RETURN
TEST_SIGNAL_DONE:
    BIT 6,[HL]
    JR NZ,TEST_SIGNAL_CLEAR
    SET 5,[HL]
TEST_SIGNAL_CLEAR:
    RES 7,[HL]
    LD A,$01
TEST_SIGNAL_RETURN:
    OR A
    RET
;; The keypad's numbers by the code its controller reads in the low four bits: 0-9, 10 for *, 11 for #, and 15 for
;; no key.
KEYPAD_TABLE:
    .byte $0F, $06, $01, $03, $09, $00, $0A, $0F, $02, $0B, $07, $0F, $05, $04, $08, $0F
;; Readies the controllers: joystick mode, and CONTROLLER_MAP's values, the debounce buffer, the spinners' counts
;; and the last readings all 0.
CONTROLLER_INIT:
    OUT [JOYSTICK_MODE],A
    XOR A
    LD IX,[CONTROLLER_MAP]
    INC IX
    INC IX
    LD IY,DBNCE_BUFF
    LD B,$0A
CONTROLLER_INIT_CLEAR:
    LD [IX+$00],A
    INC IX
    LD [IY+$00],A
    INC IY
    LD [IY+$00],A
    INC IY
    DEC B
    JR NZ,CONTROLLER_INIT_CLEAR
    LD [SPIN_SW0_CT],A
    LD [SPIN_SW1_CT],A
    LD [S0_C0],A
    LD [S0_C1],A
    LD [S1_C0],A
    LD [S1_C1],A
    RET
;; Gives the controllers time to settle after a mode change.
CONTROLLER_SETTLE:
    NOP
    RET
;; Reads a controller's port in the mode set, with its bits made active high.
;; In: H = 0 for controller 0, else controller 1
;; Out: A = the reading
READ_CONTROLLER:
    LD A,H
    CP $00
    JR NZ,READ_CONTROLLER_1
    IN A,[CONTROLLER_0]
    JR READ_CONTROLLER_INVERT
READ_CONTROLLER_1:
    IN A,[CONTROLLER_1]
READ_CONTROLLER_INVERT:
    CPL
    RET
;; CONTROLLER_SCAN's code: reads both controllers' joystick segments into S0_C0 and S0_C1 and their keypad
;; segments into S1_C0 and S1_C1, active high, leaving them in joystick mode.
DO_CONTROLLER_SCAN:
    IN A,[CONTROLLER_0]
    CPL
    LD [S0_C0],A
    IN A,[CONTROLLER_1]
    CPL
    LD [S0_C1],A
    OUT [KEYPAD_MODE],A
    CALL CONTROLLER_SETTLE
    IN A,[CONTROLLER_0]
    CPL
    LD [S1_C0],A
    IN A,[CONTROLLER_1]
    CPL
    LD [S1_C1],A
    OUT [JOYSTICK_MODE],A
    RET
;; UPDATE_SPINNER's code: counts each spinner's pulse into SPIN_SW0_CT or SPIN_SW1_CT, up or down as its direction
;; bit says. The cartridge's handler of the spinners' interrupt (IRQ_INT_VECT) calls it.
DO_UPDATE_SPINNER:
    IN A,[CONTROLLER_0]
    LD HL,SPIN_SW0_CT
    BIT 4,A
    JR NZ,UPDATE_SPINNER_1
    BIT 5,A
    JR NZ,UPDATE_SPINNER_0_UP
    DEC [HL]
    JR UPDATE_SPINNER_1
UPDATE_SPINNER_0_UP:
    INC [HL]
UPDATE_SPINNER_1:
    IN A,[CONTROLLER_1]
    BIT 4,A
    JR NZ,UPDATE_SPINNER_DONE
    INC HL
    BIT 5,A
    JR NZ,UPDATE_SPINNER_1_UP
    DEC [HL]
    JR UPDATE_SPINNER_DONE
UPDATE_SPINNER_1_UP:
    INC [HL]
UPDATE_SPINNER_DONE:
    RET
;; DECODER's code: reads one segment of a controller, without debouncing.
;; In: H = the controller (0 or 1), L = the segment: 0 for the joystick, 1 for the keypad
;; Out: for the joystick, L = its directions (bits 0-3), H = the fire button (bit 6), E = the spinner's count, which
;; is cleared; for the keypad, L = the key's number (15 for none), H = the arm button (bit 6)
DO_DECODER:
    LD A,L
    CP $01
    JR Z,DECODER_KEYPAD
    LD BC,SPIN_SW0_CT
    LD A,H
    CP $00
    JR Z,DECODER_JOYSTICK
    INC BC
DECODER_JOYSTICK:
    LD A,[BC]
    LD E,A
    XOR A
    LD [BC],A
    CALL READ_CONTROLLER
    LD D,A
    AND $0F
    LD L,A
    LD A,D
    AND $40
    LD H,A
    JR DECODER_DONE
DECODER_KEYPAD:
    OUT [KEYPAD_MODE],A
    CALL READ_CONTROLLER
    LD D,A
    OUT [JOYSTICK_MODE],A
    AND $0F
    LD HL,KEYPAD_TABLE
    LD B,$00
    LD C,A
    ADD HL,BC
    LD L,[HL]
    LD A,D
    AND $40
    LD H,A
DECODER_DONE:
    RET
;; POLLER's code: reads both controllers into CONTROLLER_MAP's five bytes for each controller whose byte has bit 7
;; set, as its bits ask: the fire button (bit 0), the joystick (bit 1), the arm button (bit 3) and the keypad (bit
;; 4), each value reported once two readings agree, and the spinner's count since the last call (bit 2), added in.
DO_POLLER:
    CALL DO_CONTROLLER_SCAN
    LD IY,DBNCE_BUFF
    LD IX,[CONTROLLER_MAP]
    PUSH IX
    LD A,[IX+$00]
    BIT 7,A
    JR Z,POLLER_1
    LD B,A
    LD DE,$0002
    ADD IX,DE
    AND $07
    JR Z,POLLER_0_KEYPAD
    LD A,[S0_C0]
    LD HL,SPIN_SW0_CT
    CALL POLL_JOYSTICK_SEGMENT
POLLER_0_KEYPAD:
    LD A,B
    AND $18
    JR Z,POLLER_1
    LD A,[S1_C0]
    CALL POLL_KEYPAD_SEGMENT
POLLER_1:
    POP IX
    LD A,[IX+$01]
    BIT 7,A
    JR Z,POLLER_DONE
    LD B,A
    LD DE,$000A
    ADD IY,DE
    LD DE,$0007
    ADD IX,DE
    AND $07
    JR Z,POLLER_1_KEYPAD
    LD A,[S0_C1]
    LD HL,SPIN_SW1_CT
    CALL POLL_JOYSTICK_SEGMENT
POLLER_1_KEYPAD:
    LD A,B
    AND $18
    JR Z,POLLER_DONE
    LD A,[S1_C1]
    CALL POLL_KEYPAD_SEGMENT
POLLER_DONE:
    RET
;; Debounces a controller's joystick segment: the fire button and the directions, and adds the spinner's count.
;; In: A = the segment, B = the controller's map byte, HL = its spinner count, IX = its values, IY = its debounce
;; bytes
POLL_JOYSTICK_SEGMENT:
    LD C,A
    BIT 1,B
    JR Z,POLL_FIRE
    CALL DEBOUNCE_JOYSTICK
    LD A,C
POLL_FIRE:
    BIT 0,B
    JR Z,POLL_SPINNER
    CALL DEBOUNCE_FIRE
    LD A,C
POLL_SPINNER:
    BIT 2,B
    JR Z,POLL_JOYSTICK_SEGMENT_DONE
    LD A,[HL]
    ADD A,[IX+$02]
    LD [IX+$02],A
    XOR A
    LD [HL],A
POLL_JOYSTICK_SEGMENT_DONE:
    RET
;; Debounces a controller's keypad segment: the arm button and the key.
;; In: A = the segment, B = the controller's map byte, IX = its values, IY = its debounce bytes
POLL_KEYPAD_SEGMENT:
    LD C,A
    BIT 3,B
    JR Z,POLL_KEYPAD
    CALL DEBOUNCE_ARM
    LD A,C
POLL_KEYPAD:
    BIT 4,B
    JR Z,POLL_KEYPAD_SEGMENT_DONE
    CALL DEBOUNCE_KEYPAD
POLL_KEYPAD_SEGMENT_DONE:
    RET
;; Debounces the keypad: a key's number is stored once two readings agree.
;; In: A = the keypad segment, IX = the controller's values, IY = its debounce bytes
DEBOUNCE_KEYPAD:
    PUSH BC
    PUSH DE
    PUSH HL
    AND $0F
    LD E,A
    LD B,[IY+KBD_OLD]
    LD A,[IY+KBD_STATE]
    CP $00
    JR NZ,DEBOUNCE_KEYPAD_STABLE
    LD A,E
    CP B
    JR Z,DEBOUNCE_KEYPAD_STEADY
    LD [IY+KBD_OLD],E
    JR DEBOUNCE_KEYPAD_DONE
DEBOUNCE_KEYPAD_STEADY:
    LD A,$01
    LD [IY+KBD_STATE],A
    LD HL,KEYPAD_TABLE
    LD D,$00
    ADD HL,DE
    LD A,[HL]
    LD [IX+$04],A
    JR DEBOUNCE_KEYPAD_DONE
DEBOUNCE_KEYPAD_STABLE:
    LD A,E
    CP B
    JR Z,DEBOUNCE_KEYPAD_DONE
    LD [IY+KBD_OLD],E
    XOR A
    LD [IY+KBD_STATE],A
DEBOUNCE_KEYPAD_DONE:
    POP HL
    POP DE
    POP BC
    RET
;; Debounces the fire button.
;; In: A = the joystick segment, IX = the controller's values, IY = its debounce bytes
DEBOUNCE_FIRE:
    PUSH BC
    PUSH DE
    AND $40
    LD E,A
    LD B,[IY+FIRE_OLD]
    LD A,[IY+FIRE_STATE]
    CP $00
    JR NZ,DEBOUNCE_FIRE_STABLE
    LD A,E
    CP B
    JR Z,DEBOUNCE_FIRE_STEADY
    LD [IY+FIRE_OLD],E
    JR DEBOUNCE_FIRE_DONE
DEBOUNCE_FIRE_STEADY:
    LD A,$01
    LD [IY+FIRE_STATE],A
    LD [IX+$00],E
    JR DEBOUNCE_FIRE_DONE
DEBOUNCE_FIRE_STABLE:
    LD A,E
    CP B
    JR Z,DEBOUNCE_FIRE_DONE
    LD [IY+FIRE_OLD],E
    XOR A
    LD [IY+FIRE_STATE],A
DEBOUNCE_FIRE_DONE:
    POP DE
    POP BC
    RET
;; Debounces the joystick's directions.
;; In: A = the joystick segment, IX = the controller's values, IY = its debounce bytes
DEBOUNCE_JOYSTICK:
    PUSH BC
    PUSH DE
    AND $0F
    LD E,A
    LD B,[IY+JOY_OLD]
    LD A,[IY+JOY_STATE]
    CP $00
    JR NZ,DEBOUNCE_JOYSTICK_STABLE
    LD A,E
    CP B
    JR Z,DEBOUNCE_JOYSTICK_STEADY
    LD [IY+JOY_OLD],E
    JR DEBOUNCE_JOYSTICK_DONE
DEBOUNCE_JOYSTICK_STEADY:
    LD A,$01
    LD [IY+JOY_STATE],A
    LD [IX+$01],E
    JR DEBOUNCE_JOYSTICK_DONE
DEBOUNCE_JOYSTICK_STABLE:
    LD A,E
    CP B
    JR Z,DEBOUNCE_JOYSTICK_DONE
    LD [IY+JOY_OLD],E
    XOR A
    LD [IY+JOY_STATE],A
DEBOUNCE_JOYSTICK_DONE:
    POP DE
    POP BC
    RET
;; Debounces the arm button.
;; In: A = the keypad segment, IX = the controller's values, IY = its debounce bytes
DEBOUNCE_ARM:
    PUSH BC
    PUSH DE
    AND $40
    LD E,A
    LD B,[IY+ARM_OLD]
    LD A,[IY+ARM_STATE]
    CP $00
    JR NZ,DEBOUNCE_ARM_STABLE
    LD A,E
    CP B
    JR Z,DEBOUNCE_ARM_STEADY
    LD [IY+ARM_OLD],E
    JR DEBOUNCE_ARM_DONE
DEBOUNCE_ARM_STEADY:
    LD A,$01
    LD [IY+ARM_STATE],A
    LD [IX+$03],E
    JR DEBOUNCE_ARM_DONE
DEBOUNCE_ARM_STABLE:
    LD A,E
    CP B
    JR Z,DEBOUNCE_ARM_DONE
    LD [IY+ARM_OLD],E
    XOR A
    LD [IY+ARM_STATE],A
DEBOUNCE_ARM_DONE:
    POP DE
    POP BC
    RET
;; The title screen: the COLECOVISION logo and the copyright in graphics mode I. With a cartridge, its name lines
;; from GAME_NAME, a delay of about 11 seconds (3 in the PAL OS7), and the game starts at START_GAME; without one, a
;; notice to turn the power off before inserting one, for about 66 seconds, then a blank screen for good.
TITLE_SCREEN:
    LD HL,$0000
    LD DE,$4000
    LD A,$00
    CALL DO_FILL_VRAM
    CALL DO_MODE_1
    CALL DO_LOAD_ASCII
    LD HL,LOGO_NAMES
    LD DE,$0060
TITLE_LOGO_PATTERN:
    PUSH HL
    PUSH DE
    LD A,[HL]
    CP $FF
    JR Z,TITLE_LOGO_DONE
    LD B,A
    INC B
    LD HL,LOGO_PATTERNS
    LD DE,$0008
TITLE_LOGO_FIND:
    DJNZ TITLE_LOGO_STEP
    POP DE
    PUSH DE
    LD IY,$0001
    LD A,$03
    CALL PUT_VRAM
    POP DE
    POP HL
    INC DE
    INC HL
    JR TITLE_LOGO_PATTERN
TITLE_LOGO_DONE:
    POP DE
    POP HL
    JR TITLE_TEXT
TITLE_LOGO_STEP:
    ADD HL,DE
    JR TITLE_LOGO_FIND
TITLE_TEXT:
    LD HL,TITLE_LOGO_TOP
    LD DE,$0085
    LD IY,$0016
    LD A,$02
    CALL PUT_VRAM
    LD HL,TITLE_LOGO_BOTTOM
    LD DE,$00A5
    LD IY,$0016
    LD A,$02
    CALL PUT_VRAM
    LD HL,TITLE_TRADEMARK
    LD DE,$009B
    LD IY,$0002
    LD A,$02
    CALL PUT_VRAM
    LD HL,TITLE_COPYRIGHT
    LD DE,$02AA
    LD IY,$000D
    LD A,$02
    CALL PUT_VRAM
    LD HL,TITLE_COLORS
    LD DE,$0000
    LD A,$04
    LD IY,$0012
    CALL PUT_VRAM
    LD B,$01
    LD C,$C0
    CALL WRITE_REGISTER
    LD HL,CARTRIDGE
    LD A,[HL]
    CP $AA
    JR NZ,TITLE_NO_CARTRIDGE
    INC HL
    LD A,[HL]
    CP $55
    JR NZ,TITLE_NO_CARTRIDGE
    LD HL,GAME_NAME
    CALL NAME_LENGTH
    LD DE,GAME_NAME
    LD HL,$0201
    CALL PUT_CENTERED
    LD HL,GAME_NAME
    CALL NAME_LENGTH
    INC HL
    LD D,H
    LD E,L
    CALL NAME_LENGTH
    LD HL,$01C1
    CALL PUT_CENTERED
    LD HL,GAME_NAME
    CALL NAME_LENGTH
    INC HL
    CALL NAME_LENGTH
    INC HL
    LD DE,$02AC
    LD IY,$0004
    LD A,$02
    CALL PUT_VRAM
    CALL TITLE_DELAY
    LD B,$01
    LD C,$80
    CALL WRITE_REGISTER
    LD HL,[START_GAME]
    JP [HL]
TITLE_NO_CARTRIDGE:
    LD HL,TITLE_TURN_GAME_OFF
    LD DE,$01AA
    LD IY,$000D
    LD A,$02
    CALL PUT_VRAM
    LD HL,TITLE_BEFORE_INSERTING
    LD DE,$01E4
    LD IY,$001A
    LD A,$02
    CALL PUT_VRAM
    LD HL,TITLE_OR_EXPANSION
    LD DE,$0227
    LD IY,$0014
    LD A,$02
    CALL PUT_VRAM
    LD HL,$8A00
    CALL DELAY
    LD B,$01
    LD C,$80
    CALL WRITE_REGISTER
TITLE_HANG:
    JR TITLE_HANG
;; The title's color table, a byte for each group of eight names: transparent for the first three, white on
;; transparent for the font's, and a color for each of the logo's.
TITLE_COLORS:
    .byte $00, $00, $00, $F0, $F0, $F0, $F0, $F0, $F0, $F0, $F0, $F0, $D0, $80, $90, $B0
    .byte $30, $40
;; The logo's two rows of names.
TITLE_LOGO_TOP:
    .byte $60, $61, $68, $69, $70, $71, $78, $79, $80, $81, $88, $89, $64, $65, $6C, $74
    .byte $75, $7C, $84, $85, $8C, $8D
TITLE_LOGO_BOTTOM:
    .byte $62, $63, $6A, $6B, $72, $73, $7A, $7B, $82, $83, $8A, $8B, $66, $67, $6D, $76
    .byte $77, $7D, $86, $87, $8E, $8F
TITLE_TURN_GAME_OFF:
    .byte "TURN GAME OFF"
TITLE_BEFORE_INSERTING:
    .byte "BEFORE INSERTING CARTRIDGE"
TITLE_OR_EXPANSION:
    .byte "OR EXPANSION MODULE."
TITLE_COPYRIGHT:
    .byte COPYRIGHT_SIGN, " 1982 COLECO"
TITLE_TRADEMARK:
    .byte TRADEMARK_SIGN, TRADEMARK_SIGN + 1
;; The logo's patterns, which LOGO_NAMES puts at names $60 on.
LOGO_PATTERNS:
    .byte $00, $00, $00, $00, $00, $00, $00, $00 ; 0
    .byte $3F, $7F, $FF, $FF, $F3, $F3, $F0, $F0 ; 1
    .byte $00, $80, $C0, $C0, $C0, $C0, $00, $00 ; 2
    .byte $3F, $7F, $FF, $FF, $F3, $F3, $F3, $F3 ; 3
    .byte $00, $80, $C0, $C0, $C0, $C0, $C0, $C0 ; 4
    .byte $F0, $F0, $F0, $F0, $F0, $F0, $F0, $F0 ; 5
    .byte $FF, $FF, $FF, $F0, $F0, $FF, $FF, $FF ; 6
    .byte $C0, $C0, $C0, $00, $00, $00, $00, $00 ; 7
    .byte $F1, $F1, $F1, $7B, $7B, $7B, $3F, $3F ; 8
    .byte $E0, $E0, $E0, $C0, $C0, $C0, $80, $80 ; 9
    .byte $1F, $3F, $7F, $79, $78, $7F, $7F, $3F ; 10
    .byte $80, $C0, $E0, $E0, $00, $80, $C0, $E0 ; 11
    .byte $F3, $F3, $FB, $FB, $FB, $FF, $FF, $FF ; 12
    .byte $C0, $C0, $C0, $C0, $C0, $C0, $C0, $C0 ; 13
    .byte $F3, $F3, $FF, $FF, $7F, $3F, $00, $00 ; 14
    .byte $C0, $C0, $C0, $C0, $80, $00, $00, $00 ; 15
    .byte $F0, $F0, $FF, $FF, $FF, $FF, $00, $00 ; 16
    .byte $00, $00, $C0, $C0, $C0, $C0, $00, $00 ; 17
    .byte $3F, $1F, $1F, $1F, $0E, $0E, $00, $00 ; 18
    .byte $80, $00, $00, $00, $00, $00, $00, $00 ; 19
    .byte $F0, $F0, $F0, $F0, $F0, $F0, $00, $00 ; 20
    .byte $1F, $01, $79, $7F, $3F, $1F, $00, $00 ; 21
    .byte $E0, $E0, $E0, $E0, $C0, $80, $00, $00 ; 22
    .byte $FF, $F7, $F7, $F7, $F3, $F3, $00, $00 ; 23
    .byte $C0, $C0, $C0, $C0, $C0, $C0, $00, $00 ; 24
;; The font: patterns for characters $1D to $7F ($1D the copyright sign, $1E and $1F a trademark sign), from
;; which LOAD_ASCII loads $1D-$7C.
FONT:
    .byte $7E, $81, $BD, $A1, $A1, $BD, $81, $7E ; $1D copyright
    .byte $1F, $04, $04, $04, $00, $00, $00, $00 ; $1E trademark, left
    .byte $44, $6C, $54, $54, $00, $00, $00, $00 ; $1F trademark, right
FONT_SPACE:
    .byte $00, $00, $00, $00, $00, $00, $00, $00 ; $20 space
    .byte $20, $20, $20, $20, $20, $00, $20, $00 ; $21 '!'
    .byte $50, $50, $50, $00, $00, $00, $00, $00 ; $22 '"'
    .byte $50, $50, $F8, $50, $F8, $50, $50, $00 ; $23 '#'
    .byte $20, $78, $A0, $70, $28, $F0, $20, $00 ; $24 '$'
    .byte $C0, $C8, $10, $20, $40, $98, $18, $00 ; $25 '%'
    .byte $40, $A0, $A0, $40, $A8, $90, $68, $00 ; $26 '&'
    .byte $20, $20, $20, $00, $00, $00, $00, $00 ; $27 "'"
    .byte $20, $40, $80, $80, $80, $40, $20, $00 ; $28 '('
    .byte $20, $10, $08, $08, $08, $10, $20, $00 ; $29 ')'
    .byte $20, $A8, $70, $20, $70, $A8, $20, $00 ; $2A '*'
    .byte $00, $20, $20, $F8, $20, $20, $00, $00 ; $2B '+'
    .byte $00, $00, $00, $00, $20, $20, $40, $00 ; $2C ','
    .byte $00, $00, $00, $F8, $00, $00, $00, $00 ; $2D '-'
    .byte $00, $00, $00, $00, $00, $00, $20, $00 ; $2E '.'
    .byte $00, $08, $10, $20, $40, $80, $00, $00 ; $2F '/'
FONT_DIGITS:
    .byte $70, $88, $98, $A8, $C8, $88, $70, $00 ; $30 '0'
    .byte $20, $60, $20, $20, $20, $20, $70, $00 ; $31 '1'
    .byte $70, $88, $08, $30, $40, $80, $F8, $00 ; $32 '2'
    .byte $F8, $08, $10, $30, $08, $88, $70, $00 ; $33 '3'
    .byte $10, $30, $50, $90, $F8, $10, $10, $00 ; $34 '4'
    .byte $F8, $80, $F0, $08, $08, $88, $70, $00 ; $35 '5'
    .byte $38, $40, $80, $F0, $88, $88, $70, $00 ; $36 '6'
    .byte $F8, $08, $10, $20, $40, $40, $40, $00 ; $37 '7'
    .byte $70, $88, $88, $70, $88, $88, $70, $00 ; $38 '8'
    .byte $70, $88, $88, $78, $08, $10, $E0, $00 ; $39 '9'
    .byte $00, $00, $20, $00, $20, $00, $00, $00 ; $3A ':'
    .byte $00, $00, $20, $00, $20, $20, $40, $00 ; $3B ';'
    .byte $10, $20, $40, $80, $40, $20, $10, $00 ; $3C '<'
    .byte $00, $00, $F8, $00, $F8, $00, $00, $00 ; $3D '='
    .byte $40, $20, $10, $08, $10, $20, $40, $00 ; $3E '>'
    .byte $70, $88, $10, $20, $20, $00, $20, $00 ; $3F '?'
    .byte $70, $88, $A8, $B8, $B0, $80, $78, $00 ; $40 '@'
FONT_LETTERS:
    .byte $20, $50, $88, $88, $F8, $88, $88, $00 ; $41 'A'
    .byte $F0, $88, $88, $F0, $88, $88, $F0, $00 ; $42 'B'
    .byte $70, $88, $80, $80, $80, $88, $70, $00 ; $43 'C'
    .byte $F0, $88, $88, $88, $88, $88, $F0, $00 ; $44 'D'
    .byte $F8, $80, $80, $F0, $80, $80, $F8, $00 ; $45 'E'
    .byte $F8, $80, $80, $F0, $80, $80, $80, $00 ; $46 'F'
    .byte $78, $80, $80, $80, $98, $88, $78, $00 ; $47 'G'
    .byte $88, $88, $88, $F8, $88, $88, $88, $00 ; $48 'H'
    .byte $70, $20, $20, $20, $20, $20, $70, $00 ; $49 'I'
    .byte $08, $08, $08, $08, $08, $88, $70, $00 ; $4A 'J'
    .byte $88, $90, $A0, $C0, $A0, $90, $88, $00 ; $4B 'K'
    .byte $80, $80, $80, $80, $80, $80, $F8, $00 ; $4C 'L'
    .byte $88, $D8, $A8, $A8, $88, $88, $88, $00 ; $4D 'M'
    .byte $88, $88, $C8, $A8, $98, $88, $88, $00 ; $4E 'N'
    .byte $70, $88, $88, $88, $88, $88, $70, $00 ; $4F 'O'
    .byte $F0, $88, $88, $F0, $80, $80, $80, $00 ; $50 'P'
    .byte $70, $88, $88, $88, $A8, $90, $68, $00 ; $51 'Q'
    .byte $F0, $88, $88, $F0, $A0, $90, $88, $00 ; $52 'R'
    .byte $70, $88, $80, $70, $08, $88, $70, $00 ; $53 'S'
    .byte $F8, $20, $20, $20, $20, $20, $20, $00 ; $54 'T'
    .byte $88, $88, $88, $88, $88, $88, $70, $00 ; $55 'U'
    .byte $88, $88, $88, $88, $88, $50, $20, $00 ; $56 'V'
    .byte $88, $88, $88, $A8, $A8, $D8, $88, $00 ; $57 'W'
    .byte $88, $88, $50, $20, $50, $88, $88, $00 ; $58 'X'
    .byte $88, $88, $50, $20, $20, $20, $20, $00 ; $59 'Y'
    .byte $F8, $08, $10, $20, $40, $80, $F8, $00 ; $5A 'Z'
    .byte $F8, $C0, $C0, $C0, $C0, $C0, $F8, $00 ; $5B '['
    .byte $00, $80, $40, $20, $10, $08, $00, $00 ; $5C '\'
    .byte $F8, $18, $18, $18, $18, $18, $F8, $00 ; $5D ']'
    .byte $00, $00, $20, $50, $88, $00, $00, $00 ; $5E '^'
    .byte $00, $00, $00, $00, $00, $00, $00, $F8 ; $5F '_'
    .byte $40, $20, $10, $00, $00, $00, $00, $00 ; $60 '`'
    .byte $00, $00, $70, $88, $F8, $88, $88, $00 ; $61 'a'
    .byte $00, $00, $F0, $48, $70, $48, $F0, $00 ; $62 'b'
    .byte $00, $00, $78, $80, $80, $80, $78, $00 ; $63 'c'
    .byte $00, $00, $F0, $48, $48, $48, $F0, $00 ; $64 'd'
    .byte $00, $00, $F0, $80, $E0, $80, $F0, $00 ; $65 'e'
    .byte $00, $00, $F0, $80, $E0, $80, $80, $00 ; $66 'f'
    .byte $00, $00, $78, $80, $B8, $88, $70, $00 ; $67 'g'
    .byte $00, $00, $88, $88, $F8, $88, $88, $00 ; $68 'h'
    .byte $00, $00, $F8, $20, $20, $20, $F8, $00 ; $69 'i'
    .byte $00, $00, $70, $20, $20, $A0, $E0, $00 ; $6A 'j'
    .byte $00, $00, $90, $A0, $C0, $A0, $90, $00 ; $6B 'k'
    .byte $00, $00, $80, $80, $80, $80, $F8, $00 ; $6C 'l'
    .byte $00, $00, $88, $D8, $A8, $88, $88, $00 ; $6D 'm'
    .byte $00, $00, $88, $C8, $A8, $98, $88, $00 ; $6E 'n'
    .byte $00, $00, $F8, $88, $88, $88, $F8, $00 ; $6F 'o'
    .byte $00, $00, $F0, $88, $F0, $80, $80, $00 ; $70 'p'
    .byte $00, $00, $F8, $88, $A8, $90, $E0, $00 ; $71 'q'
    .byte $00, $00, $F8, $88, $F8, $A0, $90, $00 ; $72 'r'
    .byte $00, $00, $78, $80, $70, $08, $F0, $00 ; $73 's'
    .byte $00, $00, $F8, $20, $20, $20, $20, $00 ; $74 't'
    .byte $00, $00, $88, $88, $88, $88, $70, $00 ; $75 'u'
    .byte $00, $00, $88, $88, $90, $A0, $40, $00 ; $76 'v'
    .byte $00, $00, $88, $88, $A8, $D8, $88, $00 ; $77 'w'
    .byte $00, $00, $88, $60, $20, $60, $88, $00 ; $78 'x'
    .byte $00, $00, $88, $50, $20, $20, $20, $00 ; $79 'y'
    .byte $00, $00, $F8, $10, $20, $40, $F8, $00 ; $7A 'z'
    .byte $38, $40, $20, $C0, $20, $40, $38, $00 ; $7B '{'
    .byte $40, $20, $10, $08, $10, $20, $40, $00 ; $7C '|'
    .byte $E0, $10, $20, $18, $20, $10, $E0, $00 ; $7D '}'
    .byte $40, $A8, $10, $00, $00, $00, $00, $00 ; $7E '~'
    .byte $A8, $50, $A8, $50, $A8, $50, $A8, $00 ; $7F checkerboard
;; Which logo pattern goes at each name from $60; $FF ends the list.
LOGO_NAMES:
    .byte 1, 2, 14, 15, 8, 9, 18, 19
    .byte 3, 4, 14, 15, 5, 20, 0, 0
    .byte 5, 0, 16, 17, 10, 11, 21, 22
    .byte 6, 7, 16, 17, 5, 20, 0, 0
    .byte 1, 2, 14, 15, 3, 4, 14, 15
    .byte 3, 4, 14, 15, 12, 13, 23, 24
    .byte $FF
;; FILL_VRAM's code: writes A into DE bytes of video RAM from HL.
;; In: HL = the address, DE = the count, A = the byte
DO_FILL_VRAM:
    LD C,A
    LD A,L
    OUT [VDP_CONTROL],A
    LD A,H
    OR $40
    OUT [VDP_CONTROL],A
FILL_VRAM_NEXT:
    LD A,C
    OUT [VDP_DATA],A
    DEC DE
    LD A,D
    OR E
    JR NZ,FILL_VRAM_NEXT
    CALL READ_REGISTER
    RET
;; MODE_1's code: graphics mode I with the display off, and OS7's places for the tables: patterns at $0000, sprite
;; attributes at $1B00, names at $1800, colors at $2000, sprite patterns at $3800; register 7 0, a transparent
;; backdrop.
DO_MODE_1:
    LD B,$00
    LD C,$00
    CALL WRITE_REGISTER
    LD B,$01
    LD C,$80
    CALL WRITE_REGISTER
    LD A,$02
    LD HL,$1800
    CALL INIT_TABLE
    LD A,$04
    LD HL,$2000
    CALL INIT_TABLE
    LD A,$03
    LD HL,$0000
    CALL INIT_TABLE
    LD A,$00
    LD HL,$1B00
    CALL INIT_TABLE
    LD A,$01
    LD HL,$3800
    CALL INIT_TABLE
    LD B,$07
    LD C,$00
    CALL WRITE_REGISTER
    RET
;; LOAD_ASCII's code: the font's characters $1D-$7C into the pattern generator table at their codes, and a blank
;; pattern at its entry 0.
DO_LOAD_ASCII:
    LD HL,FONT
    LD DE,$001D
    LD IY,$0060
    LD A,$03
    CALL PUT_VRAM
    LD HL,FONT_SPACE
    LD DE,$0000
    LD IY,$0001
    LD A,$03
    CALL PUT_VRAM
    RET
;; Counts a GAME_NAME line's characters, up to its '/'.
;; In: HL = the line
;; Out: BC = its length, HL = its '/'
;;
NAME_LENGTH:
    LD BC,$0000
NAME_LENGTH_NEXT:
    LD A,[HL]
    CP $2F
    RET Z
    INC HL
    INC BC
    JR NAME_LENGTH_NEXT
;; Writes a line of the title, centered in a row.
;; In: DE = the line, BC = its length, HL = the row's name address (column 1)
PUT_CENTERED:
    PUSH BC
    POP IY
    LD A,$20
    SBC A,C
    RRA
    LD B,$00
    LD C,A
    ADD HL,BC
    LD B,H
    LD C,L
    LD H,D
    LD L,E
    LD D,B
    LD E,C
    LD A,$02
    CALL PUT_VRAM
    RET
;; The title's delay before the game starts: shorter in the PAL OS7.
TITLE_DELAY:
.if PAL
    LD HL,$0600
.else
    LD HL,$1700
.endif
;; Waits HL times about 255 loops.
;; In: HL = the count
DELAY:
    LD DE,$00FF
DELAY_INNER:
    DEC DE
    LD A,D
    OR E
    JR NZ,DELAY_INNER
    DEC HL
    LD A,H
    OR L
    JR NZ,DELAY
    RET
;; GAME_OPT's code: the screen of game options: "1 = SKILL 1/ONE PLAYER" to "8 = SKILL 4/TWO PLAYERS".
DO_GAME_OPT:
    LD HL,$0000
    LD DE,$4000
    LD A,$00
    CALL FILL_VRAM
    CALL MODE_1

    ; Register 15, which the video display processor takes as register 7: a dark blue backdrop.
    LD B,$0F
    LD C,$04
    CALL WRITE_REGISTER
    CALL LOAD_ASCII
    LD HL,OPTION_SELECT
    LD DE,$0025
    LD IY,$0016
    LD A,$02
    CALL PUT_VRAM
    LD HL,OPTION_PRESS
    LD DE,$0065
    LD IY,$0017
    LD A,$02
    CALL PUT_VRAM
    LD DE,$00C5
    CALL PUT_OPTION_LINE
    LD DE,$0105
    CALL PUT_OPTION_LINE
    LD DE,$0145
    CALL PUT_OPTION_LINE
    LD DE,$0185
    CALL PUT_OPTION_LINE
    LD DE,$01E5
    CALL PUT_OPTION_LINE
    LD DE,$0225
    CALL PUT_OPTION_LINE
    LD DE,$0265
    CALL PUT_OPTION_LINE
    LD DE,$02A5
    CALL PUT_OPTION_LINE
    LD DE,$0105
    CALL PUT_OPTION_2
    LD DE,$0145
    CALL PUT_OPTION_3
    LD DE,$0185
    CALL PUT_OPTION_4
    LD HL,OPTION_DIGITS + 3
    LD DE,$01E5
    CALL PUT_OPTION_CHARACTER
    LD HL,OPTION_DIGITS + 4
    LD DE,$0225
    CALL PUT_OPTION_CHARACTER
    LD HL,OPTION_DIGITS + 5
    LD DE,$0265
    CALL PUT_OPTION_CHARACTER
    LD HL,OPTION_DIGITS + 6
    LD DE,$02A5
    CALL PUT_OPTION_CHARACTER
    LD DE,$010F
    CALL PUT_OPTION_2
    LD DE,$014F
    CALL PUT_OPTION_3
    LD DE,$018F
    CALL PUT_OPTION_4
    LD DE,$01F1
    CALL PUT_OPTION_TWO
    LD DE,$0231
    CALL PUT_OPTION_TWO
    LD DE,$0271
    CALL PUT_OPTION_TWO
    LD DE,$02B1
    CALL PUT_OPTION_TWO
    LD DE,$022F
    CALL PUT_OPTION_2
    LD DE,$026F
    CALL PUT_OPTION_3
    LD DE,$02AF
    CALL PUT_OPTION_4
    LD DE,$01FB
    CALL PUT_OPTION_PLURAL
    LD DE,$023B
    CALL PUT_OPTION_PLURAL
    LD DE,$027B
    CALL PUT_OPTION_PLURAL
    LD DE,$02BB
    CALL PUT_OPTION_PLURAL
    LD HL,[COLORTABLE]
    LD DE,$0020
    LD A,$F4
    CALL FILL_VRAM
    LD B,$01
    LD C,$C0
    CALL WRITE_REGISTER
    RET
OPTION_SELECT:
    .byte "TO SELECT GAME OPTION,"
OPTION_PRESS:
    .byte "PRESS BUTTON ON KEYPAD."
OPTION_LINE:
    .byte "1 = SKILL 1/ONE PLAYER"
OPTION_DIGITS:
    .byte "2345678"
OPTION_TWO:
    .byte "TWO"
OPTION_PLURAL:
    .byte "S"
;; Writes an option's line at DE, as for option 1.
PUT_OPTION_LINE:
    LD HL,OPTION_LINE
    LD IY,$0016
    LD A,$02
    CALL PUT_VRAM
    RET
PUT_OPTION_2:
    LD HL,OPTION_DIGITS
    JR PUT_OPTION_CHARACTER
PUT_OPTION_3:
    LD HL,OPTION_DIGITS + 1
    JR PUT_OPTION_CHARACTER
PUT_OPTION_4:
    LD HL,OPTION_DIGITS + 2
;; Writes the character at HL to the name at DE.
PUT_OPTION_CHARACTER:
    LD IY,$0001
    LD A,$02
    CALL PUT_VRAM
    RET
PUT_OPTION_TWO:
    LD HL,OPTION_TWO
    LD IY,$0003
    LD A,$02
    CALL PUT_VRAM
    RET
PUT_OPTION_PLURAL:
    LD HL,OPTION_PLURAL
    LD IY,$0001
    LD A,$02
    CALL PUT_VRAM
    RET
;; INIT_TABLEP's parameters: the table (a byte) and its address (a word).
INIT_TABLE_PARAMETERS:
    .word 2, 1, 2
;; INIT_TABLEP's code: INIT_TABLE for a Pascal program.
DO_INIT_TABLEP:
    LD BC,INIT_TABLE_PARAMETERS
    LD DE,PARAM_AREA
    CALL GET_PARAMETERS
    LD A,[PARAM_AREA]
    LD HL,[PARAM_AREA + 1]
;; INIT_TABLE's code: keeps table A's address in VRAM_ADDR_TABLE and sets its register. In graphics mode II the
;; pattern and color tables may be at $0000 or $2000 only, with their address masks set.
;; In: A = the table: 0 sprite attributes, 1 sprite patterns, 2 names, 3 patterns, 4 colors; HL = its address
DO_INIT_TABLE:
    LD C,A
    LD B,$00
    LD IX,VRAM_ADDR_TABLE
    ADD IX,BC
    ADD IX,BC
    LD [IX+$00],L
    LD [IX+$01],H
    LD A,[VDP_MODE_WORD]
    BIT 1,A
    JR Z,INIT_TABLE_SHIFT
    LD A,C
    CP $03
    JR Z,INIT_TABLE_MODE_2_PATTERNS
    CP $04
    JR Z,INIT_TABLE_MODE_2_COLORS
    JR INIT_TABLE_SHIFT
INIT_TABLE_MODE_2_PATTERNS:
    LD B,$04
    LD A,L
    OR H
    JR NZ,INIT_TABLE_PATTERNS_HIGH
    LD C,$03
    JR INIT_TABLE_WRITE
INIT_TABLE_PATTERNS_HIGH:
    LD C,$07
    JR INIT_TABLE_WRITE
INIT_TABLE_MODE_2_COLORS:
    LD B,$03
    LD A,L
    OR H
    JR NZ,INIT_TABLE_COLORS_HIGH
    LD C,$7F
    JR INIT_TABLE_WRITE
INIT_TABLE_COLORS_HIGH:
    LD C,$FF
    JR INIT_TABLE_WRITE
INIT_TABLE_SHIFT:
    LD IY,TABLE_REGISTERS
    ADD IY,BC
    ADD IY,BC
    LD A,[IY+$00]
    LD B,[IY+$01]
INIT_TABLE_SHIFT_NEXT:
    SRL H
    RR L
    DEC A
    JR NZ,INIT_TABLE_SHIFT_NEXT
    LD C,L
INIT_TABLE_WRITE:
    CALL DO_WRITE_REGISTER
    RET
;; For each table, how far its address shifts for its register, and the register.
TABLE_REGISTERS:
    .byte $07, $05, $0B, $06, $0A, $02, $0B, $04, $06, $03
;; GET_VRAMP's parameters: the table (a byte), the first item (two bytes), the buffer (by reference) and the
;; count (a word).
GET_VRAM_PARAMETERS:
    .word 5, 1, 1, 1, BY_REFERENCE, 2
;; GET_VRAMP's code: GET_VRAM for a Pascal program.
DO_GET_VRAMP:
    LD BC,GET_VRAM_PARAMETERS
    LD DE,PARAM_AREA
    CALL GET_PARAMETERS
    LD A,[PARAM_AREA]
    LD DE,[PARAM_AREA + 1]
    LD IY,[PARAM_AREA + 5]
    LD HL,[PARAM_AREA + 3]
;; GET_VRAM's code: reads IY items of table A from item DE into HL.
;; In: A = the table, DE = the first item, HL = the buffer, IY = the count
DO_GET_VRAM:
    CALL TABLE_ITEM_ADDRESS
    CALL DO_READ_VRAM
    RET
;; Gives an item's address in a table and the bytes in a count of them: four bytes a sprite's attributes, eight a
;; pattern, one a name, eight a color in graphics mode II and one in mode I.
;; In: A = the table, DE = the item, IY = the count
;; Out: DE = its address, BC = the bytes (also in SAVED_COUNT)
TABLE_ITEM_ADDRESS:
    LD [SAVED_COUNT],IY
    LD IX,VRAM_ADDR_TABLE
    LD C,A
    LD B,$00
    CP $04
    JR NZ,TABLE_ITEM_SHIFT
    LD A,[VDP_MODE_WORD]
    BIT 1,A
    JR Z,TABLE_ITEM_ADD
TABLE_ITEM_SHIFT:
    LD IY,TABLE_ITEM_SHIFTS
    ADD IY,BC
    LD A,[IY+$00]
    CP $00
    JR Z,TABLE_ITEM_ADD
TABLE_ITEM_SHIFT_INDEX:
    SLA E
    RL D
    DEC A
    JR NZ,TABLE_ITEM_SHIFT_INDEX
    PUSH BC
    LD BC,[SAVED_COUNT]
    LD A,[IY+$00]
    CP $00
    JR Z,TABLE_ITEM_SHIFTED
TABLE_ITEM_SHIFT_COUNT:
    SLA C
    RL B
    DEC A
    JR NZ,TABLE_ITEM_SHIFT_COUNT
    LD [SAVED_COUNT],BC
TABLE_ITEM_SHIFTED:
    POP BC
TABLE_ITEM_ADD:
    PUSH HL
    ADD IX,BC
    ADD IX,BC
    LD L,[IX+$00]
    LD H,[IX+$01]
    ADD HL,DE
    EX DE,HL
    POP HL
    LD BC,[SAVED_COUNT]
    RET
;; For each table, the shift that turns an item number into its offset.
TABLE_ITEM_SHIFTS:
    .byte $02, $03, $00, $03, $03
;; PUT_VRAMP's parameters, as GET_VRAMP's.
PUT_VRAM_PARAMETERS:
    .word 5, 1, 1, 1, BY_REFERENCE, 2
;; PUT_VRAMP's code: PUT_VRAM for a Pascal program.
DO_PUT_VRAMP:
    LD BC,PUT_VRAM_PARAMETERS
    LD DE,PARAM_AREA
    CALL GET_PARAMETERS
    LD A,[PARAM_AREA]
    LD DE,[PARAM_AREA + 1]
    LD IY,[PARAM_AREA + 5]
    LD HL,[PARAM_AREA + 3]
;; PUT_VRAM's code: writes IY items of table A from HL to item DE. Sprite attributes go to LOCAL_SPR_TBL in RAM
;; while MUX_SPRITES is set.
;; In: A = the table, DE = the first item, HL = the buffer, IY = the count
DO_PUT_VRAM:
    PUSH AF
    CP $00
    JR NZ,PUT_VRAM_TO_VRAM
    LD A,[MUX_SPRITES]
    CP $01
    JR NZ,PUT_VRAM_TO_VRAM
    POP AF
    PUSH HL
    LD HL,[LOCAL_SPR_TBL]
    LD A,E
    SLA A
    SLA A
    LD E,A
    ADD HL,DE
    EX DE,HL
    PUSH IY
    POP BC
    LD A,C
    SLA A
    SLA A
    LD C,A
    POP HL
    LDIR
    JR PUT_VRAM_DONE
PUT_VRAM_TO_VRAM:
    POP AF
    CALL TABLE_ITEM_ADDRESS
    CALL DO_WRITE_VRAM
PUT_VRAM_DONE:
    RET
;; INIT_SPR_ORDERP's parameters: the number of sprites (a byte).
INIT_SPR_ORDER_PARAMETERS:
    .word 1, 1
;; INIT_SPR_ORDERP's code: INIT_SPR_ORDER for a Pascal program.
DO_INIT_SPR_ORDERP:
    LD BC,INIT_SPR_ORDER_PARAMETERS
    LD DE,PARAM_AREA
    CALL GET_PARAMETERS
    LD A,[PARAM_AREA]
;; INIT_SPR_ORDER's code: sets SPRITE_ORDER's list to 0, 1, 2 and on, A entries.
;; In: A = the number of sprites
DO_INIT_SPR_ORDER:
    LD B,A
    XOR A
    LD HL,[SPRITE_ORDER]
INIT_SPR_ORDER_NEXT:
    LD [HL],A
    INC HL
    INC A
    CP B
    JR NZ,INIT_SPR_ORDER_NEXT
    RET
;; WR_SPR_NM_TBLP's parameters: the number of sprites (a byte).
WR_SPR_NM_TBL_PARAMETERS:
    .word 1, 1
;; WR_SPR_NM_TBLP's code: WR_SPR_NM_TBL for a Pascal program.
DO_WR_SPR_NM_TBLP:
    LD BC,WR_SPR_NM_TBL_PARAMETERS
    LD DE,PARAM_AREA
    CALL GET_PARAMETERS
    LD A,[PARAM_AREA]
;; WR_SPR_NM_TBL's code: writes A sprites' attributes from LOCAL_SPR_TBL to the sprite attribute table, in
;; SPRITE_ORDER's order, so sprites can take turns at the front.
;; In: A = the number of sprites
DO_WR_SPR_NM_TBL:
    LD IX,[SPRITE_ORDER]
    PUSH AF
    LD IY,VRAM_ADDR_TABLE
    LD E,[IY+$00]
    LD D,[IY+$01]
    LD A,E
    OUT [VDP_CONTROL],A
    LD A,D
    OR $40
    OUT [VDP_CONTROL],A
    POP AF
WR_SPR_NM_TBL_SPRITE:
    LD HL,[LOCAL_SPR_TBL]
    LD C,[IX+$00]
    INC IX
    LD B,$00
    ADD HL,BC
    ADD HL,BC
    ADD HL,BC
    ADD HL,BC
    LD B,$04
    LD C,VDP_DATA
WR_SPR_NM_TBL_BYTE:
    OUTI
    NOP
    NOP
    JR NZ,WR_SPR_NM_TBL_BYTE
    DEC A
    JR NZ,WR_SPR_NM_TBL_SPRITE
    RET
;; WRITE_REGISTERP's parameters: the register and the value (bytes).
WRITE_REGISTER_PARAMETERS:
    .word 2, 1, 1
;; WRITE_REGISTERP's code: WRITE_REGISTER for a Pascal program.
DO_WRITE_REGISTERP:
    LD BC,WRITE_REGISTER_PARAMETERS
    LD DE,PARAM_AREA
    CALL GET_PARAMETERS
    LD HL,[PARAM_AREA]
    LD C,H
    LD B,L
;; WRITE_REGISTER's code: writes C to the video display processor's register B, keeping registers 0 and 1 in
;; VDP_MODE_WORD.
;; In: B = the register, C = the value
DO_WRITE_REGISTER:
    LD A,C
    OUT [VDP_CONTROL],A
    LD A,B
    ADD A,$80
    OUT [VDP_CONTROL],A
    LD A,B
    CP $00
    JR NZ,WRITE_REGISTER_NOT_0
    LD A,C
    LD [VDP_MODE_WORD],A
WRITE_REGISTER_NOT_0:
    LD A,B
    CP $01
    JR NZ,WRITE_REGISTER_DONE
    LD A,C
    LD [VDP_MODE_WORD + 1],A
WRITE_REGISTER_DONE:
    RET
;; WRITE_VRAMP's parameters: the buffer (by reference), the address and the count (words).
WRITE_VRAM_PARAMETERS:
    .word 3, BY_REFERENCE, 2, 2
;; WRITE_VRAMP's code: WRITE_VRAM for a Pascal program.
DO_WRITE_VRAMP:
    LD BC,WRITE_VRAM_PARAMETERS
    LD DE,PARAM_AREA
    CALL GET_PARAMETERS
    LD HL,[PARAM_AREA]
    LD DE,[PARAM_AREA + 2]
    LD BC,[PARAM_AREA + 4]
;; WRITE_VRAM's code: writes BC bytes from HL to video RAM at DE; but when B and C are both not 0, 256 fewer (C,
;; then 256 for each of B - 1), and a count of 0 writes 256.
;; In: HL = the bytes, DE = the address, BC = the count
DO_WRITE_VRAM:
    PUSH HL
    PUSH DE
    POP HL
    LD DE,$4000
    ADD HL,DE
    LD A,L
    OUT [VDP_CONTROL],A
    LD A,H
    OUT [VDP_CONTROL],A
    PUSH BC
    POP DE
    POP HL
    LD C,VDP_DATA
    LD B,E
WRITE_VRAM_BYTE:
    OUTI
    NOP
    NOP
    JP NZ,WRITE_VRAM_BYTE
    DEC D
    JP M,WRITE_VRAM_DONE
    JR NZ,WRITE_VRAM_BYTE
WRITE_VRAM_DONE:
    RET
;; READ_VRAMP's parameters, as WRITE_VRAMP's.
READ_VRAM_PARAMETERS:
    .word 3, BY_REFERENCE, 2, 2
;; READ_VRAMP's code: READ_VRAM for a Pascal program.
DO_READ_VRAMP:
    LD BC,READ_VRAM_PARAMETERS
    LD DE,PARAM_AREA
    CALL GET_PARAMETERS
    LD HL,[PARAM_AREA]
    LD DE,[PARAM_AREA + 2]
    LD BC,[PARAM_AREA + 4]
;; READ_VRAM's code: reads BC bytes of video RAM at DE into HL; but when B and C are both not 0, 256 fewer (C,
;; then 256 for each of B - 1), and a count of 0 reads 256.
;; In: HL = the buffer, DE = the address, BC = the count
DO_READ_VRAM:
    LD A,E
    OUT [VDP_CONTROL],A
    LD A,D
    OUT [VDP_CONTROL],A
;; The operand byte of the OUT above, the video display processor's control port; CVPG Appendix F lists its address.
CTRL_PORT_PTR = * - 1
    PUSH BC
    POP DE
    LD C,VDP_DATA
;; The operand byte of the LD above, the video display processor's data port; CVPG Appendix F lists its address.
DATA_PORT_PTR = * - 1
    LD B,E
READ_VRAM_BYTE:
    INI
    NOP
    NOP
    JP NZ,READ_VRAM_BYTE
    DEC D
    JP M,READ_VRAM_DONE
    JR NZ,READ_VRAM_BYTE
READ_VRAM_DONE:
    RET
;; READ_REGISTER's code: reads the video display processor's status, which also clears its interrupt.
;; Out: A = the status
DO_READ_REGISTER:
    IN A,[VDP_CONTROL]
    RET
;; REFLECT_VERTICAL's code: each of BC generators from DE, mirrored left to right, into the generators from HL,
;; in table A.
;; In: A = the table, DE = the first source, HL = the first destination, BC = the count
DO_REFLECT_VERTICAL:
    LD IX,TRANSFORM_REFLECT_VERTICAL
    JR TRANSFORM
;; REFLECT_HORIZONTAL's code: as REFLECT_VERTICAL, flipped top to bottom.
DO_REFLECT_HORIZONTAL:
    LD IX,TRANSFORM_REFLECT_HORIZONTAL
    JR TRANSFORM
;; ROTATE_90's code: as REFLECT_VERTICAL, turned a quarter.
DO_ROTATE_90:
    LD IX,TRANSFORM_ROTATE_90
    JR TRANSFORM
;; ENLARGE's code, by Coleco's name for it: as REFLECT_VERTICAL, each generator doubled into four, left column first.
ENLRG:
    LD IX,TRANSFORM_ENLARGE
;; Transforms BC generators from DE into the generators from HL with the routine at IX, in table A: reads each
;; into WORK_BUFFER and runs the routine, which writes the result and steps HL, and goes on at TRANSFORM_STEP.
TRANSFORM:
    EXX
    EX AF,AF'
    PUSH IX
TRANSFORM_NEXT:
    EX AF,AF'
    PUSH AF
    EX AF,AF'
    POP AF
    EXX
    PUSH DE
    EXX
    POP DE
    LD IY,$0001
    LD HL,[WORK_BUFFER]
    CALL DO_GET_VRAM
    POP IX
    PUSH IX
    JP [IX]
TRANSFORM_STEP:
    INC DE
    DEC BC
    LD A,B
    OR C
    EXX
    JR NZ,TRANSFORM_NEXT
    POP IX
    RET
TRANSFORM_REFLECT_VERTICAL:
    LD HL,[WORK_BUFFER]
    LD BC,$0008
    PUSH HL
    POP DE
    ADD HL,BC
    EX DE,HL
    CALL MIRROR_PATTERN
    CALL PUT_TRANSFORMED
    CALL TRANSFORM_COLORS
    CP $01
    JR NZ,REFLECT_VERTICAL_DONE
    CALL GET_TRANSFORM_COLOR
    CALL PUT_TRANSFORM_COLOR
REFLECT_VERTICAL_DONE:
    EXX
    INC HL
    JR TRANSFORM_STEP
TRANSFORM_REFLECT_HORIZONTAL:
    LD HL,[WORK_BUFFER]
    LD BC,$0008
    PUSH HL
    POP DE
    ADD HL,BC
    EX DE,HL
    CALL FLIP_PATTERN
    CALL PUT_TRANSFORMED
    CALL TRANSFORM_COLORS
    CP $01
    JR NZ,REFLECT_HORIZONTAL_DONE
    CALL GET_TRANSFORM_COLOR
    LD HL,[WORK_BUFFER]
    LD BC,$0008
    PUSH HL
    POP DE
    ADD HL,BC
    EX DE,HL
    CALL FLIP_PATTERN
    CALL PUT_TRANSFORM_COLOR
REFLECT_HORIZONTAL_DONE:
    EXX
    INC HL
    JR TRANSFORM_STEP
TRANSFORM_ROTATE_90:
    LD HL,[WORK_BUFFER]
    LD BC,$0008
    PUSH HL
    POP DE
    ADD HL,BC
    EX DE,HL
    CALL ROTATE_PATTERN
    CALL PUT_TRANSFORMED
    CALL TRANSFORM_COLORS
    CP $01
    JR NZ,ROTATE_90_DONE
    CALL GET_TRANSFORM_COLOR
    CALL PUT_TRANSFORM_COLOR
ROTATE_90_DONE:
    EXX
    INC HL
    JP TRANSFORM_STEP
TRANSFORM_ENLARGE:
    LD HL,[WORK_BUFFER]
    LD BC,$0008
    PUSH HL
    POP DE
    ADD HL,BC
    EX DE,HL
    CALL ENLARGE_PATTERN
    EX AF,AF'
    PUSH AF
    EX AF,AF'
    POP AF
    EXX
    PUSH HL
    EXX
    POP DE
    LD HL,[WORK_BUFFER]
    LD BC,$0008
    ADD HL,BC
    LD IY,$0004
    CALL DO_PUT_VRAM
    CALL TRANSFORM_COLORS
    CP $01
    JR NZ,ENLARGE_DONE
    CALL GET_TRANSFORM_COLOR
    LD HL,[WORK_BUFFER]
    LD BC,$0008
    PUSH HL
    POP DE
    ADD HL,BC
    EX DE,HL
    CALL ENLARGE_COLOR
    LD A,$04
    EXX
    PUSH HL
    EXX
    POP DE
    LD HL,[WORK_BUFFER]
    LD BC,$0008
    ADD HL,BC
    LD IY,$0004
    CALL DO_PUT_VRAM
ENLARGE_DONE:
    EXX
    INC HL
    INC HL
    INC HL
    INC HL
    JP TRANSFORM_STEP
;; Says whether the transform moves colors too: for the pattern table in graphics mode II.
;; Out: A = 1 when it does, else 0
TRANSFORM_COLORS:
    EX AF,AF'
    PUSH AF
    EX AF,AF'
    POP AF
    CP $03
    JR NZ,TRANSFORM_NO_COLORS
    LD HL,VDP_MODE_WORD
    BIT 1,[HL]
    JR Z,TRANSFORM_NO_COLORS
    LD A,$01
    RET
TRANSFORM_NO_COLORS:
    LD A,$00
    RET
;; Writes the transformed generator from WORK_BUFFER + 8 to the destination.
PUT_TRANSFORMED:
    EX AF,AF'
    PUSH AF
    EX AF,AF'
    POP AF
    EXX
    PUSH HL
    EXX
    POP DE
    LD HL,[WORK_BUFFER]
    LD BC,$0008
    ADD HL,BC
    LD IY,$0001
    CALL DO_PUT_VRAM
    RET
GET_TRANSFORM_COLOR:
    LD A,$04
    EXX
    PUSH DE
    EXX
    POP DE
    LD HL,[WORK_BUFFER]
    LD IY,$0001
    CALL DO_GET_VRAM
    RET
PUT_TRANSFORM_COLOR:
    LD A,$04
    EXX
    PUSH HL
    EXX
    POP DE
    LD HL,[WORK_BUFFER]
    LD IY,$0001
    CALL DO_PUT_VRAM
    RET
;; Doubles a pattern into four: each bit into two, each row into two.
;; In: HL = the pattern, DE = where the four go
ENLARGE_PATTERN:
    PUSH HL
    POP IX
    PUSH DE
    POP IY
    LD BC,$0008
ENLARGE_PATTERN_ROW:
    LD A,[IX+$00]
    INC IX
    LD D,A
    LD E,$04
ENLARGE_PATTERN_LEFT:
    RL A
    RL H
    RL D
    RL H
    DEC E
    JR NZ,ENLARGE_PATTERN_LEFT
    LD E,$04
ENLARGE_PATTERN_RIGHT:
    RL A
    RL L
    RL D
    RL L
    DEC E
    JR NZ,ENLARGE_PATTERN_RIGHT
    LD [IY+$00],H
    LD [IY+$10],L
    INC IY
    LD [IY+$00],H
    LD [IY+$10],L
    INC IY
    DEC BC
    LD A,C
    OR B
    JR NZ,ENLARGE_PATTERN_ROW
    RET
;; Doubles a color generator's rows into the four generators ENLARGE makes.
;; In: HL = the color generator's eight bytes, DE = where the 32 go
ENLARGE_COLOR:
    LD BC,$0010
    PUSH HL
ENLARGE_COLOR_NEXT:
    LD A,[HL]
    INC HL
    LD [DE],A
    INC DE
    LD [DE],A
    INC DE
    DEC BC
    LD A,C
    CP $08
    JR NZ,ENLARGE_COLOR_STEP
    POP HL
ENLARGE_COLOR_STEP:
    LD A,C
    OR B
    JR NZ,ENLARGE_COLOR_NEXT
    RET
;; Mirrors a pattern left to right.
;; In: HL = the pattern, DE = where it goes
MIRROR_PATTERN:
    LD BC,$0008
MIRROR_PATTERN_ROW:
    LD B,[HL]
    LD A,$80
MIRROR_PATTERN_BIT:
    RL B
    RRA
    JR NC,MIRROR_PATTERN_BIT
    LD [DE],A
    INC HL
    INC DE
    DEC C
    JR NZ,MIRROR_PATTERN_ROW
    RET
;; Turns a pattern a quarter.
;; In: HL = the pattern, DE = where it goes
ROTATE_PATTERN:
    PUSH HL
    POP IX
    EX DE,HL
    LD BC,$0008
ROTATE_PATTERN_ROW:
    RL [IX+$00]
    RR [HL]
    RL [IX+$01]
    RR [HL]
    RL [IX+$02]
    RR [HL]
    RL [IX+$03]
    RR [HL]
    RL [IX+$04]
    RR [HL]
    RL [IX+$05]
    RR [HL]
    RL [IX+$06]
    RR [HL]
    RL [IX+$07]
    RR [HL]
    INC HL
    DEC C
    JR NZ,ROTATE_PATTERN_ROW
    RET
;; Flips a pattern top to bottom.
;; In: HL = the pattern, DE = where it goes
FLIP_PATTERN:
    LD BC,$0007
    ADD HL,BC
    INC BC
FLIP_PATTERN_ROW:
    LD A,[HL]
    LD [DE],A
    INC DE
    DEC HL
    DEC BC
    LD A,B
    OR C
    JR NZ,FLIP_PATTERN_ROW
    RET
.if PAL
    .byte $9A, $0F, $6F, $FF ; unused
.else
    .res 4,$FF                      ; unused
.endif
;; OS7's jump table: the entries cartridges call, whose addresses stay put. The entries ending in P take their
;; parameters as a Pascal program passes them.
PLAY_SONGS:
    JP DO_PLAY_SONGS
ACTIVATEP:
    JP DO_ACTIVATEP
PUTOBJP:
    JP DO_PUTOBJP
REFLECT_VERTICAL:
    JP DO_REFLECT_VERTICAL
REFLECT_HORIZONTAL:
    JP DO_REFLECT_HORIZONTAL
ROTATE_90:
    JP DO_ROTATE_90
ENLARGE:
    JP ENLRG
CONTROLLER_SCAN:
    JP DO_CONTROLLER_SCAN
DECODER:
    JP DO_DECODER
GAME_OPT:
    JP DO_GAME_OPT
LOAD_ASCII:
    JP DO_LOAD_ASCII
FILL_VRAM:
    JP DO_FILL_VRAM
MODE_1:
    JP DO_MODE_1
UPDATE_SPINNER:
    JP DO_UPDATE_SPINNER
INIT_TABLEP:
    JP DO_INIT_TABLEP
GET_VRAMP:
    JP DO_GET_VRAMP
PUT_VRAMP:
    JP DO_PUT_VRAMP
INIT_SPR_ORDERP:
    JP DO_INIT_SPR_ORDERP
WR_SPR_NM_TBLP:
    JP DO_WR_SPR_NM_TBLP
INIT_TIMERP:
    JP DO_INIT_TIMERP
FREE_SIGNALP:
    JP DO_FREE_SIGNALP
REQUEST_SIGNALP:
    JP DO_REQUEST_SIGNALP
TEST_SIGNALP:
    JP DO_TEST_SIGNALP
WRITE_REGISTERP:
    JP DO_WRITE_REGISTERP
WRITE_VRAMP:
    JP DO_WRITE_VRAMP
READ_VRAMP:
    JP DO_READ_VRAMP
INIT_WRITERP:
    JP DO_INIT_WRITERP
SOUND_INITP:
    JP DO_SOUND_INITP
PLAY_ITP:
    JP DO_PLAY_ITP
INIT_TABLE:
    JP DO_INIT_TABLE
GET_VRAM:
    JP DO_GET_VRAM
PUT_VRAM:
    JP DO_PUT_VRAM
INIT_SPR_ORDER:
    JP DO_INIT_SPR_ORDER
WR_SPR_NM_TBL:
    JP DO_WR_SPR_NM_TBL
INIT_TIMER:
    JP DO_INIT_TIMER
FREE_SIGNAL:
    JP DO_FREE_SIGNAL
REQUEST_SIGNAL:
    JP DO_REQUEST_SIGNAL
TEST_SIGNAL:
    JP DO_TEST_SIGNAL
TIME_MGR:
    JP DO_TIME_MGR
TURN_OFF_SOUND:
    JP DO_TURN_OFF_SOUND
WRITE_REGISTER:
    JP DO_WRITE_REGISTER
READ_REGISTER:
    JP DO_READ_REGISTER
WRITE_VRAM:
    JP DO_WRITE_VRAM
READ_VRAM:
    JP DO_READ_VRAM
INIT_WRITER:
    JP DO_INIT_WRITER
WRITER:
    JP DO_WRITER
POLLER:
    JP DO_POLLER
SOUND_INIT:
    JP DO_SOUND_INIT
PLAY_IT:
    JP DO_PLAY_IT
SOUND_MAN:
    JP DO_SOUND_MAN
ACTIVATE:
    JP DO_ACTIVATE
PUTOBJ:
    JP DO_PUTOBJ
RAND_GEN:
    JP DO_RAND_GEN
