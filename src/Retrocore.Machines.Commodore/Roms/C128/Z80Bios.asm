;; COMMODORE 128 Z80 BIOS ROM ($0000-$0FFF)
;;
;; The Z80's 4K, $D000-$DFFF of the 128's kernal chip, 318020 (the same in -03 and -05). The
;; Z80 starts the 128: at power-up and reset it runs this ROM, which gives the 8502 the bus to start the kernal,
;; or to start C64 mode when a cartridge is in or the Commodore key is held down. When the kernal finds a CP/M
;; boot sector it gives the bus back, and RST 8 loads CPM+.SYS from the disk, with the 8502 reading the sectors
;; through BIOS02, and starts it. Its screen functions, 40- and 80-column, stay in use under CP/M Plus, which
;; reaches them through FUNCTION_TABLE.
;;
;; The Z80 sees this ROM at $0000-$0FFF in bank 0, whatever the configuration register's I/O bit (the code keeps
;; running from it under $3F), and the I/O chips through its IN and OUT instructions, at the addresses the 8502
;; sees them.
;;
;; Names follow the CP/M BIOS equates and routine names in the Commodore 128 Programmer's Reference Guide,
;; Appendix K (C128PRG), in upper case with each $ written _ and each leading @ written AT_ (@trk is AT_TRK);
;; where ours differs, its description gives the guide's. The rest are our own, named after what each routine
;; does, as no source for this ROM is known.
;;
;; Maintained by hand. C128RomSourceTests check that it assembles byte-identically to the chip.

.cpu Z80

; The MMU's registers in the common memory map.
;; The configuration register, as the 8502 and the Z80 see it at $FF00 in every bank.
MMU_CR = $FF00
;; Writing it loads preconfiguration A into the configuration register.
MMU_LCRA = $FF01
;; Writing it loads preconfiguration C into the configuration register.
MMU_LCRC = $FF03

; Bank 0's memory while the boot runs (C128PRG, Appendix K).
;; Where START sets the 8502's first code: it enters the kernal's reset in the system map.
START_8502 = $1100
;; The 8502's disk code while booting, copied from BIOS02_CODE.
BIOS02 = $3000
;; The block READ_BLOCK reads.
BLOCK_BUFFER = $3400
;; The 128-byte records left to load of the part being loaded (GET_LOAD_COUNT).
LOAD_COUNT = $3C00
;; Points at the number of the next block READ_BLOCK reads.
LD_BLK_PTR = $3C02
;; The next record COPY_RECORD takes from BLOCK_BUFFER.
BLK_UNLD_PTR = $3C04
;; The 32-byte directory entries in a block: 32 for 1K blocks, 64 for 2K (an eighth of it is the block's sectors).
BLOCK_SIZE = $3C06
;; The end of a block in BLOCK_BUFFER.
BLOCK_END = $3C07
;; The block numbers of CPM+.SYS's two extents, 16 each.
BLOCK_PTRS = $3C09
;; CPM+.SYS's header, its first 12 bytes: the common and banked code's top page + 1 and length in pages (+0 to +3),
;; the entry (+4), the 8502's code's top page + 1 and length (+6, +7), the data tables' first page and length (+8,
;; +9), and the keyboard table's address (+10).
INFO_BUFFER = $3C29
;; The extent number of the directory entry MATCH_NAME found.
EXT_NUM = $3C35
;; The tries left of a read.
RETRY = $3C36
;; The stack's top while booting.
BOOT_STACK = $3C77

; The 40- and 80-column screens' variables, in bank 0 (C128PRG, Appendix K, BANK$parm$blk).
;; A work byte.
TEMP_1 = $2400
;; The left column of the 40-column window on the 80-column virtual screen, a multiple of 8.
;; C128PRG's name: @off40.
OFF_40 = $2402
;; OFF_40 as last painted; -1 has LINE_PAINT work it out again.
OLD_OFFSET = $2404
;; While a message prints, nonzero to decode each byte by XOR with the one before (UPDATE_IT).
PRT_FLG = $2405
;; The 40-column cursor's address in the VIC-IIe's screen, or 0 outside the window.
FLASH_POS = $2406
;; The rows SCREEN_PAINT copies.
PAINT_SIZE = $2408
;; The 40-column cursor's address in the virtual screen.
CHAR_ADR_40 = $2409
CHAR_COL_40 = $240B
CHAR_ROW_40 = $240C
;; The 40-column colour (bits 0-3) and attributes (bits 4-7).
ATTR_40 = $240D
BG_COLOR_40 = $240E
BD_COLOR_40 = $240F
;; $80 while the 40-column characters are reversed, 0 otherwise.
REV_40 = $2410
;; The 80-column cursor's address in the VDC's RAM.
CHAR_ADR = $2411
CHAR_COL = $2413
CHAR_ROW = $2414
;; The 80-column attribute the characters are written with.
CURRENT_ATR = $2415
BG_COLOR_80 = $2416
CHAR_COLOR_80 = $2417

; The system parameters in common memory, which BIOS02 and CP/M's BIOS share (C128PRG, Appendix K, parm$block).
;; The 8502's disk command: 0 sets up the drive, 1 reads.
VIC_CMD = $FD01
VIC_TRK = $FD03
VIC_SECT = $FD04
;; The sectors a read still has to take (the Z80's count; BIOS02 reads BURST_COUNT).
VIC_COUNT = $FD05
;; The 8502's result: 0, or an error ($0D a drive error, $0F no drive, $FF the data channel failed).
VIC_DATA = $FD06
;; Nonzero when the drive is a fast one (a 1571), which BIOS02 reads in bursts.
FAST = $FD08
;; Points at the keyboard's tables, from CPM+.SYS's header.
KEY_TBL = $FD09
;; Points at the function keys' table: the start of CPM+.SYS's data tables.
FUN_TBL = $FD0B
;; Points at the logical colour table.
COLOR_TBL_PTR = $FD0D
;; Nonzero while the 40-column screen is the one RST $10 reaches.
FUN_OFFSET = $FD0F
SOUND_1 = $FD10
SOUND_2 = $FD12
SOUND_3 = $FD14
;; The logical sector TRK_SECT converts.
AT_TRK = $FD16
;; Where the 8502 puts the sectors it reads.
AT_DMA = $FD18
;; A JP to CP/M's interrupt handler.
INT_VECTOR = $FDFD
;; The disk buffer.
AT_BUFFER = $FE00

; The interprocessor code in common memory (C128PRG, Appendix K).
;; 8502 code: gives the Z80 the bus.
ENABLE_Z80 = $FFD0
;; 8502 code: where the 8502 resumes when the Z80 gives it the bus back, a JMP to BIOS02 as copied; START points
;; it at START_8502, and LOAD_FILE at CP/M's 8502 code.
RETURN_Z80 = $FFDC
;; Z80 code: gives the 8502 the bus.
ENABLE_6502 = $FFE0
;; Z80 code: where the Z80 resumes when the 8502 gives it the bus back.
RETURN_6502 = $FFEE
NMI_VECTOR_8502 = $FFFA
RESET_VECTOR_8502 = $FFFC
IRQ_VECTOR_8502 = $FFFE

.org $0000

;; Power-up and reset: selects the I/O block and this ROM (configuration $3E) and starts the machine.
RESET:
    LD A,$3E
    LD [MMU_CR],A
    JP START
;; RST 8: boots CP/M. The 8502 reaches it through ENABLE_Z80 once the kernal has loaded a CP/M disk's boot
;; sector: the Z80 resumes after the OUT in ENABLE_6502 and runs the RST 8 at RETURN_6502. Also the restart after
;; a disk error.
BOOT:
    LD SP,BOOT_STACK
    LD A,$3F
    JP LOAD_CPM
;; RST $10, with a function number in the next byte: jumps to the function for the screen FUN_OFFSET picks
;; (the 80-column one, or with FUN_OFFSET nonzero the 40-column one, the next entry).
RST_SCREEN_FUNCTION:
    POP HL
    LD L,[HL]
    JP SCREEN_FUNCTION
    .byte $00, $00, $00
;; RST $18, with a function number in the next byte: jumps to that entry of FUNCTION_TABLE (the RJMP macro).
RST_FUNCTION:
    POP HL
    LD L,[HL]
    JP CALL_FUNCTION
    .byte $00, $00, $00
;; Picks the 40-column entry, two on, when FUN_OFFSET is nonzero.
;; In: L = the 80-column function's number
SCREEN_FUNCTION:
    LD A,[FUN_OFFSET]
    AND A
    JR Z,CALL_FUNCTION
    INC L
    INC L
;; Jumps to entry L of FUNCTION_TABLE; RST $28 (RCALL, with L loaded first) comes here.
;; In: L = the function number, even
CALL_FUNCTION:
    LD H,$01
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    JP [HL]
    .byte 0
;; The ROM's date, as it is written.
ROM_DATE:
    .byte "05/12/85"
;; Interrupt mode 1's entry: jumps through INT_VECTOR, which CP/M's BIOS fills in.
INTERRUPT:
    JP INT_VECTOR
;; The start-up: sets the VIC-IIe's extra keyboard lines and clock, then gives the 8502 the bus. A cartridge
;; (GAME or EXROM low) or the Commodore key held down starts C64 mode; otherwise the MMU is loaded from MMU_TABLE,
;; the 8502 is given START_8502 at $1100 as all three of its vectors, and ENABLE_6502 hands over.
START:
    LD BC,$D02F
    LD DE,$FFFC
    OUT [C],D
    INC BC
    OUT [C],E
    LD BC,$D505
    LD A,$B0
    OUT [C],A
    IN A,[C]
    CPL
    AND $30
    JR Z,CHECK_COMMODORE_KEY
;; C64 mode: the MCR's bit 6 and bit 0, which hands the bus to the 8502 in the 64's map.
GO_64:
    LD A,$F1
    OUT [C],A
    RST $00
;; Reads the keyboard's row 7 through CIA 1, column 5 being the Commodore key.
CHECK_COMMODORE_KEY:
    LD BC,$DC0F
    LD A,$08
    OUT [C],A
    DEC C
    OUT [C],A
    LD C,$03
    XOR A
    OUT [C],A
    DEC C
    DEC A
    OUT [C],A
    DEC C
    DEC C
    LD A,$7F
    OUT [C],A
    INC BC
    IN A,[C]
    AND $20
    LD BC,$D505
    JR Z,GO_64
    LD HL,MMU_TABLE+10
    LD BC,$D50A
    LD D,$0B
;; Writes MMU_TABLE to the MMU's registers, $D50A down to $D500.
LOAD_MMU:
    LD A,[HL]
    OUT [C],A
    DEC HL
    DEC C
    DEC D
    JR NZ,LOAD_MMU
    LD HL,START_8502_CODE
    LD DE,START_8502
    LD BC,START_8502_CODE_END-START_8502_CODE
    LDIR
    LD HL,INTERPROCESSOR_CODE
    LD DE,ENABLE_Z80
    LD BC,INTERPROCESSOR_CODE_END-INTERPROCESSOR_CODE
    LDIR
    LD HL,START_8502
    LD [NMI_VECTOR_8502],HL
    LD [RESET_VECTOR_8502],HL
    LD [IRQ_VECTOR_8502],HL
    LD [RETURN_Z80+1],HL
    JP ENABLE_6502
;; Reads the next directory block and looks through its entries for CPM+.SYS, saving the block
;; numbers of each extent found (SAVE_EXTENT).
SEARCH_DIRECTORY:
    CALL READ_BLOCK
    LD A,[BLOCK_SIZE]
SEARCH_ENTRY:
    LD [AT_DMA],HL
    LD DE,CPM_FILE_NAME
    PUSH AF
    CALL MATCH_NAME
    CALL Z,SAVE_EXTENT
    POP AF
    LD HL,[AT_DMA]
    LD DE,$0020
    ADD HL,DE
    DEC A
    JR NZ,SEARCH_ENTRY
    RET
;; Compares a directory entry's user number, name and type with CPM_FILE_NAME, ignoring the attribute bits,
;; and on a match keeps the entry's extent number in EXT_NUM.
;; In: HL = the entry; DE = CPM_FILE_NAME
;; Out: zero = set on a match
MATCH_NAME:
    LD B,$0C
    EX DE,HL
MATCH_NEXT:
    LD A,[DE]
    AND $7F
    CP [HL]
    RET NZ
    INC HL
    INC DE
    DJNZ MATCH_NEXT
    LD A,[BLOCK_SIZE]
    CP $40
    LD A,[DE]
    JR NZ,SAVE_EXT
    RRA
SAVE_EXT:
    LD [EXT_NUM],A
;; The table's unused functions: return with A = 0 and zero set.
NO_FUNCTION:
    XOR A
    RET
;; The directory entry MATCH_NAME looks for: user 0, CPM+.SYS.
CPM_FILE_NAME:
    .byte 0, "CPM+    SYS"
    .byte 0
;; Compares HL with DE.
;; Out: zero = set when equal; carry = set when HL < DE
;; C128PRG's name: R$cmp$hl$de.
CMP_HL_DE:
    LD A,H
    CP D
    RET NZ
    LD A,L
    CP E
    RET
;; The functions RST $10, RST $18 and RST $28 reach by number, even, the 40-column version of a screen function
;; two after the 80-column one (C128PRG, Appendix K, Part III).
FUNCTION_TABLE:
    .word WR_CHAR ; $00
    .word WR_CHAR_40 ; $02
    .word CURSOR_POS ; $04
    .word CURSOR_POS_40 ; $06
    .word CURSOR_UP ; $08
    .word CURSOR_UP_40 ; $0A
    .word CURSOR_DOWN ; $0C
    .word CURSOR_DOWN_40 ; $0E
    .word CURSOR_LEFT ; $10
    .word CURSOR_LEFT_40 ; $12
    .word CURSOR_RT ; $14
    .word CURSOR_RT_40 ; $16
    .word DO_CR ; $18
    .word DO_CR_40 ; $1A
    .word CEL ; $1C
    .word CEL_40 ; $1E
    .word CES ; $20
    .word CES_40 ; $22
    .word CHAR_INS ; $24
    .word CHAR_INS_40 ; $26
    .word CHAR_DEL ; $28
    .word CHAR_DEL_40 ; $2A
    .word LINE_INS ; $2C
    .word LINE_INS_40 ; $2E
    .word LINE_DEL ; $30
    .word LINE_DEL_40 ; $32
    .word COLOR ; $34
    .word COLOR_40 ; $36
    .word ATTR ; $38
    .word SET_ATTR_40 ; $3A
    .word RD_CHR_ATR ; $3C
    .word RD_CHR_ATR_40 ; $3E
    .word WR_CHR_ATR ; $40
    .word WR_CHR_ATR_40 ; $42
    .word RD_COLOR ; $44
    .word RD_COLOR_40 ; $46
    .word NO_FUNCTION ; $48
    .word NO_FUNCTION ; $4A
    .word NO_FUNCTION ; $4C
    .word NO_FUNCTION ; $4E
    .word TRK_SECT ; $50
    .word CHECK_CBM ; $52
    .word BELL ; $54
    .word NO_FUNCTION ; $56
    .word NO_FUNCTION ; $58
    .word NO_FUNCTION ; $5A
    .word NO_FUNCTION ; $5C
    .word NO_FUNCTION ; $5E
    .word TRK_40 ; $60
    .word SET_CUR_40 ; $62
    .word LINE_PAINT ; $64
    .word SCREEN_PAINT ; $66
    .word PRT_MSG_BOTH ; $68
    .word PRT_DE_BOTH ; $6A
    .word UPDATE_IT ; $6C
    .word NO_FUNCTION ; $6E
    .word ASCII_TO_PET ; $70
    .word CUR_ADR_40 ; $72
    .word CUR_ADR_80 ; $74
    .word LOOK_COLOR ; $76
    .word NO_FUNCTION ; $78
    .word BLK_FILL ; $7A
    .word BLK_MOVE ; $7C
    .word CHR_INST ; $7E
;; The fixed entries CP/M's BIOS calls: writes D and A to the VDC's RAM at HL and HL + $0800.
R_WRITE_MEMORY:
    JP WRITE_MEMORY
;; Reads the VDC's RAM at HL into B and at HL + $0800 into A.
R_READ_MEMORY:
    JP READ_MEMORY
;; Sets the VDC's update address to HL.
R_SET_UPDATE_ADR:
    JP SET_UPDATE_ADR
;; Selects VDC register A, after waiting for the VDC to be ready.
R_WAIT:
    JP SELECT_REGISTER
;; Loads CPM+.SYS: clears bank 0 from $3000, runs BIOS02 on the 8502 to set up the disk, clears the
;; screens' memory, sets up both screens and the VDC's font, finds CPM+.SYS in the directory and loads it.
LOAD_CPM:
    LD [MMU_CR],A
    LD HL,$3000
    LD DE,$3001
    LD BC,$CEFF
    LD [HL],L
    LDIR
    LD HL,BIOS02_CODE
    LD DE,BIOS02
    LD BC,BIOS02_CODE_END-BIOS02_CODE
    LDIR
    LD HL,INTERPROCESSOR_CODE
    LD DE,ENABLE_Z80
    LD BC,INTERPROCESSOR_CODE_END-INTERPROCESSOR_CODE
    LDIR
    LD A,$C9
    LD [RETURN_6502],A
    CALL ENABLE_6502
    LD HL,MMU_TABLE+10
    LD BC,$D50A
    LD D,$0B
LOAD_MMU_AGAIN:
    LD A,[HL]
    OUT [C],A
    DEC HL
    DEC C
    DEC D
    JR NZ,LOAD_MMU_AGAIN
    LD HL,$1000
    LD DE,$1001
    LD BC,$1FFF
    LD [HL],L
    LDIR
    LD A,$1A
    CALL SELECT_REGISTER
    LD A,$90
    OUT [C],A
    LD A,$83
    LD [CURRENT_ATR],A
    LD A,$0E
    LD [ATTR_40],A
    CALL SET_UP_FONT
    LD A,$19
    LD [PAINT_SIZE],A
    CALL PRT_MSG_BOTH
    .byte $FF, $81, 10, "BOOTING CP/M PLUS", 0
    LD BC,$D018
    LD A,$B6
    OUT [C],A
    CALL CHECK_CBM_DISK
    JP NZ,NO_FILE
    LD HL,DIRECTORY_BLOCKS
    LD [LD_BLK_PTR],HL
    CALL SEARCH_DIRECTORY
    CALL SEARCH_DIRECTORY
    LD HL,[BLOCK_PTRS]
    LD A,H
    OR L
    JP Z,NO_FILE
;; Loads CPM+.SYS from the blocks in BLOCK_PTRS: its first record's header (INFO_BUFFER), the second's message, then the
;; data tables (from their first page up), the common and banked code and the 8502's code (each from the top down),
;; and jumps to its entry with the 8502's return jump pointed at its code.
LOAD_FILE:
    LD HL,BLOCK_PTRS
    LD [LD_BLK_PTR],HL
    CALL READ_BLOCK
    LD HL,BLOCK_BUFFER
    LD DE,INFO_BUFFER
    LD BC,$000C
    LDIR
    CALL PRT_MSG_BOTH
    .byte $8A, 0, 0
    LD HL,BLOCK_BUFFER+$80
    CALL PRINT_BOTH
    LD HL,BLOCK_BUFFER+$100
    LD [BLK_UNLD_PTR],HL
    CALL PRT_MSG_BOTH
    .byte $83, 12, "DATA TABLES", 0
    LD HL,[INFO_BUFFER+10]
    LD [KEY_TBL],HL
    LD HL,INFO_BUFFER+9
    CALL GET_LOAD_COUNT
    LD [FUN_TBL],HL
DATA_TABLES_LOOP:
    CALL COPY_RECORD
    LD DE,$0080
    ADD HL,DE
    JR NZ,DATA_TABLES_LOOP
    CALL PRT_MSG_BOTH
    .byte $84, 12, "COMMON CODE", 0
    LD HL,INFO_BUFFER+1
    CALL LOAD_DOWN
    CALL PRT_MSG_BOTH
    .byte $85, 12, "BANKED CODE", 0
    LD HL,INFO_BUFFER+3
    CALL LOAD_DOWN
    CALL PRT_MSG_BOTH
    .byte $86, 12, "BIOS8502 CODE", 0
    LD HL,INFO_BUFFER+7
    CALL LOAD_DOWN
    LD A,[INFO_BUFFER+7]
    LD B,A
    LD A,[INFO_BUFFER+6]
    SUB B
    LD [RETURN_Z80+2],A
    XOR A
    LD [RETURN_Z80+1],A
    LD HL,[INFO_BUFFER+4]
    JP [HL]
;; Reads track 1, sector 0 into AT_BUFFER and checks it for a CP/M Plus disk (CHECK_CBM), setting the block
;; size from the disk's sides: 1K blocks single-sided, 2K double-sided.
;; Out: zero = set for a CP/M Plus disk
CHECK_CBM_DISK:
    LD HL,AT_BUFFER
    LD [AT_DMA],HL
    XOR A
    LD [VIC_SECT],A
    INC A
    LD [VIC_TRK],A
    CALL READ_SECTORS
    CALL CHECK_CBM
    RET NZ
    INC A
    LD HL,$3800
    LD A,$20
    JR NZ,SET_BLOCK_SIZE
    LD H,$3C
    ADD A,A
SET_BLOCK_SIZE:
    LD [BLOCK_END],HL
    LD [BLOCK_SIZE],A
    XOR A
    RET
;; Saves the block numbers of the extent MATCH_NAME found (EXT_NUM 0 or 1), and loads the file once all its
;; extents are found; a third extent is too big.
SAVE_EXTENT:
    LD DE,BLOCK_PTRS
    LD A,[EXT_NUM]
    OR A
    JR Z,COPY_POINTERS
    LD DE,BLOCK_PTRS+16
    DEC A
    JP NZ,TOO_BIG
COPY_POINTERS:
    LD HL,[AT_DMA]
    LD BC,$0010
    ADD HL,BC
    LDIR
    LD A,[BLOCK_PTRS]
    OR A
    RET Z
    LD HL,[BLOCK_PTRS+15]
    XOR A
    CP L
    JR Z,ALL_FOUND
    CP H
    RET Z
ALL_FOUND:
    JP LOAD_FILE
;; Loads a part of CPM+.SYS from the top down, record by record.
;; In: HL = its header entry: the number of pages, after the page above its top
LOAD_DOWN:
    CALL GET_LOAD_COUNT
LOAD_DOWN_LOOP:
    LD DE,$FF80
    ADD HL,DE
    CALL COPY_RECORD
    JR NZ,LOAD_DOWN_LOOP
    RET
;; Sets LOAD_COUNT from a header entry's length, and HL from the page in the byte before it.
;; In: HL = the entry
;; Out: HL = that page times 256: the part's top page + 1 for LOAD_DOWN, the data tables' first page
GET_LOAD_COUNT:
    LD E,[HL]
    LD D,$00
    LD A,E
    OR A
    JP Z,BAD_FILE
    EX DE,HL
    ADD HL,HL
    LD [LOAD_COUNT],HL
    EX DE,HL
    DEC HL
    LD H,[HL]
    LD L,$00
    RET
;; Copies the next 128-byte record from the block buffer to HL, reading the next block when the buffer is used.
;; Out: zero = set when LOAD_COUNT reaches 0
COPY_RECORD:
    PUSH HL
    LD HL,[BLOCK_END]
    EX DE,HL
    LD HL,[BLK_UNLD_PTR]
    CALL CMP_HL_DE
    CALL Z,READ_BLOCK
    EX DE,HL
    LD HL,$0080
    ADD HL,DE
    LD [BLK_UNLD_PTR],HL
    POP HL
    PUSH HL
    EX DE,HL
    LD BC,$0080
    LDIR
    LD HL,[LOAD_COUNT]
    DEC HL
    LD [LOAD_COUNT],HL
    LD A,L
    OR H
    POP HL
    RET
;; Reads the next block whose number LD_BLK_PTR points at into BLOCK_BUFFER, with the 8502's help: sector by
;; sector, or with the drive in fast mode as bursts of a track's consecutive sectors.
READ_BLOCK:
    LD HL,BLOCK_BUFFER
    LD [AT_DMA],HL
    PUSH HL
    LD HL,[LD_BLK_PTR]
    LD D,$00
    LD E,[HL]
    INC HL
    LD [LD_BLK_PTR],HL
    EX DE,HL
    ADD HL,HL
    ADD HL,HL
    LD A,[BLOCK_SIZE]
    RRCA
    RRCA
    RRCA
    CP $04
    JR Z,SET_FIRST
    ADD HL,HL
SET_FIRST:
    LD [AT_TRK],HL
READ_PART:
    DEC A
    LD [VIC_COUNT],A
    PUSH AF
    LD A,$01
    LD [BURST_COUNT],A
    CALL TRK_SECT
    LD HL,[AT_TRK]
    INC HL
    LD [AT_TRK],HL
    POP AF
    JR Z,NEXT_PART
    LD A,[FAST]
    AND A
    JR Z,NEXT_PART
    LD HL,[VIC_TRK]
    PUSH HL
READ_BURST:
    CALL TRK_SECT
    POP HL
    LD A,[VIC_TRK]
    CP L
    JR NZ,BURST_DONE
    PUSH HL
    LD HL,[AT_TRK]
    INC HL
    LD [AT_TRK],HL
    LD HL,BURST_COUNT
    INC [HL]
    LD HL,VIC_COUNT
    DEC [HL]
    JR NZ,READ_BURST
    POP HL
BURST_DONE:
    LD [VIC_TRK],HL
NEXT_PART:
    CALL READ_SECTORS
    LD HL,AT_DMA+1
    LD A,[BURST_COUNT]
    ADD A,[HL]
    LD [HL],A
    LD A,[VIC_COUNT]
    AND A
    JR NZ,READ_PART
    POP HL
    RET
;; Converts AT_TRK, a logical 256-byte sector of the disk, into VIC_TRK and VIC_SECT, with the zone's skew and
;; the second side's tracks from 36.
;; C128PRG names its function number FR$trk$sect.
TRK_SECT:
    LD A,$23
    LD [TEMP_1],A
    LD HL,[AT_TRK]
    LD DE,$02A8
    OR A
    SBC HL,DE
    JR NC,FIND_ZONE
    XOR A
    LD [TEMP_1],A
    ADD HL,DE
FIND_ZONE:
    INC HL
    INC HL
    LD DE,$0165
    LD BC,$1500
    OR A
    SBC HL,DE
    JR C,ZONE_FOUND
    INC HL
    LD DE,$0085
    LD BC,$1311
    SBC HL,DE
    JR C,ZONE_FOUND
    LD DE,$006C
    LD BC,$1218
    SBC HL,DE
    JR C,ZONE_FOUND
    LD DE,$0000
    LD BC,$111E
ZONE_FOUND:
    ADD HL,DE
    LD D,$00
    LD E,B
    OR A
DIVIDE:
    INC C
    SBC HL,DE
    JR NC,DIVIDE
    ADD HL,DE
    LD A,[TEMP_1]
    ADD A,C
    LD [VIC_TRK],A
    PUSH HL
    LD HL,SKEW_TABLES
    LD BC,$0015
    LD A,E
    CP C
    JR Z,SKEW_FOUND
    ADD HL,BC
    DEC BC
    DEC BC
FIND_SKEW:
    CP C
    JR Z,SKEW_FOUND
    ADD HL,BC
    DEC BC
    JR FIND_SKEW
SKEW_FOUND:
    POP BC
    ADD HL,BC
    LD A,[HL]
    LD [VIC_SECT],A
    INC A
    RET
;; Has the 8502 read sectors (BIOS02's command 1), showing the track and sector, with up to 3 tries.
READ_SECTORS:
    LD A,$03
    LD [RETRY],A
READ_TRY:
    LD A,$01
    LD [VIC_CMD],A
    CALL SHOW_TRACK_SECTOR
    CALL ENABLE_6502
    LD A,$3F
    LD [MMU_CR],A
    LD A,[VIC_DATA]
    OR A
    JR NZ,READ_FAILED
    RET
;; Checks AT_BUFFER for CBM in its first bytes.
;; Out: zero = set when there; A = its last byte, $FF for a double-sided disk
CHECK_CBM:
    LD HL,AT_BUFFER
    LD A,[HL]
    CP $43
    RET NZ
    INC L
    LD A,[HL]
    CP $42
    RET NZ
    INC L
    LD A,[HL]
    CP $4D
    RET NZ
    LD L,$FF
    LD A,[HL]
    RET
;; Reports a CPM+.SYS of more than two extents, and starts again.
TOO_BIG:
    CALL PRT_MSG_BOTH
    .byte $93, 5, "32K MAX CPM+.SYS SIZE", 0
RESTART:
    RST $08
;; A failed read: starts again when the data channel failed ($FF), retries, and after 3 tries reports a read
;; error.
READ_FAILED:
    INC A
    JR Z,RESTART
    LD A,[RETRY]
    DEC A
    LD [RETRY],A
    JR NZ,READ_TRY
    CALL PRT_MSG_BOTH
    .byte $93, 5, "READ ERROR", 0
;; Asks for RETURN to try again or DEL to start C128 mode, and waits for one of them.
ASK_RETRY:
    CALL PRT_MSG_BOTH
    .byte " - HIT RETURN TO RETRY", $94, 15, "DEL TO ENTER C128 MODE", 0
WAIT_KEY:
    LD BC,$DC00
    LD A,$FE
    OUT [C],A
    INC C
    IN A,[C]
    AND $02
    JR Z,RESTART
    IN A,[C]
    AND $01
    JR NZ,WAIT_KEY
    RST $00
;; Reports a disk without CPM+.SYS.
NO_FILE:
    CALL PRT_MSG_BOTH
    .byte $93, 5, "NO", 0
FILE_MESSAGE:
    CALL PRT_MSG_BOTH
    .byte " CPM+.SYS FILE", 0
    JR ASK_RETRY
;; Reports a CPM+.SYS with an empty part.
BAD_FILE:
    CALL PRT_MSG_BOTH
    .byte $93, 5, "BAD", 0
    JR FILE_MESSAGE
;; Prints the message after the call on both screens, and returns after its end.
PRT_MSG_BOTH:
    EX [SP],HL
    CALL PRINT_BOTH
    EX [SP],HL
    RET
;; Prints the message at DE on both screens, each byte decoded by XOR with the decoded byte before it ($FF
;; before the first), as the message at CREDITS is. Storing $FFFF at OLD_OFFSET sets PRT_FLG, the byte after it, to $FF,
;; which turns the decoding on; the message's zero end turns it off.
UPDATE_IT:
    LD HL,$FFFF
    LD [OLD_OFFSET],HL
;; Prints the message at DE on both screens.
PRT_DE_BOTH:
    PUSH DE
    POP HL
;; Prints a message on both screens: a byte with bit 7 set and the next byte put the cursor at that row and
;; column; $FF clears both screens; CR starts a new line; LF is ignored; 0 or $ ends it.
;; In: HL = the message
PRINT_BOTH:
    LD D,[HL]
    INC HL
    LD A,[PRT_FLG]
    AND A
    JR Z,PRINT_BYTE
    XOR D
    LD [PRT_FLG],A
    LD D,A
PRINT_BYTE:
    LD A,D
    OR A
    RET Z
    CP $24
    RET Z
    PUSH HL
    LD HL,PRINT_BOTH-1
    PUSH HL
    CP $0A
    RET Z
    CP $0D
    JR NZ,CHECK_CLEAR
    CALL DO_CR_40
    CALL DO_CR
    CALL CURSOR_DOWN_40
    RST $18
    .byte $0C
CHECK_CLEAR:
    CP $FF
    JR NZ,CHECK_POSITION
    LD DE,$1800
    CALL POSITION_BOTH
    CALL CEL_40
    CALL CEL
    LD DE,$0000
    CALL POSITION_BOTH
    CALL CES_40
    RST $18
    .byte $20
CHECK_POSITION:
    AND $80
    JR Z,PRINT_D
    POP BC
    POP HL
    LD E,[HL]
    INC HL
    PUSH HL
    PUSH BC
    RES 7,D
POSITION_BOTH:
    PUSH DE
    CALL CURSOR_POS_40
    POP DE
    RST $18
    .byte $04
;; Shows VIC_TRK and VIC_SECT at the bottom right of both screens.
SHOW_TRACK_SECTOR:
    LD DE,$184A
    CALL CURSOR_POS
    LD DE,$1822
    CALL CURSOR_POS_40
    LD A,[VIC_TRK]
    CALL PRINT_NUMBER
    LD D,$20
    CALL PRINT_D
    LD A,[VIC_SECT]
;; Prints A, 0-99, as two digits on both screens.
PRINT_NUMBER:
    LD B,$2F
TENS:
    INC B
    SUB $0A
    JR NC,TENS
    ADD A,$3A
    PUSH AF
    LD A,B
    CALL PRINT_CHARACTER
    POP AF
;; Prints A on both screens.
PRINT_CHARACTER:
    LD D,A
PRINT_D:
    PUSH DE
    CALL WR_CHAR_40
    POP DE
    RST $18
    .byte $00
;; Rearranges the VDC's second character set, which the kernal loaded in screen-code order, into ASCII order,
;; and installs the nine characters ASCII has and the 128's set lacks from ASCII_CHARACTERS. Does nothing when
;; it is already done.
SET_UP_FONT:
    LD HL,$3004
    CALL READ_VDC
    INC B
    DEC B
    RET Z
    LD HL,$3800
    LD BC,$0400
    LD D,$00
    CALL FILL
    LD HL,$37A0
    LD DE,$38A0
    LD BC,$0008
    CALL MOVE
    LD HL,$3690
    LD DE,$3890
    LD BC,$0008
    CALL MOVE
    LD HL,$35E0
    LD DE,$38E0
    LD BC,$0018
    CALL MOVE
    LD HL,$3010
    LD DE,$3610
    LD BC,$0198
    CALL MOVE
    LD HL,$3000
    LD BC,$0200
    LD D,$00
    CALL FILL
    LD HL,$2000
    LD DE,$3400
    LD BC,$0008
    CALL MOVE
    LD HL,$21B0
    LD DE,$35B0
    LD BC,$0028
    CALL MOVE
    LD HL,$21C0
    LD DE,$3800
    LD BC,$0008
    CALL MOVE
    LD HL,$21E0
    LD DE,$3810
    LD BC,$0018
    CALL MOVE
    LD HL,$2400
    LD DE,$3C00
    LD BC,$03F8
    CALL MOVE
    LD DE,ASCII_CHARACTERS
    LD HL,$35C0
    CALL INSTALL_CHARACTER
    LD HL,$35E0
    LD B,$03
    CALL INSTALL_LOOP
    LD HL,$37B0
    LD B,$05
    JR INSTALL_LOOP
;; Installs character definitions in the VDC's RAM.
CHR_INST:
    POP HL
    EX [SP],HL
INSTALL_LOOP:
    PUSH BC
    PUSH HL
    CALL INSTALL_CHARACTER
    POP HL
    LD BC,$0010
    ADD HL,BC
    POP BC
    DJNZ INSTALL_LOOP
    RET
;; Writes an 8-row character definition to the VDC's RAM.
;; In: HL = the VDC address; DE = the rows
;; Out: DE = after them
INSTALL_CHARACTER:
    CALL SET_UPDATE_ADR
    LD H,$08
INSTALL_ROW:
    LD A,[DE]
    OUT [C],A
    DEC C
    INC DE
INSTALL_WAIT:
    IN A,[C]
    RLA
    JR NC,INSTALL_WAIT
    INC C
    DEC H
    JR NZ,INSTALL_ROW
    RET
;; Writes D at the 80-column cursor with CURRENT_ATR and moves the cursor right, to the next line at the end.
WR_CHAR:
    LD HL,[CHAR_ADR]
    CALL WRITE_CURRENT
    LD A,[CHAR_COL]
    CP $4F
    JR Z,NEXT_ROW
    INC A
    LD [CHAR_COL],A
    LD HL,[CHAR_ADR]
    INC HL
    LD [CHAR_ADR],HL
;; Puts the VDC's cursor at HL.
SET_VDC_CURSOR:
    LD A,$0E
    CALL SELECT_REGISTER
    OUT [C],H
    LD A,$0F
    CALL SELECT_REGISTER
    OUT [C],L
    RET
;; Puts the 80-column cursor at row D, column E.
CURSOR_POS:
    LD A,D
    CP $19
    RET NC
    LD A,E
    CP $50
    RET NC
    EX DE,HL
    LD [CHAR_COL],HL
;; Sets CHAR_ADR and the VDC's cursor from CHAR_ROW and CHAR_COL.
UPDATE_CURSOR:
    LD HL,[CHAR_COL]
    CALL ROW_COLUMN
    LD [CHAR_ADR],HL
    JR SET_VDC_CURSOR
CURSOR_UP:
    LD A,[CHAR_ROW]
    OR A
    RET Z
    DEC A
SET_ROW:
    LD [CHAR_ROW],A
    JR UPDATE_CURSOR
NEXT_ROW:
    XOR A
    LD [CHAR_COL],A
;; Moves the 80-column cursor down a row, scrolling at the bottom.
CURSOR_DOWN:
    LD A,[CHAR_ROW]
    CP $17
    JR Z,SCROLL_UP
    JR NC,BOTTOM_ROW
    INC A
    JR SET_ROW
CURSOR_LEFT:
    LD A,[CHAR_COL]
    OR A
    RET Z
    DEC A
SET_COLUMN:
    LD [CHAR_COL],A
    JR UPDATE_CURSOR
CURSOR_RT:
    LD A,[CHAR_COL]
    INC A
    CP $50
    JR NZ,SET_COLUMN
    RET
;; Puts the 80-column cursor at the start of its row.
DO_CR:
    XOR A
    JR SET_COLUMN
BOTTOM_ROW:
    LD A,$17
    LD [CHAR_ROW],A
;; Scrolls the 80-column screen's 24 rows up one and clears the last.
SCROLL_UP:
    LD HL,$0050
    LD DE,$0000
    LD BC,$0730
    CALL MOVE
CLEAR_LAST_ROW:
    LD HL,$0730
    LD BC,$0050
    CALL FILL_SPACES
    JR UPDATE_CURSOR
;; Clears the attribute bits in B, then sets those in C, in CURRENT_ATR.
ATTR:
    LD A,[CURRENT_ATR]
    CPL
    OR B
    CPL
    OR C
    LD [CURRENT_ATR],A
    RET
;; Sets the 80-column colour: B = a colour code, $20-$2F the characters', $30-$3F the background's, or $50-$6F
;; one of the logical colour table's (LOOK_UP_COLOR); other codes do nothing.
COLOR:
    LD A,B
    SUB $20
    CP $20
    JR C,COLOR_CODE
    LD C,$20
    CALL LOOK_UP_COLOR
    RET C
    LD A,[HL]
    AND $0F
    ADD A,B
COLOR_CODE:
    LD [TEMP_1],A
    LD C,$20
    ADD A,$30
    LD HL,COLOR_CONVERT_TBL
    CALL LOOK_UP
    LD A,[HL]
    ADD A,B
    CP $10
    JR C,CHARACTER_COLOR
    AND $0F
    LD [BG_COLOR_80],A
    PUSH AF
    LD A,$1A
    CALL SELECT_REGISTER
    POP AF
    OUT [C],A
    RET
;; Out: A = the character colour; B = the background colour; D = CURRENT_ATR
RD_COLOR:
    LD A,[BG_COLOR_80]
    LD B,A
    LD A,[CURRENT_ATR]
    LD D,A
    LD A,[CHAR_COLOR_80]
    RET
CHARACTER_COLOR:
    LD B,A
    LD A,[CURRENT_ATR]
    AND $F0
    OR B
    LD [CURRENT_ATR],A
    LD A,[TEMP_1]
    LD [CHAR_COLOR_80],A
    LD HL,[CHAR_ADR]
    LD DE,$0800
    ADD HL,DE
    CALL SET_UPDATE_ADR
    LD A,[CURRENT_ATR]
    OUT [C],A
    RET
;; Clears the 80-column screen from the cursor to the end of its row.
CEL:
    CALL CUR_ADR_80
    INC BC
    JR CLEAR
;; Clears the 80-column screen from the cursor to the end of row 23.
CES:
    CALL CUR_ADR_80
    EX DE,HL
    LD HL,$0780
    XOR A
    SBC HL,DE
    RET M
    LD B,H
    LD C,L
    EX DE,HL
CLEAR:
    JP FILL_SPACES
;; Opens a space at the 80-column cursor, moving the rest of the row right.
CHAR_INS:
    CALL CUR_ADR_80
    LD HL,$004F
    ADD HL,DE
    DEC A
    JR Z,WRITE_SPACE_AT
    LD D,H
    LD E,L
    DEC HL
    PUSH BC
    PUSH HL
    PUSH DE
    CALL MOVE_BACK
    LD BC,$0800
    POP HL
    ADD HL,BC
    EX DE,HL
    POP HL
    ADD HL,BC
    POP BC
MOVE_BACK:
    PUSH BC
    CALL SET_UPDATE_ADR
    IN A,[C]
    EX DE,HL
    PUSH AF
    CALL SET_UPDATE_ADR
    POP AF
    OUT [C],A
    EX DE,HL
    POP BC
    DEC HL
    DEC DE
    DEC BC
    LD A,B
    OR C
    JR NZ,MOVE_BACK
    LD HL,[CHAR_ADR]
WRITE_SPACE_AT:
    JP WRITE_SPACE
;; Deletes the character at the 80-column cursor, moving the rest of the row left.
CHAR_DEL:
    CALL CUR_ADR_80
    PUSH DE
    LD D,H
    LD E,L
    INC HL
    CALL MOVE
    POP HL
    LD DE,$004F
    ADD HL,DE
    JP WRITE_SPACE
;; Opens a row at the 80-column cursor's, moving the rows below it down. On the status row (24) with the
;; cursor in column 24 it shows the credits (CREDITS).
LINE_INS:
    LD DE,CREDITS
    LD A,$17
    LD HL,[CHAR_COL]
    CP H
    JP Z,CLEAR_LAST_ROW
    JR C,STATUS_ROW
    LD HL,$06E0
    LD DE,$0730
    LD B,$18
LINE_INS_LOOP:
    CALL MOVE_ROW
    LD A,[CHAR_ROW]
    CP B
    JR NZ,LINE_INS_LOOP
    CALL CUR_ADR_80
    EX DE,HL
    LD BC,$0050
    JR FILL_SPACES
STATUS_ROW:
    INC A
    CP L
    RET NZ
    JP UPDATE_IT
;; Copies a row, B counts down, and moves HL and DE back a row.
MOVE_ROW:
    PUSH BC
    PUSH HL
    PUSH DE
    LD BC,$0050
    CALL MOVE
    LD BC,$FFB0
    POP HL
    ADD HL,BC
    EX DE,HL
    POP HL
    ADD HL,BC
    POP BC
    DEC B
    RET
;; Deletes the 80-column cursor's row, moving the rows below it up.
LINE_DEL:
    LD A,[CHAR_ROW]
    CP $18
    RET NC
    CALL CUR_ADR_80
    LD HL,$0050
    ADD HL,DE
    EX DE,HL
    PUSH HL
    LD HL,$0780
    XOR A
    SBC HL,DE
    LD B,H
    LD C,L
    POP HL
    EX DE,HL
    CALL MOVE
    JP CLEAR_LAST_ROW
;; Fills the VDC's RAM from the address on the stack, with characters and their attributes.
BLK_FILL:
    POP HL
    EX [SP],HL
    JR FILL
;; Fills BC characters of the 80-column screen from HL with spaces in CURRENT_ATR.
FILL_SPACES:
    LD A,[CURRENT_ATR]
    LD E,A
    LD D,$20
;; Fills B pages and C bytes of the VDC's RAM from HL with D, and their attributes, $0800 on, with E where those
;; are below $2000 (CHECK_ATTRIBUTES).
FILL:
    LD A,B
    AND A
    JR Z,FILL_REST
FILL_PAGE:
    PUSH HL
    PUSH DE
    PUSH BC
    XOR A
    CALL FILL_PART
    POP BC
    POP DE
    POP HL
    INC H
    DJNZ FILL_PAGE
FILL_REST:
    LD A,C
    AND A
    RET Z
FILL_PART:
    PUSH AF
    PUSH HL
    PUSH DE
    CALL FILL_VDC
    POP DE
    LD BC,$0800
    POP HL
    ADD HL,BC
    CALL CHECK_ATTRIBUTES
    POP AF
    LD D,E
;; Fills A bytes of the VDC's RAM from HL with D, by its block write; finishes by hand where the VDC's update
;; address stops short.
FILL_VDC:
    PUSH AF
    CALL SET_UPDATE_ADR
    OUT [C],D
    POP AF
    DEC A
    RET Z
    PUSH AF
    LD A,$18
    CALL SELECT_REGISTER
    IN A,[C]
    AND $7F
    OUT [C],A
    LD A,$1E
    CALL SELECT_REGISTER
    POP AF
    OUT [C],A
    LD B,$00
    LD C,A
    INC BC
    ADD HL,BC
    PUSH DE
    PUSH HL
    LD A,$12
    CALL SELECT_REGISTER
    IN H,[C]
    LD A,$13
    CALL SELECT_REGISTER
    IN L,[C]
    POP DE
    POP BC
FINISH_FILL:
    CALL CMP_HL_DE
    RET NC
    PUSH BC
    CALL SET_UPDATE_ADR
    POP BC
    OUT [C],B
    INC HL
    JR FINISH_FILL
;; Copies the VDC's RAM from the address on the stack, with the attributes.
BLK_MOVE:
    POP HL
    EX [SP],HL
;; Copies B pages and C bytes of the VDC's RAM from HL to DE, and their attributes, $0800 on, where those are
;; below $2000 (CHECK_ATTRIBUTES).
MOVE:
    LD A,B
    AND A
    JR Z,MOVE_REST
MOVE_PAGE:
    PUSH HL
    PUSH DE
    PUSH BC
    XOR A
    CALL MOVE_PART
    POP BC
    POP DE
    POP HL
    INC H
    INC D
    DJNZ MOVE_PAGE
MOVE_REST:
    LD A,C
    AND A
    RET Z
MOVE_PART:
    EX DE,HL
    PUSH AF
    PUSH HL
    PUSH DE
    CALL COPY_VDC
    LD BC,$0800
    POP HL
    ADD HL,BC
    EX DE,HL
    POP HL
    ADD HL,BC
    CALL CHECK_ATTRIBUTES
    POP AF
;; Copies A bytes of the VDC's RAM from DE to HL, by its block copy.
COPY_VDC:
    PUSH AF
    CALL SET_UPDATE_ADR
    LD A,$18
    CALL SELECT_REGISTER
    IN A,[C]
    OR $80
    OUT [C],A
    LD A,$20
    CALL SELECT_REGISTER
    OUT [C],D
    LD A,$21
    CALL SELECT_REGISTER
    OUT [C],E
    LD A,$1E
    CALL SELECT_REGISTER
    POP AF
    OUT [C],A
    RET
;; Makes its caller return, dropping the caller's saved AF, when HL, an attribute address, is at $2000 or above,
;; past the attributes.
CHECK_ATTRIBUTES:
    LD A,H
    CP $20
    RET C
    POP AF
    POP AF
    RET
;; Writes a space with CURRENT_ATR at HL.
WRITE_SPACE:
    LD D,$20
;; Writes D with CURRENT_ATR at HL.
WRITE_CURRENT:
    LD A,[CURRENT_ATR]
;; Writes D to the VDC's RAM at HL and A at HL + $0800, its attribute.
WRITE_MEMORY:
    PUSH HL
    PUSH DE
    LD DE,$0800
    ADD HL,DE
    LD D,A
    CALL WRITE_VDC
    POP DE
    POP HL
;; Writes D to the VDC's RAM at HL.
WRITE_VDC:
    CALL SET_UPDATE_ADR
    OUT [C],D
    RET
;; Reads the character and attribute at row D, column E of the 80-column screen.
;; Out: B = the character; C = the attribute
RD_CHR_ATR:
    CALL CURSOR_POS
    LD HL,[CHAR_ADR]
    CALL READ_MEMORY
    LD C,A
    RET
;; Writes character B and attribute C at row D, column E of the 80-column screen.
WR_CHR_ATR:
    PUSH BC
    CALL CURSOR_POS
    LD HL,[CHAR_ADR]
    POP BC
    LD D,B
    LD A,C
    JR WRITE_MEMORY
;; Reads the VDC's RAM at HL + $0800 into A and at HL into B.
READ_MEMORY:
    PUSH HL
    LD DE,$0800
    ADD HL,DE
    CALL READ_VDC
    LD A,B
    POP HL
;; Reads the VDC's RAM at HL into B.
READ_VDC:
    PUSH AF
    CALL SET_UPDATE_ADR
    POP AF
    IN B,[C]
    RET
;; Waits for the VDC to be ready, then selects register A.
;; Out: BC = $D601, the VDC's data register
SELECT_REGISTER:
    PUSH AF
    LD BC,$D600
WAIT_READY:
    IN A,[C]
    RLA
    JR NC,WAIT_READY
    POP AF
    OUT [C],A
    INC C
    RET
;; Sets the VDC's update address (R18, R19) to HL and selects its data register (R31), ready.
;; Out: BC = $D601
SET_UPDATE_ADR:
    LD A,$12
    CALL SELECT_REGISTER
    OUT [C],H
    LD A,$13
    CALL SELECT_REGISTER
    OUT [C],L
    LD A,$1F
    CALL SELECT_REGISTER
    DEC C
WAIT_DATA:
    IN A,[C]
    RLA
    JR NC,WAIT_DATA
    INC C
    RET
;; The 40-column screen's wr$char: writes D at the cursor of the 80-column virtual screen in bank 0's RAM,
;; with REV_40 and ATTR_40, and moves the cursor right.
WR_CHAR_40:
    LD B,D
    CALL ASCII_TO_PET
    LD HL,[CHAR_ADR_40]
    LD B,A
    LD A,[REV_40]
    OR B
    LD [HL],A
    INC HL
    LD [CHAR_ADR_40],HL
    LD DE,$07FF
    ADD HL,DE
    LD A,[ATTR_40]
    LD [HL],A
    LD A,[CHAR_COL_40]
    CP $4F
    JR Z,NEXT_ROW_40
    INC A
    LD [CHAR_COL_40],A
    JP SET_CUR_40
;; The 40-column rd$chr$atr.
RD_CHR_ATR_40:
    CALL SET_POSITION_40
    LD HL,[CHAR_ADR_40]
    LD B,[HL]
    LD DE,$0800
    ADD HL,DE
    LD C,[HL]
    RET
;; The 40-column wr$chr$atr: bit 6 of C reverses the character.
WR_CHR_ATR_40:
    PUSH BC
    CALL SET_POSITION_40
    POP BC
    LD HL,[CHAR_ADR_40]
    LD A,B
    AND $7F
    BIT 6,C
    JR Z,STORE_40
    ADD A,$80
STORE_40:
    LD [HL],A
    LD DE,$0800
    ADD HL,DE
    LD [HL],C
    JP SET_CUR_40
;; The 40-column cursor$pos; marks the screen for painting.
CURSOR_POS_40:
    LD HL,OLD_OFFSET
    SET 6,[HL]
SET_POSITION_40:
    LD A,D
    CP $19
    RET NC
    LD A,E
    CP $50
    RET NC
    EX DE,HL
    LD [CHAR_COL_40],HL
UPDATE_ADDRESS_40:
    LD HL,[CHAR_COL_40]
    CALL ROW_COLUMN
    LD DE,$1400
    ADD HL,DE
    LD [CHAR_ADR_40],HL
    JP SET_CUR_40
CURSOR_UP_40:
    LD A,[CHAR_ROW_40]
    OR A
    RET Z
    DEC A
SET_ROW_40:
    LD [CHAR_ROW_40],A
MARK_PAINT_40:
    LD HL,OLD_OFFSET
    SET 6,[HL]
    JR UPDATE_ADDRESS_40
NEXT_ROW_40:
    XOR A
    LD [CHAR_COL_40],A
;; The 40-column cursor$down, scrolling the virtual screen and its colours at the bottom.
CURSOR_DOWN_40:
    LD A,[CHAR_ROW_40]
    CP $17
    JR Z,SCROLL_UP_40
    JR NC,BOTTOM_ROW_40
    INC A
    JR SET_ROW_40
BOTTOM_ROW_40:
    LD A,$17
    LD [CHAR_ROW_40],A
SCROLL_UP_40:
    LD HL,$1450
    LD DE,$1400
    LD BC,$0730
    LDIR
    EX DE,HL
    LD DE,$1B31
    LD BC,$004F
    CALL FILL_SPACES_40
    LD HL,$1C50
    LD DE,$1C00
    LD BC,$0730
    LDIR
    EX DE,HL
    LD DE,$2331
    LD BC,$004F
    LD A,[ATTR_40]
    LD [HL],A
    LDIR
    JR MARK_PAINT_40
CURSOR_LEFT_40:
    LD A,[CHAR_COL_40]
    OR A
    RET Z
    DEC A
SET_COLUMN_40:
    LD [CHAR_COL_40],A
    JR UPDATE_ADDRESS_40
CURSOR_RT_40:
    LD A,[CHAR_COL_40]
    INC A
    CP $50
    JR NZ,SET_COLUMN_40
    RET
DO_CR_40:
    XOR A
    JR SET_COLUMN_40
;; The 40-column CEL, then LINE_PAINT.
CEL_40:
    LD HL,LINE_PAINT
    PUSH HL
    CALL CUR_ADR_40
    LD DE,$1400
    ADD HL,DE
    CALL STORE_SPACE_40
    LD A,C
    AND A
    RET Z
    PUSH BC
    PUSH HL
    LD D,H
    LD E,L
    INC DE
    LDIR
    JR FILL_COLORS_40
;; The 40-column CES, then SCREEN_PAINT.
CES_40:
    LD HL,SCREEN_PAINT
    PUSH HL
    LD DE,$1B7F
    LD HL,[CHAR_ADR_40]
    EX DE,HL
    XOR A
    SBC HL,DE
    RET M
    EX DE,HL
    JR Z,STORE_SPACE_40
    LD B,D
    LD C,E
    LD D,H
    LD E,L
    INC DE
    PUSH BC
    PUSH HL
    CALL FILL_SPACES_40
FILL_COLORS_40:
    LD BC,$0800
    POP HL
    ADD HL,BC
    POP BC
    LD D,H
    LD E,L
    INC DE
    LD A,[ATTR_40]
    LD [HL],A
    LDIR
    RET
CHAR_INS_40:
    LD HL,LINE_PAINT
    PUSH HL
    CALL CUR_ADR_40
    LD HL,$144F
    ADD HL,DE
    DEC A
    JR Z,STORE_SPACE_40
    LD D,H
    LD E,L
    DEC HL
    PUSH BC
    PUSH DE
    LDDR
    EX DE,HL
    CALL STORE_SPACE_40
    POP HL
    LD BC,$0800
    ADD HL,BC
    POP BC
    LD D,H
    LD E,L
    DEC HL
    LDDR
    RET
STORE_SPACE_40:
    LD A,[REV_40]
    ADD A,$20
    LD [HL],A
    RET
CHAR_DEL_40:
    LD HL,LINE_PAINT
    PUSH HL
    CALL CUR_ADR_40
    LD DE,$1400
    ADD HL,DE
    DEC A
    JR Z,STORE_SPACE_40
    LD D,H
    LD E,L
    PUSH BC
    PUSH HL
    INC HL
    LDIR
    EX DE,HL
    CALL STORE_SPACE_40
    POP HL
    LD BC,$0801
    ADD HL,BC
    POP BC
    LD D,H
    LD E,L
    INC HL
    LDIR
    RET
LINE_INS_40:
    LD HL,SCREEN_PAINT
    PUSH HL
    LD A,[CHAR_ROW_40]
    CP $17
    JR Z,CLEAR_LAST_ROW_40
    RET NC
    CALL CUR_ADR_40
    LD HL,$1400
    ADD HL,DE
    PUSH HL
    LD DE,$0050
    ADD HL,DE
    EX DE,HL
    LD HL,$1B80
    XOR A
    SBC HL,DE
    LD B,H
    LD C,L
    LD HL,$1B2F
    LD DE,$1B7F
    PUSH BC
    LDDR
    POP BC
    LD HL,$232F
    LD DE,$237F
    LDDR
    POP HL
    LD D,H
    LD E,L
    INC DE
    LD BC,$004F
    JR FILL_SPACES_40
CLEAR_LAST_ROW_40:
    LD HL,$1B30
    LD DE,$1B31
    LD BC,$004F
FILL_SPACES_40:
    LD A,[REV_40]
    ADD A,$20
    LD [HL],A
    LDIR
    RET
LINE_DEL_40:
    LD HL,SCREEN_PAINT
    PUSH HL
    LD A,[CHAR_ROW_40]
    CP $17
    JR Z,CLEAR_LAST_ROW_40
    RET NC
    CALL CUR_ADR_40
    LD HL,$1400
    ADD HL,DE
    PUSH HL
    LD DE,$0050
    ADD HL,DE
    EX DE,HL
    LD HL,$1B80
    XOR A
    SBC HL,DE
    LD B,H
    LD C,L
    EX DE,HL
    POP DE
    PUSH BC
    PUSH HL
    PUSH DE
    LDIR
    LD BC,$0800
    POP HL
    ADD HL,BC
    EX DE,HL
    POP HL
    ADD HL,BC
    POP BC
    LDIR
    JR CLEAR_LAST_ROW_40
;; The 40-column attr: bits 4-6 of B and C; bit 6, reverse, sets REV_40.
SET_ATTR_40:
    LD A,B
    AND $70
    LD B,A
    LD A,C
    AND $70
    LD C,A
    LD A,[ATTR_40]
    CPL
    OR B
    CPL
    OR C
    LD [ATTR_40],A
    RLA
    AND $80
    LD [REV_40],A
    RET
;; The 40-column color: B = a colour code, $20-$2F the characters', $30-$3F the background's ($D021), $40-$4F
;; the border's ($D020), or $50-$7F one of the logical colour table's; other codes do nothing.
COLOR_40:
    LD A,B
    SUB $20
    CP $30
    JR C,COLOR_KIND
    LD C,$30
    CALL LOOK_UP_COLOR
    RET C
    LD A,[HL]
    RRCA
    RRCA
    RRCA
    RRCA
    AND $0F
    ADD A,B
COLOR_KIND:
    CP $10
    JR C,CHARACTER_COLOR_40
    CP $20
    JR C,BACKGROUND_40
    AND $0F
    LD [BD_COLOR_40],A
    LD BC,$D020
    OUT [C],A
    RET
BACKGROUND_40:
    AND $0F
    LD [BG_COLOR_40],A
    LD BC,$D021
    OUT [C],A
    RET
;; The 40-column rd$color.
;; Out: A = the character colour; B = the background; C = the border; D = ATTR_40
RD_COLOR_40:
    LD A,[BG_COLOR_40]
    LD B,A
    LD A,[BD_COLOR_40]
    LD C,A
    LD A,[ATTR_40]
    LD D,A
    AND $0F
    RET
CHARACTER_COLOR_40:
    LD B,A
    LD A,[ATTR_40]
    AND $F0
    OR B
    LD [ATTR_40],A
    LD HL,[CHAR_ADR_40]
    LD DE,$0800
    ADD HL,DE
    LD [HL],A
;; Copies the cursor's row of the virtual screen to the VIC-IIe's screen, or the whole window when OFF_40 has
;; moved (SCREEN_PAINT); OLD_OFFSET of -1 first works out OFF_40 (TRK_40).
LINE_PAINT:
    LD A,[OLD_OFFSET]
    LD B,A
    OR A
    CALL M,TRK_40
    LD A,[OFF_40]
    CP B
    LD [OLD_OFFSET],A
    JR NZ,SCREEN_PAINT
    CALL CUR_ADR_40
    LD HL,$1400
    ADD HL,DE
    EX DE,HL
    LD HL,[OFF_40]
    ADD HL,DE
    PUSH HL
    LD A,[CHAR_ROW_40]
    LD L,A
    CALL ROW_40
    EX DE,HL
    POP HL
    PUSH HL
    PUSH DE
    LD A,$01
    CALL COPY_ROWS
    POP HL
    LD BC,$E400
    ADD HL,BC
    EX DE,HL
    POP HL
    LD BC,$0800
    ADD HL,BC
    LD A,$01
    JR COPY_ROWS
;; Copies the 40-column window at OFF_40 of the virtual screen and its colours to the VIC-IIe's screen and colour
;; RAM.
SCREEN_PAINT:
    LD HL,[OFF_40]
    LD A,[PAINT_SIZE]
    PUSH HL
    PUSH AF
    LD DE,$1400
    ADD HL,DE
    LD DE,$2C00
    CALL COPY_ROWS
    POP AF
    POP HL
    LD DE,$1C00
    ADD HL,DE
    LD DE,$1000
;; Copies A rows of 40 bytes from HL, a row of 80, to DE, with the MMU's preconfiguration C selected.
;; In: A = the rows; HL = the source; DE = the target
COPY_ROWS:
    LD [MMU_LCRC],A
COPY_ROW:
    LD BC,$0028
    LDIR
    PUSH DE
    LD DE,$0028
    ADD HL,DE
    POP DE
    DEC A
    JR NZ,COPY_ROW
    LD [MMU_LCRA],A
    RET
;; Sets OFF_40, the window's left column, from the cursor's: 32 columns left of it, on a multiple of 8.
TRK_40:
    LD A,[CHAR_COL_40]
    SUB $20
    JR NC,STORE_OFFSET
    XOR A
STORE_OFFSET:
    AND $F8
    LD [OFF_40],A
    RET
;; Paints the 40-column window (LINE_PAINT) and sets FLASH_POS to the cursor's place in the VIC-IIe's
;; screen, or 0 outside the window.
SET_CUR_40:
    CALL NO_FLASH
    CALL LINE_PAINT
    LD A,[OFF_40]
    LD B,A
    LD HL,[CHAR_COL_40]
    LD A,L
    SUB B
    JR C,NO_FLASH
    CP $28
    JR NC,NO_FLASH
    LD C,A
    LD B,$00
    LD L,H
    CALL ROW_40
    ADD HL,BC
    JR STORE_FLASH
NO_FLASH:
    LD HL,$0000
STORE_FLASH:
    LD [FLASH_POS],HL
    RET
;; Out: HL = the VIC-IIe's screen at row L
ROW_40:
    LD H,$00
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    LD D,H
    LD E,L
    ADD HL,HL
    ADD HL,HL
    ADD HL,DE
    LD DE,$2C00
    ADD HL,DE
    RET
;; Converts ASCII character B to the screen code that draws it in the 40-column character set.
;; Out: A = the screen code
;; C128PRG's names: ASCII$pet, and FR$ASCII$to$pet for its function number.
ASCII_TO_PET:
    LD A,B
    CP $40
    JR Z,PET_AT
    RET C
    CP $5B
    RET C
    SUB $40
    CP $20
    JR Z,PET_GRAVE
    JR C,PET_PUNCTUATION
    SUB $20
    CP $1B
    RET C
    CP $1B
    JR Z,PET_LEFT_BRACE
    CP $1C
    JR Z,PET_BAR
    CP $1D
    JR Z,PET_RIGHT_BRACE
    CP $1E
    RET NZ
    LD A,$40
    RET
PET_GRAVE:
    LD A,$7E
    RET
PET_LEFT_BRACE:
    LD A,$73
    RET
PET_BAR:
    LD A,$5D
    RET
PET_RIGHT_BRACE:
    LD A,$6B
    RET
PET_PUNCTUATION:
    CP $1C
    JR Z,PET_BACKSLASH
    CP $1F
    RET NZ
    LD A,$64
    RET
PET_BACKSLASH:
    LD A,$7F
    RET
PET_AT:
    XOR A
    RET
;; The 40-column cursor's offset in the virtual screen.
;; Out: HL = row * 80 + column; DE = row * 80, the row's start; BC = 79 - column; A = 80 - column
CUR_ADR_40:
    LD HL,[CHAR_COL_40]
    JR CUR_ADR
;; As CUR_ADR_40, for the 80-column cursor.
CUR_ADR_80:
    LD HL,[CHAR_COL]
CUR_ADR:
    LD A,$4F
    SUB L
    LD C,A
;; Out: HL = H * 80 + L; DE = H * 80; B = 0
ROW_COLUMN:
    LD B,L
    LD L,H
    LD H,$00
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    LD D,H
    LD E,L
    ADD HL,HL
    ADD HL,HL
    ADD HL,DE
    EX DE,HL
    LD L,B
    LD H,$00
    ADD HL,DE
    LD B,$00
    INC A
    RET
;; Looks up colour code B, $30 to $30 + C - 1, in the logical colour table COLOR_TBL_PTR points at.
;; Out: carry = set when out of range; HL = the table + ((B - $30) AND $0F); B = (B - $30) AND $30, the kind
LOOK_COLOR:
    LD A,B
LOOK_UP_COLOR:
    LD HL,[COLOR_TBL_PTR]
LOOK_UP:
    SUB $30
    RET C
    CP C
    CCF
    RET C
    LD B,A
    AND $0F
    LD E,A
    LD D,$00
    ADD HL,DE
    LD A,B
    AND $30
    LD B,A
    RET
;; Sounds the bell on the SID from SOUND_1, SOUND_2 and SOUND_3.
BELL:
    LD BC,$D418
    LD HL,[SOUND_1]
    OUT [C],H
    LD C,$05
    OUT [C],L
    LD HL,[SOUND_2]
    INC C
    OUT [C],H
    LD C,$01
    OUT [C],L
    LD HL,[SOUND_3]
    LD C,$04
    OUT [C],H
    OUT [C],L
    RET

;; The 8502's first code, which START copies to START_8502: selects the system map and enters the kernal's reset.
START_8502_CODE:
.cpu Mos6502
.logicalorg START_8502
    LDA #$00
    STA MMU_CR
    JMP (RESET_VECTOR_8502)
.logicalorg
.cpu Z80
START_8502_CODE_END:

;; BIOS02, the 8502's disk code while booting, which LOAD_CPM copies to BIOS02. The Z80 hands it a command in
;; VIC_CMD and the bus; it does the command through the kernal and hands the bus back.
;; C128PRG's name: bios02 (BIOS02 is where it runs).
BIOS02_CODE:
.cpu Mos6502
.logicalorg BIOS02
DMA_POINTER = $20                   ;; where the sectors go, from AT_DMA
SERIAL = $0A1C                      ;; the kernal's fast serial flag: bit 6 set when the drive is a fast one
CIA1_SDR = $DC0C                    ;; the fast serial bus's data
CIA1_ICR = $DC0D
CIA2_PRA = $DD00                    ;; bit 4: the serial bus's clock line out
CIA2_ICR = $DD0D
VIC_IRQ_FLAGS = $D019
VIC_IRQ_MASK = $D01A
IRQ_RAM_VECTOR = $0314
BRK_RAM_VECTOR = $0316
NMI_RAM_VECTOR = $0318
SETBNK = $FF68                      ;; the kernal's jump table
READSS = $FFB7
SETLFS = $FFBA
SETNAM = $FFBD
OPEN = $FFC0
CLOSE = $FFC3
CHKIN = $FFC6
CKOUT = $FFC9
CLRCH = $FFCC
BASIN = $FFCF
BSOUT = $FFD2
COMMAND_FILE = 15                   ;; the logical files and secondary addresses BIOS02 opens
DATA_FILE = 11
DATA_CHANNEL = 8
DRIVE = 8

;; Does the command in VIC_CMD with VIC_DATA cleared, then hands the bus back to the Z80.
BIOS02_ENTRY:
    LDA #$00
    STA VIC_DATA
    JSR DO_COMMAND
;; Selects the Z80's configuration and hands it the bus.
RETURN_TO_Z80:
    SEI
    LDA #$3E
    STA MMU_CR
    JMP ENABLE_Z80
;; VIC_CMD 0 sets up: the system map, the VIC-IIe's interrupts off, every RAM vector at IGNORE_INTERRUPT, and the
;; drive's channels opened (OPEN_DRIVE). 1 reads from VIC_TRK and VIC_SECT to AT_DMA: BURST_COUNT sectors in a
;; burst from a fast drive, otherwise one sector with a block read command.
DO_COMMAND:
    CLD
    LDA VIC_CMD
    BNE READ
    LDX #$00
    STX MMU_CR
    STX VIC_IRQ_MASK
    LDX #<IGNORE_INTERRUPT
    LDY #>IGNORE_INTERRUPT
    STX IRQ_RAM_VECTOR
    STY IRQ_RAM_VECTOR+1
    STX BRK_RAM_VECTOR
    STY BRK_RAM_VECTOR+1
    STX NMI_RAM_VECTOR
    STY NMI_RAM_VECTOR+1
    JMP OPEN_DRIVE
READ:
    LDA AT_DMA
    STA DMA_POINTER
    LDA AT_DMA+1
    STA DMA_POINTER+1
    LDA VIC_TRK
    STA BURST_TRACK
    JSR TO_DIGITS
    STX TRACK_TENS
    STA TRACK_ONES
    LDA VIC_SECT
    STA BURST_SECTOR_NUMBER
    JSR TO_DIGITS
    STX SECTOR_TENS
    STA SECTOR_ONES
    LDA FAST
    BNE BURST_READ
    STA MMU_CR
    LDX #DATA_FILE
    JSR CHKIN
    BCS CHANNEL_FAILED
    JSR CLRCH
    JSR SEND_BLOCK_READ
    JSR CHKIN_DATA
    LDY #$00
READ_BYTE:
    JSR BASIN
    STA (DMA_POINTER),Y
    INY
    BNE READ_BYTE
    JMP CLRCH
CHANNEL_FAILED:
    LDA #$FF
    .byte $2C                       ; BIT abs: skips the LDA
;; Returns a drive error ($0D) to the Z80; CHANNEL_FAILED returns $FF, the data channel failed.
DRIVE_ERROR:
    LDA #$0D
    STA VIC_DATA
    JMP RETURN_TO_Z80
;; Sends the burst read command, then reads each sector's status byte and its 256 bytes.
BURST_READ:
    LDA #$00
    STA MMU_CR
    LDX #COMMAND_FILE
    JSR CKOUT
    BCS DRIVE_ERROR
    LDY #BURST_COMMAND_END-BURST_COMMAND
SEND_BURST:
    LDA BURST_COMMAND-1,Y
    JSR BSOUT
    DEY
    BNE SEND_BURST
    JSR CLRCH
    BIT CIA1_ICR
    LDX BURST_COUNT
BURST_SECTOR:
    JSR GET_BURST_BYTE
    AND #$0E
    BNE DRIVE_ERROR
    LDY #$00
BURST_BYTE:
    JSR GET_BURST_BYTE
    STA (DMA_POINTER),Y
    INY
    BNE BURST_BYTE
    INC DMA_POINTER+1
    DEX
    BNE BURST_SECTOR
    LDA CIA2_PRA
    AND #$EF
    STA CIA2_PRA
    RTS
;; Returns no drive ($0F) to the Z80.
NO_DRIVE:
    LDA #$0F
    STA VIC_DATA
    JMP RETURN_TO_Z80
;; Opens the command channel to drive 8 with LOG_IN_COMMAND. A fast drive leaves FAST nonzero; otherwise the data
;; channel is opened too (OPEN_DATA) and FAST cleared.
OPEN_DRIVE:
    LDA #COMMAND_FILE
    CLC
    JSR CLOSE
    LDA #COMMAND_FILE
    STA FAST
    LDX #DRIVE
    TAY
    JSR SETLFS
    LDA #$00
    STA SERIAL
    TAX
    JSR SETBNK
    LDA #LOG_IN_COMMAND_END-LOG_IN_COMMAND
    LDX #<LOG_IN_COMMAND
    LDY #>LOG_IN_COMMAND
    JSR SETNAM
    JSR OPEN
    BCS NO_DRIVE
    JSR READSS
    ROL A
    BCS NO_DRIVE
    BIT SERIAL
    BVS OPENED
;; Opens the data channel, "#", as DATA_FILE, and clears FAST.
OPEN_DATA:
    LDA #DATA_FILE
    CLC
    JSR CLOSE
    LDA #DATA_FILE
    LDX #DRIVE
    LDY #DATA_CHANNEL
    JSR SETLFS
    LDA #$00
    STA FAST
    TAX
    JSR SETBNK
    LDA #1
    LDX #<DATA_CHANNEL_NAME
    LDY #>DATA_CHANNEL_NAME
    JSR SETNAM
    JSR OPEN
    BCS NO_DRIVE
OPENED:
    RTS
;; Sends BLOCK_READ_COMMAND on the command channel and reads the drive's status, setting VIC_DATA to a drive error
;; unless it starts with 0.
SEND_BLOCK_READ:
    JSR CHKOUT_COMMAND
    LDY #BLOCK_READ_COMMAND_END-BLOCK_READ_COMMAND
SEND_COMMAND_BYTE:
    LDA BLOCK_READ_COMMAND-1,Y
    JSR BSOUT
    DEY
    BNE SEND_COMMAND_BYTE
    JSR CLRCH
    JSR READ_STATUS
    BEQ STATUS_OK
    LDA #$0D
    STA VIC_DATA
STATUS_OK:
    JMP CLRCH
;; Reads a byte from the fast serial bus: toggles the clock line to ask for it and waits for the serial port.
;; Out: A = the byte
GET_BURST_BYTE:
    SEI
    LDA CIA2_PRA
    EOR #$10
    STA CIA2_PRA
    LDA #$08
WAIT_BYTE:
    BIT CIA1_ICR
    BEQ WAIT_BYTE
    LDA CIA1_SDR
    RTS
;; The interrupt, BRK and NMI handler while BIOS02 runs: clears the CIAs' and the VIC-IIe's interrupts and
;; returns as the kernal's handler would.
IGNORE_INTERRUPT:
    LDA CIA1_ICR
    LDA CIA2_ICR
    LDA #$0F
    STA VIC_IRQ_FLAGS
    PLA
    STA MMU_CR
    PLA
    TAY
    PLA
    TAX
    PLA
    RTI
;; Converts A, 0-99, to two ASCII digits.
;; Out: X = the tens; A = the ones
TO_DIGITS:
    CLD
    LDX #'0'
    SEC
COUNT_TENS:
    SBC #10
    BCC ONES
    INX
    BCS COUNT_TENS
ONES:
    ADC #'0'+10
    RTS
REOPEN_STATUS:
    JSR OPEN_DRIVE
;; Reads the first byte of the drive's status.
;; Out: zero = set when it is "0", no error
READ_STATUS:
    LDX #COMMAND_FILE
    JSR CHKIN
    BCS REOPEN_STATUS
    JSR BASIN
    CMP #'0'
    RTS
REOPEN_DATA:
    JSR OPEN_DATA
;; Makes the data channel the input.
CHKIN_DATA:
    LDX #DATA_FILE
    JSR CHKIN
    BCS REOPEN_DATA
    RTS
REOPEN_COMMAND:
    JSR OPEN_DRIVE
;; Makes the command channel the output.
CHKOUT_COMMAND:
    LDX #COMMAND_FILE
    JSR CKOUT
    BCS REOPEN_COMMAND
    RTS
;; The block read command, "U1:8 0 tt ss" with the track and sector in two digits each, then a return, stored backwards:
;; SEND_COMMAND_BYTE sends it from its end. Its U is also LOG_IN_COMMAND's first byte.
BLOCK_READ_COMMAND:
    .byte $0D
SECTOR_ONES:
    .byte "s"
SECTOR_TENS:
    .byte "s "
TRACK_ONES:
    .byte "t"
TRACK_TENS:
    .byte "t 0 8:1"
;; The command channel's name, "U0", $4C and 0: the 1571's burst INQUIRE STATUS with C, bit 6, set to log in the
;; disk (the 1571 User's Guide, chapter 10).
LOG_IN_COMMAND:
BLOCK_READ_COMMAND_END = LOG_IN_COMMAND + 1
    .byte "U0", $4C, 0
LOG_IN_COMMAND_END:
;; The data channel's name: any free buffer.
DATA_CHANNEL_NAME:
    .byte "#"
;; The burst read command, "U0", 0 (read), the track, the sector and the count, stored backwards: SEND_BURST sends
;; it from its end.
BURST_COMMAND:
BURST_COUNT:
    .byte 1
BURST_SECTOR_NUMBER:
    .byte 0
BURST_TRACK:
    .byte 0
    .byte 0, "0U"
BURST_COMMAND_END:
.logicalorg
.cpu Z80
BIOS02_CODE_END:

;; The interprocessor code, which START copies to common memory at ENABLE_Z80: the 8502's half, then the Z80's.
INTERPROCESSOR_CODE:
.cpu Mos6502
.logicalorg ENABLE_Z80
    SEI
    LDA #$3E
    STA MMU_CR
    LDA #$B0
    STA $D505
    NOP
.assert * = RETURN_Z80, "RETURN_Z80 follows ENABLE_Z80."
    JMP BIOS02
    NOP
.cpu Z80
.assert * = ENABLE_6502, "ENABLE_6502 follows RETURN_Z80."
    DI
    LD A,$3E
    LD [MMU_CR],A
    LD BC,$D505
    LD A,$B1
    OUT [C],A
    NOP
.assert * = RETURN_6502, "RETURN_6502 follows ENABLE_6502."
    RST $08
.logicalorg
INTERPROCESSOR_CODE_END:
    .byte $9E, $FF, $BD, $58, $6F, $CE  ; not used

;; The VDC's colours for the VIC-IIe's: entry n is the VDC's RGBI colour for VIC-IIe colour n.
;; C128PRG's name: R$color$convert$tbl.
COLOR_CONVERT_TBL:
    .byte $00, $0F, $08, $07, $0B, $04, $02, $0D, $0A, $0C, $09, $06, $01, $05, $03, $0E

;; The nine characters SET_UP_FONT installs in the VDC's ASCII set, eight rows each: \, ^, _, `, {, |, }, ~ and DEL.
ASCII_CHARACTERS:
    .byte $00, $60, $30, $18, $0C, $06, $03, $00  ; \
    .byte $18, $3C, $66, $00, $00, $00, $00, $00  ; ^
    .byte $00, $00, $00, $00, $00, $00, $7F, $00  ; _
    .byte $60, $30, $18, $00, $00, $00, $00, $00  ; `
    .byte $1C, $30, $30, $60, $30, $30, $1C, $00  ; {
    .byte $18, $18, $18, $18, $18, $18, $18, $00  ; |
    .byte $38, $0C, $0C, $06, $0C, $0C, $38, $00  ; }
    .byte $00, $1B, $2A, $66, $00, $00, $00, $00  ; ~
    .byte $00, $00, $00, $00, $00, $41, $7F, $00  ; DEL

;; The credits LINE_INS shows, decoded as UPDATE_IT does: the screens cleared, then "Von Ertwine", "Fred Bowen",
;; "Terry Ryan", a blank line, "Bil Herd", "Dave Haynie" and "Frank Palaia", each on its own line.
CREDITS:
    .byte $00, $F2, $5B, $39, $01, $4E, $65, $37, $06, $03, $1E, $07, $0B, $68, $4B, $34
    .byte $17, $01, $44, $62, $2D, $18, $12, $0B, $63, $59, $31, $17, $00, $0B, $59, $72
    .byte $2B, $18, $0F, $63, $00, $4F, $2B, $05, $4C, $68, $2D, $17, $16, $69, $49, $25
    .byte $17, $13, $45, $68, $29, $18, $17, $07, $0C, $68, $4B, $34, $13, $0F, $05, $4B
    .byte $70, $31, $0D, $0D, $08, $08, $6C, $0D

;; The MMU's registers, $D500 to $D50A, as START and LOAD_CPM load them: the configuration register and
;; preconfigurations A to D, the mode configuration register (the Z80 running, 128 mode), the RAM configuration
;; register (16K common at the top), and the zero page and stack page pointers (pages 0 and 1, bank 0), the last
;; three bytes being DIRECTORY_BLOCKS's.
MMU_TABLE:
    .byte $3F, $3F, $7F, $3E, $7E, $B0, $0B, $00
;; The directory's blocks, 0 and 1, which LOAD_CPM reads (the MMU_TABLE's last bytes).
DIRECTORY_BLOCKS:
    .byte $00, $01, $00

;; The sector skew tables for tracks of 21, 19, 18 and 17 sectors: the sector that holds each logical sector.
SKEW_TABLES:
    .byte 0, 5, 10, 15, 20, 4, 9, 14, 19, 3, 8, 13, 18, 2, 7, 12, 17, 1, 6, 11, 16  ; 21 sectors
    .byte 0, 5, 10, 15, 1, 6, 11, 16, 2, 7, 12, 17, 3, 8, 13, 18, 4, 9, 14  ; 19 sectors
    .byte 0, 5, 10, 15, 2, 7, 12, 17, 4, 9, 14, 1, 6, 11, 16, 3, 8, 13  ; 18 sectors
    .byte 0, 5, 10, 15, 3, 8, 13, 1, 6, 11, 16, 4, 9, 14, 2, 7, 12  ; 17 sectors
.assert * = $1000, "The Z80 BIOS is 4K."
