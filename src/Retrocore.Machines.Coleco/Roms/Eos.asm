;; COLECO ADAM ELEMENTARY OPERATING SYSTEM (EOS 6) ($E000-$FFFF)
;;
;; The first half of the Adam's "EOS 6 rev 57" ROM chip. At power-on SmartWriter's ROM copies it to RAM at $E000 and
;; starts it at _EOS_START, which resets AdamNet, finds the devices and boots from a disk or the Data Pack, or else
;; goes back to SmartWriter.
;;
;; Programs call it through the jump table at $FC30, whose addresses stay put, for AdamNet's devices (the keyboard,
;; the printer, the Data Pack and disk drives: each has a DCB, a device control block, which the master 6801 reads
;; and answers through DMA, and the PCB, the processor control block, leads to them), the file manager (files of 1K
;; blocks named in a directory from block 1; a file is read and written through an FCB, a file control block, and
;; its 1K buffer), a console in a window of the screen, and the video, controller and sound routines of OS7, adapted.
;; Its variables are in RAM above its code, from $FD60; the chip holds $FF there.
;;
;; The names of the jump table's entries and EOS's variables are Coleco's, from the ADAM Technical Reference Manual
;; (ADAMTRM), read from a poor copy of it, written whole where the manual cuts them at 15 characters. Where a
;; routine's code is an entry's, it has the entry's name without the underscore (OPEN_FILE), or, for the entries
;; with no underscore (the video, controller, sound, memory and arithmetic ones), DO_ and the name (DO_WRITE_VRAM);
;; the other labels are our own, named after what each routine does.
;;
;; The errors the routines return are ADAMTRM's numbers (4.1.8): 1 no DCB, 2 the DCB is busy, 3 the DCB is idle, 4 no
;; date, 5 no file, 6 the file exists, 7 no FCB free, 8 the names differ, 9 a bad file number, 10 the file's end, 11
;; too big, 12 the directory is full, 13 the medium is full, 14 a bad name, 15 renaming, 16 deleting, 17 out of
;; range, 18 and 19 AdamNet doesn't answer, 20 protected, 21 the Data Pack's status, 22 the device's own error, 23
;; no such program, 24 no directory.
;;
;; Maintained by hand. ColecoRomSourceTests check that it assembles byte-identically to the ROM.

.cpu Z80

; The end of a name or of a text.
ETX = $03

; SmartWriter's ROM (MEM_CNFG00).
;; Where SmartWriter starts.
WP_START = $0100
;; The word that gives the address of SmartWriter's font.
WP_ASCII_TABLE = $0102

; OS7's ROM (MEM_CNFG03): the operand bytes of its instructions that give its ports, for PORT_COLLECTION.
;; The operand of OS7's OUT to the sound chip.
SOUND_PORT_PTR = $018E
;; The operand of OS7's IN from the first controller.
CONTROLLER_0_PORT_PTR = $114B
;; The operand of OS7's IN from the second controller.
CONTROLLER_1_PORT_PTR = $1151
;; The operand of OS7's OUT that sets the controllers to their keypads.
STROBE_SET_PORT_PTR = $1157
;; The operand of OS7's OUT that sets the controllers to their joysticks.
STROBE_RESET_PORT_PTR = $1168
;; The operand of OS7's OUT to the video display processor's control port; CVPG Appendix F lists its address.
CTRL_PORT_PTR = $1D43
;; The operand of OS7's LD of the video display processor's data port; CVPG Appendix F lists its address.
DATA_PORT_PTR = $1D47

;; Where EOS_START loads block 0 of the boot device and runs it.
BOOT_BLOCK = $C800

; EOS's RAM, from ADAMTRM.
;; Where EOS_START starts clearing EOS's RAM, CLEAR_RAM_SIZE + 1 bytes; also REV_NUM.
CLEAR_RAM_START = $FD60
REV_NUM = CLEAR_RAM_START
CLEAR_RAM_SIZE = $0147
;; The video display processor's registers 0 and 1, as WRITE_REGISTER last wrote them.
VDP_MODE_WORD = $FD61
;; The status READ_REGISTER last read.
VDP_STATUS_BYTE = $FD63
;; The video RAM addresses INIT_TABLE keeps, a word for each table: SPRITEATTRTBL (also here), SPRITEGENTBL,
;; PATTRNNAMETBL, PATTRNGENTBL and COLORTABLE.
VRAM_ADDR_TABLE = $FD64
SPRITEATTRTBL = VRAM_ADDR_TABLE
SPRITEGENTBL = $FD66
PATTRNNAMETBL = $FD68
PATTRNGENTBL = $FD6A
COLORTABLE = $FD6C
;; The memory map SWITCH_MEM last set.
CUR_BANK = $FD6E
;; The device EOS booted from.
DEFAULT_BT_DEV = $FD6F
;; The PCB's address.
CURRENT_PCB = $FD70
;; The device WR_CH_DEV, RD_CH_DEV and INIT_TAPE_DIR work with.
DEVICE_ID = $FD72
;; CLOSE_FILE's FCB, whose name SET_FILE looks for.
FILE_NAME_ADDR = $FD73
;; The key START_RD_KBD asks for.
KEYBOARD_BUFFER = $FD75
;; PR_CH's character, with an ETX after it.
PRINT_BUFFER = $FD76
;; The directory's blocks, for INIT_TAPE_DIR.
SECTORS_TO_INIT = $FD86
;; The block INIT_TAPE_DIR writes.
SECTOR_NO = $FD87
DCB_IMAGE = $FD88
;; A directory entry, for RENAME_FILE and DELETE_FILE.
QUERY_BUFFER = $FDA0
;; A directory entry, for TRIM_FILE.
FCB_BUFFER = $FDBA
;; The place of the entry SCAN_FOR_FILE found (the volume's is 1).
FILE_COUNT = $FDD4
;; TRIM_FILE's copy of FILE_COUNT.
MOD_FILE_COUNT = $FDD5
;; The tries READ_BLOCK and WRITE_BLOCK have left.
RETRY_COUNT = $FDD6
;; The file number CHECK_FCB is looking at.
FILE_NUMBR = $FDD7
;; Not 0 when SCAN_FOR_FILE compares names without their type letters (FILE_QUERY).
FILENAME_CMPS = $FDD8
;; The directory block of the deleted entry MAKE_FILE found.
DIR_BLOCK_NO = $FDD9
;; Bit 0 set when MAKE_FILE found a deleted entry with enough blocks.
FOUND_AVAIL_ENT = $FDDB
;; The date of SET_DATE, for new files.
EOS_YEAR = $FDE0
EOS_MONTH = $FDE1
EOS_DAY = $FDE2
FMGR_DIR_ENT = $FDE3
;; The three FCBs, from FMGR_INIT.
FCB_HEAD_ADDR = $FDFD
;; Their three 1K buffers.
FCB_DATA_ADDR = $FDFF
;; The file number READ_FILE or WRITE_FILE works with.
FNUM = $FE01
;; The bytes asked of READ_FILE or WRITE_FILE.
BYTES_REQ = $FE02
;; Those still to read or write.
BYTES_TO_GO = $FE04
;; Where the next byte goes or comes from in the caller's buffer.
BUF_START = $FE06
;; The FCB's buffer.
BLK_STRT_PTR = $FE08
;; Its end.
BUF_END = $FE0A
;; The blocks MAKE_FILE makes, with USER_BUF as its high word.
BLOCKS_REQ = $FE0C
USER_BUF = $FE0E
;; The name MAKE_FILE or SCAN_FOR_FILE works with.
USER_NAME = $FE10
START_BLOCK = $FE12
;; The first free block after MAKE_FILE's, four bytes.
NEW_HOLE_START = $FE16
;; The free blocks after MAKE_FILE's, or those TRIM_FILE frees.
NEW_HOLE_SIZE = $FE1A
;; The list of songs SOUND_INIT keeps.
PTR_TO_LST_OF_SND_ADDRS = $FE6E
;; The sound area playing on the noise channel; PTR_TO_S_ON_1 to 3, the tones'.
PTR_TO_S_ON_0 = $FE70
PTR_TO_S_ON_1 = $FE72
PTR_TO_S_ON_2 = $FE74
PTR_TO_S_ON_3 = $FE76
;; The noise's control SOUNDS last sent.
SAVE_CTRL = $FE78
;; The character under the console's cursor.
OLDCHAR_ = $FE79
;; The console's window: its left column, right column, top line and bottom line.
X_MIN = $FE7A
X_MAX = $FE7B
Y_MIN = $FE7C
Y_MAX = $FE7D
;; The window's lines, then its columns.
NUM_LINES = $FE9F
NUM_COLUMNS = $FEA0
;; The window's top left: its line, then its column.
UPPER_LEFT = $FEA1
;; The name table the console writes.
PTRN_NAME_TBL = $FEA3
;; The cursor: its line, then its column.
CURSOR = $FEA5
;; The PCB, where HARD_INIT puts it, with its DCBs after it.
PCB = $FEC0

;; The stack's top after EOS_START; also SPIN_SW0_CT.
EOS_STACK = $FE58
;; The spinners' counts, from UPDATE_SPINNER, for controller 0 and 1.
SPIN_SW0_CT = $FE58
SPIN_SW1_CT = $FE59
;; POLLER's last readings, four bytes for each controller.
PERSONAL_DEBOUNCE = $FE5A
;; The stack's top while PUT_ASCII has SmartWriter's ROM mapped in.
TEMP_STACK = $FE6E
;; A line of the console's window, 32 bytes.
LINEBUFFER_ = $FE7E

.org $E000
;; WRITE_VRAM's code: writes BC bytes from HL to video RAM at DE. Unlike OS7's, it writes exactly BC bytes (none
;; for 0).
;; In: HL = the bytes, DE = the address, BC = the count
DO_WRITE_VRAM:
    PUSH BC
    EX DE,HL
    CALL SET_WRITE_ADDRESS
    LD L,C
    POP BC
    EX DE,HL
    LD A,C
    LD C,E
    LD D,B
    INC D
    LD B,A
    OR A
    JR Z,WRITE_VRAM_PAGE
WRITE_VRAM_BYTE:
    OUTI
    NOP
    NOP
    JR NZ,WRITE_VRAM_BYTE
WRITE_VRAM_PAGE:
    DEC D
    JR NZ,WRITE_VRAM_BYTE
    RET
;; READ_VRAM's code: reads BC bytes of video RAM at DE into HL, exactly BC bytes (none for 0).
;; In: HL = the buffer, DE = the address, BC = the count
DO_READ_VRAM:
    PUSH BC
    EX DE,HL
    CALL SET_READ_ADDRESS
    LD L,C
    POP BC
    EX DE,HL
    LD A,C
    LD C,E
    LD D,B
    INC D
    LD B,A
    OR A
    JR Z,READ_VRAM_PAGE
READ_VRAM_BYTE:
    INI
    NOP
    NOP
    JR NZ,READ_VRAM_BYTE
READ_VRAM_PAGE:
    DEC D
    JR NZ,READ_VRAM_BYTE
    RET
;; WRITE_REGISTER's code: writes C to the video display processor's register B, keeping registers 0 and 1 in
;; VDP_MODE_WORD and the byte after it.
;; In: B = the register, C = the value
DO_WRITE_REGISTER:
    LD E,C
    LD A,[VDP_CTRL_PORT]
    LD C,A
    OUT [C],E
    LD A,B
    OR $80
    OUT [C],A
    LD A,B
    OR A
    LD A,E
    JR NZ,WRITE_REGISTER_NOT_0
    LD [VDP_MODE_WORD],A
    RET
WRITE_REGISTER_NOT_0:
    DEC B
    RET NZ
    LD [VDP_MODE_WORD + 1],A
    RET
;; READ_REGISTER's code: reads the video display processor's status, which also clears its interrupt, and keeps
;; it in VDP_STATUS_BYTE.
;; Out: A = the status
DO_READ_REGISTER:
    LD A,[VDP_CTRL_PORT]
    LD C,A
    IN A,[C]
    LD [VDP_STATUS_BYTE],A
    RET
;; FILL_VRAM's code: writes A into DE bytes of video RAM from HL (65,536 for a count of 0).
;; In: HL = the address, DE = the count, A = the byte
DO_FILL_VRAM:
    PUSH AF
    CALL SET_WRITE_ADDRESS
    POP HL
FILL_VRAM_BYTE:
    OUT [C],H
    DEC DE
    LD A,D
    OR E
    JR NZ,FILL_VRAM_BYTE
    RET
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
    JR Z,INIT_TABLE_GENERATORS
    CP $04
    JR Z,INIT_TABLE_COLORS
    JR INIT_TABLE_SHIFT
INIT_TABLE_GENERATORS:
    LD B,$04
    LD A,L
    OR H
    JR NZ,INIT_TABLE_GENERATORS_SPLIT
    LD C,$03
    JR INIT_TABLE_WRITE
INIT_TABLE_GENERATORS_SPLIT:
    LD C,$07
    JR INIT_TABLE_WRITE
INIT_TABLE_COLORS:
    LD B,$03
    LD A,L
    OR H
    JR NZ,INIT_TABLE_COLORS_SPLIT
    LD C,$7F
    JR INIT_TABLE_WRITE
INIT_TABLE_COLORS_SPLIT:
    LD C,$FF
    JR INIT_TABLE_WRITE
INIT_TABLE_SHIFT:
    LD IY,TABLE_SHIFTS
    ADD IY,BC
    ADD IY,BC
    LD A,[IY+$00]
    LD B,[IY+$01]
INIT_TABLE_SHIFT_BIT:
    SRL H
    RR L
    DEC A
    JR NZ,INIT_TABLE_SHIFT_BIT
    LD C,L
INIT_TABLE_WRITE:
    CALL WRITE_REGISTER
    RET
;; For each table of INIT_TABLE, the right shifts that make its address the register's value, and the
;; register.
TABLE_SHIFTS:
    .byte $07, $05, $0B, $06, $0A, $02, $0B, $04, $06, $03
;; PUT_VRAM's code: writes IY items of table A from HL to item DE.
;; In: A = the table, DE = the first item, HL = the buffer, IY = the count
DO_PUT_VRAM:
    CALL TABLE_ITEM_ADDRESS
    JP WRITE_VRAM
;; GET_VRAM's code: reads IY items of table A from item DE into HL.
;; In: A = the table, DE = the first item, HL = the buffer, IY = the count
DO_GET_VRAM:
    CALL TABLE_ITEM_ADDRESS
    JP READ_VRAM
;; Gives an item's address in a table and the bytes in a count of them: four bytes a sprite's attributes, eight a
;; pattern, one a name, eight a color in graphics mode II and one in mode I.
;; In: A = the table, DE = the item, IY = the count
;; Out: DE = its address, BC = the bytes
TABLE_ITEM_ADDRESS:
    PUSH IY
    LD C,A
    CP $04
    JR NZ,TABLE_ITEM_SIZE
    LD A,[VDP_MODE_WORD]
    AND $02
    JR Z,TABLE_ITEM_BASE
    LD A,C
TABLE_ITEM_SIZE:
    CP $02
    JR Z,TABLE_ITEM_BASE
    EX DE,HL
    ADD HL,HL
    ADD HL,HL
    OR A
    JR Z,TABLE_ITEM_COUNT
    ADD HL,HL
TABLE_ITEM_COUNT:
    EX DE,HL
    EX [SP],HL
    ADD HL,HL
    ADD HL,HL
    JR Z,TABLE_ITEM_COUNTED
    ADD HL,HL
TABLE_ITEM_COUNTED:
    EX [SP],HL
TABLE_ITEM_BASE:
    LD A,C
    LD BC,VRAM_ADDR_TABLE
    PUSH HL
    LD H,$00
    LD L,A
    ADD HL,HL
    ADD HL,BC
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    ADD HL,DE
    EX DE,HL
    POP HL
    POP BC
    RET
;; CALC_OFFSET's code: the offset in the name table of a row and column, either of them negative too.
;; In: D = the row, E = the column
;; Out: DE = row * 32 + column
DO_CALC_OFFSET:
    PUSH HL
    BIT 7,D
    JR Z,CALC_OFFSET_ROW_POSITIVE
    LD H,$FF
    JR CALC_OFFSET_ROW
CALC_OFFSET_ROW_POSITIVE:
    LD H,$00
CALC_OFFSET_ROW:
    LD L,D
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    BIT 7,E
    JR Z,CALC_OFFSET_COLUMN_POSITIVE
    LD D,$FF
    JR CALC_OFFSET_ADD
CALC_OFFSET_COLUMN_POSITIVE:
    LD D,$00
CALC_OFFSET_ADD:
    ADD HL,DE
    EX DE,HL
    POP HL
    RET
;; PX_TO_PTRN_POS's code: a signed pixel position in DE divided by 8, as a pattern position kept within -128 to
;; 127.
;; In: DE = the position in pixels
;; Out: E = the position in patterns
DO_PX_TO_PTRN_POS:
    PUSH HL
    PUSH BC
    LD B,$03
PX_TO_PTRN_POS_SHIFT:
    SRA D
    RR E
    DJNZ PX_TO_PTRN_POS_SHIFT
    POP BC
    LD HL,$FF80
    BIT 7,D
    JR NZ,PX_TO_PTRN_POS_NEGATIVE
    ADD HL,DE
    POP HL
    RET NC
    LD E,$7F
    RET
PX_TO_PTRN_POS_NEGATIVE:
    LD H,$00
    ADD HL,DE
    POP HL
    RET C
    LD E,$80
    RET
;; LOAD_ASCII's code: copies SmartWriter's font, its 128 characters, into the pattern generator table at
;; PATTRNGENTBL, through PUT_ASCII.
DO_LOAD_ASCII:
    LD DE,[PATTRNGENTBL]
    LD HL,$0000
    LD BC,$0080
;; PUT_ASCII's code: copies BC characters of SmartWriter's font from character HL to video RAM at DE. It
;; switches the memory to MEM_CNFG00 (SmartWriter's ROM) to read the font, whose address is the word at WP_ASCII_TABLE,
;; with the stack at TEMP_STACK meanwhile, and back after.
;; In: HL = the first character, BC = the count, DE = the address in video RAM
DO_PUT_ASCII:
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    PUSH BC
    EX [SP],HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    EX [SP],HL
    POP BC
    LD IX,$0000
    ADD IX,SP
    LD SP,TEMP_STACK
    PUSH IX
    LD A,[CUR_BANK]
    PUSH AF
    LD A,[MEM_CNFG00]
    PUSH BC
    CALL SWITCH_MEM
    POP BC
    PUSH DE
    LD DE,[WP_ASCII_TABLE]
    ADD HL,DE
    POP DE
    CALL WRITE_VRAM
    POP AF
    CALL SWITCH_MEM
    POP HL
    LD SP,HL
    RET
;; SWITCH_MEM's code: sets the memory map to A, through the port PORT_TABLE names, and keeps it in CUR_BANK.
;; In: A = the map: bits 0-1 the lower 32K, bits 2-3 the upper 32K
;; Out: B = A
DO_SWITCH_MEM:
    LD B,A
    LD A,[PORT_TABLE]
    LD C,A
    OUT [C],B
    LD A,B
    LD [CUR_BANK],A
    RET
;; PORT_COLLECTION's code: copies the ports OS7's code uses, from the operand bytes of OS7's instructions, into
;; VDP_CTRL_PORT to SOUNDPORT, with the memory switched to MEM_CNFG03 (OS7 and RAM) meanwhile.
DO_PORT_COLLECTION:
    LD A,[CUR_BANK]
    PUSH AF
    LD A,[MEM_CNFG03]
    CALL SWITCH_MEM
    LD HL,VDP_CTRL_PORT
    LD A,[CTRL_PORT_PTR]
    LD [HL],A
    INC HL
    LD A,[DATA_PORT_PTR]
    LD [HL],A
    INC HL
    LD A,[CONTROLLER_0_PORT_PTR]
    LD [HL],A
    INC HL
    LD A,[CONTROLLER_1_PORT_PTR]
    LD [HL],A
    INC HL
    LD A,[STROBE_SET_PORT_PTR]
    LD [HL],A
    INC HL
    LD A,[STROBE_RESET_PORT_PTR]
    LD [HL],A
    INC HL
    LD A,[SOUND_PORT_PTR]
    LD [HL],A
    POP AF
    CALL SWITCH_MEM
    RET
;; WR_SPR_ATTRIBUTE's code: writes A sprites' attributes to the sprite attribute table, in the order of the
;; sprite numbers at HL, each sprite's four bytes from DE plus four times its number.
;; In: A = the count, HL = the sprite numbers, DE = the attributes
DO_WR_SPR_ATTRIBUTE:
    PUSH AF
    PUSH HL
    LD HL,[VRAM_ADDR_TABLE]
    CALL SET_WRITE_ADDRESS
    POP HL
    POP AF
    LD B,A
WR_SPR_ATTRIBUTE_NEXT:
    LD A,[HL]
    ADD A,A
    ADD A,A
    INC HL
    PUSH HL
    LD L,A
    LD H,$00
    ADD HL,DE
    LD A,B
    LD B,$04
WR_SPR_ATTRIBUTE_BYTE:
    OUTI
    NOP
    NOP
    JR NZ,WR_SPR_ATTRIBUTE_BYTE
    LD B,A
    POP HL
    DJNZ WR_SPR_ATTRIBUTE_NEXT
    RET
;; Sets the video display processor's address HL for reading (from here) or, at SET_WRITE_ADDRESS, for writing.
;; The $C2 after XOR A is the opcode of a JP NZ whose operand is the LD A,$40 below: XOR A sets zero, so that JP is
;; never taken and skips it.
;; In: HL = the address
;; Out: C = VDP_DATA_PORT
SET_READ_ADDRESS:
    XOR A
    .byte $C2
SET_WRITE_ADDRESS:
    LD A,$40
    LD BC,[VDP_CTRL_PORT]
    OUT [C],L
    OR H
    OUT [C],A
    LD C,B
    RET
;; The keypad's numbers by the code its controller reads in the low four bits: 0-9, 10 for *, 11 for #, 12 for code 7
;; and 13 for code 11 (both of which OS7's table reads as no key), and 15 for no key.
KEYPAD_TABLE:
    .byte $0F, $06, $01, $03, $09, $00, $0A, $0C, $02, $0B, $07, $0D, $05, $04, $08, $0F
;; Reads a controller: the keypad side, then the joystick side, and takes its spinner's count, clearing it.
;; Interrupts are off while the mode is switched.
;; In: A = 0 for the controller at CONTROLLER_1_PORT ($FF) and its spinner's SPIN_SW1_CT, else the one at
;; CONTROLLER_0_PORT ($FC) and SPIN_SW0_CT
;; Out: L = the joystick's directions, H = the fire button ($40), B = the arm button ($40), D = the key (KEYPAD_TABLE),
;; E = the spinner's count, C = the joystick side's whole reading, A = the keypad side's
READ_CONTROLLER:
    LD C,A
    LD A,I
    PUSH AF
    DI
    LD A,C
    LD BC,[STROBE_SET_PORT]
    OUT [C],A
    LD D,B
    LD HL,SPIN_SW0_CT
    LD BC,[CONTROLLER_0_PORT]
    OR A
    JR NZ,READ_CONTROLLER_PORT
    INC HL
    LD C,B
READ_CONTROLLER_PORT:
    XOR A
    LD E,[HL]
    LD [HL],A
    LD B,D
    IN A,[C]
    CPL
    LD H,$00
    LD L,A
    LD A,C
    LD C,B
    OUT [C],A
    LD C,A
    POP AF
    JP PO,READ_CONTROLLER_DECODE
    EI
READ_CONTROLLER_DECODE:
    LD A,L
    PUSH AF
    AND $40
    LD B,A
    LD A,L
    AND $0F
    LD L,A
    PUSH DE
    LD DE,KEYPAD_TABLE
    ADD HL,DE
    POP DE
    LD D,[HL]
    IN A,[C]
    CPL
    PUSH AF
    LD L,A
    AND $40
    LD H,A
    LD A,L
    AND $0F
    LD L,A
    POP AF
    LD C,A
    POP AF
    RET
;; POLLER's code: reads the controllers that A's bit 0 (the one at CONTROLLER_1_PORT, into the first five bytes at
;; IX) and bit 1 (the one at CONTROLLER_0_PORT, into the next five) ask for: the joystick, the fire button,
;; the arm button and the keypad, each value written when two
;; readings agree (PERSONAL_DEBOUNCE keeps the last ones), and, when A's bit 7 is set, the spinner's count added to the
;; fifth byte.
;; In: A = the controllers, IX = the 10 bytes
DO_POLLER:
    LD HL,PERSONAL_DEBOUNCE
    LD C,A
    AND $01
    JR Z,POLLER_SKIP_0
    DEC A
    CALL POLL_CONTROLLER
    BIT 1,C
    RET Z
POLLER_CONTROLLER_1:
    LD A,$01
;; Reads controller A and debounces it into the five bytes at IX.
;; In: A = the controller, C = POLLER's A, HL = its four bytes in PERSONAL_DEBOUNCE, IX = its five bytes
POLL_CONTROLLER:
    PUSH BC
    PUSH HL
    CALL READ_CONTROLLER
    LD C,H
    LD A,L
    POP HL
    CALL DEBOUNCE_ALL
    POP BC
    BIT 7,C
    JR Z,POLL_CONTROLLER_DONE
    LD A,E
    ADD A,[IX+$00]
    LD [IX+$00],A
POLL_CONTROLLER_DONE:
    INC IX
    RET
POLLER_SKIP_0:
    BIT 1,C
    RET Z
    LD DE,$0004
    ADD HL,DE
    INC DE
    ADD IX,DE
    JP POLLER_CONTROLLER_1
;; Debounces a controller's four readings: A, then C, B and D.
DEBOUNCE_ALL:
    CALL DEBOUNCE
    LD A,C
    CALL DEBOUNCE
    LD A,B
    CALL DEBOUNCE
    LD A,D
;; Writes A at IX when it is the same as the last reading at HL, and keeps A at HL (with bit 7 set when it was
;; written, so the next reading isn't the same); steps both.
;; In: A = the reading, HL = the last one, IX = where it goes
DEBOUNCE:
    CP [HL]
    JR NZ,DEBOUNCE_STORE
    LD [IX+$00],A
    OR $80
DEBOUNCE_STORE:
    LD [HL],A
    INC IX
    INC HL
    RET
;; UPDATE_SPINNER's code: counts each spinner's pulse into SPIN_SW0_CT or SPIN_SW1_CT, up or down as its direction
;; bit says.
DO_UPDATE_SPINNER:
    LD BC,[CONTROLLER_0_PORT]
    IN A,[C]
    LD HL,SPIN_SW0_CT
    BIT 4,A
    JR NZ,UPDATE_SPINNER_1
    AND $20
    JR NZ,UPDATE_SPINNER_0_UP
    DEC [HL]
    DEC [HL]
UPDATE_SPINNER_0_UP:
    INC [HL]
UPDATE_SPINNER_1:
    LD C,B
    IN A,[C]
    INC HL
    BIT 4,A
    RET NZ
    AND $20
    JR NZ,UPDATE_SPINNER_1_UP
    DEC [HL]
    RET
UPDATE_SPINNER_1_UP:
    INC [HL]
    RET
;; Steps a note's frequency sweep, for the sound area at IX: counts down the steps' timer and, when it runs out,
;; adds the step to the frequency and counts down the steps left.
;; In: IX = the sound area
;; Out: zero = set when the note is over (no steps left, or no sweep and its time ran out)
FREQ_SWEEP:
    LD A,[IX+$07]
    OR A
    JR NZ,FREQ_SWEEP_STEP
    LD A,[IX+$05]
    DEC A
    RET Z
    LD [IX+$05],A
    RET
FREQ_SWEEP_STEP:
    PUSH IX
    POP HL
    LD DE,$0006
    ADD HL,DE
    CALL DO_DECLSN
    RET NZ
    CALL DO_MSNTOLSN
    DEC HL
    LD A,[HL]
    DEC A
    RET Z
    LD [HL],A
    DEC HL
    DEC HL
    LD A,[IX+$07]
    CALL DO_ADD816
    INC HL
    RES 2,[HL]
    OR $FF
    RET
;; Steps a note's attenuation sweep, for the sound area at IX: when the steps' timer runs out, adds the step to the
;; attenuation and counts down the steps left.
;; In: IX = the sound area
;; Out: zero = set when the sweep is over
ATN_SWEEP:
    LD A,[IX+$08]
    OR A
    RET Z
    PUSH IX
    POP HL
    LD DE,$0009
    ADD HL,DE
    CALL DO_DECLSN
    RET NZ
    CALL DO_MSNTOLSN
    DEC HL
    CALL DO_DECLSN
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
    RET
ATN_SWEEP_OVER:
    LD [HL],$00
    RET
;; Sends a sound area's byte 4 to the sound chip with C's command bits: its high nibble, the attenuation, when bit 4
;; of C is set, or its low nibble, the noise's control, when it is clear.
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
    JP OUT_SOUND
;; Sends a sound area's 10-bit frequency to the sound chip: the low 4 bits with D's register bits, then the high 6.
;; In: IX = the sound area, D = the register's command bits
OUT_FREQUENCY:
    LD A,[IX+$03]
    AND $0F
    OR D
    CALL OUT_SOUND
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
    JP OUT_SOUND
;; DECLSN's code: decrements the low nibble of the byte at HL, keeping the high nibble.
;; In: HL = the byte
;; Out: zero = set when the nibble was 1 (it is now 0); carry = set when it was 0
DO_DECLSN:
    XOR A
    RRD
    SUB $01
    PUSH AF
    RLD
    POP AF
    RET
;; DECMSN's code: decrements the high nibble of the byte at HL, keeping the low nibble.
;; In: HL = the byte
;; Out: zero = set when the nibble was 1; carry = set when it was 0
DO_DECMSN:
    XOR A
    RLD
    SUB $01
    PUSH AF
    RRD
    POP AF
    RET
;; MSNTOLSN's code: copies the high nibble of the byte at HL into its low nibble (reloading a sweep's timer).
;; In: HL = the byte
DO_MSNTOLSN:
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
;; ADD816's code: adds the signed byte in A to the 16-bit word at HL.
;; In: A = the signed byte, HL = the word
DO_ADD816:
    LD B,$00
    BIT 7,A
    JR Z,ADD816_ADD
    DEC B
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
;; SOUND_INIT's code: keeps the list of songs at HL, marks the B sound areas the list's first entry points at as
;; inactive ($FF) with an end mark (0) after them, points every channel at INACTIVE_AREA, and turns the sound off.
;; In: B = the number of sound areas, HL = the list of songs (each two words: the song's notes, then its area)
DO_SOUND_INIT:
    LD [PTR_TO_LST_OF_SND_ADDRS],HL
    INC HL
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    LD DE,$000A
    LD A,$FF
SOUND_INIT_CLEAR_AREAS:
    LD [HL],A
    ADD HL,DE
    DJNZ SOUND_INIT_CLEAR_AREAS
    LD [HL],$00
    LD HL,INACTIVE_AREA
    LD [PTR_TO_S_ON_0],HL
    LD [PTR_TO_S_ON_1],HL
    LD [PTR_TO_S_ON_2],HL
    LD [PTR_TO_S_ON_3],HL
    LD [SAVE_CTRL],A
;; TURN_OFF_SOUND's code: sets all four of the sound chip's channels to silence.
DO_TURN_OFF_SOUND:
    LD A,[SOUNDPORT]
    LD C,A
    LD A,$9F
    OUT [C],A
    LD A,$BF
    OUT [C],A
    LD A,$DF
    OUT [C],A
    LD A,$FF
    OUT [C],A
    RET
;; A sound area that is always inactive, which a silent channel points at: its one byte, $FF, marks it inactive.
INACTIVE_AREA:
    .byte $FF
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
    JR UPDATE_CHANNELS
;; SOUNDS's code: sends each channel's note (from the areas the PTR_TO_S_ON_ words point at) to the sound chip, the
;; noise's control only when it changed (SAVE_CTRL keeps the last), then steps every sound area's note: OS7's
;; PLAY_SONGS and SOUND_MAN in one.
DO_SOUNDS:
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
    JR NZ,SOUNDS_NOISE
    CALL OUT_SOUND
    JR SOUNDS_AREAS
SOUNDS_NOISE:
    CALL OUT_ATTENUATION
    LD A,[IX+$04]
    AND $0F
    LD HL,SAVE_CTRL
    CP [HL]
    JR Z,SOUNDS_AREAS
    LD [HL],A
    LD C,$E0
    CALL OUT_ATTENUATION
    JR SOUNDS_AREAS
;; Sends one tone channel's note, or silence for an inactive area.
;; In: IX = the area, A = the channel's silence command, C = its attenuation bits, D = its frequency bits
OUT_TONE:
    LD E,[IX+$00]
    INC E
    JR NZ,OUT_TONE_ON
    JP OUT_SOUND
OUT_TONE_ON:
    CALL OUT_ATTENUATION
    JP OUT_FREQUENCY
SOUNDS_AREAS:
    LD B,$01
    CALL AREA_OF_SONG
SOUNDS_NEXT_AREA:
    LD A,$00
    CP [IX+$00]
    RET Z
    CALL PROCESS_AREA
    LD DE,$000A
    ADD IX,DE
    JR SOUNDS_NEXT_AREA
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
    OR A
    JR Z,UPDATE_CHANNELS_DONE
    INC A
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
    LD DE,$000A
    ADD IX,DE
    JR UPDATE_CHANNELS_NEXT
UPDATE_CHANNELS_DONE:
    POP IX
    RET
;; EFFECT_OVER's code: ends a special effect, storing its next note's address and giving the area back its song
;; number, then loads the area's next note.
;; In: IX = the sound area, HL = the next note's address, DE = the song number's byte
DO_EFFECT_OVER:
    LD [IX+$01],L
    LD [IX+$02],H
    LD A,[DE]
    AND $3F
    LD B,A
    LD A,[IX+$00]
    AND $C0
    OR B
    LD [IX+$00],A
    JR PROCESS_AREA_NOTE_DONE
;; Steps one sound area, for SOUNDS: runs a special effect's routine, or steps the note's sweeps and, when the
;; note is over, loads the next.
;; In: IX = the sound area
PROCESS_AREA:
    CALL AREA_EFFECT
    CP $FF
    RET Z
    CP $3E
    JR NZ,PROCESS_AREA_SWEEP
    LD DE,$0007
    ADD HL,DE
    JP [HL]
PROCESS_AREA_SWEEP:
    CALL ATN_SWEEP
    CALL FREQ_SWEEP
    RET NZ
PROCESS_AREA_NOTE_DONE:
    LD A,[IX+$00]
    PUSH AF
    CALL NEXT_NOTE
    POP BC
    LD A,[IX+$00]
    CP B
    RET Z
    JR UPDATE_CHANNELS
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
    JP DO_PLAY_IT
NEXT_NOTE_END:
    LD A,$FF
    PUSH AF
    JP NEXT_NOTE_SET_HEADER
NEXT_NOTE_NOT_REPEAT:
    AND $3C
    CP $04
    JR NZ,NEXT_NOTE_NOT_EFFECT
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
;; Where a special effect's routine returns when it starts: its routine is called again 7 bytes in.
NEXT_NOTE_EFFECT_RETURN:
    LD DE,$0007
    ADD IY,DE
    LD DE,NEXT_NOTE_SET_HEADER
    PUSH DE
    JP [IY]
NEXT_NOTE_NOT_EFFECT:
    PUSH BC
    LD A,B
    AND $03
    OR A
    JR NZ,NEXT_NOTE_NOT_FIXED
    INC HL
    INC HL
    INC HL
    INC HL
    LD [IX+$01],L
    LD [IX+$02],H
    DEC HL
    LD DE,$0005
    CALL IX_PLUS_DE
    LD BC,$0003
    LDDR
    LD [IX+$07],$00
    LD [IX+$08],$00
    JR NEXT_NOTE_SET_HEADER
NEXT_NOTE_NOT_FIXED:
    CP $01
    JR NZ,NEXT_NOTE_NOT_FREQ_SWEPT
    LD DE,$0006
    ADD HL,DE
    LD [IX+$01],L
    LD [IX+$02],H
    DEC HL
    INC E
    CALL IX_PLUS_DE
    LD BC,$0005
    LDDR
    LD [IX+$08],$00
    JR NEXT_NOTE_SET_HEADER
NEXT_NOTE_NOT_FREQ_SWEPT:
    CP $02
    JR NZ,NEXT_NOTE_BOTH_SWEPT
    LD DE,$0006
    ADD HL,DE
    POP AF
    PUSH AF
    AND $C0
    JR NZ,NEXT_NOTE_ATN_SWEPT_SET
    DEC HL
NEXT_NOTE_ATN_SWEPT_SET:
    LD [IX+$01],L
    LD [IX+$02],H
    DEC HL
    LD E,$09
    CALL IX_PLUS_DE
    LD BC,$0002
    LDDR
    XOR A
    LD [DE],A
    DEC DE
    DEC DE
    LD C,$03
    LDDR
    JR NEXT_NOTE_SET_HEADER
NEXT_NOTE_BOTH_SWEPT:
    LD DE,$0008
    ADD HL,DE
    LD [IX+$01],L
    LD [IX+$02],H
    DEC HL
    PUSH IX
    POP IY
    INC E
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
;; IX plus DE.
;; Out: DE = IX + DE, IY = the same
IX_PLUS_DE:
    PUSH IX
    POP IY
    ADD IY,DE
    PUSH IY
    POP DE
    RET
;; Writes A to the sound chip, through SOUNDPORT.
;; In: A = the byte
OUT_SOUND:
    PUSH BC
    LD B,A
    LD A,[SOUNDPORT]
    LD C,A
    OUT [C],B
    LD A,B
    POP BC
    RET
;; FILE_QUERY's code: QUERY_FILE, but a name matches whatever its last character (the file's type letter).
FILE_QUERY:
    SCF
    JR QUERY_FILE_COMMON
;; QUERY_FILE's code: finds file DE on device A and copies the first 23 bytes of its directory entry (all but
;; the date) to HL. FILE_QUERY's entry leaves the type letter out of the comparison (FILENAME_CMPS set from A); a
;; FILE_QUERY that fails leaves FILENAME_CMPS set, for later scans too.
;; In: A = the device, DE = the name (ending with ETX), HL = the 23 bytes
;; Out: A = 0 and zero set, with BC:DE = the file's first block; or an error and zero clear
QUERY_FILE:
    SCF
    CCF
QUERY_FILE_COMMON:
    PUSH HL
    PUSH IX
    PUSH AF
    JR C,QUERY_FILE_SET_MATCH
    XOR A
QUERY_FILE_SET_MATCH:
    LD [FILENAME_CMPS],A
    POP AF
    LD [BUF_START],HL
    LD IX,[FCB_HEAD_ADDR]
    LD H,D
    LD L,E
    CALL SCAN_FOR_FILE
    JR NZ,QUERY_FILE_DONE
    PUSH DE
    PUSH BC
    LD DE,[BUF_START]
    LD L,[IX+$21]
    LD H,[IX+$22]
    LD BC,$0017
    LDIR
    POP BC
    POP DE
    XOR A
    LD [FILENAME_CMPS],A
QUERY_FILE_DONE:
    POP IX
    POP HL
    RET
;; SET_FILE's code: finds file DE on device A and writes 23 bytes from HL into its directory entry (all but the
;; date). The name is compared as FILENAME_CMPS says.
;; In: A = the device, DE = the name, HL = the 23 bytes
;; Out: A = 0 and zero set, or an error and zero clear
SET_FILE:
    PUSH BC
    PUSH DE
    PUSH HL
    PUSH IX
    LD [BUF_START],HL
    LD IX,[FCB_HEAD_ADDR]
    LD H,D
    LD L,E
    CALL SCAN_FOR_FILE
    JR NZ,SET_FILE_DONE
    LD HL,[BUF_START]
    LD E,[IX+$21]
    LD D,[IX+$22]
    LD BC,$0017
    LDIR
    LD A,[IX+$17]
    LD HL,[FCB_DATA_ADDR]
    LD E,[IX+$19]
    LD D,[IX+$1A]
    LD C,[IX+$1B]
    LD B,[IX+$1C]
    CALL WRITE_BLOCK
    JR NZ,SET_FILE_DONE
    XOR A
SET_FILE_DONE:
    POP IX
    POP HL
    POP DE
    POP BC
    RET
;; MAKE_FILE's code: makes file HL on device A, BC:DE bytes long: its blocks are the bytes / 1024 + 1. It takes
;; the first deleted entry with enough blocks (all of them), or else cuts the blocks from the start of BLOCKS LEFT's,
;; whose entry moves one place on. In block 1 the volume's entry counts as deleted when its attribute's bit 2 is set
;; (the directory's block count with bit 7 set, so for 4-7 or 12-15 blocks), so a file can be made over it. A size
;; of 0 takes all the free blocks, without checking that the name is new. It works in the first FCB, whose buffer
;; holds the directory's blocks; USER_BUF is the high word of the blocks.
;; In: A = the device, HL = the name (ending with ETX), DE = the size in bytes' low word, BC = its high word
;; Out: A = 0 and zero set; or an error and zero clear: 6 (the name is taken, whatever its type letter), 11 (too big),
;; 12 (the directory is full), 13 (not enough free blocks, or no place left after the directory's last entry for
;; BLOCKS LEFT's), 14 (a bad name), 24 (no directory), or READ_BLOCK's or WRITE_BLOCK's
MAKE_FILE:
    PUSH IY
    PUSH IX
    PUSH HL
    PUSH DE
    PUSH BC
    LD IX,[FCB_HEAD_ADDR]
    LD [IX+$18],$00
    LD [IX+$17],A
    LD [USER_NAME],HL
    LD A,B
    OR C
    JR NZ,MAKE_FILE_COUNT_BLOCKS
    LD A,E
    OR D
    JR NZ,MAKE_FILE_COUNT_BLOCKS
    SET 5,[IX+$18]
    JR MAKE_FILE_READ_DIRECTORY
MAKE_FILE_COUNT_BLOCKS:
    LD E,D
    LD D,C
    LD C,B
    LD B,$00
    SRL C
    RR D
    RR E
    SRL C
    RR D
    RR E
    LD A,C
    OR A
    JP NZ,MAKE_FILE_TOO_BIG
    INC DE
    LD A,E
    OR D
    JP Z,MAKE_FILE_TOO_BIG
    LD [BLOCKS_REQ],DE
MAKE_FILE_READ_DIRECTORY:
    LD DE,$0000
    LD [USER_BUF],DE
    LD [DIR_BLOCK_NO],DE
    XOR A
    LD [FOUND_AVAIL_ENT],A
    LD [IX+$19],$01
    LD [IX+$1A],A
    LD [IX+$1B],A
    LD [IX+$1C],A
    LD [IX+$0D],$01
    LD [IX+$0E],A
    LD [IX+$0F],A
    LD [IX+$10],A
    LD DE,[FCB_DATA_ADDR]
    LD [IX+$21],E
    LD [IX+$22],D
    LD [BLK_STRT_PTR],DE
    LD HL,$0400
    ADD HL,DE
    LD [BUF_END],HL
    LD A,[IX+$17]
    LD L,[IX+$21]
    LD H,[IX+$22]
    LD E,[IX+$19]
    LD D,[IX+$1A]
    LD C,[IX+$1B]
    LD B,[IX+$1C]
    CALL READ_BLOCK
    JP NZ,MAKE_FILE_DONE
    LD IY,[FCB_DATA_ADDR]
    LD A,[IY+$0C]
    AND $7F
    LD [IX+$1D],A
    LD [IX+$1E],$00
    LD [IX+$1F],$00
    LD [IX+$20],$00
    CALL CHECK_DIRECTORY
    JP NZ,MAKE_FILE_DONE
    LD B,$26
MAKE_FILE_NEXT_ENTRY:
    LD L,[IX+$21]
    LD H,[IX+$22]
    LD DE,$001A
    ADD HL,DE
    LD [IX+$21],L
    LD [IX+$22],H
MAKE_FILE_ENTRY:
    LD L,[IX+$21]
    LD H,[IX+$22]
    PUSH HL
    POP IY
    LD A,[IY+$0C]
    LD C,A
    BIT 0,A
    JP NZ,MAKE_FILE_BLOCKS_LEFT
    BIT 5,[IX+$18]
    JR NZ,MAKE_FILE_ENTRY_DONE
    BIT 2,C
    JR Z,MAKE_FILE_COMPARE_NAME
    LD L,[IY+$11]
    LD H,[IY+$12]
    LD DE,[BLOCKS_REQ]
    OR A
    SBC HL,DE
    JR C,MAKE_FILE_ENTRY_DONE
    LD HL,FOUND_AVAIL_ENT
    BIT 0,[HL]
    JR NZ,MAKE_FILE_ENTRY_DONE
    SET 0,[HL]
    LD E,[IX+$19]
    LD D,[IX+$1A]
    LD [DIR_BLOCK_NO],DE
    JR MAKE_FILE_ENTRY_DONE
MAKE_FILE_COMPARE_NAME:
    LD E,[IX+$21]
    LD D,[IX+$22]
    LD HL,[USER_NAME]
    CALL COMPARE_NAME_ANY_TYPE
    JP Z,MAKE_FILE_EXISTS
MAKE_FILE_ENTRY_DONE:
    DJNZ MAKE_FILE_NEXT_ENTRY
    LD HL,[BLK_STRT_PTR]
    LD [IX+$21],L
    LD [IX+$22],H
    INC [IX+$19]
    LD A,[IX+$20]
    CP [IX+$1C]
    JP C,MAKE_FILE_DIRECTORY_END
    LD A,[IX+$1F]
    CP [IX+$1B]
    JP C,MAKE_FILE_DIRECTORY_END
    LD A,[IX+$1E]
    CP [IX+$1A]
    JP C,MAKE_FILE_DIRECTORY_END
    LD A,[IX+$1D]
    CP [IX+$19]
    JP C,MAKE_FILE_DIRECTORY_END
    LD A,[IX+$17]
    LD L,[IX+$21]
    LD H,[IX+$22]
    LD E,[IX+$19]
    LD D,[IX+$1A]
    LD C,[IX+$1B]
    LD B,[IX+$1C]
    CALL READ_BLOCK
    JP NZ,MAKE_FILE_DONE
    LD B,$27
    JP MAKE_FILE_ENTRY
MAKE_FILE_DIRECTORY_END:
    LD HL,FOUND_AVAIL_ENT
    BIT 0,[HL]
    JP Z,MAKE_FILE_FULL_DIRECTORY
    JR MAKE_FILE_REUSE_ENTRY
MAKE_FILE_BLOCKS_LEFT:
    LD HL,FOUND_AVAIL_ENT
    BIT 0,[HL]
    JR Z,MAKE_FILE_FROM_FREE_BLOCKS
MAKE_FILE_REUSE_ENTRY:
    RES 0,[HL]
    LD L,[IX+$19]
    LD H,[IX+$1A]
    LD DE,[DIR_BLOCK_NO]
    OR A
    SBC HL,DE
    LD HL,[BLK_STRT_PTR]
    LD [IX+$21],L
    LD [IX+$22],H
    JR Z,MAKE_FILE_FIND_DELETED
    LD [IX+$19],E
    LD [IX+$1A],D
    LD BC,$0000
    LD A,[IX+$17]
    CALL READ_BLOCK
    JP NZ,MAKE_FILE_DONE
    JR MAKE_FILE_FIND_DELETED
MAKE_FILE_NEXT_DELETED:
    LD L,[IX+$21]
    LD H,[IX+$22]
    LD DE,$001A
    ADD HL,DE
    LD [IX+$21],L
    LD [IX+$22],H
MAKE_FILE_FIND_DELETED:
    PUSH HL
    POP IY
    BIT 2,[IY+$0C]
    JR Z,MAKE_FILE_NEXT_DELETED
    LD L,[IY+$11]
    LD H,[IY+$12]
    LD DE,[BLOCKS_REQ]
    PUSH HL
    OR A
    SBC HL,DE
    POP HL
    JR C,MAKE_FILE_NEXT_DELETED
    LD [BLOCKS_REQ],HL
    CALL NEW_DIR_ENTRY
    JP NZ,MAKE_FILE_DONE
    JP MAKE_FILE_WRITE_DIRECTORY
MAKE_FILE_FROM_FREE_BLOCKS:
    LD A,[IX+$1C]
    CP [IX+$20]
    JR C,MAKE_FILE_ROOM_FOR_ENTRY
    LD A,[IX+$1B]
    CP [IX+$1F]
    JR C,MAKE_FILE_ROOM_FOR_ENTRY
    LD A,[IX+$1A]
    CP [IX+$1E]
    JR C,MAKE_FILE_ROOM_FOR_ENTRY
    LD A,[IX+$19]
    CP [IX+$1D]
    JR C,MAKE_FILE_ROOM_FOR_ENTRY
    LD A,B
    CP $01
    JP Z,MAKE_FILE_FULL_TAPE
MAKE_FILE_ROOM_FOR_ENTRY:
    LD L,[IY+$11]
    LD H,[IY+$12]
    BIT 5,[IX+$18]
    JR Z,MAKE_FILE_SIZE_CHECK
    LD A,H
    OR L
    JP Z,MAKE_FILE_FULL_TAPE
    LD [BLOCKS_REQ],HL
    RES 5,[IX+$18]
MAKE_FILE_SIZE_CHECK:
    LD DE,[BLOCKS_REQ]
    OR A
    SBC HL,DE
    JP C,MAKE_FILE_FULL_TAPE
    LD [NEW_HOLE_SIZE],HL
    LD HL,BLOCKS_REQ
    LD A,[IY+$0D]
    ADD A,[HL]
    INC HL
    LD [NEW_HOLE_START],A
    LD A,[IY+$0E]
    ADC A,[HL]
    INC HL
    LD [NEW_HOLE_START + 1],A
    LD A,[IY+$0F]
    ADC A,[HL]
    INC HL
    LD [NEW_HOLE_START + 2],A
    LD A,[IY+$10]
    ADC A,[HL]
    INC HL
    LD [NEW_HOLE_START + 3],A
    PUSH BC
    CALL NEW_DIR_ENTRY
    POP BC
    JP NZ,MAKE_FILE_DONE
    LD L,[IX+$21]
    LD H,[IX+$22]
    LD DE,$001A
    ADD HL,DE
    LD [IX+$21],L
    LD [IX+$22],H
    DJNZ MAKE_FILE_NEW_BLOCKS_LEFT
    LD A,[IX+$17]
    LD HL,[BLK_STRT_PTR]
    LD E,[IX+$19]
    LD D,[IX+$1A]
    LD C,[IX+$1B]
    LD B,[IX+$1C]
    CALL WRITE_BLOCK
    JP NZ,MAKE_FILE_DONE
    LD HL,[BLK_STRT_PTR]
    LD [IX+$21],L
    LD [IX+$22],H
    INC [IX+$19]
    LD A,[IX+$17]
    LD L,[IX+$21]
    LD H,[IX+$22]
    LD E,[IX+$19]
    LD D,[IX+$1A]
    LD C,[IX+$1B]
    LD B,[IX+$1C]
    CALL READ_BLOCK
    JR NZ,MAKE_FILE_DONE
    LD L,[IX+$21]
    LD H,[IX+$22]
MAKE_FILE_NEW_BLOCKS_LEFT:
    PUSH HL
    POP IY
    LD HL,[NEW_HOLE_SIZE]
    LD [IY+$11],L
    LD [IY+$12],H
    LD A,[NEW_HOLE_START]
    LD [IY+$0D],A
    LD A,[NEW_HOLE_START + 1]
    LD [IY+$0E],A
    LD A,[NEW_HOLE_START + 2]
    LD [IY+$0F],A
    LD A,[NEW_HOLE_START + 3]
    LD [IY+$10],A
    LD [IY+$0C],$01
    PUSH IY
    POP DE
    LD HL,TEMPLATE_BLOCKS_LEFT
    LD BC,$000C
    LDIR
MAKE_FILE_WRITE_DIRECTORY:
    LD A,[IX+$17]
    LD HL,[BLK_STRT_PTR]
    LD E,[IX+$19]
    LD D,[IX+$1A]
    LD C,[IX+$1B]
    LD B,[IX+$1C]
    CALL WRITE_BLOCK
    JR NZ,MAKE_FILE_DONE
    XOR A
MAKE_FILE_DONE:
    OR A
    POP BC
    POP DE
    POP HL
    POP IX
    POP IY
    RET
MAKE_FILE_TOO_BIG:
    LD A,$0B
    JR MAKE_FILE_DONE
MAKE_FILE_EXISTS:
    LD A,$06
    JR MAKE_FILE_DONE
MAKE_FILE_FULL_DIRECTORY:
    LD A,$0C
    JR MAKE_FILE_DONE
MAKE_FILE_FULL_TAPE:
    LD A,$0D
    JR MAKE_FILE_DONE
;; Checks a file name: it must end with ETX within 12 characters, and not be empty.
;; In: HL = the name
;; Out: zero = set when it is good, with BC = its length with the ETX; else A = 14 and zero clear
CHECK_FILE_NAME:
    PUSH HL
    LD B,$0C
    LD C,$01
CHECK_FILE_NAME_NEXT:
    LD A,[HL]
    CP $03
    JR Z,CHECK_FILE_NAME_END
    INC C
    INC HL
    DJNZ CHECK_FILE_NAME_NEXT
CHECK_FILE_NAME_BAD:
    LD A,$0E
    OR A
    POP HL
    RET
CHECK_FILE_NAME_END:
    LD A,C
    CP $01
    JR Z,CHECK_FILE_NAME_BAD
    LD B,$00
    XOR A
    POP HL
    RET
;; Fills in the directory entry at IY for MAKE_FILE: the name at USER_NAME, a user file's attribute ($10), the
;; blocks BLOCKS_REQ as its maximum length, a used length of 1, a last count of 0, and the date. The first block is
;; the entry's own.
;; In: IY = the entry
;; Out: zero = set, or A = 14 for a bad name
NEW_DIR_ENTRY:
    PUSH IY
    POP DE
    LD HL,[USER_NAME]
    CALL CHECK_FILE_NAME
    JP NZ,NEW_DIR_ENTRY_DONE
    LDIR
    LD A,$10
    LD [IY+$0C],A
    LD BC,[BLOCKS_REQ]
    LD [IY+$11],C
    LD [IY+$12],B
    LD [IY+$13],$01
    LD [IY+$14],$00
    LD [IY+$15],$00
    LD [IY+$16],$00
    LD A,[EOS_YEAR]
    LD [IY+$17],A
    LD A,[EOS_MONTH]
    LD [IY+$18],A
    LD A,[EOS_DAY]
    LD [IY+$19],A
    XOR A
NEW_DIR_ENTRY_DONE:
    RET
;; OPEN_FILE's code: opens file HL on device A in mode B in a free FCB (the second or third) and reads its first
;; block into the FCB's buffer, except in mode 2 (writing). The modes: 1 reading, 2 writing, 3 reading and writing, 4
;; running.
;; In: A = the device, HL = the name, B = the mode
;; Out: A = the file number (1 or 2) and zero set; or an error and zero clear: 7 (no free FCB), MODE_CHECK's, or
;; QUERY_FILE's or READ_BLOCK's
OPEN_FILE:
    PUSH IY
    PUSH HL
    PUSH IX
    PUSH DE
    PUSH AF
    PUSH BC
    LD IX,[FCB_HEAD_ADDR]
    LD DE,$0023
    ADD IX,DE
    LD IY,[FCB_DATA_ADDR]
    LD DE,$0400
    ADD IY,DE
    LD B,$01
OPEN_FILE_FIND_FCB:
    LD A,[IX+$18]
    OR A
    JR Z,OPEN_FILE_FOUND_FCB
    LD DE,$0023
    ADD IX,DE
    LD DE,$0400
    ADD IY,DE
    INC B
    LD A,B
    CP $03
    JR C,OPEN_FILE_FIND_FCB
    POP BC
    POP AF
    POP DE
    POP IX
    POP HL
    POP IY
    LD A,$07
    OR A
    RET
OPEN_FILE_FOUND_FCB:
    LD [BLK_STRT_PTR],IY
    POP AF
    LD [IX+$18],A
    POP AF
    LD [IX+$17],A
    PUSH BC
    PUSH HL
    POP DE
    PUSH IX
    POP HL
    LD A,[IX+$17]
    CALL QUERY_FILE
    JP NZ,OPEN_FILE_FAILED
    CALL MODE_CHECK
    JP NZ,OPEN_FILE_FAILED
    LD A,[IX+$13]
    ADD A,[IX+$0D]
    LD [IX+$1D],A
    LD A,[IX+$0E]
    ADC A,[IX+$14]
    LD [IX+$1E],A
    LD A,[IX+$0F]
    ADC A,$00
    LD [IX+$1F],A
    LD A,[IX+$10]
    ADC A,$00
    LD [IX+$20],A
    LD A,[IX+$1D]
    SUB $01
    LD [IX+$1D],A
    LD A,[IX+$1E]
    SBC A,$00
    LD [IX+$1E],A
    LD A,[IX+$1F]
    SBC A,$00
    LD [IX+$1F],A
    LD A,[IX+$20]
    SBC A,$00
    LD [IX+$20],A
    LD DE,[BLK_STRT_PTR]
    LD [IX+$21],E
    LD [IX+$22],D
    LD A,[IX+$0D]
    LD [IX+$19],A
    LD A,[IX+$0E]
    LD [IX+$1A],A
    LD A,[IX+$0F]
    LD [IX+$1B],A
    LD A,[IX+$10]
    LD [IX+$1C],A
    LD A,[IX+$18]
    AND $07
    CP $02
    JR Z,OPEN_FILE_OPENED
    XOR A
    CP [IX+$14]
    JR NZ,OPEN_FILE_READ_FIRST
    INC A
    CP [IX+$13]
    JR NZ,OPEN_FILE_READ_FIRST
    SET 7,[IX+$18]
OPEN_FILE_READ_FIRST:
    LD A,[IX+$17]
    LD HL,[BLK_STRT_PTR]
    LD E,[IX+$19]
    LD D,[IX+$1A]
    LD C,[IX+$1B]
    LD B,[IX+$1C]
    CALL READ_BLOCK
    JR NZ,OPEN_FILE_FAILED
OPEN_FILE_OPENED:
    XOR A
    POP BC
    LD A,B
    JR OPEN_FILE_DONE
OPEN_FILE_FAILED:
    LD [IX+$18],$00
    POP BC
OPEN_FILE_DONE:
    POP DE
    POP IX
    POP HL
    POP IY
    RET
;; CLOSE_FILE's code: closes file A. When its buffer holds changes, it writes the buffer, then puts the FCB's first 23
;; bytes in the file's directory entry; then it frees the FCB.
;; In: A = the file number
;; Out: A = 0 and zero set; or an error and zero clear: 9 (no such open file), or WRITE_BLOCK's (the file stays open)
;; or SET_FILE's
CLOSE_FILE:
    PUSH IX
    PUSH HL
    PUSH DE
    PUSH BC
    OR A
    JR Z,CLOSE_FILE_BAD_FNUM
    CP $03
    JR NC,CLOSE_FILE_BAD_FNUM
    LD B,A
    LD IX,[FCB_HEAD_ADDR]
    LD HL,[FCB_DATA_ADDR]
CLOSE_FILE_FIND_FCB:
    LD DE,$0023
    ADD IX,DE
    LD DE,$0400
    ADD HL,DE
    DJNZ CLOSE_FILE_FIND_FCB
    LD A,[IX+$18]
    OR A
    JR Z,CLOSE_FILE_BAD_FNUM
    AND $40
    JR Z,CLOSE_FILE_FREE_FCB
    LD [FILE_NAME_ADDR],IX
    LD A,[IX+$17]
    LD E,[IX+$19]
    LD D,[IX+$1A]
    LD C,[IX+$1B]
    LD B,[IX+$1C]
    CALL WRITE_BLOCK
    JR NZ,CLOSE_FILE_FAILED
    LD A,[IX+$17]
    PUSH IX
    POP HL
    LD DE,[FILE_NAME_ADDR]
    CALL SET_FILE
CLOSE_FILE_FREE_FCB:
    LD [IX+$18],$00
    POP BC
    POP DE
    POP HL
    POP IX
    RET
CLOSE_FILE_BAD_FNUM:
    POP BC
    POP DE
    POP HL
    POP IX
    LD A,$09
    OR A
    RET
CLOSE_FILE_FAILED:
    POP BC
    POP DE
    POP HL
    POP IX
    OR A
    RET
;; RESET_FILE's code: goes back to the start of file A, writing a buffer that holds changes first. A file open for
;; writing starts again empty (a used length of 1, a last count of 0); otherwise its first block is read.
;; In: A = the file number
;; Out: A = 0 and zero set; or an error and zero clear: 9 (no such open file), or the block's
RESET_FILE:
    PUSH IX
    PUSH DE
    PUSH BC
    PUSH HL
    OR A
    JP Z,RESET_FILE_BAD_FNUM
    CP $03
    JP NC,RESET_FILE_BAD_FNUM
    LD B,A
    LD IX,[FCB_HEAD_ADDR]
    LD HL,[FCB_DATA_ADDR]
RESET_FILE_FIND_FCB:
    LD DE,$0023
    ADD IX,DE
    LD DE,$0400
    ADD HL,DE
    DJNZ RESET_FILE_FIND_FCB
    LD A,[IX+$18]
    OR A
    JR Z,RESET_FILE_BAD_FNUM
    AND $40
    JR Z,RESET_FILE_REWIND
    LD A,[IX+$17]
    LD E,[IX+$19]
    LD D,[IX+$1A]
    LD C,[IX+$1B]
    LD B,[IX+$1C]
    CALL WRITE_BLOCK
    JR NZ,RESET_FILE_FAILED
    RES 6,[IX+$18]
RESET_FILE_REWIND:
    RES 7,[IX+$18]
    LD A,[IX+$0D]
    LD [IX+$19],A
    LD A,[IX+$0E]
    LD [IX+$1A],A
    LD A,[IX+$0F]
    LD [IX+$1B],A
    LD A,[IX+$10]
    LD [IX+$1C],A
    LD [IX+$21],L
    LD [IX+$22],H
    LD A,[IX+$18]
    AND $07
    CP $02
    JR NZ,RESET_FILE_READ_FIRST
    LD [IX+$15],$00
    LD [IX+$16],$00
    LD [IX+$13],$01
    LD [IX+$14],$00
    JR RESET_FILE_DONE
RESET_FILE_READ_FIRST:
    LD A,[IX+$17]
    LD E,[IX+$19]
    LD D,[IX+$1A]
    LD C,[IX+$1B]
    LD B,[IX+$1C]
    CALL READ_BLOCK
    JR NZ,RESET_FILE_FAILED
RESET_FILE_DONE:
    POP HL
    POP BC
    POP DE
    POP IX
    XOR A
    RET
RESET_FILE_BAD_FNUM:
    POP HL
    POP BC
    POP DE
    POP IX
    LD A,$09
    OR A
    RET
RESET_FILE_FAILED:
    POP HL
    POP BC
    POP DE
    POP IX
    OR A
    RET
;; READ_FILE's code: reads BC bytes of file A into HL, from where the last read stopped.
;; In: A = the file number, HL = the buffer, BC = the count
;; Out: A = 0 and zero set when all were read; or an error and zero clear, with BC = the bytes read: 10 at the file's
;; end (but BC = 0 when its last block holds no bytes, even after bytes from earlier blocks; and when the end cut a
;; read short, the place isn't moved on, so the next read gives the same bytes again), 9 (a file number other than 1
;; or 2), MODE_CHECK's (17 for a file that isn't open) or READ_BLOCK's
READ_FILE:
    PUSH BC
    PUSH DE
    PUSH HL
    PUSH IX
    LD [BUF_START],HL
    LD [BYTES_REQ],BC
    LD [FNUM],A
    LD [BYTES_TO_GO],BC
    OR A
    JP Z,READ_FILE_BAD_FNUM
    CP $03
    JP NC,READ_FILE_BAD_FNUM
    LD B,A
    LD IX,[FCB_HEAD_ADDR]
    LD HL,[FCB_DATA_ADDR]
READ_FILE_FIND_FCB:
    LD DE,$0023
    ADD IX,DE
    LD DE,$0400
    ADD HL,DE
    DJNZ READ_FILE_FIND_FCB
    LD [BLK_STRT_PTR],HL
    ADD HL,DE
    LD [BUF_END],HL
    PUSH IX
    POP HL
    CALL MODE_CHECK
    JP NZ,READ_FILE_FAILED
READ_FILE_NEXT:
    BIT 7,[IX+$18]
    JP NZ,READ_FILE_LAST_BLOCK
    LD HL,[BUF_END]
    LD E,[IX+$21]
    LD D,[IX+$22]
    OR A
    SBC HL,DE
    JR Z,READ_FILE_NEXT_BLOCK
    LD B,H
    LD C,L
    LD DE,[BYTES_TO_GO]
    OR A
    SBC HL,DE
    JP NC,READ_FILE_FROM_BUFFER
    LD HL,[BYTES_TO_GO]
    OR A
    SBC HL,BC
    LD [BYTES_TO_GO],HL
    LD L,[IX+$21]
    LD H,[IX+$22]
    LD DE,[BUF_START]
    LDIR
    LD [BUF_START],DE
READ_FILE_NEXT_BLOCK:
    LD HL,[BLK_STRT_PTR]
    LD [IX+$21],L
    LD [IX+$22],H
    INC [IX+$19]
    JR NZ,READ_FILE_READ_BLOCK
    INC [IX+$1A]
    JR NZ,READ_FILE_READ_BLOCK
    INC [IX+$1B]
    JR NZ,READ_FILE_READ_BLOCK
    INC [IX+$1C]
READ_FILE_READ_BLOCK:
    LD A,[IX+$17]
    LD HL,[BLK_STRT_PTR]
    LD E,[IX+$19]
    LD D,[IX+$1A]
    LD C,[IX+$1B]
    LD B,[IX+$1C]
    CALL READ_BLOCK
    JP NZ,READ_FILE_FAILED
    LD A,[IX+$20]
    CP [IX+$1C]
    JR NZ,READ_FILE_AGAIN
    LD A,[IX+$1F]
    CP [IX+$1B]
    JR NZ,READ_FILE_AGAIN
    LD A,[IX+$1E]
    CP [IX+$1A]
    JR NZ,READ_FILE_AGAIN
    LD A,[IX+$1D]
    CP [IX+$19]
    JR NZ,READ_FILE_AGAIN
    SET 7,[IX+$18]
READ_FILE_AGAIN:
    JP READ_FILE_NEXT
READ_FILE_FROM_BUFFER:
    LD A,[IX+$20]
    CP [IX+$1C]
    JR NZ,READ_FILE_COPY_REST
    LD A,[IX+$1F]
    CP [IX+$1B]
    JR NZ,READ_FILE_COPY_REST
    LD A,[IX+$1E]
    CP [IX+$1A]
    JR NZ,READ_FILE_COPY_REST
    LD A,[IX+$1D]
    CP [IX+$19]
    JR Z,READ_FILE_AT_LAST_BLOCK
READ_FILE_COPY_REST:
    LD BC,[BYTES_TO_GO]
    LD L,[IX+$21]
    LD H,[IX+$22]
    LD DE,[BUF_START]
    LDIR
    LD [IX+$21],L
    LD [IX+$22],H
    POP IX
    POP HL
    POP DE
    POP BC
    XOR A
    RET
READ_FILE_AT_LAST_BLOCK:
    SET 7,[IX+$18]
READ_FILE_LAST_BLOCK:
    LD HL,[BLK_STRT_PTR]
    LD E,[IX+$15]
    LD D,[IX+$16]
    ADD HL,DE
    LD E,[IX+$21]
    LD D,[IX+$22]
    OR A
    SBC HL,DE
    LD B,H
    LD C,L
    JR Z,READ_FILE_EOF
    LD DE,[BYTES_TO_GO]
    OR A
    SBC HL,DE
    JR NC,READ_FILE_COPY_REST
    LD HL,[BYTES_TO_GO]
    OR A
    SBC HL,BC
    LD [BYTES_TO_GO],HL
    LD L,[IX+$21]
    LD H,[IX+$22]
    LD DE,[BUF_START]
    LDIR
    LD HL,[BYTES_REQ]
    LD BC,[BYTES_TO_GO]
    OR A
    SBC HL,BC
    LD B,H
    LD C,L
READ_FILE_EOF:
    LD A,$0A
READ_FILE_RETURN_COUNT:
    POP IX
    POP HL
    POP DE
    INC SP
    INC SP
    OR A
    RET
;; Not reached: returns error 21 with zero clear.
READ_FILE_UNUSED:
    POP IX
    POP HL
    POP DE
    POP BC
    LD A,$15
    OR A
    RET
READ_FILE_BAD_FNUM:
    LD A,$09
READ_FILE_FAILED:
    LD HL,[BYTES_REQ]
    LD BC,[BYTES_TO_GO]
    OR A
    SBC HL,BC
    LD B,H
    LD C,L
    JR READ_FILE_RETURN_COUNT
;; WRITE_FILE's code: writes BC bytes from HL to file A, from where the last write stopped, writing each block
;; as its buffer fills. In mode 3 the next block is read, and then all the bytes left are copied into its buffer
;; unchecked: more than 1K overruns it.
;; In: A = the file number, HL = the bytes, BC = the count
;; Out: A = 0 and zero set; or an error and zero clear: 10 when the file's blocks are full, 9 (a file number other
;; than 1 or 2), MODE_CHECK's (17 for a file that isn't open) or the block's
WRITE_FILE:
    PUSH BC
    PUSH DE
    PUSH HL
    PUSH IX
    LD [BUF_START],HL
    LD [BYTES_REQ],BC
    LD [FNUM],A
    LD [BYTES_TO_GO],BC
    OR A
    JP Z,WRITE_FILE_BAD_FNUM
    CP $03
    JP NC,WRITE_FILE_BAD_FNUM
    LD B,A
    LD IX,[FCB_HEAD_ADDR]
    LD DE,$0023
WRITE_FILE_FIND_FCB:
    ADD IX,DE
    DJNZ WRITE_FILE_FIND_FCB
    LD B,A
    LD DE,$0400
    LD HL,[FCB_DATA_ADDR]
WRITE_FILE_FIND_BUFFER:
    ADD HL,DE
    DJNZ WRITE_FILE_FIND_BUFFER
    LD [BLK_STRT_PTR],HL
    ADD HL,DE
    LD [BUF_END],HL
    PUSH IX
    POP HL
    CALL MODE_CHECK
    JP NZ,WRITE_FILE_FAILED
WRITE_FILE_NEXT:
    LD A,[IX+$14]
    CP [IX+$12]
    JR C,WRITE_FILE_FILL_BUFFER
    LD A,[IX+$13]
    CP [IX+$11]
    JR C,WRITE_FILE_FILL_BUFFER
    SET 7,[IX+$18]
WRITE_FILE_FILL_BUFFER:
    LD HL,[BUF_END]
    LD E,[IX+$21]
    LD D,[IX+$22]
    OR A
    SBC HL,DE
    LD B,H
    LD C,L
    LD DE,[BYTES_TO_GO]
    OR A
    SBC HL,DE
    JP NC,WRITE_FILE_TO_BUFFER
    LD A,B
    OR C
    JR Z,WRITE_FILE_BUFFER_FULL
    LD HL,[BYTES_TO_GO]
    OR A
    SBC HL,BC
    LD [BYTES_TO_GO],HL
    LD E,[IX+$21]
    LD D,[IX+$22]
    LD HL,[BUF_START]
    LDIR
    LD [BUF_START],HL
    SET 6,[IX+$18]
WRITE_FILE_BUFFER_FULL:
    BIT 7,[IX+$18]
    JR Z,WRITE_FILE_WRITE_BLOCK
    POP IX
    POP HL
    POP DE
    POP BC
    LD A,$0A
    OR A
    RET
WRITE_FILE_WRITE_BLOCK:
    INC [IX+$13]
    JR NZ,WRITE_FILE_WRITE
    INC [IX+$14]
WRITE_FILE_WRITE:
    LD A,[IX+$17]
    LD HL,[BLK_STRT_PTR]
    LD E,[IX+$19]
    LD D,[IX+$1A]
    LD C,[IX+$1B]
    LD B,[IX+$1C]
    CALL WRITE_BLOCK
    JP NZ,WRITE_FILE_FAILED
    RES 6,[IX+$18]
    LD HL,[BLK_STRT_PTR]
    LD [IX+$21],L
    LD [IX+$22],H
    LD [IX+$15],$00
    LD [IX+$16],$00
    INC [IX+$19]
    JR NZ,WRITE_FILE_NEXT_BLOCK
    INC [IX+$1A]
    JR NZ,WRITE_FILE_NEXT_BLOCK
    INC [IX+$1B]
    JR NZ,WRITE_FILE_NEXT_BLOCK
    INC [IX+$1C]
WRITE_FILE_NEXT_BLOCK:
    LD A,[IX+$18]
    AND $07
    CP $03
    JP NZ,WRITE_FILE_NEXT
    LD A,[IX+$17]
    LD HL,[BLK_STRT_PTR]
    LD E,[IX+$19]
    LD D,[IX+$1A]
    LD C,[IX+$1B]
    LD B,[IX+$1C]
    CALL READ_BLOCK
    JR NZ,WRITE_FILE_FAILED
WRITE_FILE_TO_BUFFER:
    LD BC,[BYTES_TO_GO]
    LD L,[IX+$15]
    LD H,[IX+$16]
    ADD HL,BC
    LD [IX+$15],L
    LD [IX+$16],H
    LD E,[IX+$21]
    LD D,[IX+$22]
    LD HL,[BUF_START]
    LDIR
    LD [IX+$21],E
    LD [IX+$22],D
    SET 6,[IX+$18]
    XOR A
    JR WRITE_FILE_DONE
WRITE_FILE_BAD_FNUM:
    LD A,$09
WRITE_FILE_FAILED:
    OR A
WRITE_FILE_DONE:
    POP IX
    POP HL
    POP DE
    POP BC
    RET
;; SET_DATE's code: keeps the date for new files.
;; In: D = the year, C = the month, B = the day
SET_DATE:
    PUSH AF
    LD A,B
    LD [EOS_DAY],A
    LD A,C
    LD [EOS_MONTH],A
    LD A,D
    LD [EOS_YEAR],A
    POP AF
    RET
;; GET_DATE's code: gives the date SET_DATE kept.
;; Out: D = the year, C = the month, B = the day; A = 0 and zero set, or 4 and zero clear when it is all 0
GET_DATE:
    LD A,[EOS_DAY]
    LD B,A
    LD A,[EOS_MONTH]
    LD C,A
    LD A,[EOS_YEAR]
    LD D,A
    OR B
    OR C
    JR Z,GET_DATE_NONE
    XOR A
    RET
GET_DATE_NONE:
    LD A,$04
    OR A
    RET
;; FMGR_INIT's code: sets up the file manager's three FCBs ($23 bytes each) at HL and their 1K buffers at DE,
;; all closed. The first is its own, for the directory; files get the other two.
;; In: HL = the FCBs, DE = the buffers
FMGR_INIT:
    LD [FCB_DATA_ADDR],DE
    LD [FCB_HEAD_ADDR],HL
    PUSH BC
    PUSH DE
    PUSH IX
    LD B,$03
    LD DE,$0023
    LD IX,[FCB_HEAD_ADDR]
FMGR_INIT_NEXT_FCB:
    LD [IX+$18],$00
    ADD IX,DE
    DJNZ FMGR_INIT_NEXT_FCB
    POP IX
    POP DE
    POP BC
    RET
;; SCAN_FOR_FILE's code: finds file HL in the directory of device A, reading it into the first FCB's buffer from
;; block 1 until the BLOCKS LEFT entry; deleted entries don't count. The name is compared as FILENAME_CMPS says. The
;; first FCB points at the entry, and FILE_COUNT gives its place (the volume's entry is 1).
;; In: A = the device, HL = the name
;; Out: A = 0 and zero set, with BC:DE = the file's first block; or an error and zero clear: 5 (no such file), 24 (no
;; directory), or READ_BLOCK's
SCAN_FOR_FILE:
    PUSH HL
    PUSH IX
    PUSH IY
    LD [USER_NAME],HL
    LD IX,[FCB_HEAD_ADDR]
    LD [IX+$17],A
    LD [IX+$19],$01
    LD [IX+$1A],$00
    LD [IX+$1B],$00
    LD [IX+$1C],$00
    LD DE,[FCB_DATA_ADDR]
    LD [IX+$21],E
    LD [IX+$22],D
    LD HL,FILE_COUNT
    LD [HL],$00
    LD A,[IX+$17]
    LD HL,[FCB_DATA_ADDR]
    LD E,[IX+$19]
    LD D,[IX+$1A]
    LD C,[IX+$1B]
    LD B,[IX+$1C]
    CALL READ_BLOCK
    JP NZ,SCAN_FOR_FILE_FAILED
    PUSH HL
    POP IY
    LD A,[IY+$0C]
    AND $7F
    LD [IX+$1D],A
    LD [IX+$1E],$00
    LD [IX+$1F],$00
    LD [IX+$20],$00
    CALL CHECK_DIRECTORY
    JP NZ,SCAN_FOR_FILE_FAILED
    LD A,[IX+$21]
    ADD A,$1A
    LD [IX+$21],A
    LD A,[IX+$22]
    ADC A,$00
    LD [IX+$22],A
    LD HL,FILE_COUNT
    INC [HL]
    LD B,$26
    JR SCAN_FOR_FILE_ENTRY
SCAN_FOR_FILE_NEXT_BLOCK:
    INC [IX+$19]
    LD A,[IX+$20]
    CP [IX+$1C]
    JP C,SCAN_FOR_FILE_NO_FILE
    LD A,[IX+$1F]
    CP [IX+$1B]
    JP C,SCAN_FOR_FILE_NO_FILE
    LD A,[IX+$1E]
    CP [IX+$1A]
    JP C,SCAN_FOR_FILE_NO_FILE
    LD A,[IX+$1D]
    CP [IX+$19]
    JP C,SCAN_FOR_FILE_NO_FILE
    LD A,[IX+$17]
    LD HL,[FCB_DATA_ADDR]
    LD E,[IX+$19]
    LD D,[IX+$1A]
    LD C,[IX+$1B]
    LD B,[IX+$1C]
    CALL READ_BLOCK
    JP NZ,SCAN_FOR_FILE_FAILED
    LD DE,[FCB_DATA_ADDR]
    LD [IX+$21],E
    LD [IX+$22],D
    LD B,$27
SCAN_FOR_FILE_ENTRY:
    LD HL,FILE_COUNT
    INC [HL]
    LD E,[IX+$21]
    LD D,[IX+$22]
    LD L,$0C
    LD H,$00
    ADD HL,DE
    BIT 0,[HL]
    JR NZ,SCAN_FOR_FILE_NO_FILE
    BIT 2,[HL]
    JR NZ,SCAN_FOR_FILE_NEXT_ENTRY
    LD HL,[USER_NAME]
    LD A,[FILENAME_CMPS]
    OR A
    JR Z,SCAN_FOR_FILE_EXACT
    CALL COMPARE_NAME_ANY_TYPE
    JR SCAN_FOR_FILE_COMPARED
SCAN_FOR_FILE_EXACT:
    CALL COMPARE_NAME
SCAN_FOR_FILE_COMPARED:
    JR Z,SCAN_FOR_FILE_FOUND
SCAN_FOR_FILE_NEXT_ENTRY:
    LD A,[IX+$21]
    ADD A,$1A
    LD [IX+$21],A
    LD A,[IX+$22]
    ADC A,$00
    LD [IX+$22],A
    DJNZ SCAN_FOR_FILE_ENTRY
    JP SCAN_FOR_FILE_NEXT_BLOCK
SCAN_FOR_FILE_FOUND:
    PUSH DE
    POP IY
    LD E,[IY+$0D]
    LD D,[IY+$0E]
    LD C,[IY+$0F]
    LD B,[IY+$10]
    POP IY
    POP IX
    POP HL
    XOR A
    RET
SCAN_FOR_FILE_FAILED:
    POP IY
    POP IX
    POP HL
    RET
SCAN_FOR_FILE_NO_FILE:
    POP IY
    POP IX
    POP HL
    LD A,$05
    OR A
    RET
;; Checks that the volume entry at IY has a directory: its DIR_CHECK bytes are $55, $AA, $00, $FF.
;; In: IY = the volume entry
;; Out: A = 0 and zero set, or 24 and zero clear
CHECK_DIRECTORY:
    PUSH IY
    PUSH BC
    PUSH HL
    LD HL,DIRECTORY_TEMPLATE + 13
    LD B,$04
CHECK_DIRECTORY_NEXT:
    LD A,[HL]
    CP [IY+$0D]
    JR NZ,CHECK_DIRECTORY_BAD
    INC HL
    INC IY
    DJNZ CHECK_DIRECTORY_NEXT
    XOR A
CHECK_DIRECTORY_DONE:
    POP HL
    POP BC
    POP IY
    RET
CHECK_DIRECTORY_BAD:
    LD A,$18
    JR CHECK_DIRECTORY_DONE
;; Compares two file names, up to their ETX or 12 characters. The $E6 here is AND $37 with the SCF of
;; COMPARE_NAME_ANY_TYPE, clearing carry; COMPARE_NAME_ANY_TYPE lets the two names' last characters (the type
;; letters) differ.
;; In: HL = one name, DE = the other
;; Out: A = 0 and zero set when they are the same; else A = 8 and zero clear
COMPARE_NAME:
    .byte $E6
COMPARE_NAME_ANY_TYPE:
    SCF
    PUSH HL
    PUSH DE
    PUSH BC
    PUSH AF
    LD B,$0C
COMPARE_NAME_NEXT:
    LD A,[HL]
    CP $03
    JR Z,COMPARE_NAME_END
    LD A,[DE]
    CP [HL]
    JR NZ,COMPARE_NAME_DIFFERENT
    INC HL
    INC DE
    DJNZ COMPARE_NAME_NEXT
    POP BC
    JR COMPARE_NAME_SAME
COMPARE_NAME_DIFFERENT:
    POP AF
    JR NC,COMPARE_NAME_NOT_SAME
    INC HL
    INC DE
    LD A,[HL]
    CP $03
    JR NZ,COMPARE_NAME_NOT_SAME
    JR COMPARE_NAME_CHECK_END
COMPARE_NAME_END:
    POP BC
COMPARE_NAME_CHECK_END:
    LD A,[DE]
    CP $03
    JR NZ,COMPARE_NAME_NOT_SAME
COMPARE_NAME_SAME:
    POP BC
    POP DE
    POP HL
    XOR A
    RET
COMPARE_NAME_NOT_SAME:
    POP BC
    POP DE
    POP HL
    LD A,$08
    OR A
    RET
;; CHECK_FCB's code: finds the open file named HL; but when file 1 is open and its name is the start of HL's,
;; it gives 5 without looking at file 2.
;; In: HL = the name
;; Out: A = its file number, B = its mode, HL = its FCB, zero set; or A = 5 and zero clear
CHECK_FCB:
    PUSH IX
    PUSH DE
    PUSH HL
    LD HL,[FCB_HEAD_ADDR]
    XOR A
CHECK_FCB_NEXT:
    INC A
    LD [FILE_NUMBR],A
    LD DE,$0023
    ADD HL,DE
    PUSH HL
    POP IX
    LD A,[IX+$18]
    AND $07
    CP $00
    JR Z,CHECK_FCB_NOT_THIS
    EX DE,HL
    POP HL
    PUSH HL
    PUSH DE
    LD BC,$000C
CHECK_FCB_COMPARE:
    LD A,[DE]
    CP $03
    JR Z,CHECK_FCB_NAME_END
    CPI
    INC DE
    JR Z,CHECK_FCB_COMPARE
    POP HL
CHECK_FCB_NOT_THIS:
    LD A,[FILE_NUMBR]
    CP $02
    JR NZ,CHECK_FCB_NEXT
CHECK_FCB_NONE:
    POP HL
    LD A,$05
    OR A
    JR CHECK_FCB_DONE
CHECK_FCB_NAME_END:
    LD A,[HL]
    CP $03
    POP HL
    JR NZ,CHECK_FCB_NONE
    LD A,[IX+$18]
    AND $07
    LD B,A
    XOR A
    LD A,[FILE_NUMBR]
    POP DE
CHECK_FCB_DONE:
    POP DE
    POP IX
    RET
;; MODE_CHECK's code: checks that the mode of the FCB at IX is 1-4 and that the attribute at HL (an FCB or entry)
;; allows it (MODE_PROTECTIONS).
;; In: IX = the FCB, HL = the attribute's FCB or entry
;; Out: A = 0 and zero set; or an error and zero clear: 17 (a bad mode), 20 (protected)
MODE_CHECK:
    PUSH IY
    PUSH HL
    LD A,[IX+$18]
    AND $07
    CP $00
    JR Z,MODE_CHECK_BAD_MODE
    CP $05
    JR NC,MODE_CHECK_BAD_MODE
    LD HL,MODE_PROTECTIONS - 1
    ADD A,L
    LD L,A
    JR NC,MODE_CHECK_ATTRIBUTE
    INC H
MODE_CHECK_ATTRIBUTE:
    POP IY
    PUSH IY
    LD A,[IY+$0C]
    AND [HL]
    JR NZ,MODE_CHECK_PROTECTED
    POP HL
    POP IY
    XOR A
    RET
MODE_CHECK_PROTECTED:
    LD A,$14
    JR MODE_CHECK_DONE
MODE_CHECK_BAD_MODE:
    LD A,$11
MODE_CHECK_DONE:
    POP HL
    POP IY
    OR A
    RET
;; For modes 1-4, the attribute bit that forbids it: read protection, write protection, bit 7 (permanent
;; protection, which DELETE_FILE also keeps), and run protection.
MODE_PROTECTIONS:
    .byte $20, $40, $80, $02
;; RENAME_FILE's code: renames file DE on device A to HL. When a file is already named HL, it renames nothing but
;; returns A = 0 with zero set.
;; In: A = the device, DE = the name, HL = the new name
;; Out: A = 0 and zero set, or an error and zero clear
RENAME_FILE:
    PUSH BC
    PUSH AF
    PUSH DE
    PUSH HL
    EX DE,HL
    LD HL,QUERY_BUFFER
    CALL QUERY_FILE
    JR Z,RENAME_FILE_DONE
    POP HL
    POP DE
    POP AF
    PUSH AF
    PUSH DE
    PUSH HL
    LD HL,QUERY_BUFFER
    CALL QUERY_FILE
    JR NZ,RENAME_FILE_DONE
    LD DE,QUERY_BUFFER
    POP HL
    PUSH HL
    LD BC,$000C
    LDIR
    POP HL
    POP DE
    POP AF
    PUSH AF
    PUSH DE
    PUSH HL
    LD HL,QUERY_BUFFER
    CALL SET_FILE
    JR NZ,RENAME_FILE_DONE
    XOR A
    POP HL
    POP DE
    POP BC
    POP BC
    RET
RENAME_FILE_DONE:
    OR A
    POP HL
    POP DE
    POP BC
    POP BC
    RET
;; The code of the DELETE_FILE entry: marks file HL on device A deleted, unless its attribute's bit 7 protects it.
;; ADAMTRM gives this entry's address to TRIM_FILE.
;; In: A = the device, HL = the name
;; Out: A = 0 and zero set; or an error and zero clear: 16 (protected), or QUERY_FILE's or SET_FILE's
DELETE_FILE:
    PUSH DE
    PUSH HL
    PUSH AF
    EX DE,HL
    LD HL,QUERY_BUFFER
    CALL QUERY_FILE
    JR NZ,DELETE_FILE_DONE
    LD A,[QUERY_BUFFER + 12]
    BIT 7,A
    JR NZ,DELETE_FILE_PROTECTED
    OR $04
    LD [QUERY_BUFFER + 12],A
    POP AF
    POP DE
    PUSH DE
    PUSH AF
    CALL SET_FILE
    JR NZ,DELETE_FILE_DONE
    XOR A
    POP HL
    POP HL
    POP DE
    RET
DELETE_FILE_PROTECTED:
    LD A,$10
    OR A
DELETE_FILE_DONE:
    POP HL
    POP HL
    POP DE
    RET
;; READ_BLOCK's code: reads block BC:DE of device A into HL: tries twice (once on a timeout), asks the device's
;; status and its drive's (DRIVE_STATUS), then reads again, twice at most.
;; In: A = the device (its drive in the high nibble), DE = the block's low word, BC = its high word, HL = the buffer
;; Out: A = $80 (the DCB's done status) and zero set; or an error and zero clear (22 for the device's); but when both
;; first tries fail, A = 22 with zero set, which callers that test zero take for success
READ_BLOCK:
    PUSH BC
    PUSH DE
    PUSH HL
    PUSH IX
    PUSH IY
    PUSH AF
    LD A,$02
    LD [RETRY_COUNT],A
READ_BLOCK_TRY:
    POP AF
    PUSH AF
    CALL RD_1_BLOCK
    JR Z,READ_BLOCK_STATUS
    CP $9B
    JR Z,READ_BLOCK_STATUS
    PUSH HL
    LD HL,RETRY_COUNT
    DEC [HL]
    POP HL
    JR Z,READ_BLOCK_DEVICE_ERROR
    JR READ_BLOCK_TRY
READ_BLOCK_STATUS:
    LD B,$02
READ_BLOCK_REQUEST_STATUS:
    POP AF
    PUSH AF
    CALL REQUEST_STATUS
    JR Z,READ_BLOCK_CHECK_STATUS
    CP $9B
    JR Z,READ_BLOCK_REQUEST_STATUS
    DJNZ READ_BLOCK_REQUEST_STATUS
    JR READ_BLOCK_DEVICE_ERROR
READ_BLOCK_CHECK_STATUS:
    POP AF
    PUSH AF
    CALL DRIVE_STATUS
    CP $00
    JR NZ,READ_BLOCK_DEVICE_ERROR
    LD A,$02
    LD [RETRY_COUNT],A
    POP AF
    POP IY
    POP IX
    POP HL
    POP DE
    POP BC
    PUSH BC
READ_BLOCK_RETRY:
    PUSH AF
    CALL RD_1_BLOCK
    JR Z,READ_BLOCK_DONE
    PUSH HL
    LD HL,RETRY_COUNT
    DEC [HL]
    POP HL
    JR Z,READ_BLOCK_FAILED
    POP AF
    JR READ_BLOCK_RETRY
READ_BLOCK_FAILED:
    OR A
READ_BLOCK_DONE:
    POP BC
    POP BC
    RET
READ_BLOCK_DEVICE_ERROR:
    POP IY
    POP IY
    POP IX
    POP HL
    POP DE
    POP BC
    LD A,$16
    RET
;; WRITE_BLOCK's code: writes HL to block BC:DE of device A: tries twice (once on a timeout), then asks the
;; device's status and its drive's (DRIVE_STATUS).
;; In: A = the device (its drive in the high nibble), DE = the block's low word, BC = its high word, HL = the bytes
;; Out: A = 0 and zero set, or 22 and zero clear; but when both tries fail, A = 22 with zero set, which callers that
;; test zero take for success
WRITE_BLOCK:
    PUSH BC
    PUSH IY
    PUSH AF
    LD A,$02
    LD [RETRY_COUNT],A
WRITE_BLOCK_TRY:
    POP AF
    PUSH AF
    CALL WR_1_BLOCK
    JR Z,WRITE_BLOCK_STATUS
    CP $9B
    JR Z,WRITE_BLOCK_STATUS
    PUSH HL
    LD HL,RETRY_COUNT
    DEC [HL]
    POP HL
    JR Z,WRITE_BLOCK_DEVICE_ERROR
    JR WRITE_BLOCK_TRY
WRITE_BLOCK_STATUS:
    LD B,$02
WRITE_BLOCK_REQUEST_STATUS:
    POP AF
    PUSH AF
    CALL REQUEST_STATUS
    JR Z,WRITE_BLOCK_CHECK_STATUS
    CP $9B
    JR Z,WRITE_BLOCK_REQUEST_STATUS
    DJNZ WRITE_BLOCK_REQUEST_STATUS
    JR WRITE_BLOCK_DEVICE_ERROR
WRITE_BLOCK_CHECK_STATUS:
    POP AF
    PUSH AF
    CALL DRIVE_STATUS
    CP $00
    JR Z,WRITE_BLOCK_DONE
WRITE_BLOCK_DEVICE_ERROR:
    LD A,$16
WRITE_BLOCK_DONE:
    POP BC
    POP IY
    POP BC
    RET
;; The status of drive A's medium, from its DCB's DCB_NODE_TYPE byte: the low nibble for drive 0, the high for
;; the others.
;; In: A = the device, IY = its DCB
;; Out: A = the status
DRIVE_STATUS:
    SRL A
    SRL A
    SRL A
    SRL A
    CP $00
    LD A,[IY+$14]
    JR NZ,DRIVE_STATUS_HIGH
    AND $0F
    JR DRIVE_STATUS_DONE
DRIVE_STATUS_HIGH:
    SRL A
    SRL A
    SRL A
    SRL A
DRIVE_STATUS_DONE:
    RET
;; The code of the TRIM_FILE entry: cuts file DE on device A to its used length. The freed blocks go to BLOCKS
;; LEFT only when the file's entry is just before its entry. When the file's entry isn't the last of its directory
;; block, its date is rewritten with FCB_BUFFER's last three bytes: stale bytes,
;; which QUERY_FILE doesn't fill. ADAMTRM gives this entry's address to DELETE_FILE.
;; In: A = the device, DE = the name
;; Out: A = 0 and zero set, or an error and zero clear
TRIM_FILE:
    PUSH HL
    PUSH IX
    PUSH IY
    PUSH DE
    PUSH AF
    LD HL,FCB_BUFFER
    CALL QUERY_FILE
    JP NZ,TRIM_FILE_FAILED
    LD IX,FCB_BUFFER
    LD E,[IX+$13]
    LD D,[IX+$14]
    LD L,[IX+$11]
    LD H,[IX+$12]
    OR A
    SBC HL,DE
    LD A,H
    OR L
    JP Z,TRIM_FILE_DONE
    LD [NEW_HOLE_SIZE],HL
    LD [IX+$11],E
    LD [IX+$12],D
    LD A,[FILE_COUNT]
    LD B,$27
TRIM_FILE_FIND_BLOCK:
    SUB B
    JR Z,TRIM_FILE_LAST_IN_BLOCK
    JR NC,TRIM_FILE_FIND_BLOCK
    LD IX,[FCB_HEAD_ADDR]
    LD E,[IX+$21]
    LD D,[IX+$22]
    PUSH DE
    LD BC,$001A
    PUSH BC
    LD HL,FCB_BUFFER
    LDIR
    POP DE
    POP HL
    ADD HL,DE
    PUSH HL
    POP IY
    BIT 0,[IY+$0C]
    JR Z,TRIM_FILE_WRITE_DIRECTORY
    JR TRIM_FILE_GROW_HOLE
TRIM_FILE_LAST_IN_BLOCK:
    LD A,[FILE_COUNT]
    LD [MOD_FILE_COUNT],A
    POP AF
    POP DE
    PUSH DE
    PUSH AF
    LD HL,FCB_BUFFER
    CALL SET_FILE
    JR NZ,TRIM_FILE_FAILED
    POP AF
    POP DE
    LD DE,TEMPLATE_BLOCKS_LEFT
    PUSH DE
    PUSH AF
    LD HL,FCB_BUFFER
    CALL QUERY_FILE
    LD IX,[FCB_HEAD_ADDR]
    LD L,[IX+$21]
    LD H,[IX+$22]
    PUSH HL
    POP IY
    BIT 0,[IY+$0C]
    JR Z,TRIM_FILE_FAILED
    LD HL,FILE_COUNT
    LD A,[MOD_FILE_COUNT]
    INC A
    CP [HL]
    JR NZ,TRIM_FILE_DONE
TRIM_FILE_GROW_HOLE:
    LD L,[IY+$11]
    LD H,[IY+$12]
    LD DE,[NEW_HOLE_SIZE]
    ADD HL,DE
    LD [IY+$11],L
    LD [IY+$12],H
    LD L,[IY+$0D]
    LD H,[IY+$0E]
    OR A
    SBC HL,DE
    LD [IY+$0D],L
    LD [IY+$0E],H
TRIM_FILE_WRITE_DIRECTORY:
    LD A,[IX+$17]
    LD HL,[FCB_DATA_ADDR]
    LD E,[IX+$19]
    LD D,[IX+$1A]
    LD C,[IX+$1B]
    LD B,[IX+$1C]
    CALL WRITE_BLOCK
    JR NZ,TRIM_FILE_FAILED
TRIM_FILE_DONE:
    POP DE
    POP DE
    POP IY
    POP IX
    POP HL
    XOR A
    RET
TRIM_FILE_FAILED:
    OR A
    POP DE
    POP DE
    POP IY
    POP IX
    POP HL
    RET
;; INIT_TAPE_DIR's code: writes a new directory on device A: block 1 with the volume's entry (name HL, DE blocks, C
;; blocks of directory), BOOT (block 0), DIRECTORY (blocks 1 to C) and BLOCKS LEFT (the rest), then empty blocks 2 to
;; C.
;; In: A = the device, HL = the volume's name, DE = its blocks, C = the directory's blocks
;; Out: A = 0 and zero set, or WRITE_BLOCK's error and zero clear
INIT_TAPE_DIR:
    PUSH IY
    PUSH BC
    PUSH DE
    PUSH HL
    LD [DEVICE_ID],A
    LD A,C
    LD [SECTORS_TO_INIT],A
    PUSH HL
    CALL CLEAR_FCB_DATA
    LD HL,DIRECTORY_TEMPLATE
    LD DE,[FCB_DATA_ADDR]
    LD BC,$0068
    LDIR
    POP HL
    LD DE,[FCB_DATA_ADDR]
    LD B,$0C
INIT_TAPE_DIR_NAME:
    LD A,[HL]
    CP $03
    JR Z,INIT_TAPE_DIR_NAME_END
    LD [DE],A
    INC HL
    INC DE
    DJNZ INIT_TAPE_DIR_NAME
    LD A,$03
    DEC DE
INIT_TAPE_DIR_NAME_END:
    LD [DE],A
    LD IY,[FCB_DATA_ADDR]
    LD A,[SECTORS_TO_INIT]
    OR $80
    LD [IY+$0C],A
    POP HL
    POP DE
    POP BC
    PUSH BC
    PUSH DE
    PUSH HL
    LD [IY+$11],E
    LD [IY+$12],D
    PUSH DE
    LD DE,$004E
    ADD IY,DE
    POP DE
    LD [IY-$09],C
    LD [IY-$07],C
    INC C
    LD [IY+$0D],C
    LD B,$00
    EX DE,HL
    OR A
    SBC HL,BC
    LD [IY+$11],L
    LD [IY+$12],H
    LD A,$01
    LD [SECTOR_NO],A
    CALL WRITE_DIR_BLOCK
    JR NZ,INIT_TAPE_DIR_RETURN
    LD A,[SECTORS_TO_INIT]
    LD B,A
    DEC B
    JR Z,INIT_TAPE_DIR_DONE
    CALL CLEAR_FCB_DATA
INIT_TAPE_DIR_NEXT_BLOCK:
    LD HL,SECTOR_NO
    INC [HL]
    CALL WRITE_DIR_BLOCK
    JR NZ,INIT_TAPE_DIR_RETURN
    DJNZ INIT_TAPE_DIR_NEXT_BLOCK
INIT_TAPE_DIR_DONE:
    XOR A
INIT_TAPE_DIR_RETURN:
    POP HL
    POP DE
    POP BC
    POP IY
    RET
;; Clears the first FCB's 1K buffer.
CLEAR_FCB_DATA:
    PUSH BC
    PUSH DE
    PUSH HL
    LD HL,[FCB_DATA_ADDR]
    LD DE,[FCB_DATA_ADDR]
    INC DE
    LD BC,$03FF
    LD [HL],$00
    LDIR
    POP HL
    POP DE
    POP BC
    RET
;; Writes the first FCB's buffer to block SECTOR_NO of DEVICE_ID.
;; Out: A = 0 and zero set, or WRITE_BLOCK's error
WRITE_DIR_BLOCK:
    PUSH BC
    LD HL,[FCB_DATA_ADDR]
    LD A,[SECTOR_NO]
    LD E,A
    LD D,$00
    LD BC,$0000
    LD A,[DEVICE_ID]
    CALL WRITE_BLOCK
    POP BC
    RET
;; INIT_TAPE_DIR's first four directory entries, 26 bytes each: the volume (its name filled in; attribute $80,
;; then DIR_CHECK and the size).
DIRECTORY_TEMPLATE:
    .byte "            ", $80, $55, $AA, $00, $FF, $00, $00, $00, $00, $00, $00, $00, $00, $00
;; BOOT: the boot block, block 0.
TEMPLATE_BOOT:
    .byte "BOOT", ETX, "       ", $88, $00, $00, $00, $00, $01, $00, $01, $00, $00, $00, $00, $00, $00
;; DIRECTORY: from block 1; INIT_TAPE_DIR fills in its blocks.
TEMPLATE_DIRECTORY:
    .byte "DIRECTORY", ETX, "  ", $C8, $01, $00, $00, $00, $80, $00, $01, $00, $00, $04, $00, $00, $00
;; BLOCKS LEFT: the free blocks, after the directory; INIT_TAPE_DIR fills in where. MAKE_FILE and TRIM_FILE also
;; use its name. Its date bytes are $57, $07, $11.
TEMPLATE_BLOCKS_LEFT:
    .byte "BLOCKS LEFT", ETX, $01, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $57, $07, $11
;; The code of the entries POSIT_FILE, EOS_1, EOS_2, EOS_3 and CYA, which this EOS doesn't have.
;; Out: A = 23 and zero clear
NO_SUCH_ENTRY:
    LD A,$17
    OR A
    RET
;; FIND_DCB's code (also GET_DCB_ADDR's): finds the DCB of device A among the current PCB's.
;; In: A = the device (its low nibble)
;; Out: IY = its DCB, A = the device and zero set; or A = 1 and zero clear
FIND_DCB:
    PUSH BC
    PUSH DE
    LD C,A
    LD IY,[CURRENT_PCB]
    LD B,[IY+$03]
    XOR A
    CP B
    JR Z,FIND_DCB_NONE
    LD DE,$0004
    ADD IY,DE
    LD DE,$0015
    LD A,C
    AND $0F
FIND_DCB_NEXT:
    CP [IY+$10]
    JR Z,FIND_DCB_FOUND
    ADD IY,DE
    DJNZ FIND_DCB_NEXT
    JR FIND_DCB_NONE
FIND_DCB_FOUND:
    LD A,C
    JR FIND_DCB_DONE
FIND_DCB_NONE:
    LD A,$01
    OR A
FIND_DCB_DONE:
    POP DE
    POP BC
    RET
;; REQUEST_STATUS's code: has device A's DCB ask for its status, and waits for the answer.
;; In: A = the device
;; Out: A = the DCB's status, zero = set when it is $80 (done); or A = 1 and zero clear (no DCB); IY = the DCB
REQUEST_STATUS:
    CALL FIND_DCB
    JR NZ,REQUEST_STATUS_DONE
    LD [IY+$00],$01
REQUEST_STATUS_WAIT:
    BIT 7,[IY+$00]
    JR Z,REQUEST_STATUS_WAIT
    LD A,[IY+$00]
    CP $80
REQUEST_STATUS_DONE:
    RET
;; RD_DEV_DEP_STAT's code: device A's device-dependent status, its DCB's DCB_NODE_TYPE byte.
;; In: A = the device
;; Out: A = the status and zero set; or A = 1 and zero clear
RD_DEV_DEP_STAT:
    PUSH IY
    CALL FIND_DCB
    JR NZ,RD_DEV_DEP_STAT_DONE
    XOR A
    LD A,[IY+$14]
RD_DEV_DEP_STAT_DONE:
    POP IY
    RET
;; Checks that the DCB at IY is free for a command: its status byte is 0 or done (bit 7 set).
;; In: IY = the DCB
;; Out: A = A and zero set; or A = 2 and zero clear
CHECK_DCB_FREE:
    PUSH BC
    LD C,A
    LD A,[IY+$00]
    CP $00
    JR Z,CHECK_DCB_FREE_YES
    BIT 7,[IY+$00]
    JR Z,CHECK_DCB_FREE_BUSY
CHECK_DCB_FREE_YES:
    XOR A
    LD A,C
    JR CHECK_DCB_FREE_DONE
CHECK_DCB_FREE_BUSY:
    INC A
    LD A,$02
CHECK_DCB_FREE_DONE:
    POP BC
    RET
;; Checks that the DCB at IY has a command: its status byte isn't 0.
;; In: IY = the DCB
;; Out: A = 0 and zero set; or A = 3 and zero clear
CHECK_DCB_ACTIVE:
    LD A,[IY+$00]
    OR A
    JR NZ,CHECK_DCB_ACTIVE_YES
    LD A,$03
    OR A
    RET
CHECK_DCB_ACTIVE_YES:
    XOR A
    RET
;; RD_KBD's code: waits for a key from the keyboard (forever, if its DCB has no command).
;; Out: A = the key and zero set; or an error and zero clear
RD_KBD:
    PUSH BC
    PUSH DE
    CALL START_RD_KBD
    JR NZ,RD_KBD_DONE
    LD C,A
RD_KBD_WAIT:
    LD A,C
    CALL END_RD_KBD
    JR NC,RD_KBD_WAIT
RD_KBD_DONE:
    POP DE
    POP BC
    RET
;; REQ_KBD_STAT's code: REQUEST_STATUS for the keyboard (device 1).
REQ_KBD_STAT:
    LD A,$01
    JP REQUEST_STATUS
;; START_RD_KBD's code: asks the keyboard for a key, into KEYBOARD_BUFFER.
;; Out: zero = set when asked; else A = the error
START_RD_KBD:
    PUSH BC
    PUSH DE
    LD A,$01
    LD DE,KEYBOARD_BUFFER
    LD BC,$0001
    CALL START_RD_CH_DEV
    POP DE
    POP BC
    RET
;; END_RD_KBD's code: checks for the key START_RD_KBD asked for; when the keyboard has none ($8C), asks again.
;; Out: carry = clear while waiting; set when done, with zero set and A = the key, or zero clear and A = the error; but
;; A = 3 (the DCB has no command) comes back with carry clear, as if waiting
END_RD_KBD:
    LD A,$01
    CALL END_RD_CH_DEV
    JR NC,END_RD_KBD_DONE
    JR Z,END_RD_KBD_KEY
    CP $8C
    JR NZ,END_RD_KBD_ERROR
    CALL START_RD_KBD
    JR Z,END_RD_KBD_AGAIN
END_RD_KBD_ERROR:
    SCF
    JR END_RD_KBD_DONE
END_RD_KBD_KEY:
    LD A,[KEYBOARD_BUFFER]
    JR END_RD_KBD_DONE
END_RD_KBD_AGAIN:
    OR A
END_RD_KBD_DONE:
    RET
;; PR_CH's code: prints character A, through PRINT_BUFFER and PR_BUFF.
;; In: A = the character
;; Out: zero = set when printed; else A = the error
PR_CH:
    PUSH BC
    PUSH DE
    PUSH HL
    PUSH IY
    LD [PRINT_BUFFER],A
    LD A,$03
    LD [PRINT_BUFFER + 1],A
    LD HL,PRINT_BUFFER
    CALL PR_BUFF
    POP IY
    POP HL
    POP DE
    POP BC
    RET
;; PR_BUFF's code: prints the text at HL up to its ETX, 16 characters at a time, sending each again while the
;; printer answers $86 (busy).
;; In: HL = the text
;; Out: zero = set when printed; else A = the error
PR_BUFF:
    PUSH BC
    PUSH DE
    PUSH HL
    PUSH IY
    LD A,$02
    CALL FIND_DCB
    JR NZ,PR_BUFF_DONE
    CALL CHECK_DCB_FREE
    JR NZ,PR_BUFF_DONE
PR_BUFF_NEXT_PART:
    LD BC,$0000
    LD E,L
    LD D,H
PR_BUFF_FIND_END:
    LD A,$03
    CP [HL]
    JR Z,PR_BUFF_LAST_PART
    INC HL
    INC C
    LD A,C
    CP $10
    JR NZ,PR_BUFF_FIND_END
    EX DE,HL
PR_BUFF_WRITE_PART:
    LD A,$02
    CALL WR_CH_DEV
    JR Z,PR_BUFF_PART_DONE
    CP $86
    JR NZ,PR_BUFF_DONE
    JR PR_BUFF_WRITE_PART
PR_BUFF_PART_DONE:
    EX DE,HL
    JR PR_BUFF_NEXT_PART
PR_BUFF_LAST_PART:
    EX DE,HL
    XOR A
    CP C
    JR Z,PR_BUFF_DONE
PR_BUFF_WRITE_LAST:
    LD A,$02
    CALL WR_CH_DEV
    JR Z,PR_BUFF_DONE
    CP $86
    JR Z,PR_BUFF_WRITE_LAST
PR_BUFF_DONE:
    POP IY
    POP HL
    POP DE
    POP BC
    RET
;; Not reached: the same as START_PR_CH.
START_PR_CH_UNUSED:
    LD [PRINT_BUFFER],A
    LD A,$03
    LD [PRINT_BUFFER + 1],A
    LD HL,PRINT_BUFFER
    CALL START_PR_BUFF
    RET
;; START_PR_CH's code: starts printing character A, through PRINT_BUFFER and START_PR_BUFF.
;; In: A = the character
;; Out: zero = set when started; else A = the error
START_PR_CH:
    LD [PRINT_BUFFER],A
    LD A,$03
    LD [PRINT_BUFFER + 1],A
    LD HL,PRINT_BUFFER
    CALL START_PR_BUFF
    RET
;; END_PR_CH's code: END_PR_BUFF.
END_PR_CH:
    CALL END_PR_BUFF
    RET
;; START_PR_BUFF's code: starts printing the text at HL up to its ETX; only its first 16 characters.
;; In: HL = the text
;; Out: zero = set when started; else A = the error
START_PR_BUFF:
    PUSH BC
    PUSH DE
    PUSH HL
    PUSH IY
    LD A,$02
    CALL FIND_DCB
    JR NZ,START_PR_BUFF_DONE
    CALL CHECK_DCB_FREE
    JR NZ,PR_BUFF_DONE
    LD BC,$0000
    LD E,L
    LD D,H
START_PR_BUFF_FIND_END:
    LD A,$03
    CP [HL]
    JR Z,START_PR_BUFF_LAST_PART
    INC HL
    INC C
    LD A,C
    CP $10
    JR NZ,START_PR_BUFF_FIND_END
    EX DE,HL
    LD A,$02
    CALL START_WR_CH_DEV
    JR START_PR_BUFF_DONE
START_PR_BUFF_LAST_PART:
    EX DE,HL
    XOR A
    CP C
    LD A,$02
    CALL NZ,START_WR_CH_DEV
START_PR_BUFF_DONE:
    POP IY
    POP HL
    POP DE
    POP BC
    RET
;; END_PR_BUFF's code: checks the printing START_PR_BUFF started; when the printer answered $86 (busy), sends
;; it again.
;; Out: carry = clear while printing; set when done, with zero set, or zero clear and A = the error; but A = 3 (the
;; DCB has no command) comes back with carry clear, as if printing
END_PR_BUFF:
    PUSH IY
    LD A,$02
    CALL FIND_DCB
    CALL END_WR_CH_DEV
    JR NC,END_PR_BUFF_DONE
    JR Z,END_PR_BUFF_DONE
    CP $86
    JR NZ,END_PR_BUFF_DONE
    LD [IY+$00],$03
    OR A
END_PR_BUFF_DONE:
    POP IY
    RET
;; REQ_PR_STAT's code: REQUEST_STATUS for the printer (device 2).
REQ_PR_STAT:
    LD A,$02
    JP REQUEST_STATUS
;; REQ_TAPE_STAT's code: REQUEST_STATUS for the Data Pack (device 8).
REQ_TAPE_STAT:
    LD A,$08
    JP REQUEST_STATUS
;; CONS_INIT's code: sets up the console's window: C + 1 lines of B + 1 columns from column D of line E, in the
;; name table at HL, with the cursor (an underline) at its top left.
;; In: B = the columns - 1, C = the lines - 1, D = the left column, E = the top line, HL = the name table's address
CONS_INIT:
    INC B
    INC C
    LD [NUM_LINES],BC
    LD [UPPER_LEFT],DE
    LD [CURSOR],DE
    LD [PTRN_NAME_TBL],HL
    LD A,D
    LD [X_MIN],A
    ADD A,B
    DEC A
    LD [X_MAX],A
    LD A,E
    LD [Y_MIN],A
    ADD A,C
    DEC A
    LD [Y_MAX],A
    LD A,$20
    LD [OLDCHAR_],A
    LD A,$5F
    CALL PUT_AT_CURSOR
    RET
;; CONS_OUT's code: writes character A to the console: a control character of CONS_CONTROLS does its action,
;; any other is shown at the cursor (CONS_DISP).
;; In: A = the character, DE = the column and line for $1C
CONS_OUT:
    PUSH AF
    PUSH BC
    PUSH HL
    PUSH IX
    PUSH IY
    PUSH DE
    LD HL,CONS_CONTROLS
    LD BC,$000C
    CPIR
    JR NZ,CONS_DISP_CHARACTER
    LD HL,CONS_HANDLERS
    ADD HL,BC
    ADD HL,BC
    LD B,A
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    JP [HL]
;; CONS_DISP's code: shows character A at the cursor and moves the cursor on, to the next line at the window's
;; edge, scrolling at the bottom. The character under the cursor is kept in OLDCHAR_.
;; In: A = the character
CONS_DISP:
    PUSH AF
    PUSH BC
    PUSH HL
    PUSH IX
    PUSH IY
    PUSH DE
CONS_DISP_CHARACTER:
    CALL PUT_AT_CURSOR
    LD HL,[CURSOR]
    INC H
    LD A,[X_MAX]
    CP H
    JR NC,CONS_MOVE_CURSOR
    LD A,[X_MIN]
    LD H,A
    INC L
    LD A,[Y_MAX]
    CP L
    JR NC,CONS_MOVE_CURSOR
    DEC L
    PUSH HL
    CALL READ_AT_CURSOR
    CALL SCROLL_UP
    POP HL
CONS_MOVE_CURSOR:
    LD [CURSOR],HL
CONS_READ_UNDER_CURSOR:
    CALL READ_AT_POSITION
CONS_SHOW_CURSOR:
    LD A,$5F
    CALL PUT_AT_CURSOR
CONS_DONE:
    POP DE
    POP IY
    POP IX
    POP HL
    POP BC
    POP AF
    RET
;; Return ($0D): the cursor goes to the line's start.
CONS_RETURN:
    CALL RESTORE_UNDER_CURSOR
    LD A,[X_MIN]
    LD [CURSOR + 1],A
    LD HL,[CURSOR]
    JP CONS_READ_UNDER_CURSOR
;; Up ($A0): the cursor goes up a line, but not above the window.
CONS_UP:
    LD HL,[CURSOR]
    LD A,[Y_MIN]
    CP L
    JR Z,CONS_DONE
    DEC L
CONS_RESTORE_AND_MOVE:
    CALL RESTORE_UNDER_CURSOR
    JP CONS_MOVE_CURSOR
;; Line feed ($0A) and down ($A2): the cursor goes down a line; at the bottom a line feed scrolls.
CONS_DOWN:
    LD HL,[CURSOR]
    LD A,[Y_MAX]
    CP L
    JR Z,CONS_DOWN_AT_BOTTOM
    INC L
    JP CONS_RESTORE_AND_MOVE
CONS_DOWN_AT_BOTTOM:
    LD A,$0A
    CP B
    JR NZ,CONS_DONE
    CALL SCROLL_UP
    LD HL,[CURSOR]
    JP CONS_READ_UNDER_CURSOR
;; Right ($A1): the cursor goes right, or to the next line's start; not past the bottom right.
CONS_RIGHT:
    LD HL,[CURSOR]
    LD A,[X_MAX]
    CP H
    JR Z,CONS_RIGHT_AT_EDGE
    INC H
    JP CONS_RESTORE_AND_MOVE
CONS_RIGHT_AT_EDGE:
    LD A,[Y_MAX]
    CP L
    JR Z,CONS_DONE
    INC L
    LD A,[X_MIN]
    LD H,A
    JP CONS_RESTORE_AND_MOVE
;; Backspace ($08) and left ($A3): the cursor goes left, or to the line above's end; not past the top left.
CONS_LEFT:
    LD HL,[CURSOR]
    LD A,[X_MIN]
    CP H
    JR Z,CONS_LEFT_AT_EDGE
    DEC H
    JP CONS_RESTORE_AND_MOVE
CONS_LEFT_AT_EDGE:
    LD A,[Y_MIN]
    CP L
    JR Z,CONS_DONE
    DEC L
    LD A,[X_MAX]
    LD H,A
    JP CONS_RESTORE_AND_MOVE
;; Form feed ($0C): clears the window, the cursor at its top left.
CONS_CLEAR:
    LD A,[NUM_LINES]
    LD B,A
    LD HL,[UPPER_LEFT]
    CALL CLEAR_LINES
    LD A,$20
    LD [OLDCHAR_],A
;; $80: the cursor goes to the window's top left.
CONS_HOME:
    CALL RESTORE_UNDER_CURSOR
    LD HL,[UPPER_LEFT]
    JP CONS_MOVE_CURSOR
;; $16: erases from the cursor to the line's end.
CONS_ERASE_LINE:
    CALL ERASE_TO_END_OF_LINE
    JP CONS_SHOW_CURSOR
;; $18: erases from the cursor to the window's end.
CONS_ERASE_SCREEN:
    CALL ERASE_TO_END_OF_LINE
    LD HL,[CURSOR]
    INC L
    LD A,[Y_MIN]
    LD C,A
    LD A,[NUM_LINES]
    ADD A,C
    SUB L
    JP Z,CONS_SHOW_CURSOR
    LD B,A
    LD A,[X_MIN]
    LD H,A
    CALL CLEAR_LINES
    JP CONS_SHOW_CURSOR
;; $1C: the cursor goes to column D, line E, when that is in the window.
CONS_GOTO:
    LD A,[X_MIN]
    CP D
    JR Z,CONS_GOTO_X_MIN_OK
    JP NC,CONS_DONE
CONS_GOTO_X_MIN_OK:
    LD A,[X_MAX]
    CP D
    JR Z,CONS_GOTO_X_MAX_OK
    JP C,CONS_DONE
CONS_GOTO_X_MAX_OK:
    LD A,[Y_MIN]
    CP E
    JR Z,CONS_GOTO_Y_MIN_OK
    JP NC,CONS_DONE
CONS_GOTO_Y_MIN_OK:
    LD A,[Y_MAX]
    CP E
    JR Z,CONS_GOTO_IN_WINDOW
    JP C,CONS_DONE
CONS_GOTO_IN_WINDOW:
    EX DE,HL
    JP CONS_RESTORE_AND_MOVE
;; Fills B bytes at HL with spaces.
;; In: HL = the bytes, B = the count
FILL_SPACES:
    PUSH HL
    PUSH BC
    JR FILL_SPACES_HL
;; Fills LINEBUFFER_ with 32 spaces.
CLEAR_LINE_BUFFER:
    PUSH HL
    PUSH BC
    LD HL,LINEBUFFER_
    LD B,$20
FILL_SPACES_HL:
    LD A,$20
FILL_SPACES_NEXT:
    LD [HL],A
    INC HL
    DJNZ FILL_SPACES_NEXT
    POP BC
    POP HL
    RET
;; Clears B lines of the window's width from column H of line L.
;; In: B = the lines, H = the column, L = the first line
CLEAR_LINES:
    CALL CLEAR_LINE_BUFFER
    LD A,[NUM_COLUMNS]
    LD C,A
CLEAR_LINES_NEXT:
    PUSH BC
    PUSH HL
    CALL NAME_ADDRESS
    LD B,$00
    LD HL,LINEBUFFER_
    CALL WRITE_VRAM
    POP HL
    INC L
    POP BC
    DJNZ CLEAR_LINES_NEXT
    RET
;; Erases from the cursor to the line's end, and leaves OLDCHAR_ a space.
ERASE_TO_END_OF_LINE:
    CALL READ_REST_OF_LINE
    PUSH HL
    PUSH BC
    LD B,C
    CALL FILL_SPACES
    POP BC
    POP HL
    LD A,$20
    LD [OLDCHAR_],A
    JP WRITE_VRAM
;; Reads the line from the cursor to the window's edge into LINEBUFFER_.
;; Out: C = the characters, DE = the cursor's address, HL = LINEBUFFER_, B = 0
READ_REST_OF_LINE:
    LD HL,[CURSOR]
    LD A,[X_MAX]
    INC A
    SUB H
    LD C,A
    CALL NAME_ADDRESS
    LD HL,LINEBUFFER_
    LD B,$00
    PUSH BC
    PUSH HL
    PUSH DE
    CALL READ_VRAM
    POP DE
    POP HL
    POP BC
    RET
;; Scrolls the window up a line, clearing its bottom line.
SCROLL_UP:
    CALL RESTORE_UNDER_CURSOR
    LD HL,[UPPER_LEFT]
    PUSH HL
    CALL NAME_ADDRESS
    POP HL
    LD A,[NUM_LINES]
    LD B,A
    DEC B
SCROLL_UP_NEXT_LINE:
    PUSH BC
    PUSH DE
    INC L
    PUSH HL
    CALL NAME_ADDRESS
    PUSH DE
    LD A,[NUM_COLUMNS]
    LD C,A
    LD B,$00
    PUSH BC
    LD HL,LINEBUFFER_
    CALL READ_VRAM
    POP BC
    POP DE
    POP HL
    EX [SP],HL
    EX DE,HL
    PUSH HL
    LD HL,LINEBUFFER_
    CALL WRITE_VRAM
    POP DE
    POP HL
    POP BC
    DJNZ SCROLL_UP_NEXT_LINE
    CALL CLEAR_LINE_BUFFER
    LD HL,LINEBUFFER_
    LD A,[NUM_COLUMNS]
    LD C,A
    JP WRITE_VRAM
;; Puts OLDCHAR_ back under the cursor.
RESTORE_UNDER_CURSOR:
    LD A,[OLDCHAR_]
;; Shows character A at the cursor.
;; In: A = the character
PUT_AT_CURSOR:
    PUSH HL
    LD HL,[CURSOR]
    CALL NAME_ADDRESS
    LD HL,LINEBUFFER_
    LD [HL],A
    LD BC,$0001
    CALL WRITE_VRAM
    POP HL
    RET
;; Reads the character at the cursor into OLDCHAR_; READ_AT_POSITION at column H, line L.
READ_AT_CURSOR:
    LD HL,[CURSOR]
READ_AT_POSITION:
    CALL NAME_ADDRESS
    LD BC,$0001
    LD HL,OLDCHAR_
    JP READ_VRAM
;; A screen position's address in the name table.
;; In: H = the column, L = the line
;; Out: DE = the address
NAME_ADDRESS:
    LD E,H
    LD H,$00
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    LD D,$00
    ADD HL,DE
    LD DE,[PTRN_NAME_TBL]
    ADD HL,DE
    EX DE,HL
    RET
;; The control characters CONS_OUT acts on: backspace, return, line feed, form feed, $80, $16, $18, $1C and the
;; arrow keys up ($A0), down ($A2), left ($A3) and right ($A1).
CONS_CONTROLS:
    .byte $08, $0D, $0A, $0C, $80, $16, $18, $1C, $A0, $A2, $A3, $A1
;; Their actions, in the opposite order: CPIR leaves BC = the characters after the one found.
CONS_HANDLERS:
    .word CONS_RIGHT, CONS_LEFT, CONS_DOWN, CONS_UP, CONS_GOTO, CONS_ERASE_SCREEN
    .word CONS_ERASE_LINE, CONS_HOME, CONS_CLEAR, CONS_DOWN, CONS_RETURN, CONS_LEFT
;; EOS_START's code: starts the Adam. It clears EOS's RAM from CLEAR_RAM_START, sets REV_NUM to 5, takes the
;; ports from OS7, turns the sound off, clears the video RAM, sets the memory to MEM_CNFG01 (all RAM), sets up AdamNet
;; and the file manager (FCBs at $D390, buffers at $D400), and boots from the first of disk 4, disk 5 and the Data Pack
;; (its drive 0, then 1) whose medium status is below 3: its block 0 is read to BOOT_BLOCK and run with B = the device.
;; With none it goes to SmartWriter (GOTO_WP). A disk's read is tried until it works, the Data Pack's again only after
;; a time-out ($9B); its other errors go to SmartWriter.
EOS_START:
    LD SP,EOS_STACK
    LD BC,CLEAR_RAM_SIZE
    LD DE,CLEAR_RAM_START + 1
    LD HL,CLEAR_RAM_START
    XOR A
    LD [HL],A
    LDIR
    LD A,$05
    LD [CLEAR_RAM_START],A
    CALL PORT_COLLECTION
    CALL TURN_OFF_SOUND
    LD A,$00
    LD HL,$0000
    LD DE,$4000
    CALL FILL_VRAM
    LD A,[MEM_CNFG01]
    CALL SWITCH_MEM
    CALL HARD_INIT
    LD DE,$D400
    LD HL,$D390
    CALL FMGR_INIT
    LD A,$08
    LD [DEFAULT_BT_DEV],A
    LD A,$04
    CALL REQUEST_STATUS
    JR NZ,EOS_START_TRY_DISK_2
    LD A,$04
    CALL FIND_DCB
    LD A,[IY+$14]
    AND $0F
    CP $03
    LD A,$04
    JR C,EOS_START_SET_DEVICE
EOS_START_TRY_DISK_2:
    LD A,$05
    CALL REQUEST_STATUS
    JR NZ,EOS_START_TRY_TAPE
    LD A,$05
    CALL FIND_DCB
    LD A,[IY+$14]
    AND $0F
    CP $03
    LD A,$05
    JR C,EOS_START_SET_DEVICE
EOS_START_TRY_TAPE:
    LD A,$08
    CALL REQUEST_STATUS
    JR NZ,EOS_START_NO_BOOT
    LD A,$08
    CALL FIND_DCB
    LD A,[IY+$14]
    PUSH AF
    AND $0F
    CP $03
    JR C,EOS_START_TAPE_1
    POP AF
    SRL A
    SRL A
    SRL A
    SRL A
    CP $03
    LD A,$18
    JR C,EOS_START_SET_DEVICE
EOS_START_NO_BOOT:
    JP _GOTO_WP
EOS_START_TAPE_1:
    POP AF
    LD A,$08
EOS_START_SET_DEVICE:
    LD [DEFAULT_BT_DEV],A
EOS_START_READ_BOOT:
    LD HL,BOOT_BLOCK
    LD BC,$0000
    LD A,[DEFAULT_BT_DEV]
    LD DE,$0000
    CALL RD_1_BLOCK
    JP Z,EOS_START_RUN_BOOT
    LD C,A
    LD A,[DEFAULT_BT_DEV]
    AND $0F
    CP $08
    JR NZ,EOS_START_READ_BOOT
    LD A,C
    CP $9B
    JR Z,EOS_START_READ_BOOT
    JP EOS_START_NO_BOOT
EOS_START_RUN_BOOT:
    LD A,[DEFAULT_BT_DEV]
    LD B,A
    JP BOOT_BLOCK
;; HARD_INIT's code: puts the PCB at PCB, resets AdamNet, waits, clears the PCB and its DCBs, synchronizes with
;; the master 6801 (SYNC, until it works) and finds the devices (SCAN_ACTIVE).
HARD_INIT:
    PUSH BC
    PUSH DE
    PUSH HL
    PUSH IY
    LD HL,PCB
    LD [CURRENT_PCB],HL
    CALL HARD_RESET_NET
    CALL DLY_AFT_HRD_RES
    LD HL,PCB
    LD DE,PCB + 1
    LD BC,$013F
    LD [HL],$00
    LDIR
HARD_INIT_SYNC:
    CALL SYNC
    JR NZ,HARD_INIT_SYNC
    CALL SCAN_ACTIVE
    POP IY
    POP HL
    POP DE
    POP BC
    RET
;; SOFT_INIT's code: HARD_INIT with the PCB at HL.
;; In: HL = the PCB
SOFT_INIT:
    PUSH BC
    PUSH DE
    PUSH HL
    PUSH IY
    LD [CURRENT_PCB],HL
    CALL HARD_RESET_NET
    CALL DLY_AFT_HRD_RES
    LD HL,[CURRENT_PCB]
    LD E,L
    LD D,H
    INC DE
    LD BC,$013E
    LD [HL],$00
    LDIR
SOFT_INIT_SYNC:
    CALL SYNC
    JR NZ,SOFT_INIT_SYNC
    CALL SCAN_ACTIVE
    POP IY
    POP HL
    POP DE
    POP BC
    RET
;; HARD_RESET_NET's code: resets AdamNet's devices, holding the reset port's bits a moment.
;; Out: A = 0, C = NET_RESET_PORT
HARD_RESET_NET:
    LD A,[NET_RESET_PORT]
    LD C,A
    LD A,$0F
    OUT [C],A
    LD A,$00
HARD_RESET_NET_WAIT:
    NOP
    NOP
    NOP
    DEC A
    JR NZ,HARD_RESET_NET_WAIT
    XOR A
    OUT [C],A
    RET
;; The code of the DLY_AFT_HRD_RES entry, the delay after AdamNet's reset: its counts are 1, so it loops once.
DLY_AFT_HRD_RES:
    PUSH BC
    PUSH DE
    LD B,$01
DLY_AFT_HRD_RES_OUTER:
    LD DE,$0001
DLY_AFT_HRD_RES_INNER:
    DEC DE
    LD A,D
    OR E
    JR NZ,DLY_AFT_HRD_RES_INNER
    DJNZ DLY_AFT_HRD_RES_OUTER
    POP DE
    POP BC
    RET
;; SYNC's code: synchronizes with the master 6801 through the PCB: its SYNC1 command (1), then SYNC2 (2), each
;; answered with bit 7 set, and gives the PCB's address in its own bytes 1-2. No DCBs are counted.
;; Out: A = 0 and zero set; or A = 18 or 19 (no answer to SYNC1, SYNC2) and zero clear
SYNC:
    PUSH IY
    PUSH HL
    PUSH BC
    PUSH DE
    LD IY,[CURRENT_PCB]
    LD [IY+$03],$00
    LD [IY+$00],$01
    LD DE,$0000
    LD B,$02
SYNC_WAIT_1:
    DEC DE
    LD A,D
    OR E
    JR NZ,SYNC_CHECK_1
    LD DE,$0000
    DJNZ SYNC_CHECK_1
    LD A,$12
    OR A
    JR SYNC_DONE
SYNC_CHECK_1:
    LD A,[IY+$00]
    CP $81
    JR NZ,SYNC_WAIT_1
    LD [IY+$00],$02
    LD DE,$0000
    LD B,$02
SYNC_WAIT_2:
    DEC DE
    LD A,D
    OR E
    JR NZ,SYNC_CHECK_2
    LD DE,$0000
    DJNZ SYNC_CHECK_2
    LD A,$13
    OR A
    JR SYNC_DONE
SYNC_CHECK_2:
    LD A,[IY+$00]
    CP $82
    JR NZ,SYNC_WAIT_2
    PUSH IY
    POP HL
    LD [IY+$01],L
    LD [IY+$02],H
    XOR A
SYNC_DONE:
    POP DE
    POP BC
    POP HL
    POP IY
    RET
;; SCAN_ACTIVE's code: clears the DCBs and asks devices 1-15 for their status, keeping a DCB for each that
;; answers; the PCB's byte 3 counts them.
SCAN_ACTIVE:
    PUSH BC
    PUSH DE
    PUSH HL
    PUSH IY
    PUSH IX
    LD HL,[CURRENT_PCB]
    LD DE,$0004
    ADD HL,DE
    LD E,L
    LD D,H
    INC DE
    LD BC,$013A
    LD [HL],$00
    LDIR
    LD IY,[CURRENT_PCB]
    LD DE,$0004
    ADD IY,DE
    LD IX,[CURRENT_PCB]
    LD [IX+$03],$01
    LD A,$01
SCAN_ACTIVE_NEXT:
    PUSH AF
    LD [IY+$10],A
    LD [IY+$00],$01
SCAN_ACTIVE_WAIT:
    BIT 7,[IY+$00]
    JR Z,SCAN_ACTIVE_WAIT
    LD A,[IY+$00]
    CP $80
    JR Z,SCAN_ACTIVE_FOUND
    POP AF
    INC A
    CP $10
    JR NZ,SCAN_ACTIVE_NEXT
    DEC [IX+$03]
    JR SCAN_ACTIVE_DONE
SCAN_ACTIVE_FOUND:
    INC [IX+$03]
    LD DE,$0015
    ADD IY,DE
    POP AF
    INC A
    CP $10
    JR NZ,SCAN_ACTIVE_NEXT
    DEC [IX+$03]
SCAN_ACTIVE_DONE:
    POP IX
    POP IY
    POP HL
    POP DE
    POP BC
    RET
;; RELOC_PCB's code: tells the master 6801 the PCB's new address HL (command 3), waits for the answer ($83), and
;; keeps it in CURRENT_PCB. It copies no bytes: the caller moves the PCB.
;; In: HL = the new PCB
RELOC_PCB:
    PUSH IY
    LD IY,[CURRENT_PCB]
    LD [IY+$01],L
    LD [IY+$02],H
    LD [IY+$00],$03
RELOC_PCB_WAIT:
    LD A,[IY+$00]
    CP $83
    JR NZ,RELOC_PCB_WAIT
    LD [CURRENT_PCB],HL
    POP IY
    RET
;; GET_PCB_ADDR's code.
;; Out: IY = the current PCB
GET_PCB_ADDR:
    LD IY,[CURRENT_PCB]
    RET
;; SOFT_RES_KBD's code: SOFT_RES_DEV for the keyboard (device 1).
SOFT_RES_KBD:
    LD A,$01
    JR SOFT_RES_DEV
;; SOFT_RES_PR's code: SOFT_RES_DEV for the printer (device 2).
SOFT_RES_PR:
    LD A,$02
    JR SOFT_RES_DEV
;; SOFT_RES_TAPE's code: SOFT_RES_DEV for the Data Pack (device 8).
SOFT_RES_TAPE:
    LD A,$08
    JR SOFT_RES_DEV
;; SOFT_RES_DEV's code: resets device A (DCB command 2) and waits for the answer.
;; In: A = the device
;; Out: A = the DCB's status, zero = set when it is $80; or an error and zero clear
SOFT_RES_DEV:
    PUSH IY
    CALL FIND_DCB
    JR NZ,SOFT_RES_DEV_DONE
    CALL CHECK_DCB_FREE
    JR NZ,SOFT_RES_DEV_DONE
    LD [IY+$00],$02
SOFT_RES_DEV_WAIT:
    BIT 7,[IY+$00]
    JR Z,SOFT_RES_DEV_WAIT
    LD A,[IY+$00]
    CP $80
SOFT_RES_DEV_DONE:
    POP IY
    RET
;; RD_KBD_RET_CODE's code: RD_RET_CODE for the keyboard.
RD_KBD_RET_CODE:
    LD A,$01
    JR RD_RET_CODE
;; RD_PR_RET_CODE's code: RD_RET_CODE for the printer.
RD_PR_RET_CODE:
    LD A,$02
    JR RD_RET_CODE
;; RD_TAPE_RET_CODE's code: RD_RET_CODE for the Data Pack.
RD_TAPE_RET_CODE:
    LD A,$08
    JR RD_RET_CODE
;; The code of the entry at $FC75 (RD_RET_CODE, a name read from a poor copy of ADAMTRM, where its place in the
;; alphabetical list, between RD_PR_RET_CODE and RD_TAPE_RET_CODE, fits it): device A's DCB's
;; status byte.
;; In: A = the device
;; Out: A = the status and zero set; or A = 1 and zero clear
RD_RET_CODE:
    PUSH IY
    CALL FIND_DCB
    JR NZ,RD_RET_CODE_DONE
    LD A,[IY+$00]
RD_RET_CODE_DONE:
    POP IY
    RET
;; GOTO_WP's code: switches the memory to MEM_CNFG00 (SmartWriter's ROM) and starts SmartWriter.
GOTO_WP:
    LD A,[MEM_CNFG00]
    CALL SWITCH_MEM
    JP WP_START
;; READ_EOS's code: does nothing.
READ_EOS:
    RET
;; RD_1_BLOCK's code: reads block BC:DE of device A into HL and waits for the end (forever, if its DCB has no command).
;; In: A = the device (its drive in the high nibble), DE = the block's low word, BC = its high word, HL = the buffer
;; Out: A = the DCB's status and zero set when it is $80; or an error and zero clear
RD_1_BLOCK:
    PUSH IY
    PUSH AF
    CALL START_RD_1_BLOCK
    JR NZ,RD_1_BLOCK_DONE
RD_1_BLOCK_WAIT:
    POP AF
    PUSH AF
    CALL END_RD_1_BLOCK
    JR NC,RD_1_BLOCK_WAIT
RD_1_BLOCK_DONE:
    POP IY
    POP IY
    RET
;; WR_1_BLOCK's code: writes HL to block BC:DE of device A and waits for the end (forever, if its DCB has no command).
;; In: A = the device (its drive in the high nibble), DE = the block's low word, BC = its high word, HL = the bytes
;; Out: A = the DCB's status and zero set when it is $80; or an error and zero clear
WR_1_BLOCK:
    PUSH IY
    PUSH AF
    CALL START_WR_1_BLOCK
    JR NZ,WR_1_BLOCK_DONE
WR_1_BLOCK_WAIT:
    POP AF
    PUSH AF
    CALL END_WR_1_BLOCK
    JR NC,WR_1_BLOCK_WAIT
WR_1_BLOCK_DONE:
    POP IY
    POP IY
    RET
;; START_RD_1_BLOCK's code: starts reading block BC:DE of device A into HL (DCB command 4).
;; In: A = the device, DE = the block's low word, BC = its high word, HL = the buffer
;; Out: zero = set when started; else A = the error
START_RD_1_BLOCK:
    PUSH BC
    PUSH DE
    PUSH HL
    PUSH IY
    CALL FIND_DCB
    JR NZ,START_RD_1_BLOCK_DONE
    CALL CHECK_DCB_FREE
    JR NZ,START_RD_1_BLOCK_DONE
    CALL SET_BLOCK_DCB
    LD [IY+$00],$04
START_RD_1_BLOCK_DONE:
    POP IY
    POP HL
    POP DE
    POP BC
    RET
;; END_RD_1_BLOCK's code: checks the read START_RD_1_BLOCK started.
;; In: A = the device
;; Out: carry = clear while busy; set when done, with zero set when the status is $80, else A = the status or error;
;; but A = 3 (the DCB has no command) comes back with carry clear, as if busy
END_RD_1_BLOCK:
    PUSH IY
    CALL FIND_DCB
    SCF
    JR NZ,END_RD_1_BLOCK_DONE
    CALL CHECK_DCB_ACTIVE
    JR NZ,END_RD_1_BLOCK_DONE
    OR A
    BIT 7,[IY+$00]
    JR Z,END_RD_1_BLOCK_DONE
    LD A,[IY+$00]
    CP $80
    SCF
END_RD_1_BLOCK_DONE:
    POP IY
    RET
;; START_WR_1_BLOCK's code: starts writing HL to block BC:DE of device A (DCB command 3).
;; In: A = the device, DE = the block's low word, BC = its high word, HL = the bytes
;; Out: zero = set when started; else A = the error
START_WR_1_BLOCK:
    PUSH BC
    PUSH DE
    PUSH HL
    PUSH IY
    CALL FIND_DCB
    JR NZ,START_WR_1_BLOCK_DONE
    CALL CHECK_DCB_FREE
    JR NZ,START_WR_1_BLOCK_DONE
    CALL SET_BLOCK_DCB
    LD [IY+$00],$03
START_WR_1_BLOCK_DONE:
    POP IY
    POP HL
    POP DE
    POP BC
    RET
;; END_WR_1_BLOCK's code: checks the write START_WR_1_BLOCK started.
;; In: A = the device
;; Out: carry = clear while busy; set when done, with zero set when the status is $80, else A = the status or error;
;; but A = 3 (the DCB has no command) comes back with carry clear, as if busy
END_WR_1_BLOCK:
    PUSH IY
    CALL FIND_DCB
    SCF
    JR NZ,END_WR_1_BLOCK_DONE
    CALL CHECK_DCB_ACTIVE
    JR NZ,END_WR_1_BLOCK_DONE
    OR A
    BIT 7,[IY+$00]
    JR Z,END_WR_1_BLOCK_DONE
    LD A,[IY+$00]
    CP $80
    SCF
END_WR_1_BLOCK_DONE:
    POP IY
    RET
;; Sets the DCB at IY for a block: the drive (A's high nibble), the buffer HL, the device's maximum message as its
;; length, and the block BC:DE.
;; In: IY = the DCB, A = the device, DE = the block's low word, BC = its high word, HL = the buffer
SET_BLOCK_DCB:
    PUSH AF
    SRL A
    SRL A
    SRL A
    SRL A
    LD [IY+$09],A
    LD A,[IY+$11]
    LD [IY+$03],A
    LD A,[IY+$12]
    LD [IY+$04],A
    LD [IY+$05],E
    LD [IY+$06],D
    LD [IY+$07],C
    LD [IY+$08],B
    LD [IY+$01],L
    LD [IY+$02],H
    POP AF
    RET
;; Reads BC bytes from character device A into DE and waits for the end (forever,
;; if its DCB has no command). No entry of the jump table leads here.
;; In: A = the device, DE = the buffer, BC = the count
;; Out: A = the DCB's status and zero set when it is $80; or an error and zero clear
RD_CH_DEV:
    LD [DEVICE_ID],A
    CALL START_RD_CH_DEV
    JR NZ,RD_CH_DEV_DONE
RD_CH_DEV_WAIT:
    LD A,[DEVICE_ID]
    CALL END_RD_CH_DEV
    JR NC,RD_CH_DEV_WAIT
RD_CH_DEV_DONE:
    RET
;; WR_CH_DEV's code: writes BC bytes from HL to character device A and waits for the end (forever,
;; if its DCB has no command).
;; In: A = the device, HL = the bytes, BC = the count
;; Out: A = the DCB's status and zero set when it is $80; or an error and zero clear
WR_CH_DEV:
    LD [DEVICE_ID],A
    CALL START_WR_CH_DEV
    JR NZ,WR_CH_DEV_DONE
WR_CH_DEV_WAIT:
    LD A,[DEVICE_ID]
    CALL END_WR_CH_DEV
    JR NC,WR_CH_DEV_WAIT
WR_CH_DEV_DONE:
    RET
;; START_RD_CH_DEV's code: starts reading BC bytes from character device A into DE (DCB command 4).
;; In: A = the device, DE = the buffer, BC = the count
;; Out: zero = set when started; else A = the error
START_RD_CH_DEV:
    PUSH IY
    CALL FIND_DCB
    JR NZ,START_RD_CH_DEV_DONE
    CALL CHECK_DCB_FREE
    JR NZ,START_RD_CH_DEV_DONE
    LD [IY+$01],E
    LD [IY+$02],D
    LD [IY+$03],C
    LD [IY+$04],B
    LD [IY+$00],$04
START_RD_CH_DEV_DONE:
    POP IY
    RET
;; END_RD_CH_DEV's code: checks the read START_RD_CH_DEV started.
;; In: A = the device
;; Out: carry = clear while busy; set when done, with zero set when the status is $80, else A = the status or error;
;; but A = 3 (the DCB has no command) comes back with carry clear, as if busy
END_RD_CH_DEV:
    PUSH IY
    CALL FIND_DCB
    SCF
    JR NZ,END_RD_CH_DEV_DONE
    CALL CHECK_DCB_ACTIVE
    JR NZ,END_RD_CH_DEV_DONE
    OR A
    BIT 7,[IY+$00]
    JR Z,END_RD_CH_DEV_DONE
    LD A,[IY+$00]
    CP $80
    SCF
END_RD_CH_DEV_DONE:
    POP IY
    RET
;; START_WR_CH_DEV's code: starts writing BC bytes from HL to character device A (DCB command 3).
;; In: A = the device, HL = the bytes, BC = the count
;; Out: zero = set when started; else A = the error
START_WR_CH_DEV:
    PUSH IY
    CALL FIND_DCB
    JR NZ,START_WR_CH_DEV_DONE
    CALL CHECK_DCB_FREE
    JR NZ,START_WR_CH_DEV_DONE
    LD [IY+$03],C
    LD [IY+$04],B
    LD [IY+$01],L
    LD [IY+$02],H
    LD [IY+$00],$03
START_WR_CH_DEV_DONE:
    POP IY
    RET
;; END_WR_CH_DEV's code: checks the write START_WR_CH_DEV started.
;; In: A = the device
;; Out: carry = clear while busy; set when done, with zero set when the status is $80, else A = the status or error;
;; but A = 3 (the DCB has no command) comes back with carry clear, as if busy
END_WR_CH_DEV:
    PUSH IY
    CALL FIND_DCB
    SCF
    JR NZ,END_WR_CH_DEV_DONE
    CALL CHECK_DCB_ACTIVE
    JR NZ,END_WR_CH_DEV_DONE
    OR A
    BIT 7,[IY+$00]
    JR Z,END_WR_CH_DEV_DONE
    LD A,[IY+$00]
    CP $80
    SCF
END_WR_CH_DEV_DONE:
    POP IY
    RET
    .res 1,$FF                      ; unused
;; The vectors for RST $08 to RST $38 (VECTOR_08H to VECTOR_38H), three bytes each: RET, until a program puts
;; its own jump there.
INT_VCTR_TBL:
VECTOR_08H:
    .byte $C9, $00, $00
VECTOR_10H:
    .byte $C9, $00, $00
VECTOR_18H:
    .byte $C9, $00, $00
VECTOR_20H:
    .byte $C9, $00, $00
VECTOR_28H:
    .byte $C9, $00, $00
VECTOR_30H:
    .byte $C9, $00, $00
VECTOR_38H:
    .byte $C9, $00, $00
;; The vector for the NMI: RETN.
VECTOR_66H:
    .byte $ED, $45, $00
;; The memory maps for SWITCH_MEM, by their numbers (also MEM_CNFG00): MEM_CNFG00 to MEM_CNFG0F hold 0 to 15.
SWITCH_TABLE:
MEM_CNFG00:
    .byte $00
MEM_CNFG01:
    .byte $01
MEM_CNFG02:
    .byte $02
MEM_CNFG03:
    .byte $03
MEM_CNFG04:
    .byte $04
MEM_CNFG05:
    .byte $05
MEM_CNFG06:
    .byte $06
MEM_CNFG07:
    .byte $07
MEM_CNFG08:
    .byte $08
MEM_CNFG09:
    .byte $09
MEM_CNFG0A:
    .byte $0A
MEM_CNFG0B:
    .byte $0B
MEM_CNFG0C:
    .byte $0C
MEM_CNFG0D:
    .byte $0D
MEM_CNFG0E:
    .byte $0E
MEM_CNFG0F:
    .byte $0F
;; The memory map's port (also MEM_SWITCH_PORT), the first of the ports EOS uses.
PORT_TABLE:
MEM_SWITCH_PORT:
    .byte $7F
;; AdamNet's reset port.
NET_RESET_PORT:
    .byte $3F
;; The video display processor's control port (PORT_COLLECTION copies it and those after it from OS7).
VDP_CTRL_PORT:
    .byte $BF
;; The video display processor's data port.
VDP_DATA_PORT:
    .byte $BE
;; The first controller's port.
CONTROLLER_0_PORT:
    .byte $FC
;; The second controller's port.
CONTROLLER_1_PORT:
    .byte $FF
;; The port that sets the controllers to their keypads.
STROBE_SET_PORT:
    .byte $80
;; The port that sets the controllers to their joysticks.
STROBE_RESET_PORT:
    .byte $C0
;; The sound chip's port.
SOUNDPORT:
    .byte $FF
;; EOS's jump table: the entries programs call, whose addresses stay put. Their names are the ADAM Technical
;; Reference Manual's (ADAMTRM 4.1.7), read from a poor copy: _DLY_AFT_HRD_RES and _RD_RET_CODE are best guesses
;; (each fits its place in the manual's alphabetical list), and where the code shows ADAMTRM's pairing of names and
;; addresses wrong (DELETE_FILE and TRIM_FILE, SET_DATE and GET_DATE) the names follow the code. _EOS_START starts EOS.
_EOS_START:
    JP EOS_START
_CONS_DISP:
    JP CONS_DISP
_CONS_INIT:
    JP CONS_INIT
_CONS_OUT:
    JP CONS_OUT
;; The delay after AdamNet's reset (a short one); ADAMTRM's name for it is hard to read in the copy,
;; so this one is a guess.
_DLY_AFT_HRD_RES:
    JP DLY_AFT_HRD_RES
_END_PR_BUFF:
    JP END_PR_BUFF
_END_PR_CH:
    JP END_PR_CH
_END_RD_1_BLOCK:
    JP END_RD_1_BLOCK
_END_RD_CH_DEV:
    JP END_RD_CH_DEV
_END_RD_KBD:
    JP END_RD_KBD
_END_WR_1_BLOCK:
    JP END_WR_1_BLOCK
_END_WR_CH_DEV:
    JP END_WR_CH_DEV
_FIND_DCB:
    JP FIND_DCB
_GET_DCB_ADDR:
    JP FIND_DCB
_GET_PCB_ADDR:
    JP GET_PCB_ADDR
_HARD_INIT:
    JP HARD_INIT
_HARD_RESET_NET:
    JP HARD_RESET_NET
_PR_BUFF:
    JP PR_BUFF
_PR_CH:
    JP PR_CH
_RD_1_BLOCK:
    JP RD_1_BLOCK
_RD_KBD:
    JP RD_KBD
_RD_KBD_RET_CODE:
    JP RD_KBD_RET_CODE
_RD_PR_RET_CODE:
    JP RD_PR_RET_CODE
;; Device A's DCB status; ADAMTRM's name for it is hard to read in the copy, so this one is a guess.
_RD_RET_CODE:
    JP RD_RET_CODE
_RD_TAPE_RET_CODE:
    JP RD_TAPE_RET_CODE
_RELOC_PCB:
    JP RELOC_PCB
_REQUEST_STATUS:
    JP REQUEST_STATUS
_REQ_KBD_STAT:
    JP REQ_KBD_STAT
_REQ_PR_STAT:
    JP REQ_PR_STAT
_REQ_TAPE_STAT:
    JP REQ_TAPE_STAT
_SCAN_ACTIVE:
    JP SCAN_ACTIVE
_SOFT_INIT:
    JP SOFT_INIT
_SOFT_RES_DEV:
    JP SOFT_RES_DEV
_SOFT_RES_KBD:
    JP SOFT_RES_KBD
_SOFT_RES_PR:
    JP SOFT_RES_PR
_SOFT_RES_TAPE:
    JP SOFT_RES_TAPE
_START_PR_BUFF:
    JP START_PR_BUFF
_START_PR_CH:
    JP START_PR_CH
_START_RD_1_BLOCK:
    JP START_RD_1_BLOCK
_START_RD_CH_DEV:
    JP START_RD_CH_DEV
_START_RD_KBD:
    JP START_RD_KBD
_START_WR_1_BLOCK:
    JP START_WR_1_BLOCK
_START_WR_CH_DEV:
    JP START_WR_CH_DEV
_SYNC:
    JP SYNC
_WR_1_BLOCK:
    JP WR_1_BLOCK
_WR_CH_DEV:
    JP WR_CH_DEV
_FMGR_INIT:
    JP FMGR_INIT
_INIT_TAPE_DIR:
    JP INIT_TAPE_DIR
_OPEN_FILE:
    JP OPEN_FILE
_CLOSE_FILE:
    JP CLOSE_FILE
_RESET_FILE:
    JP RESET_FILE
_MAKE_FILE:
    JP MAKE_FILE
_QUERY_FILE:
    JP QUERY_FILE
_SET_FILE:
    JP SET_FILE
_READ_FILE:
    JP READ_FILE
_WRITE_FILE:
    JP WRITE_FILE
;; Sets the date (SET_DATE's code); ADAMTRM names this address _GET_DATE.
_SET_DATE:
    JP SET_DATE
;; Gets the date (GET_DATE's code); ADAMTRM names this address _SET_DATE.
_GET_DATE:
    JP GET_DATE
_RENAME_FILE:
    JP RENAME_FILE
;; Deletes a file (DELETE_FILE's code); ADAMTRM names this address _TRIM_FILE.
_DELETE_FILE:
    JP DELETE_FILE
_RD_DEV_DEP_STAT:
    JP RD_DEV_DEP_STAT
_GOTO_WP:
    JP GOTO_WP
_READ_EOS:
    JP READ_EOS
;; Trims a file (TRIM_FILE's code); ADAMTRM names this address _DELETE_FILE.
_TRIM_FILE:
    JP TRIM_FILE
_CHECK_FCB:
    JP CHECK_FCB
_READ_BLOCK:
    JP READ_BLOCK
_WRITE_BLOCK:
    JP WRITE_BLOCK
_MODE_CHECK:
    JP MODE_CHECK
_SCAN_FOR_FILE:
    JP SCAN_FOR_FILE
_FILE_QUERY:
    JP FILE_QUERY
_POSIT_FILE:
    JP NO_SUCH_ENTRY
_EOS_1:
    JP NO_SUCH_ENTRY
_EOS_2:
    JP NO_SUCH_ENTRY
_EOS_3:
    JP NO_SUCH_ENTRY
CYA:
    JP NO_SUCH_ENTRY
PORT_COLLECTION:
    JP DO_PORT_COLLECTION
SWITCH_MEM:
    JP DO_SWITCH_MEM
PUT_ASCII:
    JP DO_PUT_ASCII
WRITE_VRAM:
    JP DO_WRITE_VRAM
READ_VRAM:
    JP DO_READ_VRAM
WRITE_REGISTER:
    JP DO_WRITE_REGISTER
READ_REGISTER:
    JP DO_READ_REGISTER
FILL_VRAM:
    JP DO_FILL_VRAM
INIT_TABLE:
    JP DO_INIT_TABLE
PUT_VRAM:
    JP DO_PUT_VRAM
GET_VRAM:
    JP DO_GET_VRAM
CALC_OFFSET:
    JP DO_CALC_OFFSET
PX_TO_PTRN_POS:
    JP DO_PX_TO_PTRN_POS
LOAD_ASCII:
    JP DO_LOAD_ASCII
WR_SPR_ATTRIBUTE:
    JP DO_WR_SPR_ATTRIBUTE
POLLER:
    JP DO_POLLER
UPDATE_SPINNER:
    JP DO_UPDATE_SPINNER
DECLSN:
    JP DO_DECLSN
DECMSN:
    JP DO_DECMSN
MSNTOLSN:
    JP DO_MSNTOLSN
ADD816:
    JP DO_ADD816
SOUND_INIT:
    JP DO_SOUND_INIT
TURN_OFF_SOUND:
    JP DO_TURN_OFF_SOUND
PLAY_IT:
    JP DO_PLAY_IT
SOUNDS:
    JP DO_SOUNDS
EFFECT_OVER:
    JP DO_EFFECT_OVER
    .res $2A1,$FF                    ; $FD5F unused, then EOS's RAM from $FD60
