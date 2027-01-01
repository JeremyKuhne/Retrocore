; rom: $8000-$BFFF sha256=e745e34895225a6650b712c1dd0656cb0b0b15f072a8ae6d9ea8d1ac257eb3d6
; data: $8006-$806E
; data: $820B-$8214
; data: $8235-$8243
; data: $8255-$825D
; data: $8262-$8263
; data: $8292-$82BB
; data: $82C3-$82C4
; data: $83AD-$83B8
; data: $8529-$852F
; data: $8580-$85CE
; data: $85EC-$85F6
; data: $8C4B-$8C60
; data: $8C90-$8C90
; data: $8C9A-$8C9F
; data: $8CA8-$8CAD
; data: $8CB3-$8CB9
; data: $8CC8-$8CD2
; data: $8CDD-$8CDE
; data: $8CF0-$8CF6
; data: $8CFF-$8D08
; data: $8D54-$8D6F
; data: $8D7F-$8D81
; data: $8D92-$8D95
; data: $8DAE-$8DAF
; data: $8DBA-$8DBC
; data: $8EB8-$8EC1
; data: $8EFF-$8F00
; data: $90A4-$90B5
; data: $9145-$9153
; data: $91B4-$91DA
; data: $931E-$9320
; data: $935E-$9361
; data: $9462-$9481
; data: $9A79-$9A80
; data: $9B20-$9B24
; data: $9C63-$9C6A
; data: $9EBA-$9EC9
; data: $9FA6-$9FAB
; data: $9FB1-$9FB5
; data: $A0A8-$A0AD
; data: $A18F-$A199
; data: $A381-$A382
; data: $A38C-$A393
; data: $A3A1-$A3A7
; data: $A3B5-$A3B6
; data: $A3CA-$A3D1
; data: $A3E6-$A3EB
; data: $A4A9-$A4B8
; data: $A4F2-$A5A2
; data: $A609-$A60B
; data: $A673-$A67B
; data: $A737-$A73F
; data: $A7F0-$A7F4
; data: $A86F-$A879
; data: $A889-$A890
; data: $A8B9-$A8BE
; data: $A963-$A96C
; data: $A9ED-$A9F3
; data: $AA23-$AA2A
; data: $AAD1-$AADB
; data: $AAEA-$AAEA
; data: $AAF3-$AAF9
; data: $AAFE-$AB04
; data: $AB0D-$AB0E
; data: $AB7C-$AB83
; data: $AB94-$AB97
; data: $ACD8-$AD0D
; data: $ADCB-$ADCF
; data: $ADD8-$ADD9
; data: $AEA5-$AEAD
; data: $AF0B-$AF19
; data: $AF1D-$AF22
; data: $B11B-$B123
; data: $B127-$B12B
; data: $B207-$B211
; data: $B261-$B26E
; data: $B39F-$B3AE
; data: $B3B4-$B3BE
; data: $B8B0-$B8B7
; data: $B9AD-$BA21
; data: $BA2B-$BA34
; data: $BA69-$BA71
; data: $BACE-$BB1D
; data: $BB24-$BB2F
; data: $BB75-$BB82
; data: $BC2A-$BC37
; data: $BC41-$BC45
; data: $BC71-$BC77
; data: $BC80-$BC85
; data: $BC8B-$BC95
; data: $BC9A-$BCAC
; data: $BCC1-$BCCB
; data: $BFDA-$BFDB
; runs: $9321-$9361 at $0016
; runs: $9362-$962F at $0400
; runs: $9F7D-$9F9C at $0D00
; runs: $AD0E-$AD20 at $0D0A
; runs: $AD21-$AD6E at $0D00
; runs: $AD6F-$AD89 at $0D00
; runs: $AD8A-$ADA4 at $0D00
; runs: $ADA5-$ADB4 at $0D00
; runs: $ADB5-$ADC4 at $0D00
; label: $9321 TUBE_BRK_HANDLER
; label: $9334 TUBE_BRK_HANDLER_LOOP
; label: $933D TUBE_RESTART
; label: $9341 TUBE_IDLE
; label: $9346 TUBE_IDLE_OSWRCH
; label: $934C TUBE_IDLE_CALL
; label: $935B TUBE_COMMAND_JUMP
; label: $935E TUBE_LANGUAGE_ADDRESS
; label: $9362 TUBE_ENTRY_CODE
; label: $9365 TUBE_ENTRY_ESCAPE
; label: $9368 TUBE_ENTRY_TRANSFER
; label: $9376 TUBE_RELEASE
; label: $9383 TUBE_MARK_FREE
; label: $938A TUBE_CLAIM
; label: $9394 TUBE_CLAIM_TAKE
; label: $9396 TUBE_CLAIM_DONE
; label: $9397 TUBE_START_TRANSFER
; label: $93A8 TUBE_START_TRANSFER_ADDRESS
; label: $93C5 TUBE_START_TRANSFER_SYNC
; label: $93C8 TUBE_START_TRANSFER_WAIT
; label: $93D3 TUBE_EXECUTE
; label: $93DC TUBE_START_TRANSFER_FLAG
; label: $93E4 TUBE_START_TRANSFER_DONE
; label: $93E6 TUBE_START_LANGUAGE
; label: $93EE TUBE_START_LANGUAGE_BREAK
; label: $93FA TUBE_COPY_LANGUAGE
; label: $9404 TUBE_COPY_LANGUAGE_PAGE
; label: $940D TUBE_COPY_LANGUAGE_BYTE
; label: $9422 TUBE_COPY_LANGUAGE_NEXT
; label: $942D TUBE_LANGUAGE_TRANSFER
; label: $9434 TUBE_FIND_LANGUAGE_ADDRESS
; label: $9447 TUBE_FIND_LANGUAGE_ADDRESS_LOOP
; label: $945D TUBE_FIND_LANGUAGE_ADDRESS_SET
; label: $9462 TUBE_COMMANDS
; label: $947A TUBE_TRANSFER_FLAGS
; label: $9482 TUBE_OSBPUT
; label: $948F TUBE_OSBGET
; label: $9499 TUBE_OSRDCH
; label: $949C TUBE_REPLY_CARRY
; label: $94A4 TUBE_OSFIND
; label: $94B4 TUBE_OSFIND_CLOSE
; label: $94C0 TUBE_OSARGS
; label: $94C6 TUBE_OSARGS_LOOP
; label: $94D9 TUBE_OSARGS_REPLY
; label: $94E4 TUBE_READ_STRING
; label: $94E8 TUBE_READ_STRING_LOOP
; label: $94F5 TUBE_READ_STRING_DONE
; label: $94F8 TUBE_OSCLI
; label: $94FE TUBE_REPLY_DONE_SEND
; label: $9500 TUBE_REPLY
; label: $9508 TUBE_REPLY_IDLE
; label: $950B TUBE_OSFILE
; label: $950D TUBE_OSFILE_LOOP
; label: $9529 TUBE_OSFILE_REPLY
; label: $9533 TUBE_OSGBPB
; label: $9535 TUBE_OSGBPB_LOOP
; label: $9548 TUBE_OSGBPB_REPLY
; label: $9554 TUBE_OSBYTE_SHORT
; label: $955E TUBE_REPLY_X
; label: $9566 TUBE_REPLY_X_IDLE
; label: $9569 TUBE_OSBYTE_LONG
; label: $957F TUBE_OSBYTE_LONG_Y
; label: $9589 TUBE_OSWORD
; label: $958D TUBE_OSWORD_IN_LENGTH
; label: $9598 TUBE_OSWORD_IN
; label: $95A7 TUBE_OSWORD_CALL
; label: $95AE TUBE_OSWORD_OUT_LENGTH
; label: $95B9 TUBE_OSWORD_OUT
; label: $95BC TUBE_OSWORD_OUT_WAIT
; label: $95C7 TUBE_OSWORD_DONE
; label: $95CA TUBE_READ_LINE
; label: $95CC TUBE_READ_LINE_BLOCK
; label: $95E2 TUBE_READ_LINE_REPLY
; label: $95E9 TUBE_READ_LINE_SEND
; label: $95F7 TUBE_SEND_R2
; label: $9600 TUBE_SEND_R4
; label: $9609 TUBE_SEND_ESCAPE
; label: $960F TUBE_SEND_EVENT
; label: $961E TUBE_SEND_R1
; label: $9627 TUBE_READ_R2
; label: $9F7D NFS_NMI
; label: $9F83 NFS_NMI_ROM
; label: $9F88 NFS_NMI_JUMP
; label: $9F8B NFS_SET_NMI_HANDLER
; label: $9F8E NFS_SET_NMI_HANDLER_LOW
; label: $9F91 NFS_NMI_RETURN
; label: $AD0E DFS_NMI_WRITE_START
; label: $AD1C DFS_NMI_WRITE_FROM_MEMORY
; label: $AD21 DFS_NMI_TRANSFER
; label: $AD2B DFS_NMI_DATA
; label: $AD3C DFS_NMI_STORE
; label: $AD3E DFS_NMI_ADVANCE
; label: $AD3E DFS_NMI_WRITE_END
; label: $AD41 NFS_NMI_END
; label: $AD44 DFS_NMI_COUNT
; label: $AD4E DFS_NMI_RETURN
; label: $AD51 DFS_NMI_RTI
; label: $AD52 DFS_NMI_INTERRUPT
; label: $AD5C DFS_NMI_PAGE_IN
; label: $AD86 DFS_NMI_READ_MEMORY_RETURN
; label: $ADA1 DFS_NMI_WRITE_MEMORY_RETURN
; label: $ADB3 DFS_NMI_READ_TUBE_RETURN
; label: $ADC3 DFS_NMI_WRITE_TUBE_RETURN
; equate: COPYRIGHT_OFFSET
; equate: LANGUAGE_ENTRY
; equate: ROM_TYPE
; location: ADLC_CONTROL_1, ADLC_CONTROL_2, ADLC_RX_DATA, ADLC_STATUS_1
; location: ADLC_STATUS_2, ADLC_TX_CONTINUE, BRKV, ERROR_POINTER
; location: ESCAPE_FLAG, EVNTV, FDC_COMMAND, FDC_DATA
; location: FDC_PARAMETER, FDC_RESET, FDC_RESULT, FDC_STATUS
; location: FILEV, FSCV, FS_SCRATCH, FS_WORKSPACE
; location: NETV, NMI_ROUTINE, NMI_WORKSPACE, OS_A
; location: OS_X, OS_Y, ROMSEL, ROMSEL_COPY
; location: ROM_POINTER, ROM_WORKSPACE_TABLE, SCREEN_MODE, SCREEN_START
; location: STACK, STARTUP_OPTIONS, STATION_ID, SYS_VIA_ACR
; location: SYS_VIA_IER, SYS_VIA_IFR, SYS_VIA_SR, TEXT_POINTER
; location: TUBE_R1_DATA, TUBE_R1_STATUS, TUBE_R2_DATA, TUBE_R2_STATUS
; location: TUBE_R3_DATA, TUBE_R4_DATA, TUBE_R4_STATUS, TUBE_TRANSFER
; location: USERV
;; The names of the BBC Micro's DNFS 1.20, $8000-$BFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.include "../MosEquates.asm"

;; <DFS_NMI_TRANSFER_CODE> with <DFS_NMI_WRITE_PATCH>: writes from memory or Tube
DFS_NMI_VARIANT_WRITE = 0

;; the call uses the file's sequential pointer, not the one in the control block
DFS_GBPB_CURRENT_POINTER = 1

;; the call transfers bytes of an open file
DFS_GBPB_FILE_DATA = 2

;; the data goes through the Tube
ECONET_FRAME_TUBE = 2

;; data goes to the caller's memory; this bit, shifted down, is the Tube reason
DFS_GBPB_TO_MEMORY = 4

;; drive status: ready 0, the select 0 drive is ready
FDC_DRIVE_READY_0 = 4

;; <DFS_NMI_READ_MEMORY_CODE>: reads bytes into memory
DFS_NMI_VARIANT_READ_MEMORY = 6

;; OSFILE's attribute for a locked file: bit 3, not deletable
LOCKED_ATTRIBUTE = 8

;; the control block for messages to the station controlling this one
NFS_REMOTE_BLOCK = 12

;; the control block for OSWORD &14's file server command
NFS_COMMAND_BLOCK = 24

;; the last byte received for the Tube waits in <ECONET_ODD_BYTE>
ECONET_FRAME_ODD_BYTE = 32

;; the data travels in the scout's acknowledgement: a PEEK's or machine type's reply
ECONET_FRAME_REPLY = 128

;; ends a sequence in <FDC_SEQUENCES>
FDC_SEQUENCE_END = 234

;; &00-&11, where the host builds the control blocks of the parasite's calls
TUBE_BLOCK = $00

;; while a language is copied across, the address in the ROM, low byte 0
TUBE_COPY_POINTER = $00

;; the control block of the transfer being started, two bytes
TUBE_BLOCK_POINTER = $12

;; bit 7 set while nobody has claimed the Tube
TUBE_FREE = $14

;; the claim (&C0 plus the claimant's number) of whoever has the Tube
TUBE_CLAIMANT = $15

;; The BRK handler while a Tube is fitted, where BRKV points: passes the error to the parasite, then goes back to
;; waiting for the parasite.
;;
;; It sends &FF on register 4, which interrupts the parasite, empties register 2, then sends on register 2 a zero,
;; the error number and the message, ending with its zero.
;; In: ERROR_POINTER = the error number, after the BRK
;; See: <TUBE_IDLE>
TUBE_BRK_HANDLER = $16

TUBE_BRK_HANDLER_LOOP = $29

;; Empties the stack and enters <TUBE_IDLE>, with interrupts enabled.
TUBE_RESTART = $32

;; The host's idle loop: prints the characters the parasite sends on register 1 and carries out the calls it sends
;; on register 2, characters first.
;;
;; A call's command byte, which is even, picks its routine from <TUBE_COMMANDS> by changing the low byte of the
;; address in the JMP indirect at <TUBE_COMMAND_JUMP>. Each routine reads its parameters from register 2, makes the
;; call, sends the results on register 2 and jumps back here.
TUBE_IDLE = $36

TUBE_IDLE_OSWRCH = $3B

TUBE_IDLE_CALL = $41

;; The JMP indirect through <TUBE_COMMANDS>, whose low byte <TUBE_IDLE> sets to the command.
TUBE_COMMAND_JUMP = $50

;; The address in the parasite that a language is copied to and started at, four bytes: &8000, or the language's
;; relocation address. <TUBE_FIND_LANGUAGE_ADDRESS> sets it.
TUBE_LANGUAGE_ADDRESS = $53

;; bit 7 set while ESCAPE may abandon a wait on the network
NFS_ESCAPE_ENABLE = $97

;; bit 7 set: the next <RELEASE_TUBE> only clears it, keeping the Tube
ECONET_TUBE_GUARD = $98

;; the network printer: bit 0 set when VDU 3 came last, bit 7 the sequence bit
NFS_PRINT_STATE = $99

;; a pointer to the control block being transmitted or awaited, two bytes
NFS_BLOCK_POINTER = $9A

;; a pointer to the NFS's first private workspace page; its low byte varies
NFS_WORKSPACE_PAGE = $9C

;; a pointer to the NFS's second private page, which holds its receive blocks
NFS_BLOCKS_PAGE = $9E

;; the page that holds the user's receive control blocks
ECONET_RX_BLOCKS_PAGE = $9F

;; &A0-&A1, the address of the transmit control block
ECONET_TX_BLOCK = $A0

;; the ROM that held the NMI before the DFS claimed it, or &FF
NMI_PREVIOUS_OWNER = $A0

;; the 8271 command for each track of the transfer, with select 0
DFS_TRANSFER_COMMAND = $A1

;; the tries left for the current command, less one
DFS_RETRIES = $A2

;; &A2-&A5, for the Tube: the start less the end, counting up to 0
ECONET_COUNT = $A2

;; the Y offset from <ECONET_BUFFER> of the next byte, or the scout byte's offset
ECONET_INDEX = $A2

;; the bytes left: low, middle and high, the last two counting from 1
DFS_TRANSFER_COUNT = $A3

;; one more than the page crossings left before the buffer's end
ECONET_PAGES = $A3

;; &A4-&A5, the base the data is indexed from, so the end falls at an offset of 0
ECONET_BUFFER = $A4

;; the address in this machine's memory of the next byte
DFS_TRANSFER_ADDRESS = $A6

;; &A6-&A7, the control block whose buffer is being filled or sent
ECONET_BLOCK = $A6

;; *CAT: 0 when the next name goes in the right-hand column
CAT_COLUMN = $A8

;; bit 7 set when <COPY_SECTORS> must create the destination file first
COPY_CREATE_FILE = $A8

;; the receive control block service 2 is marking free
NFS_BLOCK_NUMBER = $A8

;; OSWORD &13: the handle being written, 3 down to 1
NFS_HANDLE_INDEX = $A8

;; the service call's Y while the NFS carries it out; bit 7 set stops a boot
NFS_SERVICE_Y = $A8

;; two bytes: the line number in BCD, or the offset *DUMP has reached
UTILITY_COUNTER = $A8

;; bit 7 set when the source and destination are the same drive
COPY_ONE_DRIVE = $A9

;; OSGBPB 5-8: nonzero to send the data over the Tube
NFS_GBPB_TUBE = $A9

;; the service call result: zero claims the call
NFS_SERVICE_RESULT = $A9

;; *ACCESS: &80 to lock the files, 0 to unlock them
ACCESS_LOCK = $AA

;; the length of the line *BUILD has read
BUILD_LINE_LENGTH = $AA

;; *CAT: the directory of the last file printed, 0 for the current one
CAT_LAST_DIRECTORY = $AA

;; with one drive, the disc asked for last: 0 source, &80 destination
COPY_DISC_IN_DRIVE = $AA

;; &AA-&AC, which the OSWORD calls save in the workspace and use
NFS_OSWORD_SAVED = $AA

;; OSWORD &11: the receive block the caller asked for
NFS_RECEIVE_NUMBER = $AA

;; the handle of the file *BUILD is writing
BUILD_HANDLE = $AB

;; *CAT: the catalogue offset of the file in <CAT_SORT_KEY>
CAT_CANDIDATE = $AB

;; *COPY's place in the catalogue search, kept across a copy
COPY_SEARCH_POSITION = $AB

;; &FF for *LIST, which numbers lines, or 0 for *TYPE, which does not
LIST_LINE_MASK = $AB

;; the offset of OSWORD &14's next character in its control block
NFS_OSWORD_14_INDEX = $AB

;; the OSWORD calls' pointer into the NFS's workspace
NFS_OSWORD_POINTER = $AB

;; *DUMP's index into its eight bytes, 7 down to 0, as the buffer pointer's low byte
DUMP_INDEX = $AC

;; a pointer to the utilities' buffer, the private workspace's second page
UTILITY_BUFFER = $AC

;; the logical colour, then the entry in NFS_SCREEN_STATE_OSBYTES
NFS_SCREEN_STATE_INDEX = $AD

;; the OSWORD 0 control block's maximum line length
BUILD_INPUT_MAXIMUM = $AE

;; &AE-&AF, the inline routines' pointer to the bytes after their JSR
DFS_INLINE_POINTER = $AE

;; the OSWORD 0 control block's lowest character accepted
BUILD_INPUT_LOWEST = $AF

;; the OSWORD 0 control block's highest character accepted
BUILD_INPUT_HIGHEST = $B0

;; &B0-&B1, a pointer to an OSFILE control block, or to the private workspace
DFS_BLOCK = $B0

;; <MAKE_CATALOGUE_ENTRY>: the offset of the new file's entry
NEW_ENTRY_SLOT = $B0

;; COPY_REPLY_TO_CALLER: the index of the next byte from &0F05
NFS_COPY_SOURCE = $B0

;; while a file is loaded or saved, its data's first address, four bytes
NFS_FILE_START = $B0

;; the pointer <NFS_PRINT_INLINE> walks through its text, then jumps through
NFS_INLINE_POINTER = $B0

;; COPY_REPLY_TO_CALLER: the index of the next byte at NFS_NAME_POINTER
NFS_COPY_DESTINATION = $B1

;; <FIND_OPEN_CHANNEL>: the characters left to compare
CHANNEL_SEARCH_COUNT = $B2

;; ADJUST_GBPB_FIELD: bit 7 set to subtract, clear to add
NFS_ADJUST_SIGN = $B2

;; COPY_REPLY_TO_CALLER: the bytes left to copy
NFS_COPY_COUNT = $B2

;; the number <NFS_READ_DECIMAL> is reading
NFS_NUMBER = $B2

;; <FIND_OPEN_CHANNEL>: the offset of the channel being looked at
CHANNEL_SEARCH_OFFSET = $B3

;; zero when the DFS, as it starts, runs the disc's !BOOT
DFS_BOOT_FLAG = $B3

;; A, kept while the inline routines take their return address
DFS_INLINE_A = $B3

;; the digit <NFS_READ_DECIMAL> is adding
NFS_DIGIT = $B3

;; the sequence bits a sequenced transfer leaves
NFS_SEQUENCE_RESULT = $B3

;; *RENAME: the offset of the file's entry in the catalogue
RENAME_ENTRY = $B3

;; two bytes: the caller's OSGBPB control block
DFS_GBPB_BLOCK_POINTER = $B4

;; the catalogue: the number of the first entry asked for
NFS_EXAMINE_START = $B4

;; while a file is loaded or saved, the address after its data, four bytes
NFS_FILE_END = $B4

;; <DFS_OSFIND>: the call, &40 to open for input, &80 for output, &C0 for update
OSFIND_MODE = $B4

;; <FIND_OPEN_CHANNEL>: the channel's bit in <DFS_OPEN_CHANNELS>
CHANNEL_SEARCH_BIT = $B5

;; OSFSC's X, while the reason code picks the routine
DFS_FSC_X = $B5

;; the catalogue: the number of entries asked for at a time
NFS_EXAMINE_COUNT = $B5

;; &B6-&B7, a search's place in the catalogue: CATALOGUE_NAMES + 8 + the entry
DFS_ENTRY_POINTER = $B6

;; four bytes: the sequential pointer for an OSGBPB transfer
DFS_GBPB_PTR = $B6

;; the catalogue: NFS_FS_EXAMINE_LONG or NFS_FS_EXAMINE_SHORT
NFS_EXAMINE_FORMAT = $B7

;; two bytes: the next byte of OSGBPB's data in the I/O processor
DFS_GBPB_DATA_POINTER = $B8

;; the bits <CONVERT_ACCESS> has still to convert
NFS_BIT_SOURCE = $B8

;; PRINT_DECIMAL_DIGIT's power of ten
NFS_DIVISOR = $B8

;; while a file is saved, the port its acknowledgements come back to
NFS_SAVE_PORT = $B8

;; the variant of the NMI code <SET_UP_NMI_CODE> is copying
NMI_CODE_POINTER = $B8

;; where <PUT_HELP_CHARACTER> puts the next character in the error, or 0 to print
HELP_ERROR_INDEX = $B9

;; PRINT_REPLY_LIST's column, 0-3, or negative to print one entry to a line
NFS_COLUMN = $B9

;; two bytes: the byte at PTR# in the channel's buffer
DFS_BYTE_POINTER = $BA

;; &BA-&BB, the address of the file specification being read
DFS_NAME_POINTER = $BA

;; the handle OSBGET or OSBPUT was called with
NFS_BYTE_HANDLE = $BA

;; the X and Y the current filing system call was made with, two bytes
NFS_CALL_XY = $BB

;; the offset in the command table, less one, of the command being run
COMMAND_NAME_OFFSET = $BC

;; two bytes: the address in memory of a disc transfer
DFS_IO_ADDRESS = $BC

;; &BC-&BD, the low two bytes of a file's load address
DFS_LOAD = $BC

;; A command's offset in the command tables at <DFS_COMMAND_TABLE>, less one, as <SCAN_COMMAND_TABLE> sets it.
HELP_COMMAND_OFFSET = $BC

;; the A the current filing system call was made with
NFS_CALL_A = $BD

;; &BE-&BF, the low two bytes of a file's execution address
DFS_EXEC = $BE

;; a pointer to the command or file name being sent
NFS_NAME_POINTER = $BE

;; two bytes: the bytes a disc transfer moves, low byte first
DFS_IO_LENGTH = $C0

;; &C0-&C1, the low two bytes of a file's length
DFS_LENGTH = $C0

;; the file server control block's control byte: &80 to transmit, &7F to receive
NFS_FS_BLOCK = $C0

;; the file server control block's port
NFS_FS_BLOCK_PORT = $C1

;; the top bits of the sector a disc transfer starts at
DFS_IO_SECTOR_HIGH = $C2

;; a file's catalogue byte of top bits: start sector, load, length, execution
DFS_TOP_BITS = $C2

;; the file server control block's station, then its network
NFS_FS_BLOCK_STATION = $C2

;; the low byte of that sector
DFS_IO_SECTOR = $C3

;; the low byte of a file's start sector
DFS_START_SECTOR = $C3

;; the number of sectors still to copy, two bytes
COPY_SECTORS_LEFT = $C4

;; the length's third byte, while a file is saved
DFS_LENGTH_HIGH = $C4

;; the file server control block's buffer start, four bytes
NFS_FS_BLOCK_START = $C4

;; &C5-&CB, the name read by <PARSE_NAME>, padded with spaces
DFS_NAME = $C5

;; the sector to copy from next, two bytes, the high byte 0-3
COPY_SOURCE_SECTOR = $C6

;; the sector to copy to next, two bytes, the high byte 0-3
COPY_DESTINATION_SECTOR = $C8

;; the file server control block's buffer end, four bytes
NFS_FS_BLOCK_END = $C8

;; the offset of the catalogue entry *COMPACT is moving
COMPACT_ENTRY = $CA

;; the directory letter read by <PARSE_NAME>
DFS_NAME_DIRECTORY = $CC

;; the drive being used, which a file specification can set
DFS_CURRENT_DRIVE = $CD

;; the track of the current 8271 command
DFS_TRACK = $CE

;; the sector of the current 8271 command
DFS_SECTOR = $CF

;; the file server's handle for OSBGET and OSBPUT
NFS_BYTE_MASK = $CF

;; where an OSWORD's control block is put, at the bottom of the stack page
TUBE_OSWORD_BLOCK = $0128

;; TUBE_CODE, &0400: the MOS enters here instead of a language when a Tube is fitted.
;; In: A = 1 to start a language, or 0 when there is none, zero = set when A is 0,
;;   carry = set when OSBYTE &8E (such as *BASIC) is starting it, clear at reset
;; See: <TUBE_START_LANGUAGE>
TUBE_ENTRY_CODE = $0400

;; TUBE_ESCAPE, &0403: the MOS comes here when the escape flag changes.
;; See: <TUBE_SEND_ESCAPE>
TUBE_ENTRY_ESCAPE = $0403

;; TUBE_TRANSFER, &0406: claims or releases the Tube, or starts a transfer, for a filing system or other claimant.
;;
;; - A = &C0 plus the claimant's number (0-&3F) claims the Tube: carry is set when it was free, or already this
;;   claimant's, and clear when someone else has it, when the claim should be tried again.
;; - A = &80 plus the claimant's number releases the Tube, if that claimant has it.
;; - A = 0-7 starts a transfer of that type with the parasite's memory, by the Tube's holder (<TUBE_START_TRANSFER>).
;;   The Advanced User Guide documents types 0 (read the parasite's memory through register 3), 1 (write it) and 4
;;   (start the parasite running there).
;; In: A = the call, X/Y = the transfer's control block, its four-byte address, low byte first
;; Out: carry = set when a claim succeeded
;; Uses: A, X, Y
TUBE_ENTRY_TRANSFER = $0406

;; Releases the Tube: tells the parasite, on register 4, then marks it free.
;; Out: A = &80
;; Uses: A
;; Keeps: X, Y
;; Entry: TUBE_MARK_FREE = only marks the Tube free, without telling the parasite
TUBE_RELEASE = $0414

TUBE_MARK_FREE = $0421

;; Claims the Tube, for <TUBE_ENTRY_TRANSFER>.
;; In: A = the claim, &C0 plus the claimant's number
;; Out: carry = set when it is this claimant's
;; Keeps: A, X, Y
TUBE_CLAIM = $0428

TUBE_CLAIM_TAKE = $0432

TUBE_CLAIM_DONE = $0434

;; Starts a transfer between the parasite's memory and register 3, for <TUBE_ENTRY_TRANSFER>.
;;
;; It sends on register 4 the type, the claimant and the address, high byte first, sets the Tube's flags for the
;; type from <TUBE_TRANSFER_FLAGS>, then sends one more byte on register 4 and waits for the parasite to take it.
;; Types whose flags have bit 1 set have register 3 emptied before that byte, and those that also have bit 2 set
;; have the flag of bit 3 set after it. Type 4 starts the parasite running: the Tube is released, &80 is sent on
;; register 2 and the host goes back to <TUBE_RESTART>, never returning.
;; In: A = the type, X/Y = the control block
;; Uses: A, X, Y
TUBE_START_TRANSFER = $0435

TUBE_START_TRANSFER_ADDRESS = $0446

TUBE_START_TRANSFER_SYNC = $0463

TUBE_START_TRANSFER_WAIT = $0466

;; Releases the Tube, sends &80 on register 2 and goes back to waiting for the parasite, which starts running.
TUBE_EXECUTE = $0471

TUBE_START_TRANSFER_FLAG = $047A

TUBE_START_TRANSFER_DONE = $0482

;; Starts the parasite after a reset or BREAK, or copies a language across to it, for <TUBE_ENTRY_CODE>.
;;
;; With no language, it sends &7F on register 2. After a soft BREAK it copies nothing: it releases the Tube and
;; sends &80 on register 2. Otherwise, and whenever OSBYTE &8E is starting a language, it copies the language ROM
;; (&8000-&BFFF) to the parasite, a page at a time through register 3, and starts it at its address there. Each way
;; it ends in <TUBE_IDLE>.
;; In: A = 1 for a language or 0 for none, zero = set when A is 0, carry = set for OSBYTE &8E
TUBE_START_LANGUAGE = $0484

TUBE_START_LANGUAGE_BREAK = $048C

TUBE_COPY_LANGUAGE = $0498

TUBE_COPY_LANGUAGE_PAGE = $04A2

TUBE_COPY_LANGUAGE_BYTE = $04AB

TUBE_COPY_LANGUAGE_NEXT = $04C0

;; Starts a transfer with <TUBE_LANGUAGE_ADDRESS> as its address.
;; In: A = the type
;; Uses: A, X, Y
TUBE_LANGUAGE_TRANSFER = $04CB

;; Sets <TUBE_LANGUAGE_ADDRESS> to where the selected language ROM goes in the parasite, and TUBE_COPY_POINTER's
;; high byte to &80, its start.
;;
;; That is &8000 unless bit 5 of the ROM's type says that a four-byte relocation address follows the zero that ends
;; the copyright string.
;; Uses: A, X, Y
TUBE_FIND_LANGUAGE_ADDRESS = $04D2

TUBE_FIND_LANGUAGE_ADDRESS_LOOP = $04E5

TUBE_FIND_LANGUAGE_ADDRESS_SET = $04FB

;; The routines for the parasite's calls, at &0500, indexed by the command byte it sends on register 2.
;; See: <TUBE_IDLE>
TUBE_COMMANDS = $0500

;; The Tube's flags for each transfer type, 0-7, which <TUBE_START_TRANSFER> writes to register 1's status register.
;;
;; Bit 7 set sets the flags that bits 0-6 pick, and bit 7 clear clears them. Bit 1 also has register 3 emptied
;; before the transfer starts, and bits 1 and 2 together have the flag of bit 3 set once it has.
TUBE_TRANSFER_FLAGS = $0518

;; Command &10, OSBPUT. Register 2 brings Y (the handle) and the byte; the reply is &7F.
TUBE_OSBPUT = $0520

;; Command &0E, OSBGET. Register 2 brings Y (the handle); the reply is the carry (in bit 7) and the byte.
TUBE_OSBGET = $052D

;; Command &00, OSRDCH. The reply is the carry (in bit 7, set after ESCAPE) and the character.
TUBE_OSRDCH = $0537

;; Sends the carry, in bit 7 of a byte, then A, on register 2, and goes back to <TUBE_IDLE>.
;; In: A = the result, carry = the result
TUBE_REPLY_CARRY = $053A

;; Command &12, OSFIND. Register 2 brings A. To open a file, A is followed by the name, ending in a carriage return,
;; and the reply is the handle; to close one (A = 0), it is followed by Y (the handle), and the reply is &7F.
TUBE_OSFIND = $0542

TUBE_OSFIND_CLOSE = $0552

;; Command &0C, OSARGS. Register 2 brings Y (the handle), the four bytes of the control block, last first, then A.
;; The reply is A, then the four bytes, last first.
TUBE_OSARGS = $055E

TUBE_OSARGS_LOOP = $0564

TUBE_OSARGS_REPLY = $0577

;; Reads a string from register 2 into TUBE_STRING: up to a carriage return, which is kept, or 256 bytes.
;; Out: X/Y = TUBE_STRING
;; Uses: A
TUBE_READ_STRING = $0582

TUBE_READ_STRING_LOOP = $0586

TUBE_READ_STRING_DONE = $0593

;; Command &02, OSCLI. Register 2 brings the command, ending in a carriage return; the reply is &7F.
;;
;; A command that starts the parasite running (a *RUN of a file in its memory) sends &80 instead, through a type 4
;; transfer, and does not come back here.
TUBE_OSCLI = $0596

;; Sends &7F on register 2 and goes back to <TUBE_IDLE>.
;; Entry: TUBE_REPLY = sends A instead
TUBE_REPLY_DONE_SEND = $059C

TUBE_REPLY = $059E

TUBE_REPLY_IDLE = $05A6

;; Command &14, OSFILE. Register 2 brings bytes 2-17 of the control block (its addresses), last first, the file
;; name, ending in a carriage return, then A. The reply is A, then the sixteen bytes, last first.
TUBE_OSFILE = $05A9

TUBE_OSFILE_LOOP = $05AB

TUBE_OSFILE_REPLY = $05C7

;; Command &16, OSGBPB. Register 2 brings the control block's thirteen bytes, last first, then A. The reply is the
;; thirteen bytes, last first, then the carry (in bit 7) and A.
TUBE_OSGBPB = $05D1

TUBE_OSGBPB_LOOP = $05D3

TUBE_OSGBPB_REPLY = $05E6

;; Command &04, an OSBYTE that returns only X. Register 2 brings X, then A; the reply is X.
TUBE_OSBYTE_SHORT = $05F2

;; Sends X on register 2 and goes back to <TUBE_IDLE>.
TUBE_REPLY_X = $05FC

TUBE_REPLY_X_IDLE = $0604

;; Command &06, an OSBYTE that returns carry, Y and X. Register 2 brings X, Y, then A; the reply is the carry (in bit
;; 7), Y and X. OSBYTE &9D, fast Tube BPUT, gets no reply.
TUBE_OSBYTE_LONG = $0607

TUBE_OSBYTE_LONG_Y = $061D

;; Command &08, OSWORD (any but OSWORD 0). Register 2 brings A, then the length of the control block and its bytes, last
;; first; the block is put at TUBE_OSWORD_BLOCK. After the call it brings the length of the results, and the reply
;; is that many bytes of the block, last first.
TUBE_OSWORD = $0627

TUBE_OSWORD_IN_LENGTH = $062B

TUBE_OSWORD_IN = $0636

TUBE_OSWORD_CALL = $0645

TUBE_OSWORD_OUT_LENGTH = $064C

TUBE_OSWORD_OUT = $0657

TUBE_OSWORD_OUT_WAIT = $065A

TUBE_OSWORD_DONE = $0665

;; Command &0A, OSWORD 0, reading a line. Register 2 brings the control block's five bytes, last first, which are put
;; at TUBE_BLOCK; the line is read back from TUBE_STRING, so the block's buffer is expected to be there. The reply is
;; &FF after ESCAPE, otherwise &7F and the line, ending with its carriage return.
TUBE_READ_LINE = $0668

TUBE_READ_LINE_BLOCK = $066A

TUBE_READ_LINE_REPLY = $0680

TUBE_READ_LINE_SEND = $0687

;; Sends a byte on register 2, once there is room.
;; In: A = the byte
;; Keeps: A, X, Y
TUBE_SEND_R2 = $0695

;; Sends a byte on register 4, once there is room.
;; In: A = the byte
;; Keeps: A, X, Y
TUBE_SEND_R4 = $069E

;; Passes the escape flag to the parasite: a byte on register 1 with bit 7 set and the escape flag in bit 6.
;; Uses: A
TUBE_SEND_ESCAPE = $06A7

;; The event handler while a Tube is fitted, &06AD, where EVNTV points: passes the event to the parasite, sending 0,
;; Y, X and A on register 1.
;; In: A = the event, X and Y = its parameters
;; Keeps: A, X, Y
TUBE_SEND_EVENT = $06AD

;; Sends a byte on register 1, once there is room.
;; In: A = the byte
;; Keeps: A, X, Y
TUBE_SEND_R1 = $06BC

;; Waits for a byte on register 2 and reads it.
;; Out: A = the byte, zero = set when it is 0
;; Keeps: X, Y
TUBE_READ_R2 = $06C5

;; the file names and commands the parasite sends, ending in a carriage return
TUBE_STRING = $0700

;; Inherit: <DFS_NMI_TRANSFER_CODE>
DFS_NMI_TRANSFER = $0D00

NFS_NMI = $0D00

NFS_NMI_ROM = $0D06

DFS_NMI_DATA = $0D0A

DFS_NMI_WRITE_START = $0D0A

NFS_NMI_JUMP = $0D0B

DFS_NMI_READ_TUBE_RETURN = $0D0E

DFS_NMI_WRITE_TUBE_RETURN = $0D0E

;; Installs the next NMI handler and returns from the NMI: the handler's address is stored in <NFS_NMI_JUMP>.
;;
;; The ROM that was paged in is paged back, Y and A restored, and the NMIs let through again.
;; In: A/Y = the next handler, low byte in A
;; Entry: NFS_SET_NMI_HANDLER_LOW = changes only the low byte, for a handler in the same page as the current one,
;;   NFS_NMI_RETURN = keeps the current handler
NFS_SET_NMI_HANDLER = $0D0E

NFS_SET_NMI_HANDLER_LOW = $0D11

NFS_NMI_RETURN = $0D14

DFS_NMI_READ_MEMORY_RETURN = $0D17

DFS_NMI_WRITE_MEMORY_RETURN = $0D17

DFS_NMI_WRITE_FROM_MEMORY = $0D18

DFS_NMI_STORE = $0D1B

DFS_NMI_ADVANCE = $0D1D

DFS_NMI_WRITE_END = $0D1D

;; &0D20-&0D2D, the scout this station sends, from its destination station on
ECONET_SCOUT = $0D20

NFS_NMI_END = $0D20

;; the scout's destination network
ECONET_SCOUT_NETWORK = $0D21

;; this station's number, then 0 for its network, as the scout's source
ECONET_SCOUT_SOURCE = $0D22

DFS_NMI_COUNT = $0D23

;; the scout's control byte
ECONET_SCOUT_CONTROL = $0D24

;; the scout's port
ECONET_SCOUT_PORT = $0D25

;; an immediate operation's remote address, or a broadcast's first data bytes
ECONET_SCOUT_ADDRESS = $0D26

;; PEEK's and POKE's remote end address, or a broadcast's last four data bytes
ECONET_SCOUT_END = $0D2A

DFS_NMI_RETURN = $0D2D

DFS_NMI_RTI = $0D30

DFS_NMI_INTERRUPT = $0D31

DFS_NMI_PAGE_IN = $0D3B

;; the operand SET_UP_NMI_CODE sets to this ROM's number
DFS_NMI_ROM_NUMBER = $0D3C

;; &0D3D-&0D49, the scout received, from its source station on
ECONET_RX_SCOUT = $0D3D

;; the received scout's source network
ECONET_RX_NETWORK = $0D3E

;; the received scout's control byte
ECONET_RX_CONTROL = $0D3F

;; the received scout's port
ECONET_RX_PORT = $0D40

;; the scout's further bytes: an address and end address, or broadcast data
ECONET_RX_EXTRA = $0D41

;; the exchange's flags: `ECONET_FRAME_TWO_WAY` and the others below
ECONET_FRAME = $0D4A

;; two bytes, the NMI handler <SEND_ACK> installs once its frame has ended
ECONET_AFTER_ACK = $0D4B

;; the offset in <ECONET_SCOUT> of the next byte <SEND_SCOUT> sends
ECONET_SCOUT_INDEX = $0D4F

;; the number of bytes of <ECONET_SCOUT> to send
ECONET_SCOUT_LENGTH = $0D50

;; the system VIA's shift register mode, bits 2-4 of its ACR, while the NFS uses it
ECONET_SAVED_SHIFT_MODE = $0D51

;; the control byte of the immediate operation <SERVICE_UNRECOGNISED_INTERRUPT> runs
ECONET_IRQ_OPERATION = $0D57

;; four bytes, the address a remote JSR or procedure call gave
ECONET_PROCEDURE_ADDRESS = $0D58

;; the data's Tube transfer type: 2 to read the second processor, 3 to write it
ECONET_TUBE_TYPE = $0D5C

;; the last byte of a frame received for the Tube, when it came alone
ECONET_ODD_BYTE = $0D5D

;; the offset in the first workspace page of the next byte for the printer
NFS_PRINT_INDEX = $0D61

;; bit 7 set while the transmitter is free; a caller claims it by clearing it
NFS_TRANSMIT_FREE = $0D62

;; the immediate operations this station refuses: bit n refuses operation &81+n
NFS_PROTECTION = $0D63

;; bit 7: receive into the block at &00C0; bit 6: into the private receive blocks
NFS_LISTENING = $0D64

;; <NFS_PROTECTION> as it was before a remote call changed it
NFS_SAVED_PROTECTION = $0D65

;; bit 7 set while the NFS owns the NMI
ECONET_NMI_OWNED = $0D66

;; &FF when a second processor is attached, as OSBYTE &EA reads it
NFS_TUBE_PRESENT = $0D67

;; The catalogue's first sector: the disc title's first eight characters, then each file's name and directory.
;;
;; File n's entry is at CATALOGUE_NAMES+8+8n: seven characters of name, padded with spaces, and the directory's
;; letter, whose bit 7 is set when the file is locked. There are 31 entries at most.
;; See: <CATALOGUE_INFO>
CATALOGUE_NAMES = $0E00

;; the file server's station number, then its network number
NFS_FS_STATION = $0E00

;; the file server's network
NFS_FS_NETWORK = $0E01

;; the file server's handle for the user root directory, before <NFS_CSD>, <NFS_LIB>
NFS_URD = $0E02

;; the file server's handle for the currently selected directory
NFS_CSD = $0E03

;; the file server's handle for the library
NFS_LIB = $0E04

;; the boot option the file server gave at log on, 0-3
NFS_BOOT_OPTION = $0E05

;; nonzero when *OPT 1 asks for each file's information to be shown
NFS_MESSAGES = $0E06

;; a bit for each open file, set when it may be at its end
NFS_EOF_FLAGS = $0E07

;; a bit for each open file: the sequence number of its next byte transfer
NFS_SEQUENCE_BITS = $0E08

;; the number of the last error the file server reported
NFS_LAST_ERROR = $0E09

;; the address of the text after the name of the file last run, for OSARGS 1
NFS_COMMAND_TAIL = $0E0A

;; the OSFILE control block that NFS_RUN_COMMAND loads a file with
NFS_RUN_BLOCK = $0E10

;; the file name <NFS_READ_FILE_NAME> reads, ending in a carriage return
NFS_FILE_NAME = $0E30

;; The catalogue's second sector: the rest of the title, the disc's counts and options, then each file's addresses.
;;
;; Bytes 0-3 end the title, byte 4 is the sequence number, byte 5 eight times the number of files, byte 6 the boot
;; option (bits 4-5) and the top two bits of the disc's sector count (bits 0-1), and byte 7 the count's low byte.
;; File n's entry, at CATALOGUE_INFO+8+8n, holds the low two bytes of its load address, its execution address and
;; its length, then a byte with the top bits of the start sector (0-1), load address (2-3), length (4-5) and
;; execution address (6-7), and the start sector's low byte.
;; See: <CATALOGUE_NAMES>
CATALOGUE_INFO = $0F00

;; a request to the file server: the port for the reply
NFS_REQUEST = $0F00

;; the request's function code
NFS_REQUEST_FUNCTION = $0F01

;; the user root directory's handle, or the port for a load's data
NFS_REQUEST_URD = $0F02

;; the file server's reply, over the request: its command code
NFS_REPLY_COMMAND = $0F03

;; the current directory's handle
NFS_REQUEST_CSD = $0F03

;; the catalogue's sequence number, in BCD, one more with each write
CATALOGUE_SEQUENCE = $0F04

;; the reply's return code, zero or an error number
NFS_REPLY_RESULT = $0F04

;; the library's handle
NFS_REQUEST_LIB = $0F04

;; eight times the number of files in the catalogue
CATALOGUE_SIZE = $0F05

;; the reply's data, or an error message ending with a carriage return
NFS_REPLY_DATA = $0F05

;; the function's own data
NFS_REQUEST_DATA = $0F05

;; a save request's load address, then its execution address
NFS_SAVE_LOAD = $0F05

;; the boot option (bits 4-5) and the sector count's top bits (0-1)
CATALOGUE_OPTION = $0F06

;; NFS_FS_READ_ENVIRONMENT's reply: the disc's title, 16 characters
NFS_ENVIRONMENT_TITLE = $0F06

;; the low byte of the number of sectors on the disc
CATALOGUE_SECTORS = $0F07

;; NFS_FS_INFO_DIRECTORY's reply: the directory's name, 10 characters
NFS_INFO_NAME = $0F08

;; a load reply's length, three bytes, after the load and execution addresses
NFS_LOAD_LENGTH = $0F0D

;; a save request's length, three bytes
NFS_SAVE_LENGTH = $0F0D

;; a load reply's access byte, then the date in two bytes
NFS_LOAD_ACCESS = $0F10

;; a save request's file name
NFS_SAVE_NAME = $0F10

;; NFS_FS_INFO_DIRECTORY's reply: 0 when the user owns the directory
NFS_INFO_OWNER = $0F12

;; NFS_FS_INFO_DIRECTORY's reply: the directory's cycle number
NFS_INFO_CYCLE = $0F13

;; NFS_FS_READ_ENVIRONMENT's reply: the current directory's name
NFS_ENVIRONMENT_CSD = $0F16

;; NFS_FS_READ_ENVIRONMENT's reply: the library's name
NFS_ENVIRONMENT_LIBRARY = $0F20

;; an OSBGET or OSBPUT request, and its reply: the port, or the command code,
NFS_BYTE_REQUEST = $0FDC

;; the function, or the return code,
NFS_BYTE_FUNCTION = $0FDD

;; the handle, or the byte read,
NFS_BYTE_DATA = $0FDE

;; the byte written, or the flags: bit 7 at the end, bit 6 past it
NFS_BYTE_FLAGS = $0FDF

;; where <NFS_BYTE_TRANSFER> moves a reply that holds an error
NFS_BYTE_ERROR = $0FE0

;; &1000-&103F, the name being looked for, padded with spaces, wildcards and all
DFS_PATTERN = $1000

;; the DFS's variables, page &10; the parts name the fields they use
DFS_WORKSPACE = $1000

;; a copy of <DFS_TRANSFER_COUNT> and <DFS_TRANSFER_ADDRESS> for a retry
DFS_TRANSFER_SAVE = $1040

;; The copy of the state of a file *COPY is copying, which <SWAP_COPY_STATE> exchanges with &BA-&CB.
;;
;; <COPY_COMMAND> fills it with the file's catalogue entry: its name and directory at offset 11, and the second
;; sector's eight bytes (load and execution addresses, length, the byte of top bits and the start sector) at offset 2.
;; Swapped in, these lie where <CREATE_DESTINATION_FILE> wants them: the name at &C5 and the rest at &BC.
DFS_COPY_SAVED_STATE = $1045

;; &1058-&105F, a copy of <DFS_NAME> that <FIND_NAMED_FILE> looks for
DFS_NAMED_PATTERN = $1058

;; &1060-&1067, *CAT's next file to print: its name, then its directory
CAT_SORT_KEY = $1060

;; &1060-&106C, OSGBPB's copy of its control block
DFS_GBPB_BLOCK = $1060

;; the block's file handle, and the catalogue's cycle number from OSGBPB 8
DFS_GBPB_HANDLE = $1060

;; &1060-&1071, *INFO's file information, laid out as OSFILE's block
DFS_INFO_BLOCK = $1060

;; four bytes: the address of the data in memory
DFS_GBPB_ADDRESS = $1061

;; four bytes: the number of bytes (or names) to transfer
DFS_GBPB_COUNT = $1065

;; four bytes: the sequential pointer, or for OSGBPB 8 the catalogue offset
DFS_GBPB_POINTER = $1069

;; the second processor's address for a transfer, four bytes
DFS_TUBE_ADDRESS = $1072

;; bits 16-31 of a file's load address, the transfer address's high bytes
DFS_LOAD_HIGH = $1074

;; bits 16-31 of a file's execution address
DFS_EXEC_HIGH = $1076

;; bits 16-31 of the start address of the memory *SAVE or OSFILE saves
DFS_START_HIGH = $1078

;; bits 16-31 of the end address of the memory being saved
DFS_END_HIGH = $107A

;; the sectors the current command moves, those left on its track at most
DFS_COMMAND_SECTORS = $107C

;; two bytes: the address of the caller's OSGBPB control block
DFS_GBPB_BLOCK_ADDRESS = $107D

;; the Tube transfer type for OSGBPB: 0 from the parasite, 1 to it
DFS_GBPB_TUBE_TYPE = $107F

;; the Tube transfer type of the current transfer, for restarting it on a retry
DFS_TUBE_TYPE = $1080

;; bit 7 set while OSGBPB's data goes through the Tube
DFS_GBPB_TUBE = $1081

;; the drive whose catalogue is at &0E00, &FF when there is none
DFS_CATALOGUE_DRIVE = $1082

;; the drive last selected through the drive control output port
DFS_SELECTED_DRIVE = $1083

;; bit 7 once drive 0 has been sent to track 0 since a reset, bit 6 for drive 1
DFS_DRIVES_RECALIBRATED = $1085

;; ANDed with DFS_CHANNEL_FLAGS on closing: DFS_CHANNEL_EXTENT_CHANGED to update
DFS_CLOSE_MODE = $1086

;; a bit for each open channel: bit 7 for the channel at &1120 to bit 3 for &11A0
DFS_OPEN_CHANNELS = $10C0

;; &10C0-&10FF, which the private workspace keeps with &1100-&11BF
DFS_SAVED_VARIABLES = $10C0

;; the bit of the free channel <FIND_OPEN_CHANNEL> found
DFS_FREE_CHANNEL_BIT = $10C1

;; the current channel's offset in DFS_CHANNELS, &20-&A0, or 0 for none free
DFS_CHANNEL = $10C2

;; the offset in the catalogue of the current channel's file
DFS_CHANNEL_ENTRY = $10C3

;; a count of the characters <DFS_OSFIND> copies
DFS_COPY_COUNT = $10C4

;; the low byte of the sector PTR# is in, while it is worked out
DFS_PTR_SECTOR = $10C4

;; X, kept while a channel is closed
DFS_SAVED_X = $10C5

;; bit 7 set for *OPT 1,0: no file information is shown
DFS_MESSAGES_OFF = $10C6

;; 1 after *ENABLE, until the next command
DFS_ENABLE = $10C7

;; bit 7 set while the DFS holds the NMI
DFS_NMI_CLAIMED = $10C8

;; the directory *DIR set
DFS_DEFAULT_DIRECTORY = $10C9

;; the drive *DRIVE set
DFS_DEFAULT_DRIVE = $10CA

;; the library's directory letter, set by *LIB
DFS_LIBRARY = $10CB

;; the library's drive, set by *LIB
DFS_LIBRARY_DRIVE = $10CC

;; '#', which matches any one character, or &FF for no wildcards
DFS_WILDCARD_CHARACTER = $10CD

;; '*', which matches any characters, or &FF for no wildcards
DFS_WILDCARD_STRING = $10CE

;; the page the copy buffer starts at, OSHWM
DFS_COPY_BUFFER_PAGE = $10CF

;; the copy buffer's size in pages, from OSHWM to HIMEM
DFS_COPY_BUFFER_PAGES = $10D0

;; the drive *COPY and *BACKUP copy from, and the drive *COMPACT compacts
DFS_SOURCE_DRIVE = $10D1

;; the drive *COPY and *BACKUP copy to
DFS_DESTINATION_DRIVE = $10D2

;; &FF, but 0 while the DFS holds the NMI; saved in the private workspace
DFS_VARIABLES_VALID = $10D3

;; nonzero while the transfer is to or from the second processor
DFS_TUBE_TRANSFER = $10D5

;; &FF when there is no second processor, 0 when there is
DFS_NO_TUBE = $10D6

;; two bytes: the routine OSGBPB calls for each byte or name
DFS_GBPB_ROUTINE = $10D7

;; &10D9-&10DA, the address of the command line after the name *RUN ran
DFS_COMMAND_TAIL = $10D9

;; two bytes: the address of the caller's OSFILE control block
DFS_FILE_BLOCK = $10DB

;; zero while a channel's buffer is being read or written, else &FF
DFS_BUFFER_TRANSFER = $10DD

;; the open files' variables and sector buffers, from &1100
DFS_CHANNELS = $1100

;; The language entry, which the NFS uses for its OS procedure calls.
;;
;; The ROM type has no language bit, so the MOS never enters the ROM here; the Econet code calls it with JSR when
;; another station sends immediate operation &85, an OS procedure call.
;; See: <NFS_PROCEDURE_CALL>
NFS_LANGUAGE_ENTRY = $8000

;; The service entry, which the MOS calls with each paged ROM service call.
;; See: <NFS_SERVICE>
NFS_SERVICE_ENTRY = $8003

;; The ROM type: a service entry (bit 7) and 6502 code (type 2), with no language and no relocation address.
NFS_ROM_TYPE = $8006

;; The offset of the copyright string, the zero that ends the title.
NFS_COPYRIGHT_OFFSET = $8007

;; The binary version number, &83; also the base <NFS_MATCH_COMMAND_NAME> finds the names of *NET and *ROFF from.
NFS_ROM_VERSION = $8008

;; The title, "DFS,NET", whose last three letters are the name of *NET.
NFS_ROM_TITLE = $8009

;; The name *NET is matched against, ending at the zero that ends the title.
NFS_NET_NAME = $800D

;; The copyright string, a zero then "(C)", which goes on as the name of *ROFF.
NFS_COPYRIGHT = $8010

;; The name *ROFF is matched against, ending at the first of <NFS_ERROR_OFFSETS>, a zero, which also ends the
;; copyright string.
NFS_ROFF_NAME = $8014

;; The offset in <NFS_ERRORS> of each error the NFS raises itself, by index.
;;
;; Indexes 0-7 are the low three bits of a failed control block's status, as <NFS_TRANSMIT_ERROR> takes them; 8 is
;; "No reply". The first entry, zero, also ends the copyright string and the name of *ROFF.
;; See: <NFS_ERROR_ANY>
NFS_ERROR_OFFSETS = $8018

;; The ROM header's machine type (1, 0) and NFS version (&60, &03), which a machine type operation replies with.
ECONET_MACHINE_TYPE_BYTES = $8021

;; The reply to the machine type immediate operation (&88): the machine type, 1 and 0, and the NFS's version, &60
;; and 3 (3.60, as *HELP prints it), which <RECEIVE_MACHINE_TYPE> sends.
;;
;; The last byte is also the place of an entry 0 in <NFS_DISPATCH_LOW>, which no call uses.
;; See: <ECONET_MACHINE_TYPE_BYTES>
MACHINE_TYPE_REPLY = $8021

;; The low bytes of the addresses, less one, of the routines <NFS_DISPATCH> enters: entries 1-37.
;;
;; The entries are listed in `NFS_DISPATCH_ENTRIES`: the service calls, the OS procedure calls, the filing system
;; control calls, the command codes of the file server's replies to a command line, and OSBYTE &32-&35. The last
;; entry is also the place of an entry 0 in <NFS_DISPATCH_HIGH>.
;; See: <NFS_DISPATCH>, <NFS_DISPATCH_HIGH>
NFS_DISPATCH_LOW = $8025

;; The high bytes of the addresses, less one, of the routines <NFS_DISPATCH> enters.
;; See: <NFS_DISPATCH_LOW>
NFS_DISPATCH_HIGH = $804A

;; Service 7, an unrecognised OSBYTE: carries out OSBYTE &32-&35, the NFS's own.
;;
;; The call's number is in OS_A; carry is clear, as the service dispatch leaves it, so the SBC takes &32 off.
;; In: Y = the OSBYTE's Y, as the service call gives it
;; Out: NFS_SERVICE_RESULT = 0 when the call is the NFS's
;; See: <NFS_DISPATCH>
NFS_SERVICE_UNRECOGNISED_OSBYTE = $806F

I_AM_COMMAND_SKIP = $8081

;; *I AM: logs on to the file server, after taking the file server's number from the command if it gives one.
;;
;; A number before the user name, "station" or "network.station", chooses the file server (a station of 0 leaves
;; it as it was). The whole command line goes to the file server; if it holds a colon, the last colon and what
;; follows are replaced by a password, typed after the colon is printed and read without being echoed. The
;; command table in NetCommands.asm enters here, with the command after the name.
;; In: Y = the offset of the text after the command's name at (NFS_CALL_XY), NFS_NAME_POINTER = the command line
;; Uses: A, X, Y, NFS_FS_STATION, NFS_FS_NETWORK, NFS_REQUEST
;; Errors: "Escape" while the password is typed, and those of <FS_COMMAND>
;; See: <FILE_SERVER_COMMAND>
I_AM_COMMAND = $8082

I_AM_COMMAND_STATION = $8098

I_AM_COMMAND_LINE = $809D

I_AM_COMMAND_FIND_COLON = $80A0

I_AM_COMMAND_PASSWORD = $80AD

;; Sends a * command to the file server as a command line, and acts on the command code of its reply.
;;
;; The command table in NetCommands.asm enters here for *I., and for any command it does not know. A reply whose
;; command code is zero has nothing more to do; codes 1-9 are dispatched to entries 25-33 of <NFS_DISPATCH_LOW>,
;; with Y = the reply's first byte of data.
;; In: NFS_NAME_POINTER = the command line
;; Uses: A, X, Y, NFS_REQUEST
;; Errors: those of <FS_COMMAND>
FILE_SERVER_COMMAND = $80C1

FILE_SERVER_COMMAND_SEND = $80C5

;; The NFS's filing system control call, through FSCV: carries out FSCV 0-7, returning what each call's routine does.
;; In: A = the call, X, Y = its parameters
;; See: <NFS_DISPATCH>
NFS_FSC = $80D4

;; The language entry's routine: carries out an OS procedure call that another station sent.
;; In: X = the procedure, 0-4
;; See: <NFS_LANGUAGE_ENTRY>, <NFS_DISPATCH>
NFS_PROCEDURE_CALL = $80E1

NFS_PROCEDURE_CALL_CHECK = $80E3

;; Enters the routine of an entry in <NFS_DISPATCH_LOW>, through an RTS.
;;
;; The entry is the call's number plus one more than Y: each kind of call passes the entry for call 0, less one.
;; In: X = the call's number, Y = the entry for call 0 less one, A = what the routine takes in Y
;; Out: (to the routine) Y = A, X = the low byte of NFS_CALL_XY
;; Uses: A, X, Y
NFS_DISPATCH = $80E7

;; Returns, doing nothing: the routine of the calls the NFS ignores.
NFS_NO_OPERATION = $80F6

;; The service call handler: offers each call to the DFS and the NFS, and carries out the NFS's.
;;
;; Bit 7 of the start-up options (the keyboard links) decides which of the two filing systems sees a call first: set,
;; the DFS, <DFS_SERVICE_ENTRY>, is called before the NFS; clear, after it. The DFS gets the call with A = 0 if the NFS
;; claimed it.
;;
;; At service 1, the first at a reset, the NFS checks the ADLC's status registers: when either has a bit set that it
;; should not, no Econet interface is fitted, and the NFS sets bit 7 of its byte in ROM_WORKSPACE_TABLE. From then
;; on it ignores every call but the Tube's, &FE and &FF:
;;
;; - &FE, Tube post initialisation: with a Tube, explodes the font and prints the second processor's start-up
;;   message, which arrives through register 1 and ends in a zero.
;; - &FF, Tube main initialisation: starts the Tube host code (<START_TUBE>).
;;
;; Services 0-&0C, and &12 for filing system 5, go to their routines in <NFS_DISPATCH_LOW> with NFS_SERVICE_Y and
;; NFS_SERVICE_RESULT set; a routine claims the call by clearing NFS_SERVICE_RESULT. The two are kept on the stack
;; meanwhile, since the routines issue service calls of their own.
;; In: A = the service, X = this ROM's number, Y = the service's parameter
;; Out: A = 0 if the call was claimed, X = this ROM's number, Y = the service's result
;; See: `NFS_DISPATCH_ENTRIES`
NFS_SERVICE = $80F7

NFS_SERVICE_NET = $8100

NFS_SERVICE_NO_ADLC = $8113

NFS_SERVICE_CHECK_ENABLED = $811A

NFS_SERVICE_TUBE = $8123

NFS_SERVICE_TUBE_MESSAGE = $8134

;; Service &FF, Tube main initialisation: copies the Tube host code to RAM and points BRKV and EVNTV at it.
;;
;; Pages four to six are copied whole from the ROM, so the 50 bytes of NFS code after the Tube host code are copied
;; along with it, harmlessly. The code for zero page is copied to &0016-&0076, which takes in the first 32 bytes of
;; page four's code too. The service is then claimed.
;; Uses: A, X, Y, BRKV, EVNTV
;; See: <TUBE_BRK_HANDLER>, <TUBE_ENTRY_CODE>
START_TUBE = $8144

START_TUBE_COPY_PAGES = $815F

START_TUBE_COPY_ZERO_PAGE = $8179

NFS_SERVICE_CLAIM = $8181

NFS_SERVICE_NUMBERED = $8183

NFS_SERVICE_CHECK = $818F

NFS_SERVICE_PASS = $8191

NFS_SERVICE_CALL = $8193

NFS_SERVICE_EXIT = $81AF

;; Service 4, an unrecognised command: carries out *ROFF and *NET.
;; In: Y = the offset of the command at (TEXT_POINTER)
;; Out: NFS_SERVICE_RESULT = 0 if it was one of them; Y = as on entry for any other command, while a command it
;;   carries out may change it
;; See: <ROFF_COMMAND>, <NFS_COMMAND>
NFS_SERVICE_UNRECOGNISED_COMMAND = $81B5

;; *ROFF, and OSBYTE &35: ends the control another station has over this one through *REMOTE.
;;
;; If the NFS is under *REMOTE control, this re-enables the keyboard, tells the controlling station
;; (<SEND_REMOTE_MESSAGE> with A = &0A) and stops the Econet intercepting OS calls and OSWRCH. The call is claimed
;; either way.
;; Uses: A, X, Y
;; See: <PROCEDURE_START_REMOTE>
ROFF_COMMAND = $81BC

;; Sets or clears the Econet's interception of OS calls and OSWRCH (OSBYTE &CE and &D0), and claims the call.
;;
;; OSBYTE leaves A as it was and returns with carry set, so the ADC adds two: the loop writes OSBYTE &CE, then &D0,
;; leaving OSRDCH's interception (&CF) alone. NFS_BLOCKS_PAGE's low byte, normally 0, holds X meanwhile.
;; In: X = NFS_INTERCEPT to intercept, or 0 to stop
;; Out: NFS_SERVICE_RESULT = 0
;; Uses: A, X, Y
NFS_SET_INTERCEPTION = $81D2

NFS_SET_INTERCEPTION_LOOP = $81D6

NFS_SET_INTERCEPTION_DONE = $81E3

NFS_SERVICE_DONE = $81E9

NFS_SERVICE_TRY_NET = $81EA

;; *NET, and service &12 for filing system 5: selects the NFS as the filing system.
;;
;; It tells the current filing system that a new one is taking over, issues services &0F and &0A, restores
;; NFS_FS_STATION from the private workspace, and goes on to set the vectors (<NFS_SET_VECTORS>). Bit 7 of
;; NFS_SERVICE_Y is set first, so that there is no boot.
;; Uses: A, X, Y
NFS_COMMAND = $81F1

NFS_COMMAND_RESTORE = $81FC

;; Service 9, *HELP: prints the NFS's version, leaving the call for the other ROMs.
;; Out: Y = NFS_SERVICE_Y
;; Uses: A
NFS_SERVICE_HELP = $8208

;; Leaves a service call unclaimed, with Y as the service gave it.
;; Out: Y = NFS_SERVICE_Y
NFS_SERVICE_NOT_CLAIMED = $8215

;; Tells the current filing system that a new one is about to take over: FSCV 6.
;; Uses: A, X, Y
ANNOUNCE_NEW_FILING_SYSTEM = $8218

;; Service 3, auto-boot: starts the NFS at BREAK unless a key other than N is held down.
;;
;; The current filing system is told first that a new one is taking over. With N held, OSBYTE &78 records N as the
;; first key held and no key as the last one pressed. Starting prints "Econet Station n" and, when the network has
;; no clock, " No Clock", then sets the vectors and, if Y was zero, boots.
;; In: Y = 0 to boot
;; See: <NFS_SET_VECTORS>
NFS_SERVICE_AUTO_BOOT = $821D

NFS_START = $8232

NFS_START_NEW_LINES = $825F

;; Points the filing system vectors and NETV at the NFS, claims the call, and boots if NFS_SERVICE_Y is zero.
;;
;; FILEV-FSCV get their extended vector entries, with the NFS's routines in their extended vectors.
;; In: NFS_SERVICE_Y = 0 to boot
;; Out: NFS_SERVICE_RESULT = 0
;; Uses: A, X, Y, FILEV..FSCV+1, NETV, ROM_POINTER
NFS_SET_VECTORS = $8264

NFS_SET_VECTORS_LOOP = $8266

;; Issues services &0F (vectors claimed) and &0A (claim the static workspace), then boots if NFS_SERVICE_Y is zero.
;;
;; The boot logs on as the user BOOT, through the command "I .BOOT", which is *I AM abbreviated.
;; In: NFS_SERVICE_Y = 0 to boot
;; Uses: A, X, Y
NFS_CLAIM_AND_BOOT = $827B

NFS_BOOT = $828B

;; The command that boots the NFS: *I AM BOOT, abbreviated.
NFS_BOOT_COMMAND = $8292

;; The values for FILEV-FSCV: their extended vector entries.
NFS_VECTOR_VALUES = $829A

;; The NFS's routines for the extended vectors of FILEV-FSCV, in the extended vectors' layout.
;;
;; <NFS_SET_EXTENDED_VECTORS> copies each address and writes the ROM's number over the third byte, so those bytes
;; ("J", "D", "W", "B", "A" and "R") are never used. The last entry's third byte is the first of the code that
;; follows.
NFS_VECTOR_HANDLERS = $82A8

NFS_VECTOR_VALUES_END = $82A8

;; Service 1, absolute workspace claim: claims pages &0E and &0F.
;; In: Y = the top page claimed so far
;; Out: Y = &10 or more
NFS_SERVICE_ABSOLUTE_WORKSPACE = $82BC

NFS_ABSOLUTE_WORKSPACE_DONE = $82C2

;; The NFS's routine for NETV's extended vector.
NFS_NETV_HANDLER = $82C3

;; Service 2, private workspace claim: claims two pages and, after a power-on or hard reset, sets up the NFS's state.
;;
;; The two pages become NFS_WORKSPACE_PAGE and NFS_BLOCKS_PAGE. The *REMOTE state is cleared, and the transmitter
;; marked busy until the Econet starts. Unless the reset was a soft BREAK, the file server becomes station &FE on
;; network 0, the protection, boot option and *OPT 1 setting are cleared, receive block 0's station becomes &EB on
;; network 0, and every receive control block is marked free. Then the station's number is read, the Econet is
;; started (<ECONET_INITIALISE>), reception into the private page's blocks is enabled, and NETV is pointed at the NFS.
;; In: Y = the first page available
;; Out: Y = the page after the NFS's
;; Uses: A, X
NFS_SERVICE_PRIVATE_WORKSPACE = $82C5

NFS_SERVICE_PRIVATE_WORKSPACE_FREE = $8307

NFS_SERVICE_PRIVATE_WORKSPACE_STATION = $8316

;; Points NETV at its extended vector entry, and the extended vector at the NFS's routine.
;;
;; Only NETV's low byte is written: the MOS's default for it is in page &FF already.
;; Out: Y = the page after the NFS's private workspace
;; Uses: A, X, ROM_POINTER
NFS_SET_NETV = $8325

;; Copies routines from <NFS_VECTOR_HANDLERS> or <NFS_NETV_HANDLER> to extended vectors, with this ROM's number.
;; In: X = the number of vectors, Y = the first one's offset, ROM_POINTER = the extended vectors' address
;; Out: X = 0, Y = the page after the NFS's private workspace
;; Uses: A
NFS_SET_EXTENDED_VECTORS = $8339

;; FSCV 6, a new filing system is about to take over: keeps NFS_FS_STATION in the private workspace, and closes the
;; *SPOOL and *EXEC files.
;; Uses: A, X, Y
NFS_FSC_NEW_FILING_SYSTEM = $8351

NFS_FSC_NEW_FILING_SYSTEM_LOOP = $8353

;; Matches the command at (TEXT_POINTER),NFS_SERVICE_Y with a name in the ROM's header, ignoring case.
;;
;; A full stop ends an abbreviation. The command matches only when nothing but spaces follows it.
;; In: X = the name's offset from <NFS_ROM_VERSION>, NFS_SERVICE_Y = the command's offset
;; Out: zero = set for a match, Y = the offset after it
;; Uses: A, X
NFS_MATCH_COMMAND_NAME = $8362

NFS_MATCH_COMMAND_NAME_LOOP = $8364

NFS_MATCH_COMMAND_NAME_END = $8377

NFS_SKIP_SPACES_NEXT = $837D

;; Skips spaces at (TEXT_POINTER),Y, and says whether the line ends there.
;; In: Y = the offset
;; Out: Y = the offset of the first character that is not a space, zero = set if it is a carriage return
;; Uses: A
NFS_SKIP_SPACES = $837E

;; Sets up NFS_FS_BLOCK to receive the file server's reply into NFS_REPLY_COMMAND, on port &90.
;; Out: Y = &FF
;; Uses: A
SET_UP_REPLY_BLOCK = $8387

;; Sets up NFS_FS_BLOCK to receive from the file server into NFS_REPLY_COMMAND on a port.
;; In: A = the port
;; Out: Y = &FF
SET_UP_RECEIVE_BLOCK = $8389

;; Copies <FS_CONTROL_BLOCK_TEMPLATE> to NFS_FS_BLOCK, with the file server's station and network.
;; Out: Y = &FF
;; Keeps: A, X
SET_UP_FS_CONTROL_BLOCK = $8395

SET_UP_FS_CONTROL_BLOCK_LOOP = $8398

SET_UP_FS_CONTROL_BLOCK_NEXT = $83A8

;; A control block that sends NFS_REQUEST to the file server's command port.
;;
;; The station and network are filled in from NFS_FS_STATION, and the end's low byte from the request's length.
;; The buffer addresses are 32 bits, &FFFF in the top half for the I/O processor.
;; See: <SET_UP_FS_CONTROL_BLOCK>
FS_CONTROL_BLOCK_TEMPLATE = $83AD

;; The rest of <FS_CONTROL_BLOCK_TEMPLATE>: the start's top half, then the end.
;;
;; Its first byte, &FF, is also what other parts BIT to set overflow.
FS_CONTROL_BLOCK_TEMPLATE_HIGH = $83B3

;; Sends a request whose reply waits on the handle's sequence bit, and checks the reply.
;; In: A = the file server's handle, X = the length of the data, Y = the function, NFS_REQUEST_DATA = the data
;; Out: NFS_SEQUENCE_RESULT = the new sequence bits, X = 0
;; Uses: A, Y, NFS_FS_BLOCK
;; Errors: those of <FS_COMMAND>
;; See: <SEND_SEQUENCED_BLOCK>
FS_COMMAND_SEQUENCED = $83B9

FS_CONTROL_BLOCK_TEMPLATE_END = $83B9

;; Sends a request to the file server with NFS_REQUEST_URD as the caller set it, and checks the reply.
;; In: X = the length of the data, Y = the function, NFS_REQUEST_URD = the port for the data
;; Out: Y = 1, X = 0
;; Uses: A, NFS_FS_BLOCK
;; Errors: those of <FS_COMMAND>
FS_COMMAND_WITH_PORT = $83BD

;; *BYE: closes the *SPOOL and *EXEC files and logs off.
;; Errors: those of <FS_COMMAND>
BYE_COMMAND = $83C0

;; Sends a request to the file server and waits for its reply, raising the error it holds if there is one.
;;
;; The request at NFS_REQUEST is the reply port, the function, the handles of the user root, current and library
;; directories, then X bytes of data. The reply comes to NFS_REPLY_COMMAND: its command code, its return code, then its
;; data. A return code other than zero is raised as an error with the reply's message (see <FS_ERROR>).
;; In: X = the length of the data, Y = the function, NFS_REQUEST_DATA = the data
;; Out: Y = 1, X = 0
;; Uses: A, NFS_FS_BLOCK, NFS_BLOCK_POINTER
;; Errors: the file server's, those of <TRANSMIT>, and "No reply" (&A5)
FS_COMMAND = $83C7

;; Sends a request to the file server as <FS_COMMAND> does, returning a "Not found" error if overflow is set.
;; In: X = the length of the data, Y = the function, overflow = set to return error &D6 (Not found) rather than raise
;; Out: carry = set if the file was not found, Y = 1
;; Uses: A, X, NFS_FS_BLOCK, NFS_BLOCK_POINTER
FS_COMMAND_IF_FOUND = $83C8

FS_COMMAND_CLEAR_CARRY = $83CE

FS_COMMAND_FUNCTION = $83CF

FS_COMMAND_COPY_HANDLES = $83D4

;; Sends the request at NFS_REQUEST, whose function and handles are set, and waits for the reply.
;; In: X = the length of the data, carry = set for a sequenced request (with its handle on the stack),
;;   overflow = as for <FS_COMMAND_IF_FOUND>
;; Inherit: <FS_COMMAND_IF_FOUND> Out
;; Uses: A, X, Y, NFS_FS_BLOCK, NFS_BLOCK_POINTER
FS_SEND_REQUEST = $83DD

;; Waits for the file server's reply on port &90, and checks it as <FS_COMMAND> does.
;; In: overflow = as for <FS_COMMAND_IF_FOUND>, carry = clear
;; Inherit: <FS_COMMAND_IF_FOUND> Out
;; Uses: A, X, Y, NFS_FS_BLOCK
FS_AWAIT_REPLY = $83F3

FS_CHECK_REPLY = $83FB

FS_CHECK_REPLY_ERROR = $8405

FS_CHECK_REPLY_DONE = $8407

FS_SEND_SEQUENCED = $8408

;; The NFS's OSBPUT, through BPUTV: writes a byte to an open file.
;; In: A = the byte, Y = the handle
;; Keeps: A, X, Y
;; Errors: the file server's, those of <TRANSMIT>, and "No reply" (&A5)
NFS_OSBPUT = $8413

;; Reads or writes a byte of an open file, through the file server's function 8 or 9.
;;
;; The request and its reply are at NFS_BYTE_REQUEST, with the handle converted to the file server's, and the reply
;; waits on the handle's sequence bit. On an error, the reply is moved up to NFS_BYTE_ERROR, and the *SPOOL or
;; *EXEC file is closed if it is the file in question, before the error is raised.
;; In: A = the byte to write, Y = the handle, carry = set to read
;; Out: NFS_BYTE_REQUEST = the reply
;; Keeps: A, X, Y
;; Errors: the file server's, those of <TRANSMIT>, and "No reply" (&A5)
NFS_BYTE_TRANSFER = $8414

NFS_BYTE_TRANSFER_FUNCTION = $8441

NFS_BYTE_TRANSFER_MOVE_ERROR = $8452

NFS_BYTE_TRANSFER_CLOSE = $846D

NFS_BYTE_TRANSFER_ERROR = $8473

;; Raises the error a file server's reply holds.
;;
;; The reply's command code, zero, becomes the BRK; its return code the error number, raised to &A8 if lower (and
;; kept in NFS_LAST_ERROR); and its message, ending in a carriage return, the error message. The reply is copied
;; to the stack page, with a zero for the carriage return, and run there.
;; In: X = the return code, NFS_FS_BLOCK_START = the reply's address
;; See: <NFS_RAISE_ERROR_IN_STACK>
FS_ERROR = $847A

FS_ERROR_COPY = $8487

FS_ERROR_COPY_LOOP = $8489

NFS_BYTE_TRANSFER_DONE = $8498

NFS_CHECK_ESCAPE_DONE = $84A0

;; Raises "Escape" if an ESCAPE condition is pending while NFS_ESCAPE_ENABLE allows it, acknowledging it first.
;; Uses: A
;; Errors: "Escape" (&11)
NFS_CHECK_ESCAPE = $84A1

;; OS procedure 1: brings this station under the control of the station that sent the call, as *REMOTE asks.
;;
;; If it is under control already, it only restores the protection. Otherwise it records the controller in
;; receive block 1, has the Econet intercept OS calls and OSWRCH, calls <BUILD_REMOTE_BLOCK>, disables the keyboard, and
;; stops the current program with error 0 (<PROCEDURE_ABANDON>).
;; Uses: A, X, Y
PROCEDURE_START_REMOTE = $84AF

PROCEDURE_IGNORE = $84B5

START_REMOTE = $84B8

;; OS procedure 3: restores the protection and raises error 0, with no message, to stop the current program.
PROCEDURE_ABANDON = $84DD

PROCEDURE_ABANDON_LOOP = $84E4

;; Raises the error that has been built in the stack page, by running its BRK.
NFS_RAISE_ERROR_IN_STACK = $84EA

;; OS procedure 4: a key from another station, which starts *REMOTE control if there is none, and is typed if it
;; comes from the controlling station.
;; Uses: A, X, Y
PROCEDURE_REMOTE_KEY = $84ED

;; OS procedure 0: puts the character that came with the call into the keyboard buffer, as if it were typed.
;; Uses: A, X, Y
PROCEDURE_INSERT_KEY = $84FD

;; Raises "No reply" (&A5).
NFS_RAISE_NO_REPLY = $850C

;; Raises the error for a control block that failed, from the low three bits of its status.
;; In: X = 0, NFS_BLOCK_POINTER = the control block
NFS_TRANSMIT_ERROR = $8510

;; Raises one of the NFS's errors, by the low three bits of A.
;; In: A = the index, in bits 0-2
;; See: <NFS_ERROR_OFFSETS>
NFS_ERROR = $8512

;; Raises one of the NFS's errors, copying it from <NFS_ERRORS> to the stack page with a BRK before it.
;; In: A = the index, 0-8
NFS_ERROR_ANY = $8514

NFS_ERROR_COPY = $851D

;; The command that closes the *SPOOL file.
NFS_SPOOL_CLOSE_COMMAND = $8529

;; The command that closes the *EXEC file.
NFS_EXEC_CLOSE_COMMAND = $852D

;; Waits for a reception into the control block at NFS_BLOCK_POINTER, raising "No reply" if none comes in time.
;;
;; The block's control byte gets bit 7 set on reception. While a block in zero page is awaited, bit 7 of
;; NFS_LISTENING is set, so that the Econet receives into it. The wait counts down a three-byte count on the stack,
;; &2A times 65536 polls.
;; Out: Y = 0, zero = clear
;; Uses: A, X
;; Errors: "No reply" (&A5)
AWAIT_RECEPTION = $8530

AWAIT_RECEPTION_START = $8540

AWAIT_RECEPTION_LOOP = $8546

AWAIT_RECEPTION_DONE = $8559

;; The NFS's OSBGET, through BGETV: reads a byte from an open file.
;;
;; The file's bit in NFS_EOF_FLAGS is set when the byte read is the last, and cleared otherwise.
;; In: Y = the handle
;; Out: A = the byte, or &FE past the end, carry = set past the end
;; Keeps: X, Y
;; Errors: the file server's, those of <TRANSMIT>, and "No reply" (&A5)
NFS_OSBGET = $8563

NFS_OSBGET_SET_EOF = $8579

NFS_OSBGET_DONE = $857F

LINE_JAMMED_MESSAGE = $8580

;; The errors the NFS raises itself, each its number, message and a zero.
;; See: <NFS_ERROR_OFFSETS>
NFS_ERRORS = $8580

NFS_ERROR_MESSAGE = $858D

NOT_LISTENING_MESSAGE = $8598

NO_CLOCK_MESSAGE = $85A7

ESCAPE_MESSAGE = $85B1

BAD_OPTION_MESSAGE = $85B9

NO_REPLY_MESSAGE = $85C5

;; Converts an OSFILE control block's attributes to the file server's access byte.
;;
;; Attribute bits 0-5 (read, write, execute and locked for the owner, read and write for others) become access bits
;; 2, 3, 7, 4, 0 and 1.
;; In: NFS_CALL_XY = the control block
;; Out: A = the access byte
;; Uses: X, Y, NFS_BIT_SOURCE
ATTRIBUTES_TO_ACCESS = $85CF

;; Converts the file server's access byte to OSFILE attributes.
;;
;; Access bits 0-4 become attribute bits 4 and 6 (others may read and execute), 5 (others may write), 0 and 2 (the
;; owner may read and execute), 1 (the owner may write), and 3 and 7 (locked).
;; In: A = the access byte
;; Out: A = the attributes
;; Uses: X, NFS_BIT_SOURCE
ACCESS_TO_ATTRIBUTES = $85D9

CONVERT_ACCESS = $85DD

CONVERT_ACCESS_LOOP = $85E1

CONVERT_ACCESS_NEXT = $85E9

;; The bits <CONVERT_ACCESS> sets for each bit of an access byte, then for each bit of OSFILE's attributes.
NFS_ACCESS_BITS = $85EC

NFS_ACCESS_FROM_ATTRIBUTES = $85F1

;; Transmits NFS_FS_BLOCK, the control block at &00C0, as <TRANSMIT> does.
;; Uses: A, X, Y, NFS_BLOCK_POINTER
;; Errors: those of <TRANSMIT>
TRANSMIT_FS_BLOCK = $85F7

;; Transmits the control block at NFS_BLOCK_POINTER, trying again after a pause when it fails.
;;
;; It waits for the transmitter to be free and claims it, has the Econet transmit the block (<ECONET_TRANSMIT>), and
;; waits for the block's status to lose bit 7. A status with bit 6 clear is success. "Line Jammed" is raised at once;
;; other failures are tried up to 255 more times, each after a pause that depends on the control byte, with ESCAPE
;; checked, before the error the status gives is raised.
;; Out: X = 0
;; Uses: A, Y, NMI_WORKSPACE..NMI_WORKSPACE+1
;; Errors: "Line Jammed" (&A0), "Net Error" (&A1), "Not listening" (&A2), "No Clock" (&A3), "Escape" (&11),
;;   "Bad Option" (&CB)
TRANSMIT = $85FF

TRANSMIT_TRY = $860A

TRANSMIT_WAIT_FREE = $860D

TRANSMIT_WAIT_DONE = $861D

TRANSMIT_PAUSE = $8637

TRANSMIT_FAILED = $863F

TRANSMIT_DONE = $8643

;; Keeps the registers of a command or filing system call that has a command line or file name, in TEXT_POINTER
;; too.
;; In: A, X, Y = the call's registers
;; Out: TEXT_POINTER, NFS_CALL_XY, NFS_NAME_POINTER = X and Y, NFS_CALL_A = A
;; Keeps: A, X, Y
SAVE_COMMAND_REGISTERS = $8649

;; Keeps a filing system call's registers, and stops ESCAPE interrupting.
;; In: A, X, Y = the call's registers
;; Out: NFS_CALL_XY, NFS_NAME_POINTER = X and Y, NFS_CALL_A = A
;; Keeps: A, X, Y
SAVE_CALL_REGISTERS = $864D

;; Clears bit 7 of NFS_ESCAPE_ENABLE, so that ESCAPE does not interrupt waits on the network.
;; Keeps: A, X, Y, carry
DISALLOW_ESCAPE = $8657

;; Prints the text that follows the JSR to it, through OSASCI, and goes on at the first byte with bit 7 set.
;;
;; That byte, the end of the text, is the next instruction's opcode.
;; Out: Y = 0, A = the byte that ended the text
;; Uses: NFS_INLINE_POINTER
;; Keeps: X
NFS_PRINT_INLINE = $865C

NFS_PRINT_INLINE_NEXT = $8664

NFS_PRINT_INLINE_CHARACTER = $866A

NFS_PRINT_INLINE_DONE = $8674

;; Reads a decimal number at (NFS_CALL_XY),Y, up to a full stop or a character below it.
;;
;; Any character above the full stop counts as a digit, by its low four bits.
;; In: Y = the offset of the first digit
;; Out: A = the number, modulo 256, Y = the offset of the character that ended it, carry = set if a full stop,
;;   zero = set if the number is 0
;; Uses: NFS_NUMBER, NFS_DIGIT
;; Keeps: X
NFS_READ_DECIMAL = $8677

NFS_READ_DECIMAL_LOOP = $867B

NFS_READ_DECIMAL_END = $8696

NFS_READ_DECIMAL_DONE = $8697

;; Converts a file handle in A to the file server's handle, as <HANDLE_TO_MASK> does.
;; In: A = the handle
;; Out: Y = the file server's handle
;; Keeps: A, X
HANDLE_IN_A_TO_MASK = $869A

;; Converts a file handle, &20-&27, to the file server's handle, the byte with bit (handle - &20) set.
;; In: Y = the handle
;; Out: Y = the file server's handle, or &FF for a handle out of range
;; Keeps: A, X
HANDLE_TO_MASK = $869B

;; Converts a file handle as <HANDLE_TO_MASK> does when carry is clear; with carry set, a handle of zero stays zero.
;; In: Y = the handle, carry = set to keep zero
;; Out: Y = the file server's handle
;; Keeps: A, X
HANDLE_TO_MASK_KEEP_ZERO = $869C

HANDLE_TO_MASK_CONVERT = $86A4

HANDLE_TO_MASK_SHIFT = $86AA

HANDLE_TO_MASK_DONE = $86B3

;; Converts the file server's handle, a byte with one bit set, to a file handle, &20-&27.
;; In: A = the file server's handle
;; Out: A, X = the file handle
MASK_TO_HANDLE = $86B7

MASK_TO_HANDLE_LOOP = $86B9

;; Compares NFS_FILE_START with NFS_FILE_END, all four bytes.
;;
;; It compares bytes 3, 2, 1 and 0, from the top, and stops at the first that differs.
;; Out: zero = set if they are equal
;; Uses: A, X
NFS_COMPARE_ADDRESSES = $86BF

NFS_COMPARE_ADDRESSES_LOOP = $86C1

NFS_COMPARE_ADDRESSES_DONE = $86CA

;; FSCV 7: gives the range of file handles the NFS uses, &20-&27.
;; Out: X = the lowest, Y = the highest
NFS_FSC_HANDLES = $86CB

;; Sets the bits of NFS_EOF_FLAGS that A has set.
;; In: A = the file server's handles
;; Out: A = NFS_EOF_FLAGS
SET_EOF_FLAGS = $86D0

;; Clears the bits of NFS_EOF_FLAGS that A has set.
;; In: A = the file server's handles
;; Out: A = NFS_EOF_FLAGS
CLEAR_EOF_FLAGS = $86D5

STORE_EOF_FLAGS = $86DA

;; Reads the file name an OSFILE control block points to into NFS_FILE_NAME, through GSREAD.
;; In: NFS_CALL_XY = the control block
;; Out: NFS_NAME_POINTER = NFS_FILE_NAME, X = the name's length
;; Uses: A, Y, TEXT_POINTER
NFS_READ_FILE_NAME = $86DE

NFS_READ_FILE_NAME_POINTER = $86E0

;; Reads the file name at TEXT_POINTER into NFS_FILE_NAME, as <NFS_READ_FILE_NAME> does.
;; In: TEXT_POINTER = the name
;; Inherit: <NFS_READ_FILE_NAME> Out
;; Uses: A, Y
NFS_READ_FILE_NAME_TEXT = $86E8

;; Reads the file name at (TEXT_POINTER),Y into NFS_FILE_NAME, as <NFS_READ_FILE_NAME> does.
;; In: Y = the name's offset
;; Inherit: <NFS_READ_FILE_NAME> Out
;; Uses: A, Y
NFS_READ_FILE_NAME_AT = $86EA

NFS_READ_FILE_NAME_LOOP = $86F2

NFS_READ_FILE_NAME_END = $86FD

;; The NFS's OSFILE, through FILEV: loads and saves files here, and passes the other calls to <NFS_OSFILE_INFO>.
;;
;; A negative call other than &FF does nothing.
;; In: A = the call, X/Y = the control block
;; Out: X/Y = as on entry, A = the call for a load or save; for the other calls the object's type (1 for a file),
;;   or 0 when it is not found
;; Errors: the file server's, those of <TRANSMIT>, "No reply" (&A5) and "Escape" (&11)
NFS_OSFILE = $870C

NFS_OSFILE_LOAD = $871D

;; Loads a file: sends the request, receives the data on port &92, and fills in the control block.
;;
;; The data goes to the control block's load address, or the file's own if the execution address's low byte is not
;; zero. ESCAPE may interrupt. The file server's reply gives the load and execution addresses and the length, which
;; are copied to the control block, then the access and date.
;; In: X = the length of the request's data, Y = the function, NFS_CALL_XY = the control block
;; Uses: A, X, Y, NFS_FILE_START, NFS_FILE_END, NFS_FS_BLOCK
;; Errors: the file server's, those of <TRANSMIT>, "No reply" (&A5) and "Escape" (&11)
NFS_LOAD_FILE = $8722

NFS_LOAD_FILE_OWN_ADDRESS = $873A

NFS_LOAD_FILE_RANGE = $8740

NFS_LOAD_FILE_RANGE_LOOP = $8742

NFS_LOAD_FILE_ACCESS = $875A

;; Receives data from NFS_FILE_START to NFS_FILE_END, block by block, on port &92.
;;
;; Each block is received after the one before, until a reception ends at NFS_FILE_END.
;; In: NFS_FS_BLOCK_END = NFS_FILE_START
;; Uses: A, X, Y, NFS_FS_BLOCK
;; Errors: "No reply" (&A5)
RECEIVE_DATA = $8765

RECEIVE_DATA_BLOCK = $876E

RECEIVE_DATA_SET_UP = $8770

RECEIVE_DATA_CHECK = $8784

RECEIVE_DATA_DONE = $878F

NFS_OSFILE_OTHER = $8790

;; OSFILE 0: saves a file, sending the data to the port the file server's reply names.
;;
;; The control block's start address is replaced by the length, as the request takes it.
;; Uses: A, X, Y
NFS_OSFILE_SAVE = $8795

NFS_OSFILE_SAVE_LENGTH = $8799

NFS_OSFILE_SAVE_ADDRESSES = $87B7

;; Finishes a load or save: waits for the file server's last reply, shows the file's information if *OPT 1 asks,
;; and puts the attributes and date in the control block.
;;
;; The information is the name, padded to twelve characters, and the load and execution addresses and length in
;; hexadecimal. When the first reply's command code is not zero, the name printed is the reply's
;; (<PRINT_REPLY_LIST_AT>).
OSFILE_FINISH = $87D8

OSFILE_FINISH_NAME = $87EF

OSFILE_FINISH_PAD = $87FB

OSFILE_FINISH_ADDRESSES = $8803

OSFILE_FINISH_ATTRIBUTES = $8817

OSFILE_FINISH_ATTRIBUTES_LOOP = $8822

;; Copies the load address of an OSFILE control block to NFS_FILE_START.
;; In: NFS_CALL_XY = the control block
;; Out: Y = 6
;; Uses: A
NFS_GET_LOAD_ADDRESS = $882F

NFS_GET_LOAD_ADDRESS_LOOP = $8831

;; Adds 5 to Y, the step from one address of an OSFILE control block to the next but one byte.
;; In: Y = the offset
;; Out: Y = the offset plus 5
ADD_5_TO_Y = $883B

;; Adds 4 to Y, the step from one address of an OSFILE control block to the next.
;; In: Y = the offset
;; Out: Y = the offset plus 4
ADD_4_TO_Y = $883C

;; Copies a file's load and execution addresses and its length from a load reply into the OSFILE control block.
;;
;; The reply holds the load address at &0F05, the execution address at &0F09 and three bytes of length at &0F0D;
;; they go to bytes 2-12 of the control block, and X to byte 13, the length's top byte. Falls into
;; <SUBTRACT_4_FROM_Y>.
;; In:    X = the length's top byte, NFS_CALL_XY = the OSFILE control block
;; Out:   Y = &FD, carry = clear
;; Uses:  A
COPY_FILE_INFO_TO_BLOCK = $8841

COPY_FILE_INFO_TO_BLOCK_LOOP = $8844

;; Subtracts 4 from Y, to step back from one four-byte field of a control block to the one before.
;; Out:   Y = Y - 4 (Y - 3 from SUBTRACT_3_FROM_Y)
;; Keeps: A, X, carry
;; Entry: SUBTRACT_3_FROM_Y = subtracts 3
SUBTRACT_4_FROM_Y = $884E

SUBTRACT_3_FROM_Y = $884F

;; Sends the memory from NFS_FILE_START to NFS_FILE_END to the file server, block by block.
;;
;; Each block is at most the size the server gave (&0F06-&0F07), and is transmitted to port A. After each block but
;; the last it opens the control block at &C0 for receiving on NFS_PORT_ACKNOWLEDGE, into &0F04, and waits for the
;; server's acknowledgement (<AWAIT_RECEPTION>); after the last it leaves the control block set to receive on
;; NFS_SAVE_PORT for the caller to wait on. Nothing is sent when the start and end are already equal.
;; In:    A = the server's data port, NFS_FILE_START, NFS_FILE_END, NFS_REPLY_DATA+1 = the largest block
;;          (two bytes), NFS_SAVE_PORT
;; Out:   carry = set once the last block has been sent (unchanged if there was nothing to send),
;;          Y = NFS_CALL_XY+1
;; Uses:  X, NFS_FILE_START (moved past the data), NFS_FS_BLOCK..NFS_FS_BLOCK_END+3
;; Keeps: A
;; See:   <NFS_EOF_RETURN>
SEND_DATA_BLOCKS = $8853

SEND_DATA_BLOCKS_LOOP = $8859

SEND_DATA_BLOCKS_RANGE = $8869

SEND_DATA_BLOCKS_COMPARE = $8879

SEND_DATA_BLOCKS_LAST = $8887

SEND_DATA_BLOCKS_TRANSMIT = $888E

;; FSCV 1, EOF#: says whether an open file's pointer is at its end.
;;
;; A handle whose bit in NFS_EOF_FLAGS is clear is not at its end, and the file server is not asked. Otherwise it sends
;; NFS_FS_EOF with the handle's mask as its one data byte; the reply's first data byte is nonzero at the end of
;; the file, and when it is zero the handle's hint is cleared.
;; In:    X = the handle
;; Out:   X = nonzero at the end of the file, 0 if not
;; Uses:  NFS_REQUEST
;; Keeps: A, Y
;; Entry: NFS_EOF_RETURN = pulls A and reloads Y from NFS_CALL_XY+1
NFS_EOF = $88AD

NFS_EOF_RETURN = $88CD

;; OSFILE with A = 1-6: writes or reads a file's catalogue information, or deletes it.
;;
;; The NFS's OSFILE, at &870C, comes here for any A from 1 up, with the name already read into &0E30. Each request
;; carries the OSFILE reason first, then its data, then the name:
;;
;; - A = 1: NFS_FS_SET_INFO with the load and execution addresses (&0F06-&0F0D) and the access byte (&0F0E),
;;   translated from the control block's attributes by <ATTRIBUTES_TO_ACCESS>.
;; - A = 2 or 3: NFS_FS_SET_INFO with the load or the execution address (&0F06-&0F09).
;; - A = 4: NFS_FS_SET_INFO with the access byte (&0F06).
;; - A = 5: NFS_FS_READ_INFO. The reply holds the object's type (&0F05), its load and execution addresses
;;   (&0F06-&0F0D), three bytes of length (&0F0E-&0F10), its access byte (&0F11) and its date (&0F12-&0F13); they
;;   go into the control block, the access translated by <ACCESS_TO_ATTRIBUTES>.
;; - A = 6: NFS_FS_DELETE with just the name.
;;
;; Larger values of A do nothing. An error the server returns is raised.
;; In:    A = OSFILE's A, NFS_CALL_XY = the control block, NFS_NAME_POINTER = the name, ending in a carriage return
;; Out:   X, Y = the call's, A = for A = 5, the object's type (0 not found, 1 a file, 2 a directory); otherwise
;;          NFS_CALL_A
;; Uses:  NFS_REQUEST
NFS_OSFILE_INFO = $88D1

NFS_OSFILE_INFO_ADDRESS = $88EE

NFS_OSFILE_WRITE_ALL = $88FB

NFS_OSFILE_WRITE_ALL_LOOP = $8905

NFS_OSFILE_INFO_SEND = $8910

NFS_OSFILE_DELETE = $8917

NFS_OSFILE_INFO_REQUEST = $891C

NFS_OSFILE_INFO_DONE = $8922

NFS_OSFILE_WRITE_ACCESS = $8926

NFS_OSFILE_READ_INFO = $8930

NFS_OSFILE_READ_INFO_LOOP = $894D

NFS_OSFILE_READ_INFO_DATE = $895A

NFS_OSFILE_INFO_RETURN = $8966

;; ARGSV: OSARGS, reading or writing an open file's pointer or extent, or the filing system's own details.
;;
;; With Y = 0, A = 0 returns 5, the Econet filing system's number; A = 1 writes NFS_COMMAND_TAIL, the address of the
;; rest of the line after the name of the file last run, into the zero page block, as an I/O processor address;
;; A = 2 returns 1.
;;
;; With a handle in Y, A = 0 (pointer) and A = 2 (extent) send NFS_FS_READ_ARGUMENTS, and A = 1 sends
;; NFS_FS_SET_ARGUMENTS. The request's data is the handle's mask, then 0 for the pointer or 1 for the extent,
;; then for a write three bytes of the new pointer; a read's reply holds three bytes of the value, which go into the
;; zero page block with a zero top byte. Writing the pointer sets the handle's bit in NFS_EOF_FLAGS. Other values of A
;; do nothing. An error the server returns is raised.
;; In:    A = the reason, X = the zero page control block, Y = the handle, or 0
;; Out:   A = 0, or for Y = 0 the filing system's number for A = 0 and 1 for A = 2; the call's A for A from 3 up
;; Keeps: X, Y
NFS_OSARGS = $8968

NFS_OSARGS_READ_LOOP = $898E

NFS_OSARGS_DONE = $8997

NFS_OSARGS_WRITE_POINTER = $8999

NFS_OSARGS_WRITE_POINTER_LOOP = $899D

;; Returns from a filing system call with the A it was called with, or the one put in NFS_CALL_A, and its X and Y.
;; Out:   A = NFS_CALL_A (unchanged from NFS_CALL_RETURN_A), X = NFS_CALL_XY, Y = NFS_CALL_XY+1
;; Entry: NFS_CALL_RETURN_A = returns A as it is
NFS_CALL_RETURN = $89B3

NFS_CALL_RETURN_A = $89B5

NFS_OSARGS_FILING_SYSTEM = $89BA

NFS_OSARGS_HALVE = $89C5

NFS_OSARGS_COMMAND_TAIL = $89C8

;; Returns from a filing system call with A = 0, and its X and Y.
;; Out:   A = 0, X = NFS_CALL_XY, Y = NFS_CALL_XY+1
NFS_RETURN_ZERO = $89D4

;; FINDV: OSFIND, opening or closing a file on the file server.
;;
;; To open, it sends NFS_FS_OPEN with two bytes and the name: &80 if the file is opened for input or update,
;; else 0, then 1 if it is opened for input only, else 0. The reply's first data byte is the file's handle, as a
;; mask: its bit is set in NFS_EOF_FLAGS and it is returned as a handle &20-&27. A with any of bits 0-5 set returns 0.
;;
;; To close, it sends NFS_FS_CLOSE with the handle's mask, or 0 to close every file, which first closes the
;; *SPOOL and *EXEC files with OSBYTE &77; the handle's bit is then set in NFS_EOF_FLAGS. An error the server returns
;; is raised.
;;
;; X and Y are returned as they came, from NFS_CALL_XY, but not after closing every file when OSBYTE &77 closed a
;; *SPOOL or *EXEC file on the network: that file's own call here stores its X and Y there instead.
;; In:    A = 0 to close, &40 to open for input, &80 for output, &C0 for update; X, Y = the name's address to open,
;;          Y = the handle to close, or 0 for all
;; Out:   A = the new handle, or 0; A = 0 after closing
;; Uses:  X, Y (kept, but for closing every file, as above)
NFS_OSFIND = $89D8

NFS_OSFIND_CLOSE = $8A10

NFS_OSFIND_CLOSE_HANDLE = $8A1A

NFS_OSFIND_DONE = $8A2A

;; FSCV 0, *OPT: sets the NFS's options.
;;
;; *OPT 0 and *OPT 1 set NFS_MESSAGES to Y, which turns the messages on loading and saving on or off. *OPT 4 sets the
;; boot option to Y, 0-3, both on the file server (NFS_FS_SET_BOOT_OPTION, with Y as its data) and in
;; NFS_BOOT_OPTION. Anything else raises error &CB, "Bad Option".
;; In:    X, Y = *OPT's two numbers, zero = set when X is 0
;; Out:   A, X, Y = the call's
NFS_OPT = $8A2C

NFS_OPT_1 = $8A36

NFS_OPT_MESSAGES = $8A39

NFS_OPT_BAD = $8A3E

NFS_OPT_BOOT = $8A43

NFS_OPT_DONE = $8A50

;; Adds the four-byte count at &0F06 to an OSGBPB control block's pointer (bytes 9-12), then its address (bytes 1-4).
;;
;; Falls into <ADD_TRANSFER_TO_ADDRESS>. Each subtracts instead when bit 7 of NFS_ADJUST_SIGN is set.
;; In:    NFS_REPLY_DATA+1 = the count, four bytes, NFS_CALL_XY = the control block, NFS_ADJUST_SIGN
;; Out:   Y = 5, X = 0
;; Uses:  A
ADD_TRANSFER_TO_POINTER = $8A52

;; Adds the four-byte count at &0F06 to an OSGBPB control block's address (bytes 1-4).
;;
;; Falls into <ADJUST_GBPB_FIELD>.
;; In:    NFS_REPLY_DATA+1 = the count, four bytes, NFS_CALL_XY = the control block, NFS_ADJUST_SIGN
;; Out:   Y = 5, X = 0
;; Uses:  A
ADD_TRANSFER_TO_ADDRESS = $8A57

;; Adds the four-byte count at &0F06 to four bytes of an OSGBPB control block, or subtracts it.
;;
;; It adds when bit 7 of NFS_ADJUST_SIGN is clear and subtracts when it is set. ADJUST_GBPB_FIELD_CARRY takes the carry
;; as it is: set to subtract.
;; In:    Y = the field's offset in the block, NFS_CALL_XY = the control block, NFS_REPLY_DATA+1 = the count,
;;          NFS_ADJUST_SIGN
;; Out:   Y = the offset after the field, X = 0, zero = set
;; Uses:  A
;; Entry: ADJUST_GBPB_FIELD_CARRY = with the carry already set up
ADJUST_GBPB_FIELD = $8A59

ADJUST_GBPB_FIELD_CARRY = $8A5A

ADJUST_GBPB_FIELD_LOOP = $8A5C

ADJUST_GBPB_FIELD_SUBTRACT = $8A68

ADJUST_GBPB_FIELD_STORE = $8A6B

;; GBPBV: OSGBPB, reading or writing a group of bytes of an open file, or reading the user's environment.
;;
;; A = 1-4 transfer data. It sends NFS_FS_PUT_BYTES (A = 1 or 2) or NFS_FS_GET_BYTES (A = 3 or 4) through
;; <FS_COMMAND_SEQUENCED>, which sends it with the handle's sequence bit; the request's third byte is the port the
;; client uses, NFS_PORT_ACKNOWLEDGE or NFS_PORT_DATA, and its data is the handle's mask, 0 to use the block's pointer
;; (A = 1, 3) or 1 to use the file's own (A = 2, 4), three bytes of count and three of pointer. The first reply, at
;; &0F00, gives the server's data port (byte 2) and the largest block it takes (bytes 3-4); the data then goes to the
;; server with <SEND_DATA_BLOCKS> or comes from it with <RECEIVE_DATA>. The final reply's first data byte has bit 7 set
;; when the file ended before the transfer was done, and the next four bytes count the bytes transferred, which are
;; added to the block's address and pointer and taken from its count.
;;
;; A = 5-8 read the user's environment into memory at the block's address, over the Tube when one is attached and
;; the address's top two bytes are not &FFFF:
;;
;; - A = 5: NFS_FS_READ_ENVIRONMENT; the title's length (16), the title and the boot option.
;; - A = 6 and 7: NFS_FS_READ_INFO with NFS_FS_INFO_DIRECTORY for the current directory or the library: a zero (the
;;   device's length), the name's length (10), the name and the ownership byte.
;; - A = 8: NFS_FS_EXAMINE of the current directory with NFS_FS_EXAMINE_NAMES, from the entry in the block's
;;   pointer, for as many names as its count. Byte 0 gets the directory's cycle number, the pointer moves past the
;;   names, the address past their bytes, and the count drops by the names returned.
;;
;; Other values of A do nothing. An error the server returns is raised.
;; In:    A = the reason, X, Y = the control block's address
;; Out:   A = 0, or the call's A when it does nothing; carry = set when A = 1-4 reached the file's end
;; Keeps: X, Y
NFS_OSGBPB = $8A72

NFS_OSGBPB_IGNORE = $8A7D

NFS_OSGBPB_VALID = $8A80

NFS_OSGBPB_TRANSFER = $8A8B

NFS_OSGBPB_COPY_LOOP = $8A97

NFS_OSGBPB_COPY_NEXT = $8AA2

NFS_OSGBPB_POINTER_FLAG = $8AAB

NFS_OSGBPB_REQUEST = $8AB9

NFS_OSGBPB_RANGE_LOOP = $8ACD

NFS_OSGBPB_BLOCK_SIZE = $8AE4

NFS_OSGBPB_RECEIVE = $8AF8

NFS_OSGBPB_FINISH = $8AFB

NFS_OSGBPB_MARK_EOF = $8B08

NFS_OSGBPB_READ_TITLE = $8B1C

NFS_OSGBPB_INFO = $8B31

NFS_OSGBPB_SET_DESTINATION = $8B3F

NFS_OSGBPB_ADDRESS_LOOP = $8B41

NFS_OSGBPB_READ_DIRECTORY = $8B53

;; Copies bytes of a reply into the caller's memory, then returns from the filing system call with A = 0.
;;
;; The bytes go to (NFS_NAME_POINTER) in the I/O processor, or, when NFS_GBPB_TUBE is nonzero, through the Tube to the
;; address in bytes 1-4 of the caller's control block, with a short delay after each.
;; In:    NFS_COPY_SOURCE = the first byte's index from &0F05, NFS_COPY_DESTINATION = its index at NFS_NAME_POINTER,
;;          NFS_COPY_COUNT = the number of bytes, NFS_GBPB_TUBE, NFS_CALL_XY = the control block
;; Out:   A = 0, X = NFS_CALL_XY, Y = NFS_CALL_XY+1, NFS_COPY_COUNT = 0
COPY_REPLY_TO_CALLER = $8B7F

COPY_REPLY_TO_CALLER_LOOP = $8B87

COPY_REPLY_TO_CALLER_TUBE = $8B94

COPY_REPLY_TO_CALLER_START = $8BA1

COPY_REPLY_TO_CALLER_TUBE_LOOP = $8BA6

COPY_REPLY_TO_CALLER_DELAY = $8BAF

COPY_REPLY_TO_CALLER_DONE = $8BBB

NFS_OSGBPB_READ_NAMES = $8BBE

NFS_OSGBPB_READ_NAMES_COUNT = $8BFA

NFS_OSGBPB_READ_NAMES_ZERO = $8BFC

;; Claims the Tube for the NFS, waiting until it is free.
;; Out:   carry = set
;; Uses:  A, X, Y
CLAIM_TUBE = $8C13

;; FSCV 3: a * command no paged ROM recognised, which the NFS looks up in <NFS_COMMAND_TABLE>.
;;
;; It compares the command with each name in turn, in either case. A "." in the command where it stops matching ends
;; it as an abbreviation of that name. The handler is called through RTS, with the command's text at (TEXT_POINTER),Y.
;; The last entry matches anything, and sends the command to the file server. <NFS_BOOT> comes here with the start-up
;; command "I .BOOT".
;; In:    X, Y = the command's address
;; Out:   Y = the index after the name in the command, for the handler
;; Uses:  A, X, NFS_COLUMN (set negative, one entry to a line), NFS_ESCAPE_ENABLE (set)
NFS_UNRECOGNISED_COMMAND = $8C1B

NFS_UNRECOGNISED_COMMAND_ENTRY = $8C24

NFS_UNRECOGNISED_COMMAND_NEXT = $8C26

NFS_UNRECOGNISED_COMMAND_COMPARE = $8C28

NFS_UNRECOGNISED_COMMAND_SKIP = $8C34

NFS_UNRECOGNISED_COMMAND_FOUND = $8C45

;; The NFS's * commands, which <NFS_UNRECOGNISED_COMMAND> searches in order.
;;
;; Each entry is an <NFS_COMMAND>: the name, then the handler's address less one, high byte first. "I." comes first
;; so that *I. goes to the file server rather than being read as *I AM. *BYE must end the line. The last entry, with
;; no name, sends any other command to the file server (in <I_AM_COMMAND_FIND_COLON>'s routine).
NFS_COMMAND_TABLE = $8C4B

;; *EX: prints a directory's details and those of its entries, one to a line.
;;
;; Sets up <NFS_CATALOGUE> to ask for three entries at a time with NFS_FS_EXAMINE_LONG, and goes on into it.
;; In:    Y = the index of the directory's name in the command, at (TEXT_POINTER),Y
EX_COMMAND = $8C61

;; FSCV 5, *CAT: prints a directory's details and its entries' names, four to a line.
;;
;; Sets up <NFS_CATALOGUE> to ask for eleven entries at a time with NFS_FS_EXAMINE_SHORT, and goes on into it.
;; In:    TEXT_POINTER = the rest of the command line: the directory's name
NFS_CAT = $8C67

;; Prints a directory's catalogue: its details, the disc's, and then its entries, as *CAT and *EX do.
;;
;; It sends NFS_FS_READ_INFO with NFS_FS_INFO_DIRECTORY and the directory's name, and prints the name, the cycle
;; number in brackets, and "Owner" or "Public"; then NFS_FS_READ_ENVIRONMENT, and prints the disc's title, the
;; boot option as a number and a name (<NFS_BOOT_OPTION_NAMES>), and the names of the current directory and the library.
;; Then it sends NFS_FS_EXAMINE again and again, each asking for the next NFS_EXAMINE_COUNT entries in
;; NFS_EXAMINE_FORMAT, and prints what comes back with <PRINT_REPLY_LIST>, until a reply holds none. An error the
;; server returns is raised.
;;
;; Each examine request's data is the format, the first entry, the number of entries and the directory's name; its
;; reply holds the number of entries returned, a byte, then the entries' text, each ending in a zero, then &80.
;; In:    A = entries to ask for at a time, X = the format, Y = the index of the name at (TEXT_POINTER),Y
;; Uses:  A, X, Y, NFS_REQUEST, NFS_EXAMINE_START, NFS_EXAMINE_COUNT, NFS_EXAMINE_FORMAT, NFS_COLUMN
NFS_CATALOGUE = $8C72

NFS_CATALOGUE_PUBLIC = $8CB0

NFS_CATALOGUE_DISC = $8CBA

NFS_CATALOGUE_OPTION_NAME = $8CE2

NFS_CATALOGUE_DIRECTORIES = $8CED

NFS_CATALOGUE_EXAMINE = $8D11

NFS_CATALOGUE_ENTRIES = $8D33

NFS_CATALOGUE_FIND_END = $8D34

;; Prints a name from a reply: ten characters at &0F05+X.
;;
;; PRINT_REPLY_TEXT prints Y characters.
;; In:    X = the name's index from NFS_REPLY_DATA, Y = the number of characters for PRINT_REPLY_TEXT
;; Out:   X = the index after the text, Y = 0
;; Uses:  A
;; Entry: PRINT_REPLY_TEXT = with the length in Y
PRINT_REPLY_NAME = $8D47

PRINT_REPLY_TEXT = $8D49

;; The offsets of the boot options' names from this table, indexed by the option, for the catalogue.
;;
;; Each name lies between two routines, and ends at the next routine's first byte, which has bit 7 set.
NFS_BOOT_OPTION_NAMES = $8D54

;; The command that boot option 1 runs on logging on, which loads !BOOT. Option 2's command, which runs it, is the
;; end of this one.
NFS_BOOT_LOAD_COMMAND = $8D58

;; The command that boot option 3 runs on logging on, which *EXECs !BOOT. Option 0's command, an empty line, is its
;; carriage return.
NFS_BOOT_EXEC_COMMAND = $8D60

;; The low bytes of the boot commands' addresses, indexed by the boot option, for <NFS_LOG_ON>.
NFS_BOOT_COMMANDS = $8D68

;; Boot option 3's name.
NFS_BOOT_EXEC_NAME = $8D6C

;; Prints four bytes of the caller's control block in hexadecimal, from byte Y down, then a space.
;;
;; *OPT 1's messages print a file's addresses and length with it.
;; In:    Y = the first byte's offset, X = the number of bytes, for PRINT_BLOCK_HEX_X, NFS_CALL_XY
;; Out:   Y = the offset before the last byte printed, X = 0
;; Uses:  A
;; Entry: PRINT_BLOCK_HEX_X = prints X bytes, PRINT_SPACE = prints just the space
PRINT_BLOCK_HEX = $8D70

PRINT_BLOCK_HEX_X = $8D72

PRINT_SPACE = $8D7B

;; Boot option 0's name.
NFS_BOOT_OFF_NAME = $8D7F

;; Copies a name ending in a carriage return from (NFS_NAME_POINTER) into the request's data, carriage return and all.
;; In:    NFS_NAME_POINTER = the name, X = the index from NFS_REQUEST_DATA, for COPY_NAME_TO_REQUEST_AT_X
;; Out:   X = the index after the carriage return, the length of the request's data, Y = the name's length with
;;          its carriage return, A = 0, zero = set
;; Entry: COPY_NAME_TO_REQUEST_AT_X = copies to NFS_REQUEST_DATA+X
COPY_NAME_TO_REQUEST = $8D82

COPY_NAME_TO_REQUEST_AT_X = $8D84

COPY_NAME_TO_REQUEST_LOOP = $8D86

COPY_NAME_TO_REQUEST_RETURN = $8D91

;; Boot option 1's name.
NFS_BOOT_LOAD_NAME = $8D92

;; Prints the text in a reply, a list of entries each ending in a zero, up to a byte with bit 7 set.
;;
;; The file server's reply with command code 4 comes here, as does the catalogue. Each zero prints a separator: a
;; new line when NFS_COLUMN is negative; otherwise NFS_COLUMN counts 0-3, and a new line starts at 0 and two spaces
;; go between the others, giving four entries to a line.
;; In:    X = the index of the first character from NFS_REPLY_DATA, for PRINT_REPLY_LIST_AT, NFS_COLUMN
;; Out:   X = the index of the end byte, A = the end byte
;; Uses:  Y, NFS_COLUMN
;; Entry: PRINT_REPLY_LIST_AT = from index X, PRINT_REPLY_LIST_SEPARATOR = prints a separator first, then the text
;;          from X+1
PRINT_REPLY_LIST = $8D96

PRINT_REPLY_LIST_AT = $8D98

PRINT_REPLY_LIST_SEPARATOR = $8D9F

PRINT_REPLY_LIST_NEWLINE = $8DB2

PRINT_REPLY_LIST_CHARACTER = $8DB4

PRINT_REPLY_LIST_NEXT = $8DB7

;; Boot option 2's name.
NFS_BOOT_RUN_NAME = $8DBA

;; Prints A in decimal, as three digits with leading zeros.
;; In:    A = the number
;; Uses:  A, X, Y, NFS_DIVISOR
;; See:   <PRINT_DECIMAL_DIGIT>
PRINT_DECIMAL = $8DBD

;; Prints one decimal digit: how many times a power of ten goes into Y.
;; In:    A = the power of ten, Y = the number
;; Out:   Y = the remainder
;; Uses:  A, X, NFS_DIVISOR
;; Entry: PRINT_DECIMAL_CHARACTER = prints the character in A with OSASCI
PRINT_DECIMAL_DIGIT = $8DCA

PRINT_DECIMAL_LOOP = $8DD0

PRINT_DECIMAL_CHARACTER = $8DD9

;; FSCV 2 and 4, */ and *RUN: loads a file from the file server and runs it.
;;
;; Reads the name into &0E30 and the request's data, and goes on into <NFS_RUN_COMMAND>.
;; In:    TEXT_POINTER = the name, then the rest of the command line
NFS_RUN = $8DDC

;; Loads the file a command names and runs it: the file server's reply with command code 8 comes here.
;;
;; It skips the name at (TEXT_POINTER) and spaces after it, keeping the address of the rest of the line in
;; NFS_COMMAND_TAIL for OSARGS 1. It loads the file with <NFS_LOAD_FILE>, sending NFS_FS_LOAD_COMMAND and the command at
;; &0F05, through the control block at NFS_RUN_BLOCK, whose byte 6 it sets nonzero so that the file loads at its own
;; address. The file then runs at its execution address, from the reply at &0F09: in the second processor, through
;; the Tube, when one is attached and the address's top two bytes are not &FFFF; otherwise by JMP, with A from ROL A.
;; In:    TEXT_POINTER = the command line, NFS_REQUEST_DATA = the command
NFS_RUN_COMMAND = $8DE2

NFS_RUN_COMMAND_SKIP_NAME = $8DE8

NFS_RUN_COMMAND_IO = $8E29

;; Sets the library's handle: the file server's reply with command code 9 comes here.
;;
;; Falls into <NFS_SET_DIRECTORY> when the carry is set; it is clear when a reply is acted on.
;; In:    Y = the new handle (mask), the reply's first data byte, carry = clear
;; Out:   A, X, Y = the call's
NFS_SET_LIBRARY = $8E2D

;; Sets the current directory's handle: the file server's reply with command code 7, after *DIR, comes here.
;; In:    Y = the new handle (mask), the reply's first data byte
;; Out:   A, X, Y = the call's
NFS_SET_DIRECTORY = $8E32

NFS_SET_HANDLES_DONE = $8E35

;; Logs on: the file server's reply with command code 5, after *I AM, comes here.
;;
;; It takes the handles of the root directory, the current directory and the library, and the boot option, from the
;; reply's first four data bytes, then runs the boot option's command from <NFS_BOOT_COMMANDS> with OSCLI. Falls into
;; <NFS_SET_HANDLES> with the carry set.
NFS_LOG_ON = $8E38

;; Sets the handles of the root directory, the current directory and the library from the reply: the file server's
;; reply with command code 6 comes here.
;; In:    carry = clear (set from NFS_LOG_ON)
;; Out:   A, X, Y = the call's
NFS_SET_HANDLES = $8E39

NFS_SET_HANDLES_LOOP = $8E3D

NFS_SET_HANDLES_NEXT = $8E43

;; Finds a receive control block in the second page of the NFS's private workspace, by its number in OS_X.
;;
;; The blocks are NFS_RECEIVE_BLOCK_SIZE bytes each, from the page's start, and there are NFS_RECEIVE_BLOCKS of them.
;; The number's bits 6 and 7 are shifted out before the range is checked, so they are ignored: &40 is block 0.
;; In:    OS_X = the block's number, A = it for FIND_RECEIVE_BLOCK
;; Out:   carry = clear for a valid number, with Y = its offset and A = four times the number; set for one too
;;          large, with A and Y = 0
;; Entry: FIND_RECEIVE_BLOCK = with the number in A
FIND_RECEIVE_BLOCK_X = $8E53

FIND_RECEIVE_BLOCK = $8E55

FIND_RECEIVE_BLOCK_RETURN = $8E66

;; OSBYTE &32: polls the transmission OSWORD &10 started, returning its control byte in X.
;;
;; Bit 7 is set while the transmission is in progress.
;; In:    carry = clear
;; Out:   OS_X = the transmit control block's control byte
NFS_OSBYTE_POLL_TRANSMIT = $8E67

;; OSBYTE &33: polls receive control block X, returning its control byte in X.
;;
;; Bit 7 is set once something has been received into it. A block that is not open, or a number too large, gives 0.
;; In:    OS_X = the block's number
;; Out:   OS_X = its control byte, or 0
;; Entry: NFS_OSBYTE_NONE = returns 0, NFS_OSBYTE_RESULT = returns A
NFS_OSBYTE_POLL_RECEIVE = $8E6D

NFS_OSBYTE_NONE = $8E78

NFS_OSBYTE_RESULT = $8E7A

;; OSBYTE &34: deletes receive control block X, so that it is free for OSWORD &11 to open again.
;; In:    OS_X = the block's number
;; Out:   OS_X = 0 if the number is too large
NFS_OSBYTE_DELETE_RECEIVE = $8E7D

;; Service call 8, an unrecognised OSWORD: carries out OSWORD &10-&14, the Econet calls.
;;
;; OSWORD &10 transmits, &11 opens or reads a receive control block, &12 reads the arguments of a remote procedure
;; call, &13 reads or writes the station's information, and &14 talks to the file server (<NFS_OSWORD_14>). The handler,
;; from <NFS_OSWORD_LOW> and <NFS_OSWORD_HIGH>, runs with &AA-&AC saved in the first bytes of the private workspace, and
;; they are put back afterwards.
;; In:    OS_A = the OSWORD number, OS_X/OS_Y = its control block, carry = clear
;; Out:   NFS_SERVICE_RESULT = 0 to claim the call, for the numbers the NFS handles
SERVICE_UNRECOGNISED_OSWORD = $8E87

SERVICE_UNRECOGNISED_OSWORD_RESTORE = $8E96

;; Calls the handler for an Econet OSWORD, through RTS.
;;
;; It saves &AA-&AC in the first three bytes of the private workspace, claims the service call, and enters the
;; handler with the control block's first byte.
;; In:    A = the OSWORD number less &10, 0-4, OS_X/OS_Y = the control block, carry = clear
;; Out:   (to the handler) A = the control block's first byte, X = the OSWORD number less &10, Y = 0,
;;          carry = clear
NFS_OSWORD_DISPATCH = $8E9F

NFS_OSWORD_DISPATCH_SAVE = $8EAA

SERVICE_UNRECOGNISED_OSWORD_RETURN = $8EB7

;; The low bytes of the Econet OSWORD handlers' addresses less one, indexed by the OSWORD number less &10.
;; See: <NFS_OSWORD_HIGH>, <NFS_OSWORD_DISPATCH>
NFS_OSWORD_LOW = $8EB8

;; The high bytes of the Econet OSWORD handlers' addresses less one, indexed by the OSWORD number less &10.
;; See: <NFS_OSWORD_LOW>, <NFS_OSWORD_DISPATCH>
NFS_OSWORD_HIGH = $8EBD

;; OSWORD &10: transmits, from the caller's 16-byte transmit control block.
;;
;; When a transmission is already in progress (bit 7 of NFS_TRANSMIT_FREE clear), it writes 0 to the block's first
;; byte and returns. Otherwise it takes the flag, copies the block to the first page of the private workspace at
;; NFS_TRANSMIT_OFFSET, where OSBYTE &32 polls it, and starts the transmission with <ECONET_TRANSMIT>.
;; In:    Y = 0, OS_X/OS_Y = the control block
;; Uses:  A, X, Y, NMI_WORKSPACE, NFS_OSWORD_POINTER
NFS_OSWORD_TRANSMIT = $8EC2

;; OSWORD &12: reads the arguments of the last remote procedure call into the caller's control block.
;;
;; The arguments' length is at NFS_ARGUMENTS_SIZE_OFFSET of the first page of the private workspace, and the
;; arguments follow it. Afterwards <RESTORE_PROTECTION> puts back the protection mask.
;; In:    OS_X/OS_Y = the control block, carry = clear
;; Uses:  A, X, Y, NFS_OSWORD_POINTER
NFS_OSWORD_READ_ARGUMENTS = $8EDC

;; OSWORD &13 with A = 9: reads the arguments' length into byte 1 of the control block, and &80 into byte 2.
;; In:    OS_X/OS_Y = the control block
;; Entry: NFS_OSWORD_STORE = writes A to byte Y of the control block
NFS_OSWORD_ARGUMENTS_SIZE = $8EF1

NFS_OSWORD_STORE = $8EFC

;; The low bytes of pointers one byte before the two station numbers OSWORD &13 0-3 read and write, indexed by the
;; function / 2: the file server's, in page &0D (<NFS_FS_STATION>), and receive block 0's, in the second page of the
;; private workspace (NFS_BLOCK_0_STATION), which is &EB (235) after a hard reset.
NFS_SERVER_POINTERS = $8EFF

;; OSWORD &13: reads or writes the station's information, as the control block's first byte selects.
;;
;; - 0 and 1: read and write the file server's station and network numbers, in bytes 1-2.
;; - 2 and 3: read and write receive block 0's station and network numbers, in bytes 1-2.
;; - 4 and 5: read and write the protection mask, in byte 1; both write NFS_SAVED_PROTECTION too.
;; - 6 and 7: read and write the handles of the root directory, the current directory and the library, in bytes
;;   1-3, as &20-&27.
;; - 8: reads this station's number into byte 1.
;; - 9: reads the remote procedure call's arguments' length into byte 1 (<NFS_OSWORD_ARGUMENTS_SIZE>).
;; - 10 and above: read the number of the file server's last error into byte 1.
;; In:    A = the function, the control block's first byte, Y = 0, OS_X/OS_Y = the control block
;; Uses:  A, X, Y, NFS_OSWORD_POINTER, NFS_HANDLE_INDEX
NFS_OSWORD_STATION_INFO = $8F01

NFS_OSWORD_SERVER = $8F11

;; Copies bytes between an OSWORD control block and the NFS's workspace.
;;
;; With the carry set it copies each byte from the control block into the workspace first; either way it copies each
;; byte from the workspace to the control block, so that the block ends with what the workspace holds.
;; In:    X = the number of bytes less one, Y = the first byte's offset in both, OS_X/OS_Y = the control block,
;;          NFS_OSWORD_POINTER = the workspace's address, carry = set to write the workspace
;; Out:   X = &FF, Y = the offset after the last byte
;; Uses:  A
;; Keeps: carry
COPY_CONTROL_BLOCK = $8F1C

COPY_CONTROL_BLOCK_READ = $8F22

NFS_OSWORD_PROTECTION = $8F2B

NFS_OSWORD_PROTECTION_SET = $8F36

NFS_OSWORD_READ_STATION = $8F3D

NFS_OSWORD_STATION_INFO_HIGH = $8F46

NFS_OSWORD_WRITE_HANDLES = $8F57

NFS_OSWORD_READ_ERROR = $8F69

NFS_OSWORD_READ_HANDLES = $8F70

;; OSWORD &11: opens a receive control block, or reads one and frees it.
;;
;; The control block's first byte is a receive block's number, and the twelve bytes after it are the receive block.
;; With the number 0, it opens the first free block from NFS_FIRST_OPENED_BLOCK up, returning its number in the first
;; byte; with 1, it opens block 1 if it is free. Opening copies the caller's twelve bytes into the block. With any
;; other number of an open block, or 1 when block 1 is open, it copies the block to the caller and frees it. When no
;; block is free, the number is too large, or the block is not open, the first byte becomes 0. (The search for a
;; free block also stops at a block whose control byte is 0, and writes that 0 at the block's offset in the caller's
;; control block rather than its first byte.)
;;
;; While it works, NFS_LISTENING is rotated right a place through the clear carry, which clears bit 7 and moves
;; it to bit 6; ROL moves the bits back afterwards.
;; In:    A = the number, the control block's first byte, Y = 0, OS_X/OS_Y = the control block, carry = clear
;; Uses:  A, X, Y, NFS_OSWORD_POINTER, NFS_RECEIVE_NUMBER
NFS_OSWORD_RECEIVE = $8F7C

NFS_OSWORD_RECEIVE_FIND_FREE = $8F8D

NFS_OSWORD_RECEIVE_ALLOCATED = $8FA1

NFS_OSWORD_RECEIVE_BLOCK = $8FA6

NFS_OSWORD_RECEIVE_READ = $8FBC

NFS_OSWORD_RECEIVE_COPY = $8FBD

NFS_OSWORD_RECEIVE_NOT_OPEN = $8FCA

NFS_OSWORD_RECEIVE_FAIL = $8FCF

NFS_OSWORD_RECEIVE_DONE = $8FD1

;; Sets the buffer of the control block that OSWORD &14 transmits from, offset &18 of the second page, to the
;; caller's control block.
;;
;; The buffer starts at the control block plus one plus the carry, and ends at the control block plus its byte 1.
;; In:    OS_X/OS_Y = the control block, carry = added to the start
;; Out:   Y = NFS_OSWORD_14_END+1
;; Uses:  A
;; Entry: SET_OSWORD_14_POINTER = stores A and OS_Y plus the carry at offsets Y and Y+1 of the second page
SET_OSWORD_14_BUFFER = $8FD5

SET_OSWORD_14_POINTER = $8FE6

;; OSWORD &14: sends a command to the file server and receives its reply, or makes OS procedure calls to another
;; station.
;;
;; The first byte of the control block at OS_X/OS_Y picks the operation:
;;
;; - 0: the block, from byte 2, is a file server command. Bytes 2 and 4-6 are filled in with the reply port, &90,
;;   and the three handles from NFS_URD, so the caller gives the function code in byte 3, the data from byte 7
;;   and in byte 1 the offset of the end of the command. The command goes to the file server's port &99 through
;;   <NFS_COMMAND_BLOCK>, and the reply comes back over the block, from byte 2. ESCAPE can abandon the transmission's
;;   retries, but not the wait for the reply, which ends only with the reply or "No reply".
;; - 1: bytes 1 and 2 are a station and network; the text from byte 3, up to a carriage return (sent) or a zero (not
;;   sent), goes to that station one character at a time, each as OS procedure call 0, which puts it in that
;;   station's keyboard buffer. A short pause follows each.
;; - 2 or more: bytes 1 and 2 are a station and network, which is sent OS procedure call 3, which
;;   makes the NFS there raise error 0.
;;
;; The NFS's service call 8 handler, <SERVICE_UNRECOGNISED_OSWORD>, comes here with OSWORD &14.
;; In: A = the control block's first byte, Y = 0, OS_X/OS_Y = the control block
;; Uses: A, X, Y, NFS_BLOCK_POINTER
;; See: <SET_OSWORD_14_BUFFER>, <TRANSMIT>, <AWAIT_RECEPTION>, <BUILD_OS_PROCEDURE_BLOCK>
NFS_OSWORD_14 = $8FF0

NFS_OSWORD_14_TEMPLATE = $8FF6

NFS_OSWORD_14_STORE = $8FFE

NFS_OSWORD_14_HANDLES = $9015

NFS_OSWORD_14_STATION = $903E

NFS_OSWORD_14_CHARACTER = $9055

NFS_OSWORD_14_PAUSE = $9068

NFS_OSWORD_14_DONE = $9070

NFS_OSWORD_14_ERROR = $9071

;; Enables interrupts and transmits the control block at NFS_BLOCK_POINTER.
;; Uses: A, X, Y
;; See: <TRANSMIT>
TRANSMIT_WITH_INTERRUPTS = $907C

;; The NFS's NETV handler: carries out NETV reasons 0-8, returning the registers as each reason's routine leaves them.
;;
;; The MOS calls NETV for the printer drivers (reasons 0-3 and 5, with Y the printer type), for OSWRCH (4), OSRDCH
;; (6), OSBYTE (7) and OSWORD (8) when OSBYTEs &CE-&D0 ask for them, and with &0D when a line has been read. Each
;; routine is entered with X = the reason, A = OS_A and Y as the MOS gave it. They return results by changing the
;; registers and flags stacked here: the stacked flags are at STACK+6,X after a TSX in the routine, A at STACK+5,X, X
;; at STACK+4,X and Y at STACK+3,X.
;; In: A = the reason, Y = depends on the reason
;; Out: A, X, Y = as on entry, but for OSBYTE (7) the controlling station's results
;; See: <NETV_ROUTINES_LOW>
NETV_HANDLER = $9080

NETV_HANDLER_EXIT = $9092

;; Calls the routine for a NETV reason, through <NETV_ROUTINES_LOW> and <NETV_ROUTINES_HIGH>.
;; In: X = the reason
;; Out: A = OS_A on entry to the routine
NETV_DISPATCH = $9099

;; The low bytes of the NETV routines' addresses less one, indexed by the reason; the high bytes follow.
;; See: <NETV_DISPATCH>
NETV_ROUTINES_LOW = $90A4

;; The high bytes of the NETV routines' addresses less one, indexed by the reason.
;; See: <NETV_ROUTINES_LOW>
NETV_ROUTINES_HIGH = $90AD

;; NETV 4: passes a character OSWRCH is printing to the controlling station, and lets OSWRCH print it here as well.
;; In: Y = the character
;; Uses: A, X, Y
;; See: <SEND_REMOTE_MESSAGE>
NETV_OSWRCH = $90B6

;; Sends a message to the station controlling this one: its type and the bytes after it, through
;; <NFS_REMOTE_BLOCK> to port &93.
;;
;; The block's buffer is NFS_REMOTE_MESSAGE to &DE, as <BUILD_REMOTE_BLOCK> sets it, unless <NETV_OSWORD> has moved
;; its end. Afterwards the block's control byte is left at &3F, which <NFS_OSBYTE_POLL_RECEIVE> looks for.
;; In: A = the message type
;; Out: X = 0
;; Uses: A, Y
;; Keeps: NFS_BLOCK_POINTER
SEND_REMOTE_MESSAGE = $90C4

;; NETV 7: passes an OSBYTE to the controlling station when it is one that concerns the keyboard or the display.
;;
;; The ten OSBYTEs in <REMOTE_OSBYTES> are sent as message type 2 and also carried out here. The five in
;; <REMOTE_OSBYTES_WITH_REPLY> are sent as type 3, and this station waits for the controller's reply on the same
;; block: four bytes that become the caller's Y, X, A and flags, with overflow set so that the MOS does not carry out
;; the call itself. OSBYTE &81 goes by its Y: a key scan (Y = &80-&FF) waits for a reply, a timed read with Y = 1-&7F
;; is sent without one, and one with Y = 0 is not sent.
;; In: A = the OSBYTE number, OS_A/OS_X/OS_Y = the call
;; Uses: A, X, Y
NETV_OSBYTE = $90E8

NETV_OSBYTE_SEND = $9101

NETV_OSBYTE_COPY = $910A

NETV_OSBYTE_COPY_LOOP = $910C

NETV_OSBYTE_WAIT = $9123

NETV_OSBYTE_RESULT_LOOP = $9130

NETV_OSBYTE_RESULT = $9134

NETV_OSBYTE_DONE = $913B

;; Looks an OSBYTE number up in <REMOTE_OSBYTES> and <REMOTE_OSBYTES_WITH_REPLY>.
;; In: A = the OSBYTE number, X = the last entry to look at
;; Out: zero = set when found, X = its entry
;; Keeps: A, Y
FIND_REMOTE_OSBYTE = $913C

FIND_REMOTE_OSBYTE_DONE = $9144

;; The OSBYTEs passed to the controlling station without waiting for a reply.
;; See: <NETV_OSBYTE>
REMOTE_OSBYTES = $9145

;; The OSBYTEs passed to the controlling station, which answers them; they follow <REMOTE_OSBYTES>.
;; See: <NETV_OSBYTE>
REMOTE_OSBYTES_WITH_REPLY = $914F

;; NETV 8: passes SOUND and ENVELOPE (OSWORDs 7 and 8) to the controlling station, which makes the sound.
;;
;; The message is type 1: the OSWORD number at NFS_REMOTE_MESSAGE+1, then the control block from +2. Fifteen bytes
;; of the block are copied, but the remote block's buffer is lengthened only to end at &E9, which is exclusive, so
;; the message sent is sixteen bytes, with fourteen of the block (it stays so for later messages). It falls through
;; into <BUILD_OS_PROCEDURE_BLOCK>.
;; In: A = the OSWORD number, OS_X/OS_Y = the control block
;; Uses: A, X, Y, NFS_BLOCK_POINTER
NETV_OSWORD = $9154

NETV_OSWORD_SEND = $915E

NETV_OSWORD_COPY = $9162

;; Builds the control block for an OS procedure call to another station, at NFS_PROCEDURE_BLOCK in the first
;; workspace page, from <OS_PROCEDURE_TEMPLATE>.
;;
;; The block sends the byte at NFS_PROCEDURE_DATA as OS procedure call 0; the caller has set the station and may
;; change the procedure number.
;; Out: NFS_BLOCK_POINTER = the block, carry = clear
;; Uses: A, X, Y
;; See: <BUILD_BLOCK>
BUILD_OS_PROCEDURE_BLOCK = $917F

;; Builds the control block for messages to the controlling station, at NFS_REMOTE_BLOCK in the second workspace
;; page, from <REMOTE_TEMPLATE>: control byte &80, port &93, its buffer NFS_REMOTE_MESSAGE to &DE.
;;
;; The caller sets the station.
;; Out: NFS_BLOCK_POINTER = the block, carry = set, from the NFS_TEMPLATE_END before the template
;; Uses: A, X, Y
;; See: <BUILD_BLOCK>
BUILD_REMOTE_BLOCK = $9188

;; Fills in a control block in the second workspace page from a template in <OS_PROCEDURE_TEMPLATE> and those after
;; it, working backwards.
;;
;; Each template byte is copied, except that NFS_TEMPLATE_SKIP leaves the block's byte alone, NFS_TEMPLATE_PAGE
;; stands for the workspace page's number (also stored in NFS_BLOCK_POINTER+1), and NFS_TEMPLATE_END, or running off
;; the start of the templates, ends it. NFS_BLOCK_POINTER is left at the block's first byte.
;; In: X = the template's last byte, as an offset from OS_PROCEDURE_TEMPLATE, Y = its offset in the page
;; Out: Y = the block's first byte, NFS_BLOCK_POINTER = the block when the template has a page byte
;; Uses: A, X
;; Entry: BUILD_BLOCK_LOOP = with overflow set, builds the block in the first workspace page instead
BUILD_BLOCK = $918C

BUILD_BLOCK_LOOP = $918D

BUILD_BLOCK_PAGE = $91A2

BUILD_BLOCK_STORE = $91A4

BUILD_BLOCK_FIRST_PAGE = $91AA

BUILD_BLOCK_NEXT = $91AC

BUILD_BLOCK_DONE = $91B0

;; The template of the OS procedure call block, at NFS_PROCEDURE_BLOCK in the first workspace page.
;; See: <BUILD_OS_PROCEDURE_BLOCK>
OS_PROCEDURE_TEMPLATE = $91B4

;; The template of the block for messages to the controlling station, at NFS_REMOTE_BLOCK in the second page.
;; See: <BUILD_REMOTE_BLOCK>
REMOTE_TEMPLATE = $91C3

;; The template of the block that sends the printer buffer, at NFS_PRINT_BLOCK in the second page, from its port
;; on: <SEND_PRINT_BUFFER> sets the control byte, the pages and the end.
;; See: <SEND_PRINT_BUFFER>
PRINT_TEMPLATE = $91D0

;; NETV 5: OSBYTE 5 is selecting a printer type. Selecting the network printer empties the printer's block and sets
;; NFS_PRINT_STATE to &41; any other type leaves NFS_PRINT_STATE at A, 5.
;; In: A = 5, X = 5, OS_X = the new printer type
;; Uses: A (&41 for the network printer), X
NETV_PRINTER_TYPE = $91DB

NETV_PRINTER_TYPE_SET = $91E7

NETV_PRINTER_DONE = $91E9

;; NETV 1-3 for the network printer, printer type 4.
;;
;; Reason 1, characters waiting in the printer buffer: takes them all into the network printer's buffer, sending
;; each block that fills, and returns with carry set, leaving the driver dormant. Reasons 2 and 3 go to
;; <NETV_PRINTER_VDU>.
;; In: X = the reason, Y = the printer type
;; Uses: A, X, Y
NETV_PRINTER = $91EA

NETV_PRINTER_DRAIN = $91F9

;; Puts a byte in the network printer's buffer.
;; In: A = the byte
;; Out: Y = the offset it went to
;; Keeps: A, X
ADD_TO_PRINT_BUFFER = $920F

;; NETV 2 and 3, VDU 2 and VDU 3, for the network printer.
;;
;; Puts a marker in the buffer, 0 for VDU 2 or 3 for VDU 3. When VDU 2 comes after VDU 3, or VDU 3 after VDU 2, the
;; buffer is sent, for VDU 3 after bit 0 of NFS_PRINT_STATE has been set (the control byte carries it). Then bit 0 of
;; NFS_PRINT_STATE is set for VDU 3 and cleared for VDU 2, and bits 1-3 cleared.
;; In: A = the reason, X = the reason less one
;; Uses: A, X, Y
NETV_PRINTER_VDU = $9218

NETV_PRINTER_VDU_STATE = $922A

;; Sends the network printer's buffer to the printer server, port &D1, and waits for its acknowledgement.
;;
;; The control byte is bits 0-6 of NFS_PRINT_STATE shifted left, with bit 0 the sequence bit, bit 7 of
;; NFS_PRINT_STATE, which is then flipped for the next block. The buffer is emptied.
;; Out: carry = clear
;; Uses: A, X, Y, NFS_BLOCK_POINTER
;; See: <PRINT_TEMPLATE>, <SEND_SEQUENCED_BLOCK>
SEND_PRINT_BUFFER = $9237

;; Transmits a control block, then waits for the acknowledgement, a reply whose control byte has the same bit 0.
;;
;; The data transfers to the file server number their blocks with a bit for each file in NFS_SEQUENCE_BITS; the
;; network printer numbers them with bit 7 of NFS_PRINT_STATE, already in the control byte. The acknowledgement is
;; received over the same block, on port &90 for the file server or &D1 for the printer server. ESCAPE can abandon
;; the transmission's retries when NFS_ESCAPE_ENABLE allows it, but not the wait for the acknowledgement, which
;; ends only with one or "No reply".
;; In: A = the file's bit in NFS_SEQUENCE_BITS, or 0 for the printer, X/Y = the control block
;; Out: A = NFS_SEQUENCE_BITS with that bit flipped
;; Uses: X, Y, NFS_BLOCK_POINTER
;; See: <TRANSMIT>, <AWAIT_RECEPTION>
SEND_SEQUENCED_BLOCK = $9266

SEND_SEQUENCED_BLOCK_BIT = $9272

SEND_SEQUENCED_BLOCK_PORT = $928F

SEND_SEQUENCED_BLOCK_WAIT = $9297

;; OS procedure call 2 (the NFS's language entry with X = 2): collects this machine's screen state at
;; NFS_SCREEN_STATE in the second workspace page, where the calling station can read it.
;;
;; From &E9: the screen start address, the MOS's byte address (two bytes; the 6845 is given it divided by eight in
;; modes 0-6, and converted otherwise in mode 7); the physical colours of logical colours
;; 0-15 (sixteen bytes); the screen mode; the bottom of that mode's screen memory (two bytes); then the two flashing
;; colours' durations. It falls into <RESTORE_PROTECTION>.
;; Uses: A, X, Y
;; Keeps: NFS_SCREEN_STATE_INDEX
;; See: <NFS_PROCEDURE_CALL>
READ_SCREEN_STATE = $92AB

READ_SCREEN_STATE_PALETTE = $92C2

;; Restores NFS_PROTECTION from NFS_SAVED_PROTECTION, as it was before the immediate operation that is ending.
;; Uses: A
;; Keeps: X, Y
RESTORE_PROTECTION = $92F0

;; Stores the screen mode, the bottom of its screen memory and the two flashing colours' durations, for
;; <READ_SCREEN_STATE>.
;; In: NFS_BLOCKS_PAGE = where the mode goes, Y = 0, NFS_SCREEN_STATE_INDEX = 0
;; Out: NFS_BLOCKS_PAGE = the last byte stored, X = 0
;; Uses: A, Y
STORE_SCREEN_MODE = $92F7

;; Makes the next OSBYTE in <NFS_SCREEN_STATE_OSBYTES> and stores the X it returns in the next byte of the second
;; workspace page.
;; In: NFS_BLOCKS_PAGE = the byte before
;; Out: NFS_BLOCKS_PAGE = the byte stored, X = 0, Y = the OSBYTE's Y
;; Uses: A
;; Entry: STORE_OSBYTE = makes the OSBYTE with the X given, not 0
STORE_OSBYTE_READ = $9308

STORE_OSBYTE = $930A

;; The OSBYTEs <STORE_SCREEN_MODE> makes, in order.
NFS_SCREEN_STATE_OSBYTES = $931E

;; The ROM address of the zero page part, which <START_TUBE> copies to TUBE_BRK_HANDLER.
TUBE_ZERO_PAGE_IMAGE = $9321

;; The ROM address of the part in pages four to six, which <START_TUBE> copies to TUBE_ENTRY_CODE.
TUBE_PAGES_IMAGE = $9362

;; Starts transmitting the frame a transmit control block describes.
;; See: <TX_START>
ECONET_TRANSMIT = $9630

;; Starts the Econet: resets the 68B54, reads whether a Tube is fitted, and claims the NMI.
;; See: <INITIALISE_ECONET>
ECONET_INITIALISE = $9633

;; The NFS's service call &0C, NMI claim: gives up the NMI once no frame is in progress.
;; See: <GIVE_UP_NMI>
NFS_SERVICE_NMI_CLAIM = $9636

;; The NFS's service call &0B, NMI release: takes the NMI back and copies the NMI code to page &0D.
;; See: <TAKE_NMI>
NFS_SERVICE_NMI_RELEASE = $9639

;; Service call 5, an unrecognised interrupt: runs an immediate operation another station asked for.
;;
;; The NMI handlers cannot run a remote JSR, a procedure call, HALT or CONTINUE themselves, so <RAISE_IMMEDIATE_IRQ>
;; sets the system VIA's shift register running, and its interrupt comes here. This restores the shift register's
;; mode and turns its interrupt off, then runs the operation in <ECONET_IRQ_OPERATION> through <IRQ_OPERATIONS>.
;; A remote JSR, user procedure or OS procedure first protects the station from further ones, saving the protection
;; in <NFS_SAVED_PROTECTION> for the NFS to restore.
;; In: A = 5
;; Out: A = 0 when the interrupt was the shift register's, otherwise 5
;; Keeps: X, Y
;; See: <IRQ_OPERATIONS>, <IMMEDIATE_IRQ_DONE>
SERVICE_UNRECOGNISED_INTERRUPT = $963C

SERVICE_UNRECOGNISED_INTERRUPT_OURS = $9646

SERVICE_UNRECOGNISED_INTERRUPT_RUN = $9672

;; Starts the Econet: resets the 68B54, reads whether a Tube is fitted, asks the NMI's owner to give it up, and takes
;; it.
;;
;; It issues service call &0C (NMI claim) through OSBYTE &8F, then falls through into <TAKE_NMI>.
;; Uses: A, X, Y
;; See: <ECONET_INITIALISE>, <TAKE_NMI>
INITIALISE_ECONET = $967A

;; Takes the NMI: copies the NMI code to &0D00 and makes the Econet ready to receive.
;;
;; The NMI code is given this ROM's number, and the scout's source the station's number and network 0. The Econet is
;; free to transmit, the NFS owns the NMI, and the NMIs are let through. This is service call &0B, NMI release; it
;; takes the NMI whoever released it.
;; Out: Y = 0
;; Uses: A
;; See: <NFS_SERVICE_NMI_RELEASE>, <NFS_NMI>, <GIVE_UP_NMI>
TAKE_NMI = $9698

TAKE_NMI_COPY = $969A

;; The NMI handler while nothing is happening: takes a scout's first byte, its destination station.
;;
;; A frame for this station, or for station &FF (marked a broadcast), goes on to <RECEIVE_SCOUT_NETWORK>; any other
;; is discontinued.
;; See: <RECEIVE_SCOUT_NETWORK>, <WAIT_FOR_SCOUT>
RECEIVE_SCOUT = $96BF

RECEIVE_SCOUT_FOR_US = $96D7

;; The NMI handler for a scout's second byte, its destination network: 0 for this network, or &FF.
;;
;; Network 0 clears <ECONET_FRAME>, so a frame to station &FF is a broadcast only on network &FF. Another network's
;; frame is discontinued. The rest goes on to <RECEIVE_SCOUT_BODY>.
;; Entry: RECEIVE_SCOUT_IGNORE = discontinues the frame being received and waits for the next
;; See: <RECEIVE_SCOUT>, <RECEIVE_SCOUT_BODY>
RECEIVE_SCOUT_NETWORK = $96DC

RECEIVE_SCOUT_IGNORE = $96EA

RECEIVE_SCOUT_NETWORK_LOCAL = $96F2

RECEIVE_SCOUT_NETWORK_START = $96F5

;; Ends a scout that went wrong: resets the 68B54 if a byte or an address was waiting, then listens again.
;; See: <RESET_ADLC>, <END_FRAME>
RECEIVE_SCOUT_ERROR = $96FE

RECEIVE_SCOUT_ERROR_LISTEN = $970B

;; The NMI handler for the rest of a scout: reads it into <ECONET_RX_SCOUT>, two bytes at a time, then acts on it.
;;
;; At the frame's end, or after twelve bytes, it takes the last byte with the frame-valid status. It then turns the
;; receiver off and the transmitter on, ready to acknowledge, and marks the Tube unclaimed for this frame. Port 0 goes
;; to <IMMEDIATE_OPERATION>. Otherwise it looks for an open receive control block that matches: the NFS's own at
;; &00C0 while bit 7 of <NFS_LISTENING> is set, then the user's in the page <ECONET_RX_BLOCKS_PAGE>, twelve bytes
;; apiece, while bit 6 is set. A block matches when its control byte is &7F, its port is 0 or the scout's, and its
;; station is 0 or its station and network are the scout's source. A zero control byte ends the search, and so does
;; the end of the page. A broadcast drops RTS, as no acknowledgement follows.
;; Entry: RECEIVE_SCOUT_ACCEPT = sets the buffer up from the control block at <ECONET_BLOCK> and acknowledges,
;;   SEND_SCOUT_ACK = acknowledges the scout
;; See: <RECEIVE_SCOUT_NETWORK>, <SET_UP_TRANSFER>, <SCOUT_ACK_SENT>
RECEIVE_SCOUT_BODY = $970E

RECEIVE_SCOUT_BODY_LOOP = $9713

RECEIVE_SCOUT_BODY_SECOND = $9723

RECEIVE_SCOUT_BODY_END = $9738

RECEIVE_SCOUT_PORT = $9761

RECEIVE_SCOUT_FIND = $976B

RECEIVE_SCOUT_FIND_FROM = $9774

RECEIVE_SCOUT_FIND_LOOP = $9778

RECEIVE_SCOUT_FIND_STATION = $978C

RECEIVE_SCOUT_FIND_NEXT = $979E

RECEIVE_SCOUT_NO_BLOCK = $97AB

RECEIVE_SCOUT_USER_BLOCKS = $97AE

RECEIVE_SCOUT_ACCEPT = $97B9

SEND_SCOUT_ACK = $97CB

;; The NMI handler once the scout's acknowledgement has gone: turns to receiving, for the data frame.
;; See: <RECEIVE_DATA_FRAME>
SCOUT_ACK_SENT = $97DC

;; The NMI handler for the data frame's first byte, which must be this station's number.
;; See: <RECEIVE_DATA_NETWORK>
RECEIVE_DATA_FRAME = $97E6

;; The NMI handler for the data frame's second byte, which must be network 0, then its source and its data.
;;
;; The source's two bytes are read and not checked. The data goes to <RECEIVE_MEMORY_DATA>, or to
;; <RECEIVE_TUBE_DATA> when it goes through the Tube; each handler is run at once when the 68B54 has another interrupt
;; waiting.
;; Entry: RECEIVE_DATA_SOURCE = reads the source, RECEIVE_DATA_START = goes on to the data, as when a PEEK's or
;;   machine type's reply follows its header
;; See: <RECEIVE_DATA_FRAME>, <RECEIVE_MEMORY_DATA>, <RECEIVE_TUBE_DATA>
RECEIVE_DATA_NETWORK = $97FA

RECEIVE_DATA_SOURCE = $9810

RECEIVE_DATA_START = $981B

RECEIVE_DATA_START_TUBE = $982E

;; Abandons the frame being received, or the transmission waiting for a reply.
;;
;; While <ECONET_FRAME_REPLY> is set the exchange ends as a failed transmission, with "Net Error" in the transmit
;; control block. Otherwise the 68B54 is reset and the Econet listens again.
;; Entry: DISCARD_FRAME_RESET = resets the 68B54 and ends the frame
;; See: <TX_NET_ERROR>, <END_FRAME>
DISCARD_FRAME = $9835

DISCARD_FRAME_RESET = $983D

;; The NMI handler for a data frame's data, into memory: two bytes at a time at <ECONET_BUFFER>, Y = <ECONET_INDEX>.
;;
;; A first byte with no room left discards the frame. At the frame's end it takes the last byte with the frame-valid
;; status, if there is room, and goes on to <DATA_FRAME_RECEIVED>; a frame that is not valid is discarded.
;; Entry: RECEIVE_MEMORY_DATA_LAST_BYTE = with zero set discards the frame, otherwise stores the last byte
;; See: <SET_UP_TRANSFER>, <DATA_FRAME_RECEIVED>
RECEIVE_MEMORY_DATA = $9843

RECEIVE_MEMORY_DATA_LOOP = $9848

RECEIVE_MEMORY_DATA_SECOND = $9858

RECEIVE_MEMORY_DATA_SECOND_BYTE = $985F

RECEIVE_MEMORY_DATA_NEXT = $986F

RECEIVE_MEMORY_DATA_END = $9877

RECEIVE_MEMORY_DATA_LAST_BYTE = $988E

RECEIVE_MEMORY_DATA_DONE = $989D

;; The NMI handler for a data frame's data through the Tube: two bytes at a time to register 3, counting
;; <ECONET_COUNT> up to zero.
;;
;; A first byte with no room left discards the frame. At the frame's end a last byte that came alone is kept in
;; <ECONET_ODD_BYTE>, with <ECONET_FRAME_ODD_BYTE> set, for <FINISH_TUBE_TRANSFER> to send once the two-byte transfer
;; is over; it too needs room. A frame that is not valid is discarded. Falls through into <DATA_FRAME_RECEIVED>.
;; See: <SET_UP_TRANSFER>, <COUNT_TUBE_BYTE>, <DATA_FRAME_RECEIVED>
RECEIVE_TUBE_DATA = $98A0

RECEIVE_TUBE_DATA_LOOP = $98A3

RECEIVE_TUBE_DATA_END = $98C3

;; Ends a data frame received: finishes a PEEK's or machine type's reply, or sends the final acknowledgement.
;;
;; A reply ends the transmission that asked for it. For a reply across the Tube, the transmit control block's end
;; address is set to the address after the last byte received; for one into memory it stays as it was asked for, so
;; it is not the length received.
;; Entry: SEND_FINAL_ACK = sends the final acknowledgement
;; See: <FINISH_TUBE_TRANSFER>, <TX_SUCCEEDED>, <FINAL_ACK_SENT>
DATA_FRAME_RECEIVED = $98EE

SEND_FINAL_ACK = $98F9

;; Starts an acknowledgement, or a reply in its place: sends the received scout's source as the frame's destination.
;;
;; The 68B54 must already be set to transmit. The next NMI sends this station's number and network 0
;; (<SEND_ACK_SOURCE>). A frame that already went wrong is discarded.
;; In: A/Y = the NMI handler to install once the frame has ended, low byte in A
;; See: <SEND_ACK_SOURCE>, <ECONET_AFTER_ACK>
SEND_ACK = $9907

;; The NMI handler that sends an acknowledgement's source, this station and network 0, and ends the frame.
;;
;; A reply (<ECONET_FRAME_REPLY>) goes on to send its data instead. Otherwise the frame ends after these bytes, and the
;; handler <SEND_ACK> was given is installed.
;; Entry: SEND_ACK_FAILED = discards the frame
;; See: <SEND_ACK>, <SEND_DATA_START>
SEND_ACK_SOURCE = $9925

SEND_ACK_REPLY = $9948

SEND_ACK_FAILED = $994B

;; Ends a data transfer through the Tube: sets the control block's end address and sends a last odd byte.
;;
;; The end address becomes the address after the last byte transferred. A byte kept in <ECONET_ODD_BYTE> is then
;; written to the second processor with a one-byte transfer at that address, and the end address moved past it.
;; In: ECONET_BLOCK = the control block, ECONET_COUNT = as the transfer left it
;; Out: A = &FF and zero clear after a Tube transfer; zero set when the data was not for the Tube
;; Keeps: X
;; See: <SET_UP_TRANSFER>, <RECEIVE_TUBE_DATA>
FINISH_TUBE_TRANSFER = $994E

FINISH_TUBE_TRANSFER_END = $9959

FINISH_TUBE_TRANSFER_STEP = $9987

FINISH_TUBE_TRANSFER_TUBE = $9992

FINISH_TUBE_TRANSFER_DONE = $9994

;; The NMI handler once the final acknowledgement has gone: completes the reception.
;;
;; A frame to a port, and a POKE, are complete; a remote JSR or procedure call goes on to <PROCEDURE_RECEIVED>.
;; See: <COMPLETE_RECEPTION>, <PROCEDURE_RECEIVED>
FINAL_ACK_SENT = $9995

;; Completes a reception: fills in the receive control block, then ends the frame.
;;
;; The block's end address becomes the address after the last byte received. For a port, its control byte gets the
;; scout's with bit 7 set, and its port, station and network the scout's.
;; In: ECONET_BLOCK = the receive control block
;; See: <FINISH_TUBE_TRANSFER>, <END_FRAME>
COMPLETE_RECEPTION = $99A4

COMPLETE_RECEPTION_END = $99B2

COMPLETE_RECEPTION_BLOCK = $99BB

;; Ends a frame: releases the Tube if this frame used it, sets the 68B54 listening, and waits for the next scout.
;;
;; Runs within an NMI, returning from it; it is also installed as a handler, to run when a reply has gone.
;; Entry: END_FRAME_LISTEN = only sets the 68B54 listening and waits, WAIT_FOR_SCOUT = only waits
;; See: <RECEIVE_SCOUT>, <RELEASE_TUBE>, <SET_ADLC_LISTENING>
END_FRAME = $99DB

END_FRAME_LISTEN = $99E8

WAIT_FOR_SCOUT = $99EB

;; Receives a broadcast: copies the eight bytes the scout carried to the receive block's buffer, then completes.
;;
;; A buffer too small for all eight discards the frame.
;; In: ECONET_BLOCK = the receive control block, its buffer set up by <SET_UP_TRANSFER>
;; See: <COMPLETE_RECEPTION>
RECEIVE_BROADCAST = $99F2

RECEIVE_BROADCAST_LOOP = $99FF

RECEIVE_BROADCAST_NEXT = $9A0D

RECEIVE_BROADCAST_DONE = $9A14

RECEIVE_BROADCAST_TUBE = $9A19

;; Releases the Tube, unless bit 7 of <ECONET_TUBE_GUARD> is set; either way clears that bit.
;;
;; Each frame sets the bit as it starts, and <SET_UP_TRANSFER> calls this once after claiming the Tube, which only
;; clears it. So <END_FRAME> releases the Tube only when this frame claimed it.
;; Uses: A
;; Keeps: X, Y
RELEASE_TUBE = $9A2B

RELEASE_TUBE_DONE = $9A34

;; Counts a byte through the Tube: adds one to the four bytes of <ECONET_COUNT>.
;; Out: zero = the count has reached 0, so the buffer is full
;; Keeps: A, X, Y
COUNT_TUBE_BYTE = $9A37

COUNT_TUBE_BYTE_DONE = $9A45

;; Acts on a scout to port 0, an immediate operation, through <RX_OPERATIONS>.
;;
;; A control byte outside &81-&88 is discarded. PEEK, POKE, JSR, the procedure calls and HALT are refused, and the
;; Econet listens again, when their bit of <NFS_PROTECTION> is set; CONTINUE and the machine type are always
;; answered.
;; Entry: RECEIVE_BROADCAST_FULL = ends a broadcast whose buffer filled, RECEIVE_BROADCAST_TUBE_FULL = the same
;;   through the Tube, IMMEDIATE_REFUSED = discards the frame
;; See: <RX_OPERATIONS>, <RECEIVE_SCOUT_BODY>
IMMEDIATE_OPERATION = $9A46

IMMEDIATE_OPERATION_PROTECTED = $9A5D

IMMEDIATE_OPERATION_RUN = $9A63

RECEIVE_BROADCAST_FULL = $9A6E

RECEIVE_BROADCAST_TUBE_FULL = $9A70

IMMEDIATE_REFUSED = $9A76

;; The routines that receive each immediate operation, &81-&88, as the low bytes of their addresses less one.
;; See: <IMMEDIATE_OPERATION>
RX_OPERATIONS = $9A79

;; Receives a remote JSR, user procedure or OS procedure call: keeps its address and takes the arguments.
;;
;; The arguments go to offset &82 of the page <NFS_WORKSPACE_PAGE> points into, up to the page's end, and the scout's
;; four further bytes to <ECONET_PROCEDURE_ADDRESS>. Then it acknowledges the scout.
;; See: <PROCEDURE_RECEIVED>, <SEND_SCOUT_ACK>
RECEIVE_PROCEDURE_CALL = $9A81

RECEIVE_PROCEDURE_CALL_ADDRESS = $9A93

;; Receives a POKE: the scout's further bytes, laid out as a control block's start and end addresses, say where the
;; data goes.
;; See: <RECEIVE_SCOUT_ACCEPT>
RECEIVE_POKE = $9A9F

;; Receives a request for the machine type: replies with the four bytes at <ECONET_MACHINE_TYPE_BYTES>.
;; See: <SEND_REPLY>
RECEIVE_MACHINE_TYPE = $9AAA

;; Receives a PEEK: replies with the memory between the start and end addresses the scout's further bytes give.
;;
;; A PEEK of the second processor's memory that cannot claim the Tube is ignored.
;; Entry: SEND_REPLY = replies with the data <ECONET_BUFFER> describes, RECEIVE_HALT = acknowledges a HALT or
;;   CONTINUE, which <SERVICE_UNRECOGNISED_INTERRUPT> then runs
;; See: <SET_UP_TRANSFER>, <SEND_ACK>, <RAISE_IMMEDIATE_IRQ>
RECEIVE_PEEK = $9ABC

SEND_REPLY = $9ACE

RECEIVE_HALT = $9AD6

;; Finishes receiving a remote JSR or procedure call, then has <SERVICE_UNRECOGNISED_INTERRUPT> run it.
;;
;; Just before the arguments, at offsets &7F-&81 from <NFS_WORKSPACE_PAGE>, it stores the number of argument bytes plus
;; two, and the caller's station and network.
;; See: <RECEIVE_PROCEDURE_CALL>, <RAISE_IMMEDIATE_IRQ>
PROCEDURE_RECEIVED = $9AE7

;; Hands an immediate operation to the foreground: keeps its control byte and starts the system VIA's shift register,
;; whose interrupt follows eight clocks later.
;;
;; The shift register's mode is saved in <ECONET_SAVED_SHIFT_MODE> and its interrupt enabled; reading the shift
;; register starts it. <SERVICE_UNRECOGNISED_INTERRUPT> takes the interrupt. Runs as an NMI handler after a HALT's or
;; CONTINUE's acknowledgement, and ends by listening for the next scout.
;; Entry: IMMEDIATE_DONE = listens for the next scout
;; See: <SERVICE_UNRECOGNISED_INTERRUPT>, <END_FRAME>
RAISE_IMMEDIATE_IRQ = $9AFD

IMMEDIATE_DONE = $9B1D

;; The routines that run immediate operations &83-&87 in the foreground, as the low bytes of their addresses less one.
;; See: <SERVICE_UNRECOGNISED_INTERRUPT>
IRQ_OPERATIONS = $9B20

;; Runs a remote JSR: calls the address another station gave, which returns to <IMMEDIATE_IRQ_DONE>.
;; In: ECONET_PROCEDURE_ADDRESS = the address
RUN_JSR = $9B25

;; Runs a user procedure call: raises event 8, the Econet event, with the address another station gave in X and A.
;; In: ECONET_PROCEDURE_ADDRESS = the address: X gets its low byte and A the next
;; See: <IMMEDIATE_IRQ_DONE>
RUN_USER_PROCEDURE = $9B2E

;; Runs an OS procedure call: calls the ROM's language entry, <NFS_LANGUAGE_ENTRY>, which runs the NFS's OS procedure X.
;; In: ECONET_PROCEDURE_ADDRESS = the procedure's number, for X, and a byte for Y
;; See: <IMMEDIATE_IRQ_DONE>
RUN_OS_PROCEDURE = $9B3C

;; Runs a HALT: marks the station halted and waits, with interrupts enabled, until a CONTINUE clears the mark.
;;
;; A HALT while halted does nothing. The CONTINUE arrives as another interrupt, which <RUN_CONTINUE> handles.
;; See: <RUN_CONTINUE>, <IMMEDIATE_IRQ_DONE>
RUN_HALT = $9B48

RUN_HALT_WAIT = $9B58

;; Runs a CONTINUE: clears the halted mark, letting a waiting <RUN_HALT> go on.
;; See: <RUN_HALT>
RUN_CONTINUE = $9B5F

;; Ends an immediate operation run in the foreground: restores Y and X, which
;; <SERVICE_UNRECOGNISED_INTERRUPT> pushed, and claims the interrupt.
;; Out: A = 0, the service call claimed
IMMEDIATE_IRQ_DONE = $9B67

;; Starts transmitting the exchange a transmit control block describes, and returns once the scout has begun.
;;
;; The caller has taken <NFS_TRANSMIT_FREE>. The scout's destination, control byte and port come from the block. For an
;; immediate operation its further bytes are the remote address and, for PEEK and POKE, the remote end address, the
;; remote address plus the buffer's length; the scout's length and the exchange's flags come from <SCOUT_LENGTHS> and
;; <IMMEDIATE_FLAGS>. It then waits for the line: with the clock present, it waits for the 68B54 to see the line idle
;; and its CTS bit set, with NMIs held back, trying &30000 times. With the line taken, the scout is sent by the NMI
;; handler <SEND_SCOUT>, while this sets up the data through <TX_OPERATIONS> or for a port. The NMI handlers finish
;; the exchange and put the result in the block's control byte, freeing <NFS_TRANSMIT_FREE>. A result found here goes
;; in at once: &44 for a bad control byte, &43 "No Clock", or &40 "Line Jammed".
;; In: ECONET_TX_BLOCK = the transmit control block
;; Keeps: X
;; See: <ECONET_TRANSMIT>, <SEND_SCOUT>, <TX_OPERATIONS>
TX_START = $9B6E

TX_CONTROL = $9B86

TX_LENGTH = $9B9A

TX_IMMEDIATE = $9BB1

TX_REMOTE = $9BBB

TX_WAIT = $9BC5

TX_WAIT_LOOP = $9BDD

TX_WAIT_AGAIN = $9BFB

TX_BAD_CONTROL = $9C11

TX_JAMMED = $9C15

TX_NO_CLOCK = $9C21

TX_RESULT = $9C23

TX_LINE_TAKEN = $9C2F

;; The routines that set up the data for transmitting each immediate operation, &81-&88, as the low bytes of their
;; addresses less one.
;; See: <TX_START>
TX_OPERATIONS = $9C63

;; Sets up for a machine type request: the reply comes to the transmit control block's buffer.
;;
;; The routines from here to <TX_RETURN> end <TX_START>, with its saved X and status on the stack.
;; Entry: TX_PEEK = sets up a PEEK, whose reply comes to the buffer, TX_POKE = sets up a POKE, sending the
;;   buffer, TX_PORT = sets up a frame to a port, TX_PROCEDURE_CALL = sets up a remote JSR or procedure
;;   call, sending the buffer as its arguments, TX_RETURN = returns from <TX_START>
;; See: <TX_OPERATIONS>, <SET_UP_TRANSFER>
TX_MACHINE_TYPE = $9C6B

TX_PEEK = $9C6F

TX_POKE = $9C73

TX_REMOTE_END = $9C75

TX_REMOTE_END_LOOP = $9C7C

TX_PORT = $9C8E

TX_BROADCAST_DATA = $9CA4

TX_PORT_DATA = $9CB0

TX_PROCEDURE_CALL = $9CB5

TX_TUBE_TYPE = $9CB7

TX_BUFFER = $9CBA

TX_RETURN = $9CC5

;; The NMI handler that sends the scout from <ECONET_SCOUT>, two bytes at a time, then ends the frame.
;;
;; A transmitter with no room for more fails the transmission with "Net Error".
;; Entry: NOT_LISTENING = fails the transmission with "Not listening", TX_FAILED = fails it with the result in
;;   A, after a delay that is different for each station
;; See: <TX_START>, <SCOUT_SENT>, <TX_DONE>
SEND_SCOUT = $9CCC

SEND_SCOUT_LOOP = $9CD2

NOT_LISTENING = $9CF2

SEND_SCOUT_UNDERRUN = $9CF6

TX_FAILED = $9CFD

TX_FAILED_DELAY = $9D00

SEND_SCOUT_LAST = $9D08

;; The NMI handler once the scout has gone: turns to receiving its acknowledgement.
;;
;; A broadcast has succeeded. A HALT or CONTINUE, and a PEEK or machine type, wait for the frame that ends the
;; exchange; anything else waits for the scout's acknowledgement.
;; See: <RECEIVE_SCOUT_ACK>, <WAIT_FOR_FINAL_ACK>
SCOUT_SENT = $9D14

SCOUT_SENT_NOT_BROADCAST = $9D21

SCOUT_SENT_ACK = $9D2B

;; The NMI handler for the scout acknowledgement's first byte, which must be this station's number.
;;
;; No frame at all means no station took the scout: "Not listening".
;; See: <RECEIVE_SCOUT_ACK_NETWORK>
RECEIVE_SCOUT_ACK = $9D30

;; The NMI handler for the scout acknowledgement's network, 0, and its source, which must be the scout's destination;
;; then starts the data frame.
;;
;; A valid acknowledgement turns the 68B54 to transmitting and sends the data frame's destination;
;; <SEND_DATA_SOURCE> follows, and <WAIT_FOR_FINAL_ACK> once the data has gone. Anything else fails the transmission
;; with "Net Error".
;; Entry: RECEIVE_SCOUT_ACK_FAILED = fails the transmission, RECEIVE_SCOUT_ACK_SOURCE = checks the source
;; See: <RECEIVE_SCOUT_ACK>, <SEND_DATA_SOURCE>
RECEIVE_SCOUT_ACK_NETWORK = $9D44

RECEIVE_SCOUT_ACK_FAILED = $9D58

RECEIVE_SCOUT_ACK_SOURCE = $9D5B

;; The NMI handler that sends the data frame's source, this station and network 0, then goes on to the data.
;;
;; The data comes from memory (<SEND_DATA>) or through the Tube (<SEND_TUBE_DATA>).
;; Entry: SEND_DATA_START = goes on to the data, as a PEEK's or machine type's reply does after its header
;; See: <RECEIVE_SCOUT_ACK_NETWORK>, <SEND_ACK_SOURCE>
SEND_DATA_SOURCE = $9DA3

SEND_DATA_START = $9DB3

SEND_DATA_START_TUBE = $9DC1

;; The NMI handler that sends the data from memory, two bytes at a time from <ECONET_BUFFER>, Y = <ECONET_INDEX>,
;; then ends the frame.
;;
;; At the buffer's end the frame ends after the bytes written. A reply then ends the exchange, through <END_FRAME>;
;; otherwise <ECONET_AFTER_ACK> is installed. A transmitter with no room for more fails: a reply is abandoned, and a
;; transmission ends with "Net Error".
;; Entry: SEND_DATA_LOOP = with overflow clear fails the frame, SEND_DATA_END = ends the frame
;; See: <SEND_DATA_SOURCE>, <SEND_TUBE_DATA>
SEND_DATA = $9DC8

SEND_DATA_LOOP = $9DCD

SEND_DATA_SECOND = $9DDD

SEND_DATA_NEXT = $9DED

SEND_DATA_END = $9DF5

SEND_DATA_END_AFTER_ACK = $9E06

;; The NMI handler that sends the data through the Tube, two bytes at a time from register 3, counting
;; <ECONET_COUNT> up to zero, then ends the frame as <SEND_DATA> does.
;; See: <SEND_DATA>, <SET_UP_TRANSFER>
SEND_TUBE_DATA = $9E0F

SEND_TUBE_DATA_LOOP = $9E12

SEND_TUBE_DATA_SECOND = $9E2A

SEND_TUBE_DATA_NEXT = $9E40

;; Fails a data frame the transmitter had no room for: abandons a reply, or ends a transmission with "Net Error".
;; See: <END_FRAME>, <TX_NET_ERROR>
SEND_DATA_FAILED = $9E48

;; The NMI handler once a frame this station sent has ended: turns to receiving the frame that ends the exchange.
;;
;; That is the final acknowledgement, a HALT's or CONTINUE's acknowledgement, or a PEEK's or machine type's reply.
;; See: <RECEIVE_FINAL_ACK>
WAIT_FOR_FINAL_ACK = $9E50

;; The NMI handler for the final acknowledgement's first byte, which must be this station's number.
;; See: <RECEIVE_FINAL_ACK_NETWORK>
RECEIVE_FINAL_ACK = $9E5C

;; The NMI handler for the final acknowledgement's network, 0, and its source, which must be the scout's
;; destination; then ends the transmission.
;;
;; A PEEK's or machine type's reply goes on to receive its data. Otherwise a valid frame is success, and anything
;; else "Net Error".
;; Entry: RECEIVE_FINAL_ACK_SOURCE = checks the source, TX_SUCCEEDED = ends the transmission with success,
;;   TX_NET_ERROR = ends it with "Net Error", TX_DONE = ends it with the result in A
;; See: <RECEIVE_FINAL_ACK>, <RECEIVE_DATA_START>, <END_FRAME>
RECEIVE_FINAL_ACK_NETWORK = $9E70

RECEIVE_FINAL_ACK_SOURCE = $9E84

RECEIVE_FINAL_ACK_VALID = $9EA1

TX_SUCCEEDED = $9EA8

TX_NET_ERROR = $9EAC

TX_DONE = $9EAE

;; The length of the scout for each immediate operation, &81-&88: the header, then the remote address and end address
;; as the operation needs them.
;; See: <TX_START>
SCOUT_LENGTHS = $9EBA

;; The flags each immediate operation, &81-&88, starts <ECONET_FRAME> with.
;; See: <TX_START>
IMMEDIATE_FLAGS = $9EC2

;; Sets up a control block's buffer for receiving or sending: in memory, or through the Tube.
;;
;; The Tube takes the data when one is fitted and the start address's top two bytes are not &FFFF. Then it sets
;; <ECONET_FRAME_TUBE>, puts the start less the end in <ECONET_COUNT>, claims the Tube and starts a transfer of
;; <ECONET_TUBE_TYPE> at the start address. Otherwise it sets <ECONET_INDEX>, <ECONET_PAGES> and <ECONET_BUFFER> so
;; that the start is <ECONET_BUFFER> plus <ECONET_INDEX> and the end falls where <ECONET_INDEX> wraps to 0 with
;; <ECONET_PAGES> run down to 0.
;; In: ECONET_BLOCK = the control block, ECONET_TUBE_TYPE = the Tube transfer type
;; Out: carry = set when the buffer is ready, clear when the Tube could not be claimed
;; Uses: A, Y
;; Keeps: X
;; Entry: SET_UP_MEMORY_TRANSFER = sets up a buffer in memory
;; See: <RELEASE_TUBE>, <FINISH_TUBE_TRANSFER>
SET_UP_TRANSFER = $9ECA

SET_UP_TRANSFER_COUNT = $9EE6

SET_UP_TRANSFER_DONE = $9F16

SET_UP_MEMORY_TRANSFER = $9F19

;; Resets the 68B54 and sets it up for the Econet, then sets it listening.
;;
;; Control register 1 resets both halves and selects control registers 3 and 4, which get eight-bit words and no
;; options. Falls through into <SET_ADLC_LISTENING>.
;; Uses: A
;; Keeps: X, Y
RESET_ADLC = $9F3D

;; Sets the 68B54 listening: the transmitter reset, the receive interrupt on, and the status cleared.
;; Uses: A
;; Keeps: X, Y
SET_ADLC_LISTENING = $9F4C

;; Gives up the NMI to another filing system, once no frame is in progress: service call &0C, NMI claim.
;;
;; If the NFS owns the NMI it waits until the handler is <RECEIVE_SCOUT> again, holds the NMIs back, marks the Econet
;; busy and the NMI not the NFS's, and returns the NFS's filing system number. Either way the 68B54 is left listening.
;; Out: Y = 5 when the NFS owned the NMI, otherwise unchanged
;; Uses: A
;; See: <NFS_SERVICE_NMI_CLAIM>, <TAKE_NMI>
GIVE_UP_NMI = $9F57

GIVE_UP_NMI_WAIT = $9F5C

GIVE_UP_NMI_LISTEN = $9F7A

;; The NFS's NMI code, which <TAKE_NMI> copies to &0D00, where the NMI vector points, whenever the NFS takes the NMI.
;;
;; It holds further NMIs back, saves A and Y (not X), pages this ROM in and jumps to the current handler, whose
;; address the handlers change in <NFS_NMI_JUMP>. <TAKE_NMI> puts this ROM's number in <NFS_NMI_ROM>.
;; See: <NFS_SET_NMI_HANDLER>, <TAKE_NMI>
NFS_NMI_IMAGE = $9F7D

;; Offers a service call to the DFS: the NFS's service handler calls or jumps here to pass each call on.
;; In: A = the service call, X = this ROM's number, Y = the call's parameter
DFS_SERVICE_ENTRY = $9F9D

;; Calls the current filing system's control entry, through FSCV.
;; In: A = the OSFSC reason, such as 6 to warn it that another filing system is taking over
DFS_CALL_FSCV = $9FA0

;; Raises a disc error: "Disk " and the message after the JSR, as <DFS_ERROR> does.
;;
;; Used as:
;;
;; > jsr DISK_ERROR
;; > .byte number, "message", 0
;;
;; The message can also end at a byte with bit 7 set, which is code to run, as for <DFS_ERROR>.
;; See: <BAD_ERROR>, <DFS_ERROR>
DISK_ERROR = $9FA3

;; Raises an error whose message starts "Bad ", followed by the message after the JSR, as <DFS_ERROR> does.
;;
;; Used as:
;;
;; > jsr BAD_ERROR
;; > .byte number, "message", 0
;; See: <DISK_ERROR>, <DFS_ERROR>
BAD_ERROR = $9FAE

;; Raises the error whose number and message follow the JSR, first tidying up after a failed disc access.
;;
;; The DFS's errors are written inline:
;;
;; > jsr DFS_ERROR
;; > .byte number, "message", 0
;;
;; The routine forgets which drive's catalogue is in memory, so that the next command reads it again, and if the error
;; came while a channel's buffer was being written (<DFS_BUFFER_TRANSFER> is 0), it forgets the *EXEC or *SPOOL file if
;; that is the channel (STOP_EXEC_OR_SPOOL), so that reporting the error doesn't use the file again. Then it builds the
;; error at &0100: a BRK, the number, the message and a zero, releases the Tube, and runs the BRK, which the MOS passes
;; to BRKV.
;;
;; The message can instead end at a byte with bit 7 set: that byte is an instruction, which the routine jumps to,
;; with the message built so far at &0100. <DISK_ERROR> and <BAD_ERROR> build their prefixes that way, and then
;; append their caller's message with <ERROR_APPEND>.
;; Out: X = for a message that ends at an instruction, the offset in page 1 where that byte was copied,
;;   carry = clear
;; Uses: A, Y, DFS_INLINE_POINTER, DFS_INLINE_A
;; Entry: BUILD_ERROR = doesn't tidy up first, ERROR_APPEND = with X = the offset in page 1 of the last byte built,
;;   adds the message after its own JSR to the one being built, its number replacing the number there
;; See: <DISK_ERROR>, <BAD_ERROR>
DFS_ERROR = $9FB8

DFS_ERROR_1 = $9FC0

BUILD_ERROR = $9FC8

ERROR_APPEND = $9FCF

BUILD_ERROR_LOOP = $9FE4

;; Prints the text after the JSR, then continues with the instruction after it.
;;
;; Used as:
;;
;; > jsr DFS_PRINT_INLINE
;; > .byte "text"
;; > (an instruction)
;;
;; The text ends at the first byte with bit 7 set, which is the opcode of the instruction that follows: an LDA, say,
;; or a NOP where nothing else is needed. The text is printed with <PRINT_CHARACTER>, so it doesn't go to a *SPOOL file.
;; Out: carry = clear
;; Uses: DFS_INLINE_POINTER, DFS_INLINE_A
;; Keeps: A, X, Y
DFS_PRINT_INLINE = $9FF7

DFS_PRINT_INLINE_LOOP = $A006

DFS_PRINT_INLINE_END = $A013

;; Continues at the byte the inline pointer points to, with carry clear: the end of <DFS_PRINT_INLINE> and of an error
;; message that ends at an instruction (<DFS_ERROR>).
;; In: DFS_INLINE_POINTER = the instruction
;; Out: carry = clear
INLINE_RETURN = $A016

;; Prints the low nibble of A as a hexadecimal digit, then a full stop: a drive number before a directory. Falls
;; through to PRINT_DOT.
;; Out: A = '.'
;; Keeps: X, Y
PRINT_DIGIT_AND_DOT = $A01A

;; Prints a full stop. Falls through to PRINT_CHARACTER.
;; Out: A = '.'
;; Keeps: X, Y
PRINT_DOT = $A01D

;; Prints a character to the screen, and to the printer if it is on, but not to the *SPOOL file.
;;
;; The character goes through OSASCI, so a carriage return becomes a new line. The output stream status that *FX 3 sets
;; is changed to leave out the *SPOOL file for the one character, then put back.
;; In: A = the character
;; Keeps: A, X, Y
PRINT_CHARACTER = $A01F

;; Prints A as two hexadecimal digits. Falls through to PRINT_HEX_DIGIT for the low one.
;; In: A = the byte
;; Out: A = the character of its low digit
;; Keeps: X, Y
PRINT_HEX_BYTE = $A038

;; Prints the low nibble of A as a hexadecimal digit.
;; In: A = the nibble, in bits 0-3
;; Out: A = the digit's character
;; Keeps: X, Y
PRINT_HEX_DIGIT = $A040

;; Gives the hexadecimal digit for the low nibble of A.
;; In: A = the nibble, in bits 0-3
;; Out: A = '0'-'9' or 'A'-'F'
;; Keeps: X, Y
HEX_DIGIT = $A045

HEX_DIGIT_1 = $A04D

;; Copies a four-byte address from an OSFILE control block: its low two bytes to zero page, its high two to page &10.
;;
;; OSFILE (DFS_OSFILE) calls this for each address in its block in turn, so the low bytes land in <DFS_LOAD>,
;; <DFS_EXEC>, <DFS_LENGTH> and <DFS_TOP_BITS> and the high bytes in <DFS_LOAD_HIGH>, <DFS_EXEC_HIGH> and
;; the bytes after them.
;; In: DFS_BLOCK = the control block, Y = the address's offset in it, X = the offset of the low bytes from
;;   DFS_NAME_POINTER, and of the high bytes from DFS_TUBE_ADDRESS
;; Out: X = X + 2, Y = Y + 4
COPY_BLOCK_ADDRESS = $A050

;; Copies a byte from the control block at DFS_BLOCK to DFS_TUBE_ADDRESS,X.
;; In: Y = its offset in the block, X = the offset to copy it to
;; Out: X = X + 1, Y = Y + 1
COPY_BLOCK_HIGH_BYTE = $A058

;; Copies two bytes from the control block at DFS_BLOCK to DFS_NAME_POINTER,X.
;; In: Y = their offset in the block, X = the offset to copy them to
;; Out: X = X + 2, Y = Y + 2
COPY_BLOCK_WORD = $A060

;; Copies a byte from the control block at DFS_BLOCK to DFS_NAME_POINTER,X.
;; In: Y = its offset in the block, X = the offset to copy it to
;; Out: X = X + 1, Y = Y + 1
COPY_BLOCK_BYTE = $A063

;; Reads a file specification from the command line, in the current directory and drive unless it gives others.
;; In: TEXT_POINTER = the command line, Y = the offset of the specification in it
;; Out: Y = the offset after the specification, carry = set, negative = set
;; Uses: A, X
READ_NAME = $A06A

;; Reads the file specification at the address in <DFS_NAME_POINTER>, in the current directory and drive unless it
;; gives others.
;; In: DFS_NAME_POINTER = the specification, as a string GSREAD can read
;; Out: Y = the offset after the specification, carry = set, TEXT_POINTER = the specification
;; Uses: A, X
;; Entry: READ_NAME_AT_POINTER = keeps the directory and drive already set
READ_BLOCK_NAME = $A070

READ_NAME_AT_POINTER = $A073

;; Reads a file specification, `:drive.directory.name`, where the drive and the directory can each be left out.
;;
;; A drive changes <DFS_CURRENT_DRIVE> and a directory <DFS_NAME_DIRECTORY>; otherwise they keep what they had. The
;; name, at most seven characters and never a control character or DELETE, goes to <DFS_PATTERN>, padded with spaces
;; to 64 bytes, and its first seven bytes to <DFS_NAME>. Wildcards are kept as they are, for the search to deal
;; with.
;; A specification that starts with a full stop sets the directory to a space.
;;
;; Raises "Bad name" (&CC) for an empty, too long or badly formed specification, and "Bad drive" (&CD) for a bad drive.
;; In: TEXT_POINTER = the text, Y = the offset of the specification in it, after GSINIT
;; Out: Y = the offset after the specification, carry = set, negative = set
;; Uses: A, X
PARSE_NAME = $A080

PARSE_NAME_DIRECTORY = $A08E

PARSE_NAME_DRIVE = $A092

;; Raises "Bad name" (&CC).
BAD_NAME = $A0A5

PARSE_NAME_CHARACTERS = $A0AE

PARSE_NAME_LOOP = $A0BA

;; Reads the next character of a file specification with GSREAD, checking that it may be part of a name.
;;
;; Raises "Bad name" (&CC) for a control character or DELETE, other than the carriage return that ends the line.
;; In: TEXT_POINTER = the text, Y = the offset of the next character
;; Out: A = the character, with bit 7 clear, carry = set at the end of the string, Y = the offset after it
;; Keeps: X
READ_NAME_CHARACTER = $A0C9

READ_NAME_CHARACTER_1 = $A0DB

PARSE_NAME_ONE_CHARACTER = $A0DD

PARSE_NAME_PAD = $A0DF

PARSE_NAME_PAD_LOOP = $A0E1

PARSE_NAME_COPY = $A0EB

;; Prints a file's name as the catalogue shows it: its directory and a full stop, the name, then `L` if it is locked.
;;
;; A file whose directory byte is zero, as *CAT makes it for the current directory's files, has two spaces in place of
;; the directory. The name is followed by two spaces, `L` or a space, and a space, which makes 13 characters.
;; In: Y = the file's offset in the catalogue
;; Keeps: A, X, Y
PRINT_FILE_NAME = $A0F4

PRINT_FILE_NAME_DIRECTORY = $A104

PRINT_FILE_NAME_NAME = $A10A

PRINT_FILE_NAME_LOOP = $A10C

PRINT_FILE_NAME_LOCK = $A122

;; Prints Y spaces.
;; In: Y = how many, 1-255
;; Out: Y = 0, carry = clear
;; Keeps: A, X
PRINT_SPACES = $A127

;; Gives bits 6-7 of A in bits 0-1: in a catalogue entry's top bits, those of its execution address.
;; Out: A = 0-3
;; Keeps: X, Y
BITS_6_7 = $A12E

;; Gives bits 4-5 of A in bits 0-1: in a catalogue entry's top bits, those of its length.
;; Out: A = 0-3
;; Keeps: X, Y
BITS_4_5 = $A130

;; Gives bits 2-3 of A in bits 0-1: in a catalogue entry's top bits, those of its load address.
;; Out: A = 0-3
;; Keeps: X, Y
BITS_2_3 = $A132

;; Shifts A right five bits.
;; Keeps: X, Y
SHIFT_RIGHT_5 = $A137

;; Shifts A right four bits: its high nibble, in the low nibble.
;; Keeps: X, Y
SHIFT_RIGHT_4 = $A138

;; Shifts A left five bits.
;; Keeps: X, Y
SHIFT_LEFT_5 = $A13D

;; Shifts A left four bits: its low nibble, in the high nibble.
;; Keeps: X, Y
SHIFT_LEFT_4 = $A13E

;; Sets up a transfer of a whole file: where it goes, how much there is, and the track and sector it starts at.
;;
;; The buffer address goes to <DFS_TRANSFER_ADDRESS>. The length becomes counts for the 8271 driver: the first byte of
;; <DFS_TRANSFER_COUNT> is its low byte, and the next two its middle and top bytes, each one more, less one where the
;; bytes below are zero. The ten-bit start sector, divided by the ten sectors on a track, gives <DFS_TRACK> and
;; <DFS_SECTOR>.
;; In: DFS_LOAD = the buffer, DFS_LENGTH and DFS_TOP_BITS = the length, DFS_TOP_BITS and
;;   DFS_START_SECTOR = the start sector
;; Out: DFS_TRACK, DFS_SECTOR, DFS_TRANSFER_COUNT..DFS_TRANSFER_COUNT+2, DFS_TRANSFER_ADDRESS/DFS_TRANSFER_ADDRESS+1
;; Uses: A, X
SET_UP_FILE_TRANSFER = $A143

SET_UP_FILE_TRANSFER_SECTOR = $A169

SET_UP_FILE_TRANSFER_DIVIDE = $A170

SET_UP_FILE_TRANSFER_SUBTRACT = $A171

SET_UP_FILE_TRANSFER_DONE = $A17E

;; Reads a file specification from the command line and finds the first file it matches.
;;
;; Raises "Not found" (&D6) if there is none.
;; In: TEXT_POINTER = the command line, Y = the offset of the specification in it
;; Out: Y = the file's offset in the catalogue, carry = set
;; Uses: A, X
;; Entry: FIND_BLOCK_NAME = reads the specification at the address in DFS_NAME_POINTER instead, FIND_OR_ERROR = only
;;   searches, for the specification already read
FIND_NAME = $A17F

FIND_BLOCK_NAME = $A184

FIND_OR_ERROR = $A187

;; Raises "Not found" (&D6).
NOT_FOUND = $A18C

;; *INFO: prints the information for each file that matches an ambiguous file specification.
;;
;; Each file's line gives its name, then in hexadecimal its load address, execution address, length and start sector.
;; Raises "Not found" (&D6) if no file matches.
;; In: TEXT_POINTER = the command line, Y = the offset after the command's name
INFO_COMMAND = $A19A

INFO_COMMAND_LOOP = $A1A3

;; Finds the file named in <DFS_NAME>, in the directory in <DFS_NAME_DIRECTORY>, leaving <DFS_PATTERN> alone.
;;
;; The name is copied to <DFS_NAMED_PATTERN> and looked for from the start of the catalogue, which is read first if
;; needed.
;; Out: carry = set if found, Y = the file's offset in the catalogue
;; Uses: A, X
FIND_NAMED_FILE = $A1AC

FIND_NAMED_FILE_LOOP = $A1AE

;; Finds the next file that matches <DFS_PATTERN>, after the one <FIND_FIRST> or the last FIND_NEXT found.
;; In: DFS_ENTRY_POINTER = where the last search stopped
;; Out: carry = set if found, Y = the file's offset in the catalogue, DFS_ENTRY_POINTER = 8 more
;; Uses: A, X
FIND_NEXT = $A1BF

;; Finds the first file in the catalogue that matches <DFS_PATTERN> and is in the directory <DFS_NAME_DIRECTORY>.
;;
;; The catalogue of <DFS_CURRENT_DRIVE> is read first unless it is already in memory. Names match as
;; <MATCH_NAME> says; the directory letter matches as one of its characters, ignoring the lock.
;; Out: carry = set if found, Y = the file's offset in the catalogue (its name is at CATALOGUE_NAMES+8+Y),
;;   DFS_ENTRY_POINTER = 8 more, for <FIND_NEXT>
;; Uses: A, X
;; Entry: FIND_FIRST_WITH = with A = the pattern's offset from DFS_PATTERN
FIND_FIRST = $A1C3

FIND_FIRST_WITH = $A1C5

FIND_LOOP = $A1D3

;; Subtracts 8 from Y: steps back one catalogue entry.
;; Keeps: A, X, carry
PREVIOUS_ENTRY = $A1F1

;; Tests whether the catalogue name at DFS_ENTRY_POINTER matches the pattern, from given places in each.
;;
;; The wildcard in <DFS_WILDCARD_CHARACTER> (`#`) matches any one character, and the one in <DFS_WILDCARD_STRING>
;; (`*`) any number of them, tried by calling this routine again at each place after it. Letters match in either case.
;; The pattern must end, with a space, where the seven-character name does.
;; In: X = the offset in DFS_PATTERN, Y = the offset in the name, DFS_ENTRY_POINTER = the name
;; Out: carry = set if it matches
;; Keeps: A, X, Y
MATCH_NAME = $A1FA

MATCH_NAME_LOOP = $A1FD

MATCH_NAME_STAR = $A206

MATCH_NAME_END = $A210

MATCH_NAME_CHARACTER = $A218

MATCH_NAME_FAIL = $A225

MATCH_NAME_DONE = $A226

;; Compares a pattern character with a character of a catalogue entry.
;;
;; Either wildcard matches anything; a letter matches in either case; the lock bit of a directory letter is ignored.
;; In: A = the pattern's character, DFS_ENTRY_POINTER = the entry, Y = the character's offset in it
;; Out: zero = set if they match
;; Keeps: X, Y
COMPARE_CHARACTER = $A227

COMPARE_CHARACTER_1 = $A23A

COMPARE_CHARACTER_DONE = $A23C

;; Makes a letter capital and clears bit 7, keeping the flags: *CAT compares names with it inside a subtraction.
;; In: A = the character
;; Out: A = the character, with bit 7 clear and a letter in capitals
;; Keeps: X, Y, carry
FOLD_CASE = $A23D

FOLD_CASE_1 = $A245

;; Removes a file from the catalogue in memory, moving the files after it down.
;;
;; Raises "Locked" (&C3) if the file is locked, or "Open" (&C2) if it is open.
;; In: Y = the file's offset in the catalogue
;; Out: Y = the old catalogue size, carry = clear
;; Uses: A
DELETE_ENTRY = $A249

DELETE_ENTRY_LOOP = $A24C

DELETE_ENTRY_DONE = $A265

;; Tests whether A is a letter.
;; In: A = the character
;; Out: carry = clear for a letter, A-Z or a-z
;; Keeps: A, X, Y
CHECK_LETTER = $A266

CHECK_LETTER_NOT = $A271

CHECK_LETTER_DONE = $A272

;; Prints a file's information, as <PRINT_INFO> does, if *OPT 1 has turned the messages on.
;; In: Y = the file's offset in the catalogue
PRINT_INFO_IF_ON = $A274

;; Prints a line of information about a file, as *INFO does.
;;
;; The line gives the name, as <PRINT_FILE_NAME> prints it; the load address, the execution address and the length,
;; each as six hexadecimal digits; and the start sector, as three. For example:
;;
;; > $.PROGRAM    FF1900 FF8023 000310 002
;; In: Y = the file's offset in the catalogue
;; Keeps: A, X, Y
PRINT_INFO = $A279

;; Prints three bytes of <DFS_INFO_BLOCK>, the highest first, then a space, and moves on to the next address.
;; In: Y = the offset of the four-byte address in the block
;; Out: Y = the offset of the next address, X = 0
;; Uses: A
PRINT_INFO_ADDRESS = $A2B0

PRINT_INFO_ADDRESS_LOOP = $A2B2

;; Reads the catalogue of <DFS_CURRENT_DRIVE> from the disc, keeping the registers.
;; Keeps: A, X, Y
FETCH_CATALOGUE = $A2C2

;; Fills in an OSFILE control block with a file's addresses, length and attributes from its catalogue entry.
;;
;; Bytes 2-5 get the load address, 6-9 the execution address, 10-13 the length and 14-17 the attributes, which are
;; <LOCKED_ATTRIBUTE> for a locked file and 0 otherwise. An address whose top bits are both set (a file for the I/O
;; processor) gets &FFFF as its top two bytes.
;; In: DFS_BLOCK = the control block, Y = the file's offset in the catalogue
;; Keeps: A, X, Y
GET_FILE_INFO = $A2C8

GET_FILE_INFO_CLEAR = $A2D2

GET_FILE_INFO_ADDRESSES = $A2D9

GET_FILE_INFO_TOP_BITS = $A2ED

;; Stores the low two bits of A, shifted right two first, as the third byte of an address in the control block, with
;; &FFFF as its top two bytes if both bits are set.
;; In: A = the bits, in bits 2-3, Y = the offset of the address's third byte
;; Out: A = A shifted right two bits
GET_FILE_INFO_HIGH_BITS = $A301

GET_FILE_INFO_DONE = $A313

;; Copies two bytes of a file's catalogue information to the control block at DFS_BLOCK.
;; In: X = their offset from CATALOGUE_INFO+8, Y = their offset in the block
;; Out: X = X + 2, Y = Y + 2
COPY_INFO_WORD = $A315

;; Copies one byte of a file's catalogue information to the control block at DFS_BLOCK.
;; In: X = its offset from CATALOGUE_INFO+8, Y = its offset in the block
;; Out: X = X + 1, Y = Y + 1
COPY_INFO_BYTE = $A318

;; Moves the inline routines' pointer on to the next byte.
;; In: DFS_INLINE_POINTER = the byte before
;; Keeps: A, X, Y
NEXT_INLINE_BYTE = $A320

NEXT_INLINE_BYTE_DONE = $A326

;; Keeps A, X and Y for the routine that calls it: they are put back when that routine returns.
;;
;; The routine copies its own return address and the three registers below a new frame on the stack, with a return
;; address of <RESTORE_REGISTERS> under them. So when the caller returns, it returns to RESTORE_REGISTERS, which pulls
;; the registers and returns to the caller's caller. The flags are not kept, so the caller can return a result in
;; carry. The stack holds five more bytes while the caller runs.
;; Keeps: A, X, Y
;; See: <SAVE_X_Y>
SAVE_REGISTERS = $A327

;; Inserts the frame for SAVE_REGISTERS and SAVE_X_Y: copies the return address and the three registers above it,
;; then moves those five bytes and the two above them down by two, over the caller's return address.
SAVE_REGISTERS_INSERT = $A332

SAVE_REGISTERS_COPY = $A334

SAVE_REGISTERS_MOVE = $A33E

;; Pulls Y, X and A, then returns: where the routines that called <SAVE_REGISTERS> return to.
RESTORE_REGISTERS = $A34A

;; Keeps X and Y for the routine that calls it, putting them back when it returns, with the A it returns.
;;
;; As <SAVE_REGISTERS> does, but the return address it leaves under the registers is its own, so that on the caller's
;; return it stores A over the A it kept before restoring them.
;; Keeps: A, X, Y
SAVE_X_Y = $A350

;; *CAT (OSFSC 5): prints the title and options of a disc, then the names of its files.
;;
;; The heading gives the disc's title and, in brackets, its sequence number; the drive; the boot option set by
;; *OPT 4, by number and name; and the current directory and library. The files follow two to a line, sorted by
;; directory and then name: first those in the current directory, without their directory, then, after a blank
;; line, the rest.
;;
;; To sort, the routine clears the directory letter of each file in the current directory, which puts them first, and
;; sets bit 7 of each file's first character once it is printed. That spoils the catalogue in memory, so it then
;; forgets it (<DFS_CATALOGUE_DRIVE>) for the next command to read it again.
;; In: X/Y = the rest of the command line, which can give a drive
;; Uses: A, X, Y
DFS_CAT = $A35F

DFS_CAT_TITLE = $A36C

DFS_CAT_TITLE_PRINT = $A376

DFS_CAT_OPTION_NAME = $A3BD

DFS_CAT_MARK_CURRENT = $A3FD

DFS_CAT_MARK_NEXT = $A414

DFS_CAT_NEXT_FILE = $A419

;; Finds the next file *CAT has yet to print, from the one after Y.
;; In: Y = the offset of a file in the catalogue
;; Out: carry = clear if found, Y = its offset
;; Entry: FIND_UNPRINTED = from Y itself
FIND_UNPRINTED_NEXT = $A428

FIND_UNPRINTED = $A42B

FIND_UNPRINTED_DONE = $A435

DFS_CAT_CANDIDATE = $A436

DFS_CAT_CANDIDATE_COPY = $A43A

DFS_CAT_COMPARE = $A449

DFS_CAT_COMPARE_LOOP = $A451

DFS_CAT_PRINT_FILE = $A471

DFS_CAT_NEW_LINE = $A48B

DFS_CAT_COLUMN = $A492

DFS_CAT_PRINT_NAME = $A49B

;; The names of the four boot options *OPT 4 sets, four characters each, indexed by four times the option. *CAT
;; prints all four characters, so the shorter names are padded with zeros, which print nothing.
BOOT_OPTION_NAMES = $A4A9

;; Tests whether the file being saved fits in the gap after a file on the disc.
;;
;; The catalogue keeps its files in order of start sector, the highest first, so the file before this one in the
;; catalogue is the next one on the disc; before the first file, the bytes at that place are the disc's size.
;; In: Y = the file's offset in the catalogue, DFS_LENGTH and DFS_LENGTH_HIGH = the length of the file being saved
;; Out: carry = set if it fits, DFS_TOP_BITS/DFS_START_SECTOR = the first sector after the file
;; Uses: A, X
;; Entry: CHECK_GAP = with the first free sector already in DFS_TOP_BITS (bits 0-1) and DFS_START_SECTOR
CHECK_GAP_AFTER_FILE = $A4B9

CHECK_GAP = $A4D8

;; Does nothing: the routine for a command no table entry matches on service call 4, and for OSGBPB 0.
DFS_DO_NOTHING = $A4F1

;; The DFS's own commands, which it looks up in <SCAN_COMMAND_TABLE> when OSFSC 3 gives it a command the paged ROMs
;; did not claim. A command it doesn't know is a file to run from the library: <RUN_FILE>.
;;
;; *HELP DFS lists these commands with their syntax (HELP_DFS).
DFS_COMMAND_TABLE = $A4F2

;; The utility commands, which the DFS offers on service call 4, whichever filing system is in use. *DISC and *DISK
;; select the DFS. A command that isn't here is left for other ROMs: <DFS_DO_NOTHING>.
;;
;; *HELP UTILS lists these commands with their syntax (HELP_UTILS).
UTILITY_COMMAND_TABLE = $A566

;; The *HELP topics the DFS answers on service call 9: DFS and UTILS. A word that is neither goes to HELP_OTHER_TOPIC,
;; which looks at the next word.
HELP_TOPIC_TABLE = $A593

;; OSFSC 3: looks a command the paged ROMs did not claim up in <DFS_COMMAND_TABLE> and runs it.
;; In: X/Y = the command line
DFS_UNRECOGNISED_COMMAND = $A5A3

;; Looks the command at (TEXT_POINTER),Y up in a command table and runs its routine, or the table's default routine.
;;
;; The command's name may be in either case, and may be cut short with a full stop. A name matches only if the
;; character after it is not a letter, so `*INFOX` is not *INFO. The routine is entered by pushing its address and
;; returning to it, with <COMMAND_NAME_OFFSET> set for the syntax error (REQUIRE_ARGUMENT).
;; In: TEXT_POINTER = the command line, Y = the command's offset in it, X = the table's offset from
;;   DFS_COMMAND_TABLE, less three
;; Out: Y = for the routine, the offset after the command's name (or its full stop), or of the name for the default
;;   routine, COMMAND_NAME_OFFSET = the command's offset in the table, less one
SCAN_COMMAND_TABLE = $A5A8

SCAN_NEXT_COMMAND = $A5AA

SCAN_COMMAND_COMPARE = $A5BC

SCAN_SKIP_NAME = $A5CA

SCAN_COMMAND_END = $A5D9

SCAN_COMMAND_FOUND = $A5E0

;; Points TEXT_POINTER at the string X/Y gives, from its start.
;; In: X/Y = the string
;; Out: TEXT_POINTER = the string, Y = 0
;; Keeps: A, X
SET_TEXT_POINTER = $A5EA

;; Starts reading a string with GSINIT, where a space ends a string not in quotes.
;; In: TEXT_POINTER = the text, Y = the offset to start at
;; Out: Y = the offset of the first character after any spaces, zero = set if it is the end of the line
;; Uses: A
START_STRING = $A5F1

;; *WIPE: asks about each unlocked file that matches an ambiguous file specification, deleting those answered Y.
;;
;; Each file's name is printed with " : ", and Y deletes it at once, writing the catalogue back. Raises "Not found"
;; (&D6) if no file matches.
;; In: TEXT_POINTER = the command line, Y = the offset after the command's name
WIPE_COMMAND = $A5F5

WIPE_COMMAND_LOOP = $A5FE

WIPE_COMMAND_NEW_LINE = $A61B

WIPE_COMMAND_NEXT = $A61E

;; *DELETE: deletes a file.
;;
;; The name may not have wildcards. Raises "Not found" (&D6), "Locked" (&C3) or "Open" (&C2) if the file can't be
;; deleted.
;; In: TEXT_POINTER = the command line, Y = the offset after the command's name
DELETE_COMMAND = $A624

;; *DESTROY: lists the unlocked files that match an ambiguous file specification, then deletes them all if told to.
;;
;; It asks "Go (Y/N) ?" after the list, and deletes on Y. Unless *ENABLE came just before, it asks first as well
;; (CONFIRM_UNLESS_ENABLED). It prints "Deleted" at the end. Raises "Not found" (&D6) if no file matches.
;; In: TEXT_POINTER = the command line, Y = the offset after the command's name
DESTROY_COMMAND = $A636

DESTROY_COMMAND_LIST = $A642

DESTROY_COMMAND_LIST_NEXT = $A64D

DESTROY_COMMAND_DELETE = $A65A

DESTROY_COMMAND_LOOP = $A660

DESTROY_COMMAND_NEXT = $A668

;; Adds 8 to Y: steps on to the next catalogue entry.
;; Keeps: A, X, carry
NEXT_ENTRY = $A67C

;; Adds 7 to Y.
;; Keeps: A, X, carry
ADD_7_TO_Y = $A67D

;; Deletes the file a search found, and steps the search back so that <FIND_NEXT> looks next at the file that has
;; taken its place.
;; In: Y = the file's offset in the catalogue, DFS_ENTRY_POINTER = the search's place
;; Out: Y = the search's place, less 8
DELETE_FOUND_ENTRY = $A685

;; *DRIVE: sets the current drive, and selects it.
;;
;; Raises "Bad drive" (&CD) for anything but 0-3.
;; In: TEXT_POINTER = the command line, Y = the offset after the command's name
DRIVE_COMMAND = $A690

;; Makes a drive the one being used, once the 8271 has finished what it is doing.
;; In: A = the drive, in bits 0-1
;; Out: A = the drive, DFS_CURRENT_DRIVE = the drive
;; Keeps: X, Y
SET_DRIVE = $A699

;; OSFILE &FF: loads a file, and fills in the control block with its information.
;;
;; The file goes to its own load address if the execution address's low byte in the block (<DFS_EXEC>) is nonzero,
;; and to the block's load address otherwise. Raises "Not found" (&D6) if there is no such file.
;; In: DFS_NAME_POINTER = the file's name, DFS_LOAD and DFS_LOAD_HIGH = the block's load address,
;;   DFS_EXEC = the block's execution address, DFS_BLOCK = the control block
;; Out: A = 1, a file
DFS_LOAD_FILE = $A6A1

;; Loads the file a search found.
;;
;; If <DFS_EXEC> is nonzero, the file goes to its own load address; otherwise to the address already in
;; <DFS_LOAD> and <DFS_LOAD_HIGH>. The file's information is printed if *OPT 1 is on. Falls through to
;; READ_FILE_DATA.
;; In: Y = the file's offset in the catalogue
;; Out: A = 1
LOAD_FILE = $A6AA

LOAD_FILE_OWN_ADDRESS = $A6B8

LOAD_FILE_COPY = $A6C0

;; Reads a file's data from the disc: the length in <DFS_LENGTH> from its start sector to <DFS_LOAD>.
;;
;; The data goes to the second processor if the load address's top bytes say so and there is a Tube.
;; In: DFS_LOAD and DFS_LOAD_HIGH = the address, DFS_LENGTH and DFS_TOP_BITS = the length,
;;   DFS_TOP_BITS and DFS_START_SECTOR = the start sector, DFS_CURRENT_DRIVE = the drive
;; Out: A = 1
READ_FILE_DATA = $A6D3

;; OSFILE 0: saves a block of memory as a file, and fills in the control block with its information.
;;
;; Any file of the name is deleted first. Raises "Cat full" (&BE) or "Disk full" (&C6) if there is no room, and
;; "Locked" (&C3) if the old file is locked.
;; In: DFS_NAME_POINTER = the file's name, the rest of the control block copied by <COPY_BLOCK_ADDRESS>,
;;   DFS_BLOCK = the control block
;; Out: A = 1
DFS_SAVE_FILE = $A6D8

;; Writes a file's data to the disc: the length in <DFS_LENGTH> from <DFS_LOAD> to its start sector.
;; In: DFS_LOAD and DFS_LOAD_HIGH = the address, DFS_LENGTH and DFS_TOP_BITS = the length,
;;   DFS_TOP_BITS and DFS_START_SECTOR = the start sector, DFS_CURRENT_DRIVE = the drive
;; Out: A = 1
WRITE_FILE_DATA = $A6E1

;; Carries out the read or write that is set up, then releases the NMI and the Tube.
;; Out: A = 1
TRANSFER_FILE_DATA = $A6E4

DFS_RELEASE_TUBE_NOW = $A6F5

;; Releases the NMI, if the DFS claimed it, and the Tube, if there is one.
;; Uses: X, Y (from OSBYTE &EA)
;; Keeps: A
RELEASE_NMI_AND_TUBE = $A6FC

;; Releases the Tube, if there is one, for the DFS.
;; Uses: X, Y (from OSBYTE &EA)
;; Keeps: A
DFS_RELEASE_TUBE = $A6FF

DFS_RELEASE_TUBE_DONE = $A708

;; *RUN (OSFSC 4) and */ (OSFSC 2): loads a file and runs it.
;; In: X/Y = the command line, from the file's name
DFS_RUN = $A70A

;; Loads a file and runs it: from the current directory, or else from the library.
;;
;; This is also how a command the DFS doesn't know runs, as the default routine of <DFS_COMMAND_TABLE>. The file loads
;; at its own address, and the address of the rest of the command line is kept in <DFS_COMMAND_TAIL>, for OSARGS to
;; give. If its execution address is in the I/O processor, or there is no Tube, it is called with A = 1; otherwise
;; the second processor is started at it.
;;
;; Raises "Bad command" (&FE) if the file is in neither place.
;; In: TEXT_POINTER = the command line, Y = the name's offset in it
RUN_FILE = $A70D

RUN_FILE_FOUND = $A740

RUN_FILE_HERE = $A777

;; Sets up to read a file name from the command line, for a file that loads at its own address.
;; In: TEXT_POINTER = the command line
;; Out: DFS_NAME_POINTER = TEXT_POINTER, DFS_EXEC = &FF
;; Keeps: X, Y
SET_NAME_POINTER = $A77C

;; *DIR: sets the current directory, and the current drive if one is given.
;;
;; Raises "Bad dir" (&CE) or "Bad drive" (&CD) for a bad parameter.
;; In: TEXT_POINTER = the command line, Y = the offset after the command's name
DIR_COMMAND = $A789

;; *LIB: sets the library's directory, and its drive if one is given.
;;
;; Raises "Bad dir" (&CE) or "Bad drive" (&CD) for a bad parameter.
;; In: TEXT_POINTER = the command line, Y = the offset after the command's name
LIB_COMMAND = $A78D

;; Reads a directory and stores it, and its drive, as the current directory or the library.
;; In: X = 0 for the current directory, 2 for the library
SET_DIRECTORY = $A78F

;; Saves the DFS's workspace in its private workspace: &1100-&11BF and &10C0-&10FF, in one page.
;;
;; The page holds &1100-&11BF at offsets 0-&BF and &10C0-&10FF at &C0-&FF. The service call handler
;; (DFS_SERVICE_HANDLER) calls this before another filing system or the NFS takes pages &0E-&11 over, and copies the
;; page back to start again.
;; Keeps: A, X, Y, DFS_BLOCK
SAVE_WORKSPACE = $A79B

SAVE_WORKSPACE_LOOP = $A7A9

SAVE_WORKSPACE_CHANNELS = $A7B2

SAVE_WORKSPACE_STORE = $A7B5

;; Reads *DIR's or *LIB's parameter: a directory, `:drive.directory`, or a drive alone, `:drive`.
;;
;; With no parameter, the directory is the current one and the drive 0. A directory alone keeps the current drive.
;; Raises "Bad dir" (&CE) for more than one character, or "Bad drive" (&CD).
;; In: TEXT_POINTER = the command line, Y = the offset after the command's name
;; Out: A = the drive, DFS_NAME_DIRECTORY = the directory
;; Keeps: X
READ_DIR_PARAMETER = $A7C1

DIR_PARAMETER_DRIVE = $A7D2

DIR_PARAMETER_LOOP = $A7D8

;; Raises "Bad dir" (&CE).
BAD_DIR = $A7ED

DIR_PARAMETER_LETTER = $A7F5

DIR_PARAMETER_DONE = $A7FC

;; *TITLE: sets the current drive's disc title.
;;
;; The title is up to 12 characters, padded with spaces: the first eight in the catalogue's first sector and the rest
;; in its second. The catalogue is read afresh, changed and written back.
;; In: TEXT_POINTER/Y = the command's argument
;; Entry: TITLE_COMMAND_WRITE = writes the catalogue back; other commands call it to do that
TITLE_COMMAND = $A7FF

TITLE_COMMAND_CLEAR = $A80C

TITLE_COMMAND_LOOP = $A812

TITLE_COMMAND_WRITE = $A81F

;; Stores a character of the disc title.
;; In: A = the character, X = its position, 0-11
;; Keeps: A, X, Y
SET_TITLE_CHARACTER = $A822

SET_TITLE_CHARACTER_1 = $A82A

;; *ACCESS: locks or unlocks the files that match a name, which may have wildcards.
;;
;; The attribute is L to lock the files, or nothing to unlock them. A matching file that is open stops the command with
;; the "Open" error, after the files before it are changed in the catalogue in memory but not on the disc. Each file is
;; shown when *OPT 1 is on.
;; In: TEXT_POINTER/Y = the command's argument
;; Errors: &CF = "Bad attribute", &D6 = "Not found", &C2 = "Open"
ACCESS_COMMAND = $A82E

ACCESS_COMMAND_SET = $A83E

ACCESS_COMMAND_LOOP = $A848

ACCESS_COMMAND_LOCK = $A85F

ACCESS_COMMAND_ATTRIBUTE = $A861

;; OSFSC 0, *OPT: sets the DFS's options.
;;
;; *OPT 0 and *OPT 1 turn the information shown as files are used on (a nonzero value) or off; *OPT 4 sets the boot
;; option in the current drive's catalogue, bits 0-1 of the value.
;; In: X = the option, Y = its value
;; Keeps: A, X, Y
;; Errors: &CB = "Bad option" for any other option
DFS_FSC_OPT = $A87A

DFS_FSC_OPT_MESSAGES = $A891

DFS_FSC_OPT_SET = $A898

DFS_FSC_OPT_BOOT = $A89C

;; Raises the "Disk full" error, &C6.
DISK_FULL = $A8B6

;; Makes the catalogue entry of a file about to be saved, replacing any file of that name.
;;
;; The length is the end address less the start address. The new entry is written to the disc, and the transfer is
;; set to start at the start address.
;; In: DFS_NAME_POINTER = the address of the file's name, DFS_LOAD = the load address's low bytes,
;;   DFS_EXEC = the execution address's low bytes, DFS_LENGTH = the start address's low bytes (until they are
;;   replaced by the length), DFS_TOP_BITS/DFS_START_SECTOR = the end address's low bytes, DFS_LOAD_HIGH, DFS_EXEC_HIGH,
;;   DFS_START_HIGH, DFS_END_HIGH = the high bytes of the addresses
;; Out: Y = the entry's offset, DFS_LOAD/DFS_LOAD_HIGH = the start address, the transfer's
;; Errors: &C3 = "Locked", &C2 = "Open", &BE = "Cat full", &C6 = "Disk full"
CREATE_FILE = $A8BF

CREATE_FILE_1 = $A8CA

;; Finds room for a file and adds its entry to the catalogue, which is then written to the disc.
;;
;; Entries are kept in order of start sector, highest first, so the gaps between files are found by walking from the
;; last entry back: first the gap between sector 2 (after the catalogue) and the last file, then the gap after each
;; file up to the next, and finally the gap after the first file up to the end of the disc. The file goes in the first
;; gap that holds it, and its entry is inserted there.
;; In: DFS_NAME = the name and directory, DFS_LOAD, DFS_EXEC, DFS_LENGTH, DFS_LENGTH_HIGH,
;;   DFS_LOAD_HIGH, DFS_EXEC_HIGH = the file's addresses and length
;; Out: Y = the entry's offset, DFS_LOAD..DFS_START_SECTOR = the entry's information, its start sector included
;; Errors: &BE = "Cat full", &C6 = "Disk full"
MAKE_CATALOGUE_ENTRY = $A8FB

MAKE_CATALOGUE_ENTRY_NEXT = $A910

MAKE_CATALOGUE_ENTRY_CHECK = $A918

MAKE_CATALOGUE_ENTRY_SHIFT = $A920

MAKE_CATALOGUE_ENTRY_INSERT = $A933

MAKE_CATALOGUE_ENTRY_NAME = $A938

MAKE_CATALOGUE_ENTRY_INFO = $A943

;; Raises the "Cat full" error, &BE.
CATALOGUE_FULL = $A960

;; Packs the high bits of a file's addresses into its catalogue entry's byte of high bits.
;;
;; The byte holds bits 16-17 of the execution address (bits 6-7), the length (4-5) and the load address (2-3), and
;; bits 8-9 of the start sector (0-1), which are already there.
;; In: DFS_EXEC_HIGH, DFS_LENGTH_HIGH, DFS_LOAD_HIGH = the high bytes, DFS_TOP_BITS = the start sector's top bits
;; Out: DFS_TOP_BITS = the byte
;; Uses: A
MAKE_MIXED_BYTE = $A96D

;; *ENABLE: lets the next command go ahead without asking: without it, *BACKUP and *DESTROY ask "Go (Y/N) ?"
;; first, and go on only for Y. *DESTROY still asks again after listing the files.
;;
;; OSFSC 8 counts the 1 down as each command starts, so it lasts until the command after next starts.
ENABLE_COMMAND = $A98F

;; Unpacks bits 16-31 of a file's load address from its catalogue entry's byte of high bits.
;;
;; Bits 2-3 of the byte are bits 16-17 of the address; 3 stands for &FFFF, the I/O processor's memory.
;; In: DFS_TOP_BITS = the byte
;; Out: DFS_LOAD_HIGH = the high bytes
;; Uses: A
UNPACK_LOAD_HIGH = $A995

UNPACK_LOAD_HIGH_1 = $A9A8

;; Unpacks bits 16-31 of a file's execution address from its catalogue entry's byte of high bits.
;;
;; Bits 6-7 of the byte are bits 16-17 of the address; 3 stands for &FFFF.
;; In: DFS_TOP_BITS = the byte
;; Out: DFS_EXEC_HIGH = the high bytes
;; Uses: A
UNPACK_EXEC_HIGH = $A9AC

UNPACK_EXEC_HIGH_1 = $A9BF

;; Makes the default directory and drive, set by *DIR and *DRIVE, the current ones.
;; Out: DFS_NAME_DIRECTORY, DFS_CURRENT_DRIVE
;; Uses: A
;; Entry: SELECT_DEFAULT_DRIVE = sets only the drive
SELECT_DEFAULTS = $A9C3

SELECT_DEFAULT_DRIVE = $A9C8

;; Reads an optional drive number from the command line, or uses the default drive.
;;
;; A colon before the number is skipped.
;; In: TEXT_POINTER/Y = the command line
;; Out: DFS_CURRENT_DRIVE = the drive, carry = clear for a drive given, set for the default one
;; Errors: &CD = "Bad drive"
;; Entry: READ_DRIVE_NUMBER = the number must be there
READ_DRIVE_ARGUMENT = $A9CE

READ_DRIVE_NUMBER = $A9D3

;; Raises the "Bad drive" error, &CD.
BAD_DRIVE = $A9EA

;; *RENAME: renames a file.
;;
;; Both names must be on the same drive, and the file must be unlocked and closed. The new name may be in another
;; directory. The catalogue is written back with the new name in the file's entry.
;; In: TEXT_POINTER/Y = the command's arguments, the old name and the new
;; Errors: &D6 = "Not found", &C3 = "Locked", &C2 = "Open", &CD = "Bad drive", &C4 = "Exists"
RENAME_COMMAND = $A9F4

RENAME_COMMAND_STORE = $AA2B

RENAME_COMMAND_LOOP = $AA32

;; Writes the catalogue to the current drive's disc, with its sequence number one more.
;;
;; The sequence number counts in decimal. The drive is selected and the head moved to track 0, where sectors 8 and 9 are
;; verified, which on a disc whose sectors are in order leaves the head just before sector 0, and then sectors 0 and
;; 1 are written. Each command is tried
;; up to 10 times.
;; Out: DFS_CATALOGUE_DRIVE = the drive
;; Errors: &C9 = "Disk read only", &C7 = "Disk fault" or "Drive fault", &11 = "Escape"
WRITE_CATALOGUE = $AA3B

WRITE_CATALOGUE_VERIFY = $AA4C

;; Reads a drive number from the command line, then makes sure the catalogue in memory is that drive's.
;; In: TEXT_POINTER/Y = the command line
;; Errors: &CD = "Bad drive", and those of <READ_CATALOGUE>
READ_DRIVE_AND_CATALOGUE = $AA5C

;; Makes sure the catalogue in memory is the current drive's, reading it if it may not be.
;;
;; The catalogue is kept when it came from this drive and the drive is still ready; a drive that is not ready may have
;; had its disc changed.
;; In: DFS_CURRENT_DRIVE = the drive
;; Errors: those of <READ_CATALOGUE>
ENSURE_CATALOGUE = $AA5F

;; Reads the current drive's catalogue, sectors 0 and 1 of track 0, into &0E00-&0FFF.
;; In: DFS_CURRENT_DRIVE = the drive
;; Out: DFS_CATALOGUE_DRIVE = the drive
;; Errors: &C7 = "Disk fault" or "Drive fault", &11 = "Escape"
;; Entry: START_CATALOGUE_TRANSFER = starts the command <PREPARE_TRANSFER> set up, and waits for it
READ_CATALOGUE = $AA6B

START_CATALOGUE_TRANSFER = $AA71

;; Reads the current drive's status from the 8271, and returns whether it is ready.
;;
;; Reading the status also clears the 8271's latched not ready condition.
;; In: DFS_CURRENT_DRIVE = the drive
;; Out: A = <FDC_DRIVE_READY_0> when the drive is ready, zero = clear when it is ready,
;;   carry = set for drives 1 and 3
;; Uses: A
CHECK_DRIVE_READY = $AA84

CHECK_DRIVE_READY_1 = $AA92

CHECK_DRIVE_READY_DONE = $AA94

;; Sends the 8271 a command and its parameters from <FDC_SEQUENCES>, without waiting for it to finish.
;;
;; The command goes through <FDC_SEND_DRIVE_COMMAND>, so its select bits are swapped for drives 1 and 3.
;; In: Y = the sequence's offset in FDC_SEQUENCES, DFS_CURRENT_DRIVE = the drive
;; Out: Y = the offset after the sequence, A = <FDC_SEQUENCE_END>, zero = set
FDC_SEND_SEQUENCE = $AA95

FDC_SEND_SEQUENCE_LOOP = $AA9C

;; Selects the current drive and moves its head to track 0, ready to transfer the catalogue.
;; In: DFS_CURRENT_DRIVE = the drive
;; Errors: those of <SELECT_DRIVE> and <SEEK_TRACK_0>
PREPARE_CATALOGUE_TRANSFER = $AAAA

;; Moves the current drive's head to track 0, and sets the transfer to two sectors from sector 0 of track 0.
;;
;; The NMI handler is the RTI alone, as a seek moves no data. The count is 512 bytes, the catalogue's two sectors.
;; In: DFS_CURRENT_DRIVE = the drive
;; Out: DFS_TRACK, DFS_SECTOR = 0, DFS_TRANSFER_COUNT = 512 bytes, zero = set
;; Errors: those of <DISC_ERROR>
SEEK_TRACK_0 = $AAAD

;; Raises the error for an 8271 command that failed.
;;
;; The NMI and the Tube are released first. A write protected disc gives "Disk read only". The recoverable errors and
;; sector not found give "Disk fault", and the other results, such as a drive not ready, late DMA, track 0 not found
;; and write fault, reset the 8271 and give "Drive fault". Both faults add the result, the track and the sector, as in
;; "Disk fault 18 at 00/09", the sector read from the 8271's scan sector register.
;;
;; A transfer that runs out of tries raises this from inside the NMI (<TRANSFER_INTERRUPT>).
;; In: A = the 8271's result
;; Errors: &C9 = "Disk read only", &C7 = "Disk fault" or "Drive fault"
DISC_ERROR = $AAC7

DISC_ERROR_FAULT = $AADC

DRIVE_FAULT = $AAED

DISC_FAULT_MESSAGE = $AAFB

;; Sends a drive to track 0 the first time it is used after the 8271 is reset; otherwise pauses.
;;
;; Drives 2 and 3 are the other sides of drives 0 and 1, so they share their bits of DFS_DRIVES_RECALIBRATED.
;; In: carry = set for drives 1 and 3, DFS_CURRENT_DRIVE = the drive
;; Errors: those of <SEEK_TRACK_0>
RECALIBRATE_ONCE = $AB0F

RECALIBRATE_ONCE_MARK = $AB18

RECALIBRATE_ONCE_DRIVE_1 = $AB20

;; Waits about 45 ms, the pause after selecting a drive that has been to track 0.
;; Keeps: A, X, Y
SETTLE_DELAY = $AB25

SETTLE_DELAY_LOOP = $AB2A

;; Selects the current drive, and waits until it is ready.
;;
;; Nothing is done when the drive is the one selected last and it is still ready. Otherwise the drive control output
;; port is set from <DRIVE_OUTPUT_VALUES> until the 8271 reads back the head loaded, the catalogue in memory is
;; forgotten, and the routine waits for the drive to be ready, with interrupts let in so that Escape can stop it. A
;; drive's first use after a reset seeks track 0; later ones pause instead (<RECALIBRATE_ONCE>).
;; In: DFS_CURRENT_DRIVE = the drive
;; Out: DFS_SELECTED_DRIVE = the drive
;; Keeps: A, X, Y
;; Errors: &11 = "Escape", and those of <SEEK_TRACK_0>
SELECT_DRIVE = $AB31

SELECT_DRIVE_OUTPUT = $AB41

SELECT_DRIVE_WAIT = $AB67

;; Acknowledges an escape and raises the "Escape" error, &11.
ESCAPE_ERROR = $AB76

;; Resets the 8271 and programs it again, then releases the NMI and the Tube.
;; Out: X = the Tube's presence, from OSBYTE &EA: &FF with a Tube, otherwise 0
;; Uses: A, Y
RESET_FDC = $AB84

;; The value <SELECT_DRIVE> writes to the 8271's drive control output port for each drive, 0-3.
;;
;; Select 0 or 1 picks the drive; the data sheet's write fault reset output, bit 5, picks the disc's second side for
;; drives 2 and 3. Each loads the head.
DRIVE_OUTPUT_VALUES = $AB94

;; Sets the transfer's address to be in this machine's memory, by setting its high bytes to &FFFF.
;; Out: DFS_LOAD_HIGH = &FFFF
;; Keeps: A, X, Y
SET_HOST_ADDRESS = $AB98

SET_HOST_ADDRESS_DONE = $ABA2

;; Prepares a read of sectors with the 8271's read data command, starting a Tube transfer when the address is in the
;; second processor.
;; In: DFS_LOAD, DFS_LOAD_HIGH = the address
;; Out: A = nonzero
;; Uses: X, Y
;; Entry: PREPARE_READ_NMI = without the Tube, for the catalogue
PREPARE_READ = $ABA3

PREPARE_READ_NMI = $ABA8

;; Prepares a write of sectors with the 8271's write data command, starting a Tube transfer when the address is in
;; the second processor.
;; In: DFS_LOAD, DFS_LOAD_HIGH = the address
;; Out: A = nonzero
;; Uses: X, Y
;; Entry: PREPARE_WRITE_NMI = without the Tube, for the catalogue
PREPARE_WRITE = $ABB1

PREPARE_WRITE_NMI = $ABB6

;; Sets the transfer's command, its address to the catalogue at &0E00, and its tries.
;;
;; Callers that transfer elsewhere set <DFS_TRANSFER_ADDRESS> afterwards.
;; In: A = the 8271 command
;; Out: A = DFS_RETRY_COUNT, zero = clear
;; Entry: RESET_RETRIES = sets only the tries
PREPARE_TRANSFER = $ABBD

RESET_RETRIES = $ABC7

;; Starts the Tube transfer again from its beginning, for a retry.
;; Out: carry = clear when a Tube transfer was started
;; Uses: A, X, Y
RESTART_TUBE_TRANSFER = $ABCC

;; Decides whether a transfer is to or from the second processor, and if so claims the Tube and starts it.
;;
;; The transfer goes across the Tube when there is a second processor and the address's high bytes are not &FFFF.
;; In: A = the Tube transfer type, DFS_LOAD = the address's low bytes, DFS_LOAD_HIGH = its high bytes
;; Out: DFS_TUBE_TRANSFER = nonzero for the Tube, DFS_TUBE_ADDRESS = the address,
;;   carry = clear when a Tube transfer was started
;; Keeps: A
;; Uses: X, Y
START_TUBE_TRANSFER = $ABD6

START_TUBE_TRANSFER_1 = $ABF2

START_TUBE_TRANSFER_DONE = $AC02

;; Claims the Tube for the DFS, waiting until it is free.
;; Keeps: A
DFS_CLAIM_TUBE = $AC04

DFS_CLAIM_TUBE_LOOP = $AC05

;; Handles the end of an 8271 command during a transfer; the NMI handler calls it with this ROM paged in.
;;
;; After a good result, the transfer moves to sector 0 of the next track, the Tube address is moved on by the sectors
;; just transferred, and the next command is started if bytes are left. After an error, the command is tried again
;; from the state saved when it started, with the Tube transfer restarted, until the tries run out and the error is
;; raised from inside the NMI.
;; Keeps: X
;; Uses: A, Y
;; Errors: those of <DISC_ERROR>
TRANSFER_INTERRUPT = $AC0E

TRANSFER_INTERRUPT_RETRY = $AC32

TRANSFER_INTERRUPT_RESTORE = $AC39

TRANSFER_INTERRUPT_RESTORE_LOOP = $AC3B

;; Starts the 8271 transferring the next sectors, up to the end of the current track.
;;
;; Nothing is done when the count is used up. The count and address are saved for a retry, and the command is sent
;; with the track, the sector and the number of 256-byte sectors: the rest of the track, or fewer when the count ends
;; sooner.
;; In: DFS_TRANSFER_COMMAND, DFS_TRACK, DFS_SECTOR, DFS_TRANSFER_COUNT, DFS_TRANSFER_ADDRESS, DFS_CURRENT_DRIVE
;; Out: DFS_COMMAND_SECTORS = the sectors the command moves
;; Uses: A, Y
ISSUE_TRANSFER = $AC4B

ISSUE_TRANSFER_SAVE = $AC51

ISSUE_TRANSFER_REST_OF_TRACK = $AC80

ISSUE_TRANSFER_COUNT = $AC83

;; Writes a parameter to the 8271, once its parameter register is empty.
;; In: A = the parameter
;; Uses: A
FDC_SEND_PARAMETER = $AC85

FDC_SEND_PARAMETER_WAIT = $AC86

FDC_SEND_PARAMETER_DONE = $AC91

;; Writes a command to the 8271 for the current drive, written for drive 0 and changed for the others.
;;
;; For drives 1 and 3 both select bits are swapped, so select 0 becomes select 1; a command with neither select bit,
;; as specify and the special registers have, goes with both set.
;; In: A = the command, with select 0, DFS_CURRENT_DRIVE = the drive
;; Out: carry = set for drives 1 and 3
;; Uses: A
;; Entry: FDC_SEND_COMMAND = writes the command as it is
FDC_SEND_DRIVE_COMMAND = $AC92

FDC_SEND_COMMAND = $AC9B

;; Sends a sequence from <FDC_SEQUENCES> and waits for its result.
;; In: Y = the sequence's offset in FDC_SEQUENCES, DFS_CURRENT_DRIVE = the drive
;; Out: A = the 8271's result, zero = set for success, Y = the offset after the sequence
;; Entry: FDC_READ_RESULT = only waits and reads the result
FDC_EXECUTE_SEQUENCE = $ACA4

FDC_READ_RESULT = $ACA7

;; Waits until the 8271 is idle.
;;
;; The status is read twice: one read could find the 8271 idle in the moment between one track's command ending and
;; the NMI handler starting the next.
;; Keeps: A, X, Y
FDC_WAIT_IDLE = $ACAE

;; Programs the 8271 after a reset: the drives' timing, no bad tracks and the non-DMA mode.
;;
;; The timing is one of four sequences, chosen by bits 4-5 of the start-up options, keyboard links 3 and 4. The drives
;; must then seek track 0 again.
;; Out: X = 0, DFS_DRIVES_RECALIBRATED = 0
;; Uses: A, Y
INITIALISE_FDC = $ACB9

INITIALISE_FDC_LOOP = $ACCE

;; The 8271 command sequences: each a command, its parameters, and FDC_SEQUENCE_END.
;;
;; Routines take a sequence by its offset in the table. Commands written with select 0 are for drive 0, and
;; <FDC_SEND_DRIVE_COMMAND> changes them for the current drive. The four timing sequences match the four rows of the
;; user guides' table of links 3 and 4: steps of 4, 6, 6 and 24 ms, settling of 16, 16, 16 and 20 ms, and head loads
;; of 0, 0, 56 and 64 ms.
;; See: <FDC_SEND_SEQUENCE>, <FDC_EXECUTE_SEQUENCE>, <INITIALISE_FDC>
FDC_SEQUENCES = $ACD8

FDC_BAD_TRACKS_0 = $ACF0

FDC_BAD_TRACKS_1 = $ACF6

FDC_SET_MODE = $ACFC

FDC_SEEK_TRACK_0 = $AD00

FDC_VERIFY_SECTORS_8_9 = $AD03

FDC_READ_SCAN_SECTOR = $AD08

FDC_READ_DRIVE_OUTPUT = $AD0B

;; The patch <SET_UP_NMI_CODE> copies over &0D0A-&0D1C of <DFS_NMI_TRANSFER_CODE> to make it write instead of read.
;;
;; At each data request it sends the 8271 the next byte, from the Tube's register 3 or from memory. It has no check of
;; the count: the 8271 asks for whole sectors, and gets the bytes after the count to the end of the last one too. The
;; memory path ends at the handler's next instruction, which moves the address on; the Tube path jumps to its count.
DFS_NMI_WRITE_PATCH = $AD0E

;; The NMI handler for the DFS's transfers, which <SET_UP_NMI_CODE> copies to &0D00 for reads (and, with
;; <DFS_NMI_WRITE_PATCH>, for writes).
;;
;; At each data request it takes a byte from the 8271 and passes it to the Tube's register 3 or stores it in memory,
;; dropping it once the count is used up, and counts it. When the 8271 interrupts at the end of a command, it pages
;; in this ROM, whose number SET_UP_NMI_CODE writes into the code, and calls <TRANSFER_INTERRUPT> to start the next
;; track or retry. Only A and Y are kept, so the routines it calls keep X.
;;
;; The count is three bytes, low first, decremented as one number with the middle and high bytes counting from 1: it
;; is used up when the high byte reaches 0. The RTI at its end is also copied alone, as the handler for commands that
;; move no data.
DFS_NMI_TRANSFER_CODE = $AD21

;; An NMI handler, copied to &0D00 by <SET_UP_NMI_CODE>, that reads bytes from the 8271 into memory.
;;
;; It has no count: the 8271's command decides how many bytes come, and the end of the command is left to the
;; foreground. It and the three after it are for OSWORD &7F, whose caller gives the 8271 its command.
DFS_NMI_READ_MEMORY_CODE = $AD6F

;; An NMI handler, copied to &0D00 by <SET_UP_NMI_CODE>, that writes bytes from memory to the 8271.
;;
;; Like <DFS_NMI_READ_MEMORY_CODE>, it leaves the count and the end of the command to the 8271 and the foreground.
DFS_NMI_WRITE_MEMORY_CODE = $AD8A

;; An NMI handler, copied to &0D00 by <SET_UP_NMI_CODE>, that passes bytes from the 8271 to the Tube's register 3.
;;
;; Like <DFS_NMI_READ_MEMORY_CODE>, it leaves the count and the end of the command to the 8271 and the foreground.
DFS_NMI_READ_TUBE_CODE = $ADA5

;; An NMI handler, copied to &0D00 by <SET_UP_NMI_CODE>, that passes bytes from the Tube's register 3 to the 8271.
;;
;; Like <DFS_NMI_READ_MEMORY_CODE>, it leaves the count and the end of the command to the 8271 and the foreground.
DFS_NMI_WRITE_TUBE_CODE = $ADB5

;; Adds an 8271 result, the track and the sector to an error message, as "18 at 00/09", in hexadecimal.
;;
;; The sector is the 8271's scan sector register, where a failing multi-sector command stopped.
;; In: A = the result, X = the message's length at STACK
;; Out: X = the new length
;; Uses: A, Y
APPEND_FAULT_DETAILS = $ADC5

;; Adds a byte to an error message as two hexadecimal digits.
;; In: A = the byte, X = the message's length at STACK
;; Out: X = the new length
;; Uses: A
APPEND_HEX_BYTE = $ADDF

;; OSFSC 7: gives the range of file handles the DFS uses.
;; Out: X = &11, the lowest, Y = &15, the highest
DFS_FSC_HANDLE_RANGE = $ADF3

DFS_FSC_HANDLE_RANGE_DONE = $ADF7

;; OSFSC 6: another filing system is taking over; closes the *SPOOL and *EXEC files.
;; Keeps: A, X, Y
DFS_FSC_NEW_FILING_SYSTEM = $ADF8

;; Closes the *SPOOL and *EXEC files and then every channel.
;; Out: A = 0
;; Uses: X, Y
CLOSE_ALL_FILES = $AE00

;; Closes every channel, updating their files' entries as DFS_CLOSE_MODE allows.
;;
;; It tries each offset from &20 to &E0; those that are not open channels are passed over.
;; Out: A = 0
;; Uses: X, Y
CLOSE_ALL_CHANNELS = $AE03

CLOSE_ALL_CHANNELS_LOOP = $AE05

;; Closes a file, or all files, putting each one's length in the catalogue if it has changed.
;; In: Y = the handle, or 0 for all files and the *SPOOL and *EXEC files
;; Uses: A, X, Y
;; Errors: &DE = "Channel", and those of <CLOSE_CHANNEL>
CLOSE_FILE = $AE10

;; Closes the channel at an offset, if it is open.
;;
;; Its bit in DFS_OPEN_CHANNELS is cleared. When EXT has changed and DFS_CLOSE_MODE allows, the file's entry is found
;; again and its length set from EXT, and the catalogue is written; a changed buffer is written back.
;; In: Y = the channel's offset in DFS_CHANNELS, DFS_CLOSE_MODE = DFS_CHANNEL_EXTENT_CHANGED to update the length
;; Keeps: A, X
;; Uses: Y
;; Errors: &C8 = "Disk changed" when the file is no longer on the disc, and those of <WRITE_CATALOGUE>
CLOSE_CHANNEL = $AE1B

CLOSE_CHANNEL_FLUSH = $AE64

CLOSE_CHANNEL_DONE = $AE67

;; Finds the entry in the catalogue of an open channel's file, on the channel's drive.
;; In: Y = the channel's offset in DFS_CHANNELS, which is also in DFS_CHANNEL
;; Out: DFS_CHANNEL_ENTRY = the entry's offset, Y = the channel's offset,
;;   DFS_CURRENT_DRIVE, DFS_NAME_DIRECTORY = the file's
;; Uses: A, X
;; Errors: &C8 = "Disk changed" when the file is not found
;; Entry: FIND_CHANNEL_FILE_NAME = on the current drive, with DFS_NAME_DIRECTORY already set
FIND_CHANNEL_FILE = $AE6C

FIND_CHANNEL_FILE_NAME = $AE6F

FIND_CHANNEL_FILE_LOOP = $AE71

FIND_CHANNEL_FILE_DONE = $AE86

;; Makes an open channel's directory and drive the current ones.
;; In: Y = the channel's offset in DFS_CHANNELS
;; Out: DFS_NAME_DIRECTORY, DFS_CURRENT_DRIVE
;; Uses: A
SELECT_CHANNEL_DRIVE = $AE87

;; Checks that the disc has not been changed, by reading its catalogue again and comparing the sequence numbers.
;; Keeps: A, X, Y
;; Errors: &C8 = "Disk changed"
CHECK_DISC_UNCHANGED = $AE94

;; Raises the "Disk changed" error, &C8.
DISK_CHANGED = $AEA2

;; The DFS's OSFIND: opens a file and returns its handle, or closes a file or all files.
;;
;; A file may be open on several channels for input, but on only one for output or update. Opening for output a file
;; that does not exist makes one with room for 16K (64 sectors), and opening one that does exist keeps its place on the
;; disc; either way it starts empty. A file opened for input is marked read only on its channel.
;; In: A = 0 to close, &40 to open for input, &80 for output or &C0 for update, X/Y = the address of the file's
;;   name when opening, Y = the handle when closing, 0 for all files
;; Out: A = the handle, &11-&15, or 0 when a file to open for input or update is not found
;; Keeps: X, Y
;; Errors: &C0 = "Too many open", &C2 = "Open", &C3 = "Locked", &BE = "Cat full", &C6 = "Disk full",
;;   &DE = "Channel", &C8 = "Disk changed"
DFS_OSFIND = $AEAE

DFS_OSFIND_OPEN = $AEB8

DFS_OSFIND_CREATE = $AED5

DFS_OSFIND_CLEAR = $AEDA

DFS_OSFIND_FOUND = $AEE9

DFS_OSFIND_SEARCH = $AEF0

DFS_OSFIND_ALREADY_OPEN = $AEF5

DFS_OSFIND_ALLOCATE = $AF03

;; Raises the "Open" error, &C2.
FILE_OPEN_ERROR = $AF1A

DFS_OSFIND_FILL = $AF23

DFS_OSFIND_COPY = $AF28

DFS_OSFIND_ZERO = $AF40

DFS_OSFIND_EXTENT = $AF86

DFS_OSFIND_DRIVE = $AF9B

DFS_OSFIND_OUTPUT = $AFAA

;; Goes on looking for another channel that has the same file open, after <FIND_OPEN_CHANNEL> found one.
;; Inherit: <FIND_OPEN_CHANNEL> Out
;; In: X = the file's offset in the catalogue, CHANNEL_SEARCH_OFFSET, CHANNEL_SEARCH_BIT = the channel found
CONTINUE_CHANNEL_SEARCH = $AFB1

;; Looks for a channel that has a file open, and notes a free channel on the way.
;;
;; The channels are looked at from &11A0 down to &1120; a channel matches when it is on the current drive and its name
;; and directory match the entry's, ignoring bit 7.
;; In: Y = the file's offset in the catalogue, DFS_CURRENT_DRIVE = the drive
;; Out: carry = set when an open channel has the file, Y = that channel's offset, A = its bit, X = the file's offset,
;;   DFS_CHANNEL = the offset of the last free channel seen, or 0, DFS_FREE_CHANNEL_BIT = its bit
FIND_OPEN_CHANNEL = $AFB6

FIND_OPEN_CHANNEL_LOOP = $AFC3

FIND_OPEN_CHANNEL_COMPARE = $AFDB

FIND_OPEN_CHANNEL_FREE = $AFEF

FIND_OPEN_CHANNEL_SKIP = $AFF5

FIND_OPEN_CHANNEL_STEP = $AFFF

FIND_OPEN_CHANNEL_DONE = $B009

;; OSARGS &FF: writes the buffers of one open file, or of all of them, to the disc, and returns A = 0.
;; In: Y = the file's handle, or 0 for every open file
;; Out: A = 0, through the frame of <SAVE_REGISTERS> in <DFS_OSARGS>
;; Uses: A, X, Y
;; See: <ENSURE_FILES>
DFS_OSARGS_UPDATE = $B00A

;; Writes the buffers of one open file, or of all of them, to the disc, and leaves the files open.
;;
;; It closes them as OSFIND would, then puts back <DFS_OPEN_CHANNELS>, so the buffers and the catalogue are brought up
;; to date without closing anything. For one file the catalogue entry also gets the file's new length; for all of
;; them only the buffers are written.
;; In: Y = the file's handle, or 0 for every open file
;; Uses: A, X, Y, DFS_CLOSE_MODE
;; See: <CLOSE_ALL_CHANNELS>, <CLOSE_FILE>
ENSURE_FILES = $B00D

ENSURE_FILES_ONE = $B01E

ENSURE_FILES_DONE = $B021

;; Sets to zero the A that the caller will return, so that the call reports success or claims the service call.
;;
;; It must be called directly by a routine that called <SAVE_REGISTERS> first: the A that <SAVE_REGISTERS>'s frame puts
;; back is the ninth byte up the stack from here, above X and A pushed here, this call's return address, the frame's own
;; return address, and the saved Y and X.
;; Out: zero = set when A is zero
;; Keeps: A, X, Y
ZERO_SAVED_A = $B026

;; OSARGS for the DFS: reads or changes a file's sequential pointer or extent, or reads the filing system's details.
;;
;; With Y = 0: A = 0 returns 4, the DFS's number; A = 1 writes the address of the command line's tail; A = &FF
;; updates every file. With a handle in Y: A = 0 reads PTR#, A = 1 writes it, A = 2 reads EXT#, and A = &FF updates
;; the file. A is 0 after those, except as said, and is kept for any other call.
;; In: A = the reason code, X = the four-byte block in zero page, Y = the file's handle or 0
;; Out: A = 0, or 4 for the filing system's number
;; Keeps: X, Y
;; Errors: "Channel", for a handle that is not open
;; See: <DFS_OSARGS_UPDATE>, <READ_POINTER_OR_LENGTH>, <WRITE_SEQUENTIAL_POINTER>
DFS_OSARGS = $B033

DFS_OSARGS_FILING_SYSTEM = $B04C

DFS_OSARGS_DONE = $B065

DFS_OSARGS_NUMBER = $B066

;; OSARGS 0 and 2: reads a file's sequential pointer or its extent into a four-byte block in zero page.
;; In: A = 0 for PTR#, 2 for EXT#, X = the block, Y = the file's handle
;; Out: Y = the channel's offset plus A * 2
;; Uses: A, DFS_CHANNEL, DFS_SAVED_X
;; Keeps: X
;; Errors: "Channel"
;; See: <DFS_OSARGS>
READ_POINTER_OR_LENGTH = $B06D

;; Finds whether the channel at an offset is open.
;;
;; Offset 0, which a handle out of range gives, is never open.
;; In: Y = the channel's offset, from <HANDLE_TO_CHANNEL>, X = the caller's X
;; Out: Y = DFS_CHANNEL = the offset, carry = clear when the channel is open
;; Uses: DFS_SAVED_X (X)
;; Keeps: A, X
CHECK_CHANNEL_OPEN = $B08C

CHECK_CHANNEL_OPEN_MASK = $B09F

CHECK_CHANNEL_OPEN_NOT = $B0AB

CHECK_CHANNEL_OPEN_YES = $B0AE

;; Turns the file handle in X into a channel's offset in Y, as <HANDLE_TO_CHANNEL> does for one in Y.
;;
;; Nothing in the ROM calls it.
;; In: X = the handle
;; Out: Y = the channel's offset, or 0 for a handle outside &10-&17
;; Keeps: A, X
HANDLE_X_TO_CHANNEL = $B0B1

;; Turns a file handle into the offset of its channel's block.
;;
;; Handles &10-&17 give &20 times their low three bits; any other handle gives 0, which no channel has.
;; In: Y = the handle
;; Out: Y = the channel's offset
;; Keeps: A, X
;; Entry: HANDLE_TO_CHANNEL_A = takes the handle in A, with the caller's A pushed
HANDLE_TO_CHANNEL = $B0B6

HANDLE_TO_CHANNEL_A = $B0B8

HANDLE_TO_CHANNEL_BAD = $B0C0

HANDLE_TO_CHANNEL_SHIFT = $B0C2

;; Stops *EXEC or *SPOOL, by setting its handle to 0, when its file is the channel at DFS_CHANNEL.
;;
;; Errors on a channel call it first, so that the MOS does not go on reading or writing a file the error is about.
;; It does not close the file. Once it has stopped *EXEC it leaves *SPOOL alone.
;; In: DFS_CHANNEL = the channel
;; Uses: A, X, Y
;; See: <IS_CURRENT_CHANNEL>
STOP_EXEC_OR_SPOOL = $B0C8

STOP_EXEC_OR_SPOOL_SPOOL = $B0D9

STOP_EXEC_OR_SPOOL_FORGET = $B0E5

;; Finds whether a file handle is the channel at DFS_CHANNEL.
;; In: X = the handle
;; Out: zero = set when it is, Y = the handle's channel offset
;; Keeps: X
IS_CURRENT_CHANNEL = $B0EC

IS_CURRENT_CHANNEL_DONE = $B0F4

;; OSFSC 1: finds whether a file's sequential pointer is at its end.
;; In: X = the file's handle
;; Out: X = &FF at the end of the file, otherwise 0
;; Uses: DFS_CHANNEL, DFS_SAVED_X
;; Keeps: A, Y
;; Errors: "Channel"
CHECK_EOF = $B0F5

CHECK_EOF_NOT_END = $B107

CHECK_EOF_DONE = $B109

FIND_CHANNEL_DONE = $B10C

;; Finds the open channel for a file handle, or gives the "Channel" error.
;; In: Y = the handle, X = the caller's X
;; Out: Y = DFS_CHANNEL = the channel's offset
;; Uses: DFS_SAVED_X (X)
;; Keeps: A, X
;; Errors: &DE "Channel", after <STOP_EXEC_OR_SPOOL>, when no file is open with the handle
FIND_CHANNEL = $B10D

;; Gives the "EOF" error, for OSBGET when a file's end has already been reported.
;; Errors: &DF "EOF"
EOF_ERROR = $B124

;; OSBGET for the DFS: reads the byte at a file's sequential pointer and moves the pointer on.
;;
;; At the end of the file it returns carry set and A = &FE the first time, and marks the channel; a second read there
;; is the "EOF" error. Writing PTR# clears the mark. The sector holding the pointer is read into the channel's buffer
;; when the buffer holds another, after any changes to that one are written back.
;; In: Y = the file's handle
;; Out: A = the byte, or &FE at the end, carry = set at the end of the file
;; Keeps: X, Y
;; Errors: "Channel", &DF "EOF", and the disc errors
;; See: <DFS_OSBPUT>
DFS_OSBGET = $B12C

DFS_OSBGET_READ = $B14B

DFS_OSBGET_BYTE = $B15A

DFS_OSBGET_DONE = $B189

;; Makes the sector that a channel's sequential pointer is in the one its buffer holds, and marks the buffer valid.
;;
;; The sector is the file's start sector plus the pointer's top two bytes. It falls into <MARK_BUFFER_VALID>.
;; In: Y = the channel's offset
;; Out: DFS_IO_SECTOR_HIGH/DFS_IO_SECTOR = the sector, high byte first, as the 8271 commands take it, carry = clear
;; Uses: A
;; Keeps: X, Y
SET_BUFFER_SECTOR = $B18C

;; Marks a channel's buffer as holding the sector its pointer is in.
;; In: Y = the channel's offset
;; Out: carry = clear
;; Uses: A
;; Keeps: X, Y
MARK_BUFFER_VALID = $B1A5

;; Sets bits in a channel's flags.
;; In: A = the bits, Y = the channel's offset
;; Out: carry = clear
;; Uses: A
;; Keeps: X, Y
SET_CHANNEL_FLAGS = $B1A7

;; Marks a channel's buffer as no longer holding the sector its pointer is in.
;; In: Y = the channel's offset
;; Out: carry = clear
;; Uses: A
;; Keeps: X, Y
MARK_BUFFER_INVALID = $B1AC

;; Clears bits in a channel's flags.
;; In: A = the bits to keep, Y = the channel's offset
;; Out: carry = clear
;; Uses: A
;; Keeps: X, Y
CLEAR_CHANNEL_FLAGS = $B1AE

STORE_CHANNEL_FLAGS = $B1B1

;; Writes a channel's buffer back to its sector when the buffer has been changed.
;;
;; It falls into <TRANSFER_BUFFER> with carry clear to write.
;; In: Y = DFS_CHANNEL = the channel's offset
;; Out: Y = DFS_CHANNEL
;; Uses: A, X, DFS_IO_ADDRESS, DFS_IO_ADDRESS+1, DFS_IO_LENGTH..DFS_IO_SECTOR
;; Errors: the disc errors
SAVE_BUFFER = $B1B6

;; Reads into a channel's buffer the sector its sequential pointer is in, or writes the buffer back to its sector.
;;
;; DFS_BUFFER_TRANSFER is zero while it runs, so that an error on the way stops *EXEC or *SPOOL on the file (see
;; <DFS_ERROR>). The whole sector, 256 bytes, goes between the disc and the buffer page in the I/O processor. A write
;; clears DFS_BUFFER_CHANGED; a read sets the buffer's sector from the pointer and marks it valid.
;; In: Y = DFS_CHANNEL = the channel's offset, carry = set to read, clear to write
;; Out: Y = DFS_CHANNEL
;; Uses: A, X, DFS_IO_ADDRESS, DFS_IO_ADDRESS+1, DFS_IO_LENGTH..DFS_IO_SECTOR
;; Errors: the disc errors, and "Escape" while the drive is not ready
TRANSFER_BUFFER = $B1BE

TRANSFER_BUFFER_READ = $B1F4

TRANSFER_BUFFER_DONE = $B1FA

TRANSFER_BUFFER_END = $B200

;; Gives the "Locked" error, for OSBPUT to a locked file.
;; Errors: "Locked"
DFS_OSBPUT_LOCKED = $B201

;; Gives the "Read only" error, for OSBPUT to a file opened for input.
;; Errors: &C1 "Read only"
READ_ONLY_ERROR = $B204

;; Writes a byte to the channel at an offset, as <DFS_OSBPUT> does for a handle.
;; In: A = the byte, Y = DFS_CHANNEL = the channel's offset
;; Keeps: A, X, Y
;; Errors: those of <DFS_OSBPUT>, but "Channel"
PUT_BYTE = $B212

;; OSBPUT for the DFS: writes a byte at a file's sequential pointer and moves the pointer on.
;;
;; When the pointer reaches the end of the space the file has on the disc, the file grows into the free space after
;; it: up to the next file or the end of the disc, or to the next multiple of 64K bytes when that is nearer. The
;; catalogue gets the new length, and the file "Can't extend" when there is no space after it. When the pointer
;; passes the extent, the extent follows it and is marked to be written to the catalogue on closing.
;; In: A = the byte, Y = the file's handle
;; Keeps: A, X, Y
;; Errors: "Channel", &C1 "Read only", &C3 "Locked", &BF "Can't extend", and the disc errors
;; Entry: DFS_OSBPUT_CHANNEL = with the channel's offset in Y, after the caller has called <SAVE_REGISTERS> to put
;;   its registers back, as <PUT_BYTE> does; keeps nothing
;; See: <DFS_OSBGET>, <PUT_BYTE>
DFS_OSBPUT = $B218

DFS_OSBPUT_CHANNEL = $B21E

DFS_OSBPUT_GROW_64K = $B26F

DFS_OSBPUT_GROW = $B28A

DFS_OSBPUT_BUFFER = $B29E

DFS_OSBPUT_READ_SECTOR = $B2B6

DFS_OSBPUT_STORE = $B2BA

DFS_OSBPUT_EXTENT = $B2ED

DFS_OSBPUT_EXTENT_LOOP = $B2FA

DFS_OSBPUT_DONE = $B304

;; OSARGS 1: sets a file's sequential pointer.
;;
;; A pointer beyond the extent extends the file with zeros up to it, a byte at a time through <PUT_BYTE>. That keeps
;; DFS_GBPB_PTR..DFS_GBPB_PTR+2 for OSGBPB, which passes its pointer there. Then it checks whether the buffer still
;; holds the pointer's sector.
;; In: X = the four-byte block in zero page holding the pointer, Y = the file's handle
;; Out: DFS_CHANNEL = the channel's offset
;; Keeps: A, X, Y
;; Errors: "Channel", and those of <DFS_OSBPUT> while the file is extended
;; See: <CHECK_BUFFER_SECTOR>
WRITE_SEQUENTIAL_POINTER = $B305

WRITE_SEQUENTIAL_POINTER_LOOP = $B30E

WRITE_SEQUENTIAL_POINTER_SET = $B342

;; After a channel's pointer has moved, marks its buffer valid if it holds the sector the pointer is now in, and
;; invalid if not; either way the end of file is no longer reported.
;; In: Y = the channel's offset
;; Uses: A, DFS_PTR_SECTOR
;; Keeps: X, Y
CHECK_BUFFER_SECTOR = $B351

;; Compares a channel's sequential pointer with three bytes four on from a channel's offset.
;;
;; With the channel's own offset in A, that is its extent; with the offset plus four, the space the file has on the
;; disc, whose low byte is always 0.
;; In: Y = the channel's offset, A = the same offset for the extent, or the offset plus 4 for the space
;; Out: zero = set when they are equal, carry = set when the pointer is not less, X = A
COMPARE_POINTER = $B377

COMPARE_POINTER_DONE = $B38E

;; Compares a channel's extent with a three-byte value in zero page.
;; In: Y = the channel's offset, X = the value
;; Out: carry = set when the extent is not less than the value
;; Uses: A
;; Keeps: X, Y
COMPARE_EXTENT = $B38F

;; The command that boot option 1 runs: *LOAD !BOOT.
;; See: <SELECT_DFS>
DFS_BOOT_LOAD_COMMAND = $B39F

;; The command that boot option 3 runs, *EXEC !BOOT, whose tail is option 2's.
;; See: <DFS_BOOT_RUN_COMMAND>
DFS_BOOT_EXEC_COMMAND = $B3A7

;; The command that boot option 2 runs: *!BOOT, which runs the file.
;; See: <DFS_BOOT_EXEC_COMMAND>
DFS_BOOT_RUN_COMMAND = $B3A9

;; Starts the DFS at BREAK, from service call 3: prints "Acorn DFS" and selects the DFS, running !BOOT when asked.
;; In: DFS_BOOT_FLAG = the service call's Y, 0 to boot
;; See: <SELECT_DFS>
START_DFS = $B3AF

;; *DISC and *DISK, and service call &12 for filing system 4: selects the DFS without running !BOOT.
;; See: <SELECT_DFS>
DISC_COMMAND = $B3C1

;; Makes the DFS the filing system, and runs the disc's !BOOT when asked.
;;
;; - Tells the old filing system with OSFSC 6, points FILEV to FSCV at the extended vector entries, fills in the
;;   extended vectors with the DFS's routines and its ROM number, and issues service call &0F.
;; - When the DFS still owns its workspace in &0E00-&16FF, that is all. When the private workspace holds a copy of it,
;;   saved at a soft BREAK or when another ROM claimed the space, it claims the space back and restores the copy, so
;;   files left open stay open; their buffers must be read again. Otherwise, or when booting, it starts afresh: no
;;   files open, directory $ and library $ on drive 0.
;; - Notes whether there is a Tube, then for a boot reads drive 0's catalogue and runs the command for its boot
;;   option, *LOAD, *RUN or *EXEC !BOOT.
;; In: A = 0 to boot, X = the ROM number
;; Out: A = 0, through the caller's frame of <SAVE_REGISTERS>, when there is one
;; Uses: A, X, Y, FS_SCRATCH, FS_SCRATCH+1
;; See: <START_DFS>, <DISC_COMMAND>, <DFS_FILING_SYSTEM_VECTORS>
SELECT_DFS = $B3C3

SELECT_DFS_VECTORS = $B3CE

SELECT_DFS_EXTENDED = $B3E4

SELECT_DFS_RESTORE = $B41D

SELECT_DFS_CHANNEL_BLOCK = $B428

SELECT_DFS_RESTORE_NEXT = $B42B

SELECT_DFS_CHANNELS = $B430

SELECT_DFS_INITIALISE = $B441

SELECT_DFS_TUBE = $B467

SELECT_DFS_DONE = $B480

SELECT_DFS_BOOT = $B481

SELECT_DFS_RUN = $B48F

SELECT_DFS_OSCLI = $B491

;; The DFS's service call handler, which the NFS's handler passes each call to.
;;
;; It ignores every call when bits 0 and 1 of the 8271's status register, which always read 0 on an 8271, are not
;; both clear, so with no controller fitted, or when bit 6 of its ROM's byte in <ROM_WORKSPACE_TABLE> is set. Then:
;; - &01: claims absolute workspace up to &16FF, for the catalogue, the variables and the five buffers.
;; - &02: claims two pages of private workspace. It records the page, keeping bit 7 of the ROM's byte, and after a
;;   soft BREAK copies the DFS's workspace there if it still owned it, so the open files survive.
;; - &03: starts the DFS when no key or D is held.
;; - &04: looks the command up in the utilities' table, &09: answers *HELP, &0A: gives up the workspace, &12:
;;   selects the DFS for filing system 4, &08: OSWORD &7D-&7F.
;; In: A = the service call, X = the ROM's number, Y = the call's parameter
;; Out: A = 0 when the call is claimed, otherwise unchanged; Y = as the call returns it
;; Keeps: X
;; See: <DFS_SERVICE_ENTRY>
DFS_SERVICE_HANDLER = $B494

DFS_SERVICE_ABSOLUTE_DONE = $B4AD

DFS_SERVICE_PRIVATE_WORKSPACE_CHECK = $B4AE

DFS_SERVICE_PRIVATE_NOT_OWNER = $B4DC

DFS_SERVICE_PASS = $B4E9

DFS_SERVICE_DONE = $B4EA

DFS_SERVICE_AUTO_BOOT_CHECK = $B4EB

DFS_SERVICE_AUTO_BOOT_START = $B505

DFS_SERVICE_COMMAND_CHECK = $B508

DFS_SERVICE_COMMAND_SEARCH = $B50E

DFS_SERVICE_SELECT_CHECK = $B511

DFS_SERVICE_HELP_CHECK = $B51C

DFS_SERVICE_STATIC_WORKSPACE_CHECK = $B530

DFS_SERVICE_STATIC_PASS = $B54F

DFS_SERVICE_RESTORE_A = $B551

DFS_SERVICE_RETURN = $B555

DFS_SERVICE_OSWORD_CHECK = $B556

;; OSWORD &7F: gives the 8271 a command with its parameters, transfers the data, and returns its result.
;;
;; The block holds the drive, or a negative number for the current one; the data's four-byte address; the number of
;; parameters; the command; the parameters; and then a byte for the result, 0 for success. The command's top bits
;; are adjusted for drives 1 and 3. Bit 4 of the command says which way the data goes: set from the disc. The NMI
;; routine for that direction, through the Tube or not, is copied to &0D00, and released afterwards with the Tube.
;; In: FS_SCRATCH/FS_SCRATCH+1 = the OSWORD block
;; Uses: A, X, Y, DFS_IO_ADDRESS, DFS_IO_ADDRESS+1
;; See: <FDC_SEND_DRIVE_COMMAND>, <SET_UP_NMI_CODE>
OSWORD_DISC_ACCESS = $B56D

OSWORD_DISC_ACCESS_DRIVE = $B577

OSWORD_DISC_ACCESS_PARAMETERS = $B5A7

OSWORD_DISC_ACCESS_RESULT = $B5B0

;; OSWORD &7D and &7E: reads the current drive's catalogue cycle number, or the size of its disc in bytes.
;;
;; &7D writes the catalogue's sequence number to the block's first byte; &7E writes the disc's size, the number of
;; sectors times 256, as four bytes.
;; In: Y = &7E for OSWORD &7D, &7F for &7E (the OSWORD number plus one), FS_SCRATCH/FS_SCRATCH+1 = the OSWORD block
;; Uses: A, Y
;; Errors: the disc errors
OSWORD_READ_DISC_INFO = $B5B8

OSWORD_READ_DISC_SIZE = $B5C9

;; OSFILE for the DFS: copies the control block, then runs the routine for the reason code.
;;
;; The name's address goes to FS_SCRATCH+10/FS_SCRATCH+11. Of the four addresses that follow, the low halves go to
;; FS_SCRATCH+12..FS_SCRATCH+19 and the high halves to &1074-&107B. Wildcards are not allowed in the name. A reason
;; code without a routine returns A = 0.
;; In: A = the reason code, &FF to 6, X/Y = the control block
;; Out: A = the routine's result, the file's type
;; Keeps: X, Y
;; See: <OSFILE_ROUTINES_LOW>, <OSFILE_ROUTINES_HIGH>
DFS_OSFILE = $B5E2

DFS_OSFILE_BLOCK = $B5FA

;; Returns A = 0; after a routine's address has been pushed, this enters it with A = 0.
;; Out: A = 0
DFS_RETURN_ZERO = $B610

;; OSFSC for the DFS: runs the routine for the reason code, 0-8, with A, X and Y as they came.
;;
;; A reason code beyond 8 returns A = 0.
;; In: A = the reason code, X, Y = its parameters
;; See: <FSC_ROUTINES_LOW>, <FSC_ROUTINES_HIGH>
DFS_OSFSC = $B613

DFS_OSFSC_RETURN = $B625

;; OSGBPB for the DFS: transfers bytes to or from an open file, or reads the disc's title, the directories or the file
;; names.
;;
;; Reason codes beyond 8 return at once with nothing changed. The control block is updated as the Advanced User Guide
;; describes, and the Tube is released afterwards.
;; In: A = the reason code, X/Y = the control block
;; Out: A = 0, carry = set when the transfer could not be completed
;; Keeps: X, Y
;; Errors: "Channel", and those of OSBGET and OSBPUT
;; See: <GBPB_TRANSFER>
DFS_OSGBPB = $B626

;; Carries out an OSGBPB call: copies the block, starts any Tube transfer, then calls the reason code's routine once,
;; or once for each byte or name.
;;
;; <GBPB_FLAGS> gives each reason code three bits: bit 0, keep PTR# rather than set it from the block; bit 1, a transfer
;; to or from a file; bit 2, the Tube transfer type (1 to the parasite). The count is turned into its negative and
;; counted up to zero. For a file the block's pointer is set from or read into PTR#, and stepped with each byte.
;; Afterwards the block gets the bytes not transferred, the address and the pointer that come next.
;; In: Y = the reason code
;; Out: carry = set when the routine stopped the transfer early
;; Uses: A, X, Y, DFS_GBPB_BLOCK..DFS_GBPB_BLOCK+12, DFS_GBPB_PTR..DFS_GBPB_PTR+3
;; See: <GBPB_ROUTINES_LOW>, <GBPB_ROUTINES_HIGH>
GBPB_TRANSFER = $B640

GBPB_TRANSFER_COPY = $B65B

GBPB_TRANSFER_TUBE = $B677

GBPB_TRANSFER_KIND = $B686

;; Calls OSGBPB's routine for the reason code, through DFS_GBPB_ROUTINE.
;; See: <GBPB_TRANSFER>
CALL_GBPB_ROUTINE = $B68A

GBPB_TRANSFER_FILE = $B68D

GBPB_TRANSFER_POINTER_IN = $B68F

GBPB_TRANSFER_READ_POINTER = $B6A4

GBPB_TRANSFER_POINTER_OUT = $B6A9

GBPB_TRANSFER_LOOP_START = $B6B1

GBPB_TRANSFER_LOOP = $B6B6

GBPB_TRANSFER_COUNT = $B6C3

GBPB_TRANSFER_END = $B6CB

GBPB_TRANSFER_COPY_BACK = $B6D9

;; OSGBPB 8: reads file names from the current directory, a name for each count in the block.
;;
;; The block's pointer is the offset in the catalogue to search from, 0 at first.
;; See: <READ_NEXT_FILE_NAME>
READ_FILE_NAMES = $B6E3

;; Puts the next file name in the current directory into OSGBPB's data: its length, 7, then its seven characters.
;;
;; It searches from the catalogue offset in the block's pointer, and leaves the pointer seven bytes into the entry,
;; so that the pointer's step after each name moves it to the next. The handle's byte gets the catalogue's cycle
;; number. Directory letters match either case.
;; Out: carry = set when there are no more names
;; Uses: A, X, Y, FS_SCRATCH
READ_NEXT_FILE_NAME = $B6F5

READ_NEXT_FILE_NAME_SEARCH = $B6F8

READ_NEXT_FILE_NAME_COMPARE = $B709

READ_NEXT_FILE_NAME_FOUND = $B712

READ_NEXT_FILE_NAME_COPY = $B719

READ_NEXT_FILE_NAME_END = $B725

;; OSGBPB 5: puts the current disc's title and boot option into OSGBPB's data: 12, the title's twelve characters, the
;; option, and the drive.
;; Uses: A, X, Y
READ_TITLE_AND_OPTION = $B72F

READ_TITLE_LOOP = $B73C

READ_TITLE_SECOND = $B745

READ_TITLE_PUT = $B748

;; OSGBPB 6: puts the current directory into OSGBPB's data: 1, the drive's digit, 1, the directory's letter.
;; Uses: A, X
READ_CURRENT_DIRECTORY = $B75E

;; OSGBPB 7: puts the library into OSGBPB's data: 1, the drive's digit, 1, the directory's letter.
;; Uses: A, X
READ_LIBRARY = $B771

;; Points DFS_GBPB_DATA_POINTER at OSGBPB's data in the I/O processor.
;; Out: X = 0, for (DFS_GBPB_DATA_POINTER,x)
;; Keeps: A, Y
SET_DATA_POINTER = $B784

;; Moves OSGBPB's data address on by one.
;; Keeps: A, X, Y
NEXT_DATA_ADDRESS = $B793

;; Adds one to a four-byte field of OSGBPB's copy of the block.
;; In: X = the field's offset in DFS_GBPB_BLOCK
;; Out: zero = set when the field has wrapped round to 0
;; Uses: X, Y
INCREMENT_GBPB_FIELD = $B798

INCREMENT_GBPB_FIELD_LOOP = $B79A

INCREMENT_GBPB_FIELD_DONE = $B7A3

;; Inverts each bit of OSGBPB's count, so that one more makes its negative, or after the transfer the count left.
;; Out: X = &FF
;; Uses: A
;; Keeps: Y
COMPLEMENT_GBPB_COUNT = $B7A4

COMPLEMENT_GBPB_COUNT_LOOP = $B7A6

;; Points DFS_GBPB_BLOCK_POINTER at the caller's OSGBPB control block.
;; Uses: A
;; Keeps: X, Y
GET_GBPB_BLOCK = $B7B2

GET_GBPB_BLOCK_DONE = $B7BC

;; Puts a 1, the length of a drive's or a directory's name, into OSGBPB's data.
;; Uses: A, X
;; Keeps: Y
PUT_LENGTH_ONE = $B7BD

;; OSGBPB 3 and 4: reads one byte from the file into OSGBPB's data.
;; In: Y = the file's handle
;; Out: carry = set at the end of the file
;; Uses: A, X
;; See: <DFS_OSBGET>
GET_BYTES = $B7C1

;; Puts a byte into OSGBPB's data, through the Tube or into the I/O processor's memory, and moves the address on.
;; In: A = the byte
;; Uses: X
;; Keeps: A, Y
PUT_DATA_BYTE = $B7C6

PUT_DATA_BYTE_IO = $B7D0

;; OSGBPB 1 and 2: writes the next byte of OSGBPB's data to the file.
;; In: Y = the file's handle
;; Out: carry = clear
;; Uses: A, X
;; See: <DFS_OSBPUT>
PUT_BYTES = $B7D8

;; Takes the next byte of OSGBPB's data, through the Tube or from the I/O processor's memory, and moves the address on.
;; Out: A = the byte
;; Uses: X
;; Keeps: Y
GET_DATA_BYTE = $B7E0

GET_DATA_BYTE_IO = $B7EB

;; OSFSC 8: a * command is about to be processed. Counts down *ENABLE, and turns wildcards off.
;;
;; *ENABLE sets the count to 1, so the command after it is enabled and the one after that is not.
;; Uses: A
;; See: <DISABLE_WILDCARDS>
COMMAND_STARTING = $B7F3

;; Turns wildcards off, so that "#" and "*" in a name match only themselves.
;; Out: A = &FF
;; Keeps: X, Y
;; Entry: SET_WILDCARD_CHARACTER = sets only the one-character wildcard, to A
DISABLE_WILDCARDS = $B7FB

SET_WILDCARD_CHARACTER = $B800

;; Allows wildcards in the file names that follow: "*" for any characters and "#" for any one.
;;
;; The DFS keeps the wildcard for any characters at &10CE and the one for any one character at &10CD, or &FF in
;; each when wildcards are not allowed. Finishes in SET_WILDCARD_CHARACTER, which stores A at &10CD and returns.
;; Out: A = "#"
;; See: <DISABLE_WILDCARDS>
ALLOW_WILDCARDS = $B804

;; OSFILE 5: reads a file's catalogue information into the control block.
;; In: FS_SCRATCH = the control block, holding the file name's address
;; Out: A = 1 when the file was found, 0 when it was not
;; Uses: X, Y
DFS_OSFILE_READ_INFO = $B80D

;; OSFILE 6: deletes a file, giving its catalogue information in the control block.
;;
;; Raises error &C3, "Locked", for a locked file, and error &C2, "Open", for an open one.
;; In: FS_SCRATCH = the control block, holding the file name's address
;; Out: A = 1 when the file was found and deleted, 0 when it was not found
;; Uses: X, Y
DFS_OSFILE_DELETE = $B816

;; OSFILE 1: writes a file's load address, execution address and attributes from the control block.
;; In: FS_SCRATCH = the control block
;; Out: A = 1 when the file was found, 0 when it was not
;; Uses: X, Y
DFS_OSFILE_WRITE_INFO = $B821

;; OSFILE 2: writes a file's load address from the control block.
;; In: FS_SCRATCH = the control block
;; Out: A = 1 when the file was found, 0 when it was not
;; Uses: X, Y
DFS_OSFILE_WRITE_LOAD = $B82C

;; OSFILE 3: writes a file's execution address from the control block.
;; In: FS_SCRATCH = the control block
;; Out: A = 1 when the file was found, 0 when it was not
;; Uses: X, Y
DFS_OSFILE_WRITE_EXEC = $B834

;; OSFILE 4: writes a file's attributes from the control block, which lock or unlock it.
;;
;; Raises error &C2, "Open", when the file is open.
;; In: FS_SCRATCH = the control block
;; Out: A = 1 when the file was found, 0 when it was not
;; Uses: X, Y
DFS_OSFILE_WRITE_ATTRIBUTES = $B83C

;; Sets a file's lock from the control block's attributes, then writes the catalogue back to the disc.
;;
;; Falls through into <DFS_OSFILE_SAVE_CATALOGUE>.
;; In: FS_SCRATCH = the control block, X = the file's catalogue offset
;; Out: A = 1
;; Uses: X, Y
DFS_OSFILE_ATTRIBUTES_AND_SAVE = $B842

;; Writes the catalogue back to the disc and returns 1, a file, from an OSFILE call.
;; Out: A = 1
;; Uses: X, Y
DFS_OSFILE_SAVE_CATALOGUE = $B845

;; Sets a catalogue entry's load address from an OSFILE control block.
;;
;; Takes the address's low two bytes and, into bits 2-3 of the entry's byte of top bits, bits 0-1 of its third.
;; Finishes in <SET_ENTRY_EXEC_ADDRESS>'s merge.
;; In: FS_SCRATCH = the control block, X = the entry's catalogue offset
;; Out: overflow = clear
;; Keeps: A, X, Y
SET_ENTRY_LOAD_ADDRESS = $B84B

;; Sets a catalogue entry's execution address from an OSFILE control block.
;;
;; Takes the address's low two bytes and, into bits 6-7 of the entry's byte of top bits, bits 0-1 of its third.
;; In: FS_SCRATCH = the control block, X = the entry's catalogue offset
;; Out: overflow = clear
;; Keeps: A, X, Y
;; Entry: SET_ENTRY_EXEC_ADDRESS_MERGE = with A = the top-bits byte's new bits exclusive-ORed with its old ones, after
;;   the caller's <SAVE_REGISTERS>, as <SET_ENTRY_LOAD_ADDRESS> does; keeps X, Y
SET_ENTRY_EXEC_ADDRESS = $B867

SET_ENTRY_EXEC_ADDRESS_MERGE = $B882

;; Locks or unlocks a catalogue entry as an OSFILE control block's attributes say.
;;
;; The file is locked, bit 7 of its directory set, when the attributes make it not writable or not deletable.
;; In: FS_SCRATCH = the control block, X = the entry's catalogue offset
;; Uses: A, Y
SET_ENTRY_ATTRIBUTES = $B88A

SET_ENTRY_ATTRIBUTES_1 = $B897

;; Finds the file an OSFILE control block names and checks that it is not locked.
;;
;; When there is no such file, it returns from the OSFILE call itself with A = 0. Raises error &C3, "Locked", when the
;; file is locked.
;; In: FS_SCRATCH = the control block
;; Out: X, Y = the file's catalogue offset, carry = set
;; Uses: A
OSFILE_FIND_UNLOCKED = $B8A3

;; Checks that a file is not locked, raising error &C3, "Locked", when it is.
;; In: Y = the file's catalogue offset
;; Uses: A
;; Entry: DFS_LOCKED_ERROR = raises the error
CHECK_NOT_LOCKED = $B8A8

DFS_LOCKED_ERROR = $B8AD

;; Checks that a file is neither locked nor open, raising error &C3, "Locked", or &C2, "Open".
;; In: Y = the file's catalogue offset
;; Uses: A
;; Entry: CHECK_NOT_OPEN = checks only that the file is not open
CHECK_NOT_LOCKED_OR_OPEN = $B8B8

CHECK_NOT_OPEN = $B8BB

;; Finds the file an OSFILE control block names, or returns from the OSFILE call with A = 0 when there is none.
;;
;; Returning from the call works by pulling the caller's return address, so the RTS returns to the OSFILE dispatch's
;; caller.
;; In: FS_SCRATCH = the control block
;; Out: X, Y = the file's catalogue offset, carry = set
;; Uses: A
;; Entry: OSFILE_NOT_FOUND = returns A = 0 from the OSFILE call
OSFILE_FIND = $B8C6

OSFILE_NOT_FOUND = $B8CB

OSFILE_NOT_FOUND_RETURN = $B8CF

;; Looks in the catalogue for the file an OSFILE control block names.
;;
;; Reading the name and the catalogue uses FS_SCRATCH, so it then points FS_SCRATCH at the control block again.
;; In: FS_SCRATCH = the control block, FS_SCRATCH+10 = the address of the file name
;; Out: X, Y = the file's catalogue offset, carry = set when found
;; Uses: A
OSFILE_SEARCH = $B8D0

;; Points FS_SCRATCH at the caller's OSFILE control block again.
;; Out: FS_SCRATCH = the control block's address, which the DFS's OSFILE keeps at &10DB
;; Uses: A
RESTORE_OSFILE_POINTER = $B8DA

RESTORE_OSFILE_POINTER_DONE = $B8E4

;; Finds the memory *COMPACT, *COPY and *BACKUP use as their copy buffer: from OSHWM up to HIMEM.
;; Out: DFS_COPY_BUFFER_PAGE = OSHWM's page, DFS_COPY_BUFFER_PAGES = the number of pages up to HIMEM
;; Uses: A, X, Y
FIND_COPY_BUFFER = $B8E5

;; Claims the static workspace for the DFS.
;;
;; Issues service call &0A, so that the ROM that has the workspace saves what it keeps there, then sets bytes &D3 and
;; &D4 of the DFS's private workspace, and <DFS_VARIABLES_VALID>, to &FF. The private workspace keeps a copy of
;; &10C0-&10FF at the same offsets; the service call handler in DfsFiles.asm reads byte &D4 to tell whether the DFS
;; has the static workspace.
;; Out: FS_SCRATCH = the DFS's private workspace
;; Uses: A, X, Y
CLAIM_STATIC_WORKSPACE = $B8FB

;; Points FS_SCRATCH at the DFS's private workspace, whose page the MOS keeps in ROM_WORKSPACE_TABLE.
;;
;; Bits 6 and 7 of the table's byte are flags, not part of the page.
;; Out: FS_SCRATCH = the private workspace's address
;; Keeps: A, Y
POINT_AT_PRIVATE_WORKSPACE = $B910

;; Claims the NMI for the DFS, if it does not have it, and copies a variant of the NMI code to page &0D.
;;
;; The claim issues service call &0C, which makes the NMI's owner give it up and returns the owner's number, kept in
;; <NMI_PREVIOUS_OWNER> to give the NMI back. The variants are laid out in DfsCatalogue.asm, and <NMI_CODE_LOW>,
;; <NMI_CODE_HIGH> and <NMI_CODE_LAST> say where each is. The transfer handler, <DFS_NMI_TRANSFER_CODE>, which
;; is variants 0 and 1, pages the DFS in when the 8271 finishes a command, so this ROM's number goes into it
;; (<DFS_NMI_ROM_NUMBER>); for variant 0, <DFS_NMI_WRITE_PATCH> is copied over &0D0A, which makes the handler write
;; to the 8271's data register instead of reading it.
;; In: A = the variant, <DFS_NMI_VARIANT_WRITE> to <DFS_NMI_VARIANT_READ_MEMORY>
;; Keeps: A, X, Y
;; See: <RELEASE_NMI>
SET_UP_NMI_CODE = $B920

SET_UP_NMI_CODE_COPY = $B93A

SET_UP_NMI_CODE_LOOP = $B949

SET_UP_NMI_CODE_PATCH = $B960

SET_UP_NMI_CODE_DONE = $B969

;; Waits for the 8271 to finish its command, then gives the NMI back.
;;
;; Falls through into <RELEASE_NMI>.
;; Keeps: A, X, Y
WAIT_AND_RELEASE_NMI = $B96A

;; Gives the NMI back to the ROM that had it before the DFS claimed it, if the DFS has it.
;;
;; Issues service call &0B with that ROM's number, unless no ROM had the NMI (&FF).
;; Keeps: A, X, Y
;; See: <SET_UP_NMI_CODE>
RELEASE_NMI = $B96D

RELEASE_NMI_DONE = $B983

;; Flushes the input buffer, so that a key the DFS asks for is one pressed after the question.
;; Keeps: A, X, Y
DFS_FLUSH_INPUT = $B989

;; Selects the output streams (OSBYTE 3) from A.
;; In: A = the streams, as OSBYTE 3 takes them in X
;; Out: X = the streams as they were
;; Uses: A, Y
;; Entry: DFS_SELECT_OUTPUT_X = takes the streams in X
DFS_SELECT_OUTPUT = $B994

DFS_SELECT_OUTPUT_X = $B995

;; Clears an ESCAPE condition (OSBYTE &7E).
;; Keeps: A, X, Y
DFS_ACKNOWLEDGE_ESCAPE = $B999

;; Issues a paged ROM service call (OSBYTE &8F).
;; In: X = the service call, Y = its parameter
;; Out: Y = what the ROM that claimed it returned
;; Uses: A, X
DFS_ISSUE_SERVICE_CALL = $B9A0

;; Reads the start-up options (OSBYTE &FF), which the keyboard links set.
;;
;; Falls through into <READ_OS_VARIABLE>.
;; Out: X = the options
;; Uses: A, Y
READ_STARTUP_OPTIONS = $B9A4

;; Reads an OS variable: makes OSBYTE call A with X = 0 and Y = &FF.
;;
;; Falls through into <OSBYTE_WITH_Y_FF>.
;; In: A = the OSBYTE call, &A6-&FF
;; Out: X = the variable, Y = the next variable
;; Uses: A
READ_OS_VARIABLE = $B9A6

;; Makes OSBYTE call A with Y = &FF.
;;
;; Falls through into <JUMP_OSBYTE>.
;; In: A = the OSBYTE call, X = its parameter
;; Out: X, Y = its results
;; Uses: A
OSBYTE_WITH_Y_FF = $B9A8

;; Makes OSBYTE call A with the X and Y given.
;; In: A = the OSBYTE call, X and Y = its parameters
;; Out: X, Y = its results
;; Uses: A
JUMP_OSBYTE = $B9AA

;; The values the DFS puts in the filing system vectors, FILEV to FSCV, when it starts: each points at the MOS's
;; extended vector entry for the vector.
;;
;; The start-up code in DfsFiles.asm copies the fourteen bytes to FILEV, and fills in the extended vectors from
;; <DFS_EXTENDED_VECTOR_TABLE>.
DFS_FILING_SYSTEM_VECTORS = $B9AD

;; The DFS's routines for the filing system vectors, FILEV to FSCV, three bytes each as in the extended vectors: the
;; routine's address and a byte for the ROM number.
;;
;; The start-up code in DfsFiles.asm copies each address to the extended vectors, and puts the DFS's ROM number from
;; ROMSEL_COPY in the third byte, ignoring the byte here. It indexes this table and the extended vectors with the same
;; register, starting at FILEV's offset, &1B, so it reads the table from <DFS_ISSUE_SERVICE_CALL> plus &1B.
DFS_EXTENDED_VECTOR_TABLE = $B9BB

;; The low bytes of the OSFSC routines' addresses less one, indexed by the call's A, 0-8.
;; See: <FSC_ROUTINES_HIGH>, `DFS_FSC_ROUTINES`
FSC_ROUTINES_LOW = $B9D0

;; The high bytes of the OSFSC routines' addresses less one.
;; See: <FSC_ROUTINES_LOW>, `DFS_FSC_ROUTINES`
FSC_ROUTINES_HIGH = $B9D9

;; The low bytes of the OSFILE routines' addresses less one, indexed by the call's A plus one, 0-7.
;; See: <OSFILE_ROUTINES_HIGH>, `DFS_OSFILE_ROUTINES`
OSFILE_ROUTINES_LOW = $B9E2

;; The high bytes of the OSFILE routines' addresses less one.
;; See: <OSFILE_ROUTINES_LOW>, `DFS_OSFILE_ROUTINES`
OSFILE_ROUTINES_HIGH = $B9EA

;; The low bytes of where each variant of the NMI code is in the ROM, indexed by the variant.
;; See: <SET_UP_NMI_CODE>, <NMI_CODE_HIGH>, <NMI_CODE_LAST>
NMI_CODE_LOW = $B9F2

;; The high bytes of where each variant of the NMI code is in the ROM, indexed by the variant.
;; See: <NMI_CODE_LOW>
NMI_CODE_HIGH = $B9F9

;; The offset of the last byte of each variant of the NMI code, its length less one, indexed by the variant.
;;
;; <SET_UP_NMI_CODE> copies from this offset down to 0.
;; See: <NMI_CODE_LOW>
NMI_CODE_LAST = $BA00

;; The low bytes of the OSGBPB routines' addresses, indexed by the call's A, 0-8.
;; See: <GBPB_ROUTINES_HIGH>, `DFS_GBPB_ROUTINES`, <GBPB_FLAGS>
GBPB_ROUTINES_LOW = $BA07

;; The high bytes of the OSGBPB routines' addresses.
;; See: <GBPB_ROUTINES_LOW>, `DFS_GBPB_ROUTINES`
GBPB_ROUTINES_HIGH = $BA10

;; How each OSGBPB call is carried out, indexed by the call's A, 0-8: <DFS_GBPB_CURRENT_POINTER>,
;; <DFS_GBPB_FILE_DATA> and <DFS_GBPB_TO_MEMORY>.
;;
;; The DFS's OSGBPB shifts the flags out of the bottom: the rest, bit 2 alone, is the reason it claims the Tube with
;; for a transfer, 1 to the second processor or 0 from it.
GBPB_FLAGS = $BA19

;; *HELP DFS: lists the DFS's commands with their syntax, then looks at the rest of the *HELP line.
;;
;; Falls through into <PRINT_HELP>.
;; In: Y = the offset in the *HELP line after the word
;; Uses: A, X, Y
HELP_DFS = $BA22

;; Prints the DFS's *HELP heading and a list of commands with their syntax, then looks at the rest of the *HELP line.
;;
;; Each command is on a line of its own, after two spaces. Then it goes on to <HELP_NEXT_TOPIC>.
;; In: A = the offset in the *HELP line to go on from, X = the offset of the first command in the command tables at
;;   DFS_COMMAND_TABLE, less one, Y = the number of commands
;; Uses: A, X, Y
PRINT_HELP = $BA27

PRINT_HELP_LOOP = $BA37

;; Looks up the next word of the *HELP line among the DFS's help topics, DFS and UTILS, and goes to its routine.
;;
;; The lookup is SCAN_COMMAND_TABLE's, starting from the help topics at offset &A1 in the command tables. A word that is
;; not a topic goes to <HELP_OTHER_TOPIC>.
;; In: Y = the offset in the *HELP line
;; Uses: A, X, Y
HELP_NEXT_TOPIC = $BA49

;; *HELP UTILS: lists the utility commands, *BUILD to *TYPE, with their syntax, then looks at the rest of the line.
;; In: Y = the offset in the *HELP line after the word
;; Uses: A, X, Y
HELP_UTILS = $BA4E

;; Skips a word of the *HELP line that is not one of the DFS's topics, and looks at the next.
;;
;; At the end of the line it returns.
;; In: Y = the offset in the *HELP line
;; Uses: A, X, Y
HELP_OTHER_TOPIC = $BA55

HELP_OTHER_TOPIC_SKIP = $BA5A

;; Checks that a command has an argument, raising error &DC, "Syntax: ", with the command's syntax when it does not.
;;
;; The syntax error builds the error at STACK, as BUILD_ERROR does, adding the command's name and syntax from the
;; command tables, found with <HELP_COMMAND_OFFSET>.
;; In: TEXT_POINTER, Y = the command line, after the command
;; Out: Y = the offset of the argument, zero = clear
;; Uses: A
;; Entry: DFS_SYNTAX_ERROR = raises the error
REQUIRE_ARGUMENT = $BA61

DFS_SYNTAX_ERROR = $BA66

;; Prints a command's name and syntax, from its entry in the command tables, or adds them to an error.
;;
;; The entry's syntax byte holds two syntax strings, the first in its low nibble and the second in its high nibble.
;; Falls through into <PRINT_SYNTAX_STRING> for the second.
;; In: HELP_COMMAND_OFFSET = the entry's offset in the tables at DFS_COMMAND_TABLE, less one, HELP_ERROR_INDEX = 0 to
;;   print, or
;;   where the text goes in the error at STACK
;; Out: HELP_COMMAND_OFFSET = the offset of the entry's last byte, one before the next entry
;; Uses: A, X
PRINT_COMMAND_SYNTAX = $BA7F

PRINT_COMMAND_SYNTAX_NAME = $BA81

PRINT_COMMAND_SYNTAX_SYNTAX = $BA8D

;; Prints one of the syntax strings, after a space, or adds it to an error.
;;
;; Does nothing for string 0.
;; In: A = the string's number in its low nibble, 1-9, HELP_ERROR_INDEX = 0 to print, or where it goes in the error
;; Keeps: A, X, Y
;; See: <SYNTAX_STRINGS>
PRINT_SYNTAX_STRING = $BA9A

PRINT_SYNTAX_STRING_FIND = $BAA9

PRINT_SYNTAX_STRING_LOOP = $BAB4

;; Prints a character of *HELP's text, or adds it to the error being built at STACK.
;; In: A = the character, HELP_ERROR_INDEX = 0 to print it, or where it goes in the error
;; Out: HELP_ERROR_INDEX = moved on, when not 0
;; Keeps: A, X, Y
;; Entry: PUT_HELP_CHARACTER_DONE = an RTS, which other routines branch to
PUT_HELP_CHARACTER = $BABE

PUT_HELP_CHARACTER_DONE = $BACA

PUT_HELP_CHARACTER_PRINT = $BACB

;; The syntax strings that *HELP and the "Syntax:" error show after a command, numbered from 1.
;;
;; Each starts with a character with bit 7 set, and &FF ends the list. A command's syntax byte in the command tables
;; at DFS_COMMAND_TABLE numbers one or two of them.
;; See: <PRINT_SYNTAX_STRING>
SYNTAX_STRINGS = $BACE

;; *COMPACT, with a drive or none for the current one: moves a disc's files together, leaving the free space in one
;; piece after them.
;;
;; Works through the catalogue from its last entry, the file nearest the start of the disc, to its first. A file
;; that does not start where the one before it ended is copied there through the copy buffer, from OSHWM to HIMEM,
;; and its entry changed and written back. Each file's information line is printed, before moving when *OPT 1 is on,
;; and after. Ends by printing the number of free sectors, in hexadecimal. The copy buffer overwrites what is in
;; user memory.
;; In: TEXT_POINTER, Y = the command line, after the command
;; Uses: A, X, Y
COMPACT_COMMAND = $BB1E

COMPACT_LOOP = $BB54

COMPACT_FILE = $BB85

COMPACT_MOVE = $BBCC

COMPACT_NEXT = $BBE7

;; Asks "Go (Y/N) ?" unless *ENABLE came just before, and abandons the command unless the answer is Y.
;;
;; The *ENABLE count lets the next command through; any later command has to ask. Abandoning returns from the
;; caller, by dropping its return address, after a new line.
;; Uses: A
CONFIRM_UNLESS_ENABLED = $BBEF

CONFIRM_UNLESS_ENABLED_NEWLINE = $BBFB

;; Reads the source and destination drives of *COPY or *BACKUP and announces the copy.
;;
;; Raises error &DC, "Syntax:", when either drive is missing. When the two drives are the same, the copy is made with
;; one drive, asking for the source and destination discs in turn. Also finds the copy buffer.
;; In: TEXT_POINTER, Y = the command line, after the command
;; Out: DFS_SOURCE_DRIVE, DFS_DESTINATION_DRIVE = the drives, COPY_ONE_DRIVE = bit 7 set when they are the same,
;;   Y = the offset after the destination drive, carry = clear
;; Uses: A, X
;; Entry: READ_COPY_DRIVES_DONE = an RTS, which other routines branch to
READ_COPY_DRIVES = $BBFE

READ_COPY_DRIVES_ANNOUNCE = $BC24

READ_COPY_DRIVES_DONE = $BC52

;; With one drive, asks for the source disc to be put in, unless it was the disc asked for last.
;;
;; Raises error &11, "Escape", when ESCAPE is pressed instead of a key.
;; Keeps: A, X, Y
;; See: <PROMPT_FOR_DESTINATION>
PROMPT_FOR_SOURCE = $BC53

;; With one drive, asks for the destination disc to be put in, unless it was the disc asked for last.
;;
;; Prints "Insert destination disk and hit a key", waits for a key, then falls through into <DFS_PRINT_NEWLINE>.
;; Raises error &11, "Escape", when ESCAPE is pressed instead.
;; Keeps: A, X, Y
;; Entry: PROMPT_FOR_DISC = asks for the disc in A, 0 for the source or &80 for the destination
PROMPT_FOR_DESTINATION = $BC5E

PROMPT_FOR_DESTINATION_DONE = $BC65

PROMPT_FOR_DESTINATION_1 = $BC66

PROMPT_FOR_DISC = $BC68

PROMPT_FOR_DISC_DESTINATION = $BC88

PROMPT_FOR_DISC_WAIT = $BC97

;; Starts a new line, with a carriage return through PRINT_CHARACTER.
;; Keeps: A, X, Y
DFS_PRINT_NEWLINE = $BCB6

;; Asks "Go (Y/N) ? " and reads the answer.
;;
;; Falls through into <ASK_YES_NO>.
;; Out: zero = set when the answer is Y
;; Uses: A
ASK_GO = $BCBE

;; Reads a key and echoes the answer: Y for a Y, in either case, and N for any other key.
;;
;; Raises error &11, "Escape", when ESCAPE is pressed.
;; Out: zero = set when the answer is Y
;; Uses: A
ASK_YES_NO = $BCCD

ASK_YES_NO_ECHO = $BCDE

;; Raises error &11, "Escape", for ESCAPE pressed when the DFS was waiting for a key.
READ_KEY_ESCAPE = $BCE3

;; Raises error &C6, "Disk full", when *BACKUP's destination disc is smaller than its source.
BACKUP_DISK_FULL = $BCE6

;; *BACKUP, with a source and a destination drive: copies the whole of one disc to another.
;;
;; Asks "Go (Y/N) ?" first, unless *ENABLE came just before. Copies every sector the source disc has, through the
;; copy buffer, from OSHWM to HIMEM, overwriting what is in user memory; with one drive it asks for the discs in
;; turn. Raises error &C6, "Disk full", when the destination disc has fewer sectors than the source.
;; In: TEXT_POINTER, Y = the command line, after the command
;; Uses: A, X, Y
BACKUP_COMMAND = $BCE9

BACKUP_COPY = $BD2F

;; *COPY, with a source drive, a destination drive and a name: copies the files that match the name, with wildcards.
;;
;; For each match, prints its information line, then copies it through the copy buffer, from OSHWM to HIMEM,
;; overwriting what is in user memory; with one drive it asks for the discs in turn. The copy is given the same name
;; and addresses, replacing a file of that name on the destination. Raises error &D6, "Not found", when nothing matches,
;; and the errors of <CREATE_DESTINATION_FILE>.
;;
;; Each match's catalogue entry is copied twice: to zero page, the name at &C5 and the second sector's eight bytes at
;; &BB-&C2, where the length is worked out from them, and to <DFS_COPY_SAVED_STATE> for making the new entry.
;; In: TEXT_POINTER, Y = the command line, after the command
;; Uses: A, X, Y
COPY_COMMAND = $BD35

COPY_LOOP = $BD4D

COPY_ENTRY_LOOP = $BD59

;; Makes the catalogue entry for the file *COPY is copying on the destination disc, and gives the sector to copy to.
;;
;; Takes the file's catalogue information from <DFS_COPY_SAVED_STATE>, deletes any file of the same name on the
;; destination, and makes the new entry with MAKE_CATALOGUE_ENTRY, which writes the catalogue. Raises the errors of
;; deleting the old file, &C3, "Locked", and &C2, "Open", and MAKE_CATALOGUE_ENTRY's, "Disk full" and "Cat full".
;; Out: COPY_DESTINATION_SECTOR = the new file's start sector
;; Uses: A, X, Y
CREATE_DESTINATION_FILE = $BDB3

CREATE_DESTINATION_FILE_ADD = $BDCC

;; Swaps the zero page from &BA to &CB with <DFS_COPY_SAVED_STATE>, eighteen bytes.
;;
;; *COPY keeps the copy's state in zero page while it moves sectors, and the file's catalogue information in the
;; saved state; <CREATE_DESTINATION_FILE> swaps them to make the new entry, then swaps them back.
;; Uses: A, X, Y
SWAP_COPY_STATE = $BDF1

SWAP_COPY_STATE_LOOP = $BDF3

;; Copies sectors from the source drive to the destination drive, as many at a time as the copy buffer holds.
;;
;; With one drive, asks for each disc in turn. When <COPY_CREATE_FILE> has bit 7 set, makes the destination file
;; after the first read, with <CREATE_DESTINATION_FILE>, which sets where to copy to.
;; In: COPY_SECTORS_LEFT = the number of sectors, COPY_SOURCE_SECTOR = the first to read,
;;   COPY_DESTINATION_SECTOR = the first to write, DFS_SOURCE_DRIVE, DFS_DESTINATION_DRIVE = the drives
;; Out: COPY_SECTORS_LEFT = 0, COPY_SOURCE_SECTOR, COPY_DESTINATION_SECTOR = after the sectors copied,
;;   COPY_CREATE_FILE = 0 when it was set
;; Uses: A, X, Y
COPY_SECTORS = $BE02

COPY_SECTORS_LOOP = $BE0A

COPY_SECTORS_READ = $BE19

COPY_SECTORS_WRITE = $BE49

COPY_SECTORS_1 = $BE6D

COPY_SECTORS_2 = $BE78

COPY_SECTORS_TEST = $BE83

;; Points <UTILITY_BUFFER>'s high byte at the second page of the DFS's private workspace, a buffer for *DUMP and
;; *BUILD.
;; Uses: A, X
POINT_AT_UTILITY_BUFFER = $BE8A

;; *TYPE, with a file name: prints a file as text.
;;
;; The MOS offers the command to the paged ROMs as service call 4, and the DFS takes it whichever filing system is
;; current; the file is opened with OSFIND, so it may be on any filing system. Line feeds are left out.
;; In: TEXT_POINTER, Y = the command line, after the command
;; Uses: A, X, Y
TYPE_COMMAND = $BE96

;; *LIST, with a file name: prints a file as text, with a line number before each line.
;;
;; As <TYPE_COMMAND>, but each line starts with its number, four decimal digits, and a space. Falls through into
;; <LIST_FILE>.
;; In: TEXT_POINTER, Y = the command line, after the command
;; Uses: A, X, Y
LIST_COMMAND = $BE9D

;; Prints a file as text for *TYPE and *LIST, then closes it.
;;
;; Line feeds are left out. Raises error &D6, "Not found", when the file cannot be opened, and error &11, "Escape",
;; when ESCAPE is pressed, after closing the file. At the end of the file, falls through into <CLOSE_UTILITY_FILE>.
;; In: A = <LIST_LINE_MASK>, X/Y = the file name
;; Uses: A, X, Y
;; Entry: FILE_NOT_FOUND = raises "Not found"
LIST_FILE = $BEA2

FILE_NOT_FOUND = $BEB0

LIST_FILE_LOOP = $BEB3

LIST_FILE_PRINT = $BEC7

LIST_FILE_CHECK = $BECE

LIST_FILE_END = $BED6

;; Closes the file a utility command has open.
;; In: Y = the file's handle
;; Uses: A
CLOSE_UTILITY_FILE = $BEDA

;; *DUMP, with a file name: prints a file in hexadecimal and as characters, eight bytes to a line.
;;
;; Each line has the offset in the file in hexadecimal, the bytes, then the bytes as characters, with a full stop for
;; any that cannot be printed. The last line is padded with "**". As <TYPE_COMMAND>, the file may be on any filing
;; system. Raises error &D6, "Not found", when the file cannot be opened, and error &11, "Escape", when ESCAPE is
;; pressed, after closing the file.
;; In: TEXT_POINTER, Y = the command line, after the command
;; Uses: A, X, Y
DUMP_COMMAND = $BEDF

DUMP_LINE = $BEED

DUMP_BYTE = $BF04

DUMP_END_OF_BYTES = $BF16

DUMP_PAD = $BF19

DUMP_CHARACTERS = $BF2C

DUMP_CHARACTER = $BF30

DUMP_UNPRINTABLE = $BF3A

DUMP_PRINT_CHARACTER = $BF3C

DUMP_NEXT_LINE = $BF51

;; Abandons a utility command when ESCAPE is pressed: clears the ESCAPE condition, closes the file and raises error
;; &11, "Escape".
;; In: Y = the file's handle
UTILITY_ESCAPE = $BF56

;; *BUILD, with a file name: writes the lines typed at the keyboard to a file, until ESCAPE is pressed.
;;
;; Each line is prompted with its number, four decimal digits, and read with OSWORD 0 into the second page of the
;; DFS's private workspace, then written with a carriage return. As <TYPE_COMMAND>, the file may be on any filing
;; system. ESCAPE closes the file and raises error &11, "Escape".
;; In: TEXT_POINTER, Y = the command line, after the command
;; Uses: A, X, Y
BUILD_COMMAND = $BF5F

BUILD_LINE = $BF69

BUILD_WRITE = $BF8E

BUILD_WRITE_TEST = $BF95

;; Prints two spaces.
;;
;; Falls through into <DFS_PRINT_SPACE>.
;; Out: carry = clear
;; Keeps: A, X, Y
DFS_PRINT_TWO_SPACES = $BFA6

;; Prints a space.
;; Out: carry = clear
;; Keeps: A, X, Y
DFS_PRINT_SPACE = $BFA9

;; Reads the file name argument of *TYPE, *LIST, *DUMP or *BUILD, and claims the service call they came as.
;;
;; The commands come as service call 4, from a handler that keeps its registers with SAVE_REGISTERS: the service call's
;; A is seven bytes up the stack from here, and setting it to 0 claims the call. Raises error &DC, "Syntax:", when there
;; is no name. Zeroes <UTILITY_COUNTER>.
;; In: TEXT_POINTER, Y = the command line, after the command
;; Out: X/Y = the file name, A = 0, UTILITY_COUNTER = 0
READ_UTILITY_FILE_NAME = $BFB2

READ_UTILITY_FILE_NAME_SKIP = $BFB9

READ_UTILITY_FILE_NAME_FOUND = $BFC7

;; Two bytes, "T ", that nothing refers to.
DFS_UTILITIES_UNUSED = $BFDA

;; Adds one to the line number, in BCD, and prints it as four digits.
;;
;; Falls through into <DFS_PRINT_HEX_BYTE> for the low two digits.
;; Out: carry = set
;; Uses: A
PRINT_LINE_NUMBER = $BFDC

;; Prints a byte as two hexadecimal digits.
;;
;; The NFS uses it too.
;; In: A = the byte
;; Out: carry = set
;; Uses: A
DFS_PRINT_HEX_BYTE = $BFF0

;; Prints the low nibble of A as a hexadecimal digit.
;; In: A = the digit, in the low nibble
;; Out: carry = set
;; Uses: A
DFS_PRINT_HEX_DIGIT = $BFF8

;; reading the station ID register at &FE18 holds back the Econet's NMIs
ECONET_NMI_OFF = $FE18

;; reading &FE20 lets the Econet's NMIs through again
ECONET_NMI_ON = $FE20

;; the 68B54's control register 3, written at <ADLC_CONTROL_2>
ADLC_CONTROL_3 = $FEA1

;; the 68B54's control register 4, written at <ADLC_TX_TERMINATE>
ADLC_CONTROL_4 = $FEA3

