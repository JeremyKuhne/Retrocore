; retrocore: style=strict

; Constants of the extension ROM of an MSX2 and later: ports, what the clock chip's memory has, the video chip's
; commands, and the places in the work area that only this ROM uses.

; Ports.

;; The video chip's port for the palette's colors: two bytes each, the first with red in its high half and blue in the
;; low one, the second with green.
VdpPalette = $9A
;; The low 6 bits of a character's number in the kanji character ROM.
KanjiColumn = $D8
;; Writes the high bits of a character's number in the kanji character ROM, and reads its next byte.
KanjiRow = $D9
;; The clock chip's port for the register's number.
ClockSelect = $B4
;; The clock chip's register, 4 bits.
ClockData = $B5
;; The light pen's Y, in its low 8 bits.
LightPenY8 = $B8
;; The light pen's X, its low 7 bits, in bits 1 to 7. Bit 0 is bit 8 of its Y.
LightPenX8 = $B9
;; Switches for the picture and the sound of a television or a video recorder. Bits 0 and 1 are 0 to mix the right and
;; the left sound in; 2 chooses the picture's input; 4 is the television's AV control line, 5 the brightness, and 6 and
;; 7 are the opposites of the video chip's bits for synchronizing from outside.
PictureOut = $F7
;; Philips's own switches for the picture and the sound.
PictureMix = $F8
;; Turns the built-in devices on, a bit for each: 0 the kanji character ROM, 1 the one of the rarer kanji, 2 MSX-AUDIO,
;; 3 the television's switches, 4 the MSX interface, 5 the serial interface, 6 the light pen and 7 the clock chip.
DeviceEnable = $F5
;; MSX-AUDIO's status.
AudioStatus = $C0
;; The MSX interface.
MsxInterface = $C8
;; The serial interface's 8251: its commands and status.
SerialControl = $81
;; The key cartridge, which opens a computer that asks for a password. After a 0 is written it gives
;; <KEY_CARTRIDGE_HERE> and then its number.
KeyCartridge = $7F
;; What <KeyCartridge> gives first.
KEY_CARTRIDGE_HERE = $AA

; The clock chip's registers.

;; The register that chooses the block of 13 registers, in bits 0 and 1, and lets the clock run.
CLOCK_MODE = 13
;; In <CLOCK_MODE>, the alarm is on.
CLOCK_ALARM = 4
;; In <CLOCK_MODE>, the clock runs.
CLOCK_RUNS = 8
;; The register in block 1 that is 1 for hours from 0 to 23.
CLOCK_24_HOURS = 10
;; The register that resets parts of the clock.
CLOCK_RESET = 15
;; In <CLOCK_RESET>, resets the alarm's registers.
CLOCK_RESET_ALARM = 1
;; In <CLOCK_RESET>, starts the second anew.
CLOCK_RESET_FRACTION = 2
;; In <CLOCK_RESET>, turns the output of 16 pulses a second off.
CLOCK_16_HZ_OFF = 4
;; In <CLOCK_RESET>, turns the output of a pulse a second off.
CLOCK_1_HZ_OFF = 8

; The clock chip's memory. Block 2 has in the registers from 0 on: <CLOCK_SETTINGS_VALID>; the picture's place, X and Y;
; the mode, with interlace in bit 1; the width, in two; the foreground's, background's and border's color; the switches
; that <SetScreen> stores; the sound and volume of `BEEP`; and the title's color combination. Block 3 has a text: in
; register 0 what it is for, and then its characters.

;; What the first register of block 2 has when the settings are valid.
CLOCK_SETTINGS_VALID = 10
;; Block 3 has a password.
CLOCK_TEXT_PASSWORD = 1
;; Block 3 has a prompt. For a title it is 0.
CLOCK_TEXT_PROMPT = 2
;; The password is empty, so the key cartridge opens the computer and no text does.
KEY_ONLY = 1
;; The key cartridge opens the computer, and the password too.
KEY_OR_PASSWORD = 2

; The video chip's commands, for register 46. A logical operation goes in the low half of the first ones.

;; Reads the color of a pixel.
COMMAND_POINT = $40
;; Draws a pixel.
COMMAND_PSET = $50
;; Searches a line for a color.
COMMAND_SEARCH = $60
;; Draws a line.
COMMAND_LINE = $70
;; Fills a rectangle with a color.
COMMAND_FILL_PIXELS = $80
;; Copies a rectangle.
COMMAND_COPY_PIXELS = $90
;; Reads a rectangle's pixels, in status register 7.
COMMAND_READ_PIXELS = $A0
;; Draws a rectangle, whose pixels register 44 gets one by one.
COMMAND_SEND_PIXELS = $B0
;; Fills a rectangle of whole bytes with a byte.
COMMAND_FILL_BYTES = $C0

;; In register 17's number of the register to write next: it doesn't count up.
VDP_FIXED = $80

; The logical operations.

;; The new color and the old one.
LOGICAL_AND = 1
;; The new color or the old one.
LOGICAL_OR = 2
;; The new color exclusive or the old one.
LOGICAL_XOR = 3
;; The new color's opposite.
LOGICAL_NOT = 4
;; With an operation: color 0 draws nothing.
LOGICAL_TRANSPARENT = 8

; The logo's data.

;; Ends a line of the logo's runs.
LOGO_LINE_END = $FE
;; A run that is a whole line.
LOGO_FULL_LINE = $FF

; The slots.

;; The main ROM's slot, which the start copies from <ExpandedSlots>.
MainSlot = $FFF7

; What the picture's switches were set to.

;; What <PictureMix> holds.
PictureMixValue = $FFF8

; `COPY`'s places in the work area. Programs that call <Extension::CopyScreenToScreen> and its like fill them in.

;; Where `COPY` began in the text.
CopyText = LineBuffer
;; The routine that will copy.
CopyRoutine = $F560
;; Where to copy from: X; or the address of the memory, or of a file's name.
;; Also: SX (MSX2TH)
CopyFromX = $F562
;; Where to copy from: Y; or the last address of the memory.
;; Also: SY (MSX2TH)
CopyFromY = $F564
;; The page to copy from.
CopyFromPage = $F565
;; Where to copy to: X; or the address of the memory, or of a file's name.
;; Also: DX (MSX2TH)
CopyToX = $F566
;; Where to copy to: Y; or the last address of the memory.
;; Also: DY (MSX2TH)
CopyToY = $F568
;; The page to copy to.
CopyToPage = $F569
;; The width in pixels.
;; Also: NX (MSX2TH)
CopyWidth = $F56A
;; The height in pixels.
;; Also: NY (MSX2TH)
CopyHeight = $F56C
;; The directions, as the video chip's register 45 has them: bit 2 is set to go left, and bit 3 up. A byte for the
;; color, which nothing uses, comes before it.
CopyDirections = $F56F
;; The logical operation.
;; Also: LOGOP (MSX2TH)
CopyOperation = $F570
;; The buffer for a file.
CopyBuffer = $F571
;; The buffer's size.
CopyBlockSize = $F573
;; The bytes that the last block of a file had.
CopyBytesRead = $F575
;; The file's control block.
CopyFileControl = $F577
;; The pixels from the place to the screen's side: of a clipped row, those on the screen.
CopyInside = $F5A0
;; How many of them are still to come in this row.
CopyInsideLeft = $F5A2
;; The pixels of a row that are beyond the screen's side.
CopyOutside = $F5A4
;; How many of them are still to come in this row.
CopyOutsideLeft = $F5A6
;; Not 0 if there are pixels beyond the screen's side.
CopyIsClipped = $F5A8

; `PUT SPRITE`'s places in the work area.

;; The address of the sprite's place in video RAM.
SpriteVideoAddress = LineBuffer
;; The sprite's number.
SpriteNumber = $F560
;; How many sprites there are from this one on.
SpritesFromHere = $F561
;; The places of the sprites from this one on, four bytes each: Y, X, the pattern and one that isn't used.
SpritePlaces = $F562

;; The colors of the sprite's 16 lines.
SpriteColors = $FC1A

; The disk ROM's functions, which are MSX-DOS's.

;; Opens a file.
DISK_OPEN_FILE = $0F
;; Closes a file.
DISK_CLOSE_FILE = $10
;; Makes a new file.
DISK_CREATE_FILE = $16
;; Sets the address for the data.
DISK_SET_TRANSFER = $1A
;; Writes records anywhere in a file.
DISK_WRITE_RECORDS = $26
;; Reads records anywhere in a file.
DISK_READ_RECORDS = $27

;; The instruction `RET`, which a hook has while nothing uses it.
OPCODE_RET = $C9

; The memory disk.

;; A bit in <MemoryDiskFlags>: `CALL MEMINI` ran.
MEMORY_DISK_ASKED = $10
;; A bit in <MemoryDiskFlags>: there may be no memory disk.
MEMORY_DISK_REFUSED = $20
;; A bit in <MemoryDiskFlags>: there is a memory disk.
MEMORY_DISK_READY = $40
;; The files the directory has room for.
MEMORY_DISK_FILES = 64
;; The largest disk's 16K segments of the memory mapper.
MEMORY_DISK_SEGMENTS = 6
;; The first block for files. The disk's header, table and directory are before it.
MEMORY_DISK_FIRST_BLOCK = 25
;; In the table of blocks: a file's last one.
MEMORY_LAST_BLOCK = $FFFF
;; Where the memory shows.
MemoryWindow = $4000
;; The slot of the memory disk's RAM, as <ReadSlot> takes it, or 0 for none, with the bits <MEMORY_DISK_ASKED>,
;; <MEMORY_DISK_REFUSED> and <MEMORY_DISK_READY>.
MemoryDiskFlags = SlotWork
;; The directory entry in use: 32 bytes. The name comes first, 11 characters.
MemoryFile = LineWork
;; In a directory entry: the block in use, a word.
MEMORY_FILE_CURRENT = 12
;; In a directory entry: how many blocks have been read or written in full, a word.
MEMORY_FILE_RECORD = 14
;; In a directory entry: not 0 while the file is open.
MEMORY_FILE_OPEN = 16
;; In a directory entry: the last block, a word.
MEMORY_FILE_LAST = 20
;; In a directory entry: the first block, a word.
MEMORY_FILE_FIRST = 26
;; In a directory entry: the bytes in the last block if it isn't full, and then the number of full ones, a word.
MEMORY_FILE_SIZE = 28
;; A block's word of the table.
MemoryLink = $FC38

; A file's block, as the memory disk uses it. `Constants.asm` has the rest.

;; The directory entry.
FILE_ENTRY = 1
;; A byte that was read and put back, or 0.
FILE_PUT_BACK = 3
;; The bytes that the file's last block has.
FILE_LAST_SIZE = 5
;; A bit of <FILE_FLAGS>: the buffer has the file's last block.
FILE_IN_LAST_BLOCK = 1

; The errors of the memory disk, with the disk ROM's numbers. <MemoryDiskErrors> has their texts.

;; The table of blocks is wrong.
ERROR_BAD_FAT = $3C
;; The file's mode doesn't allow the statement.
ERROR_BAD_FILE_MODE = $3D
;; The file must be closed first.
ERROR_FILE_STILL_OPEN = $40
;; A file has the new name.
ERROR_FILE_ALREADY_EXISTS = $41
;; The disk has no room.
ERROR_DISK_FULL = $42
;; The directory has no room.
ERROR_TOO_MANY_FILES = $43
;; There is no memory disk.
ERROR_DISK_OFFLINE = $46

; The MSX2+ and after.

;; The low 6 bits of a character's number in the ROM of the rarer kanji.
KanjiColumn2 = $DA
;; Writes the high bits of a character's number in the ROM of the rarer kanji, and reads its next byte.
KanjiRow2 = $DB
;; The instruction `JP nn`.
OPCODE_JP = $C3
;; Where `JP [IX]` is, in <CallPrimary>.
JumpToIx = CallPrimary + 12

;; A file's directory entry in the 32K memory disk.
RamFile = LineWork
;; In <RamFile>, the first block, or 0 for none.
RAM_FILE_FIRST = 11
;; In <RamFile>, the last block.
RAM_FILE_LAST = 12
;; In <RamFile>, $FF while the file is open.
RAM_FILE_OPEN = 13
;; In <RamFile>, the size: the bytes in the last block, and the full blocks.
RAM_FILE_SIZE = 14
;; The bytes of a directory entry.
RAM_FILE_ENTRY = 16
;; The byte of the table that <WriteMemoryLink> writes and <ReadMemoryLink> reads.
RamLink = RamFile + RAM_FILE_ENTRY
;; Where the table of the blocks is on the disk: block 1's byte comes after it.
RAM_LINKS = $007F
;; Where the directory is on the disk.
RAM_DIRECTORY = $0100
;; The entries of the directory.
RAM_DISK_FILES = 32
;; The blocks of the largest disk.
RAM_DISK_BLOCKS = 125
;; In the table, a file's last block.
RAM_LAST_BLOCK = $FF
;; In a file's block of the 32K memory disk, how many whole blocks are before the place in the file.
FILE_BLOCKS = 5
;; In it, the place in the current block.
FILE_OFFSET = 6
;; In it, the current block.
FILE_BLOCK = 7

;; In the FS-A1WX's and FS-A1ST's table of letters, a vowel, but for its place.
KIND_VOWEL = $14
;; In the FS-A1WX's and FS-A1ST's table of letters, a voiced consonant, but for its row.
KIND_VOICED = $20
;; In the FS-A1WX's and FS-A1ST's table of letters, a letter that is neither a vowel nor a consonant, from here on.
KIND_NONE = $80

; The turbo R.

;; The system timer's low 8 bits: it counts every 3.911 microseconds. Any write starts it again from 0.
SystemTimerLow = $E6
;; The system timer's high 8 bits, which count about once a millisecond.
SystemTimerHigh = $E7
;; In `COPY`, 1 when the files are MSX-DOS2's, with handles, or 0.
CopyIsDos2 = $F5A9
;; In `COPY`, the handle of its file.
CopyHandle = $F5AA
;; Disk BASIC 2 keeps the address of a file's path here.
PathPointer = $F33B
;; MSX-DOS2's function that opens a file: DE is the path's address, and A the mode. It gives a handle in B.
DOS2_OPEN = $43
;; MSX-DOS2's function that makes a new file and opens it, as <DOS2_OPEN>, with the attributes in B.
DOS2_CREATE = $44
;; MSX-DOS2's function that closes a handle, in B.
DOS2_CLOSE = $45
;; MSX-DOS2's function that reads from a handle: DE is where to, and HL how many bytes.
DOS2_READ = $48
;; MSX-DOS2's function that writes to a handle, as <DOS2_READ>.
DOS2_WRITE = $49
;; MSX-DOS2's function that gives its version, in B.
DOS2_VERSION = $6F
;; MSX-DOS2's error for a sub-function that doesn't exist, the first in <Dos2Errors>.
FIRST_DOS2_ERROR = $B8
;; A drive that there isn't.
ERROR_BAD_DRIVE_NAME = $3E
