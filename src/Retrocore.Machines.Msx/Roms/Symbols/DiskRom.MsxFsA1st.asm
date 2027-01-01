; rom: $4000-$7FFF sha256=949eec18a3aef4c39591bcd8dec5afea0f9052e7c7c502acc92136999f55bea9
; data: $4000-$400F
; data: $41C1-$41EE
; data: $456D-$456E
; data: $5374-$53A6
; data: $547D-$5494
; data: $5534-$553B
; data: $5677-$5680
; data: $5696-$56CF
; data: $570D-$576E
; data: $5808-$580A
; data: $5B0F-$5B39
; data: $5BE2-$5BFC
; data: $5C6C-$5C6D
; data: $5C96-$5D36
; data: $5D3D-$5D3E
; data: $5D4B-$5D59
; data: $5DD2-$5DE0
; data: $5E4B-$5E4C
; data: $5ECF-$5EE0
; data: $5F97-$5F97
; data: $6053-$6053
; data: $6083-$6085
; data: $60C3-$60D0
; data: $60EE-$60F0
; data: $612A-$612C
; data: $6177-$618F
; data: $61A2-$61AB
; data: $61AD-$61F0
; data: $6248-$6259
; data: $6266-$6282
; data: $6294-$62B2
; data: $62F4-$62F6
; data: $6302-$6304
; data: $632E-$6335
; data: $63BA-$63F3
; data: $65B1-$65C3
; data: $66DF-$66DF
; data: $66E3-$66E3
; data: $66E7-$66E7
; data: $69B9-$69BD
; data: $6A08-$6A08
; data: $6AB6-$6AB6
; data: $6ACA-$6ACA
; data: $6B6D-$6B6D
; data: $6B7E-$6B7E
; data: $6B85-$6B85
; data: $6BD0-$6BD0
; data: $6BFD-$6BFD
; data: $6C9E-$6C9E
; data: $6CA2-$6CA2
; data: $6CD6-$6CD6
; data: $6DB1-$6DB1
; data: $6DB4-$6DB4
; data: $6DD3-$6DD6
; data: $6DD9-$6DD9
; data: $6DDC-$6DDC
; data: $6E68-$6E6F
; data: $6F3A-$6F3A
; data: $6F3E-$6F3E
; data: $6FA8-$6FA8
; data: $6FCC-$6FD8
; data: $700C-$700C
; data: $70A6-$70A6
; data: $7198-$7198
; data: $719B-$719B
; data: $719E-$719E
; data: $71A1-$71A1
; data: $71A4-$71A4
; data: $71A7-$71A7
; data: $71AA-$71AA
; data: $71AD-$71AD
; data: $71B0-$71B0
; data: $71B3-$71B3
; data: $71B6-$71B6
; data: $71F5-$72AF
; data: $72C2-$72CF
; data: $72E1-$72E3
; data: $72F3-$72F5
; data: $72F9-$72F9
; data: $72FC-$72FC
; data: $72FF-$72FF
; data: $7302-$7302
; data: $7305-$7305
; data: $7308-$7308
; data: $730B-$730B
; data: $730E-$730E
; data: $7311-$7311
; data: $7314-$7314
; data: $7317-$7317
; data: $73C5-$7494
; data: $7829-$7861
; data: $7AC5-$7B30
; data: $7DF6-$7E4A
; data: $7F48-$7F49
; data: $7F6B-$7FCF
; data: $7FD7-$7FFF
; runs: $7B31-$7B9C at $0000
; runs: $7B9D-$7C56 at $0000
; runs: $7F10-$7F9C at $C01E
; label: $7B31 RamReadSectors
; label: $7B9D RamWriteSectors
; label: $7F10 BootSector
; label: $7F6B BootErrorText
; label: $7F91 SystemFcb
; equate: Basic::AfterCartridges
; equate: Basic::CloseAllFiles
; equate: Basic::CloseFile
; equate: Basic::ConvertToAddress
; equate: Basic::ConvertToByte
; equate: Basic::ConvertToType
; equate: Basic::EndLoad
; equate: Basic::EndPrint
; equate: Basic::EvaluateAddress
; equate: Basic::EvaluateAfterEqual
; equate: Basic::EvaluateBinaryAddress
; equate: Basic::EvaluateByte
; equate: Basic::EvaluateExpression
; equate: Basic::EvaluateIndex
; equate: Basic::EvaluateInteger
; equate: Basic::FindFile
; equate: Basic::FindRomProgram
; equate: Basic::FindVariable
; equate: Basic::FinishBload
; equate: Basic::FloatLine
; equate: Basic::FreeStringOperand
; equate: Basic::GetNextCharacter
; equate: Basic::HaveLine
; equate: Basic::IllegalFunctionCall
; equate: Basic::LinkProgram
; equate: Basic::LoadBinary
; equate: Basic::NameWithoutDevice
; equate: Basic::NextStatement
; equate: Basic::NumberToText
; equate: Basic::OpenFile
; equate: Basic::ParseFileName
; equate: Basic::PrintNewLine
; equate: Basic::ReportError
; equate: Basic::ReserveSpace
; equate: Basic::ReserveString
; equate: Basic::RestoreAfterPutBack
; equate: Basic::RunRomProgram
; equate: Basic::SaveBinary
; equate: Basic::ScreenCall
; equate: Basic::SkipAndEvaluateByte
; equate: Basic::StartNewLine
; equate: Basic::TestValueType
; equate: Basic::Title
; equate: Basic::ToNumbers
; equate: Basic::WarmStart
; equate: DISK_REGISTERS
; equate: DiskControl
; equate: DiskData
; equate: DiskDrives
; equate: DiskStatus
; equate: DriverDefaultTable
; equate: RamRoutinesEnd
; equate: RomBank
;; The names of the FS-A1ST's disk interface's ROM, $4000-$7FFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu Z80

;; Open the file.
CALL_OPEN = 0

;; Ends the program.
;; Also: _TERM0 (MSXDOS2F)
DOS_TERM0 = 0

;; National's FS-CF351, a cartridge with a 3.5-inch drive.
DRIVER_FSCF351 = 0

;; The FAT is as on the disk.
FAT_CLEAN = 0

MODEL = 0

;; The Spectravideo SVI-728, for NTSC.
MODEL_SVI728 = 0

;; The transfer is a write.
WORK_WRITES = 0

;; Starts a graphic character: the next byte is its code, 0 to 31, plus $40.
CHAR_GRAPHIC_HEADER = 1

;; Waits for a character and shows it.
;; Also: _CONIN (MSXDOS2F)
DOS_CONIN = 1

;; The Philips NMS 8250.
DRIVER_NMS8250 = 1

;; The FAT has changes that the disk lacks.
FAT_CHANGED = 1

;; The readings from one time to the next.
KEY_REPEAT = 1

;; The Yamaha CX5MU, for NTSC.
MODEL_CX5MU = 1

;; `ON`: the program traps the event.
TRAP_ON = 1

;; The transfer reads what was just written, and drops it.
WORK_VERIFIES = 1

;; Writes a character.
;; Also: _CONOUT (MSXDOS2F)
DOS_CONOUT = 2

;; The Panasonic FS-A1WX.
DRIVER_FSA1WX = 2

;; The Yamaha CX5M, for PAL, with a British keyboard.
MODEL_CX5M = 2

;; `STOP`: it is only noted for now.
TRAP_STOPPED = 2

;; The characters left in its string.
VOICE_STRING = 2

;; Gives the controller the drive's times.
COMMAND_SPECIFY = 3

;; Ends the command at hand: the controller's terminal count.
CONTROL_END = 3

;; Reads from the auxiliary device.
;; Also: _AUXIN (MSXDOS2F)
DOS_AUXIN = 3

;; The bank with MSX-DOS1 of the Panasonic FS-A1ST.
DRIVER_FSA1ST = 3

;; The interrupts from one reading of the keyboard to the next.
KEY_SCAN_PERIOD = 3

;; The Philips NMS 8250, an MSX2, for PAL.
MODEL_NMS8250 = 3

;; In <DirectoryEntry::ATTRIBUTES>, a file of the system.
ATTRIBUTE_SYSTEM = 4

;; Writes to the auxiliary device.
;; Also: _AUXOUT (MSXDOS2F)
DOS_AUXOUT = 4

;; The controller runs, and no drive.
DRIVES_OFF = 4

;; The Panasonic FS-A1WX, an MSX2+, for Japan.
MODEL_FSA1WX = 4

;; The bit of <KeyboardRow> that stops the cassette's motor.
MOTOR_BIT = 4

;; It has happened.
TRAP_HAPPENED = 4

;; The bit of <KeyboardRow> that goes to the tape.
CASSETTE_BIT = 5

;; Writes to the printer.
;; Also: _LSTOUT (MSXDOS2F)
DOS_LSTOUT = 5

;; The Panasonic FS-A1ST, an MSX turbo R, for Japan.
MODEL_FSA1ST = 5

;; The bit of <KeyboardRow> that turns the CAPS LOCK light off.
CAPS_LIGHT_BIT = 6

;; Reads a character if there is one, or writes one, without looking for control keys.
;; Also: _DIRIO (MSXDOS2F)
DOS_DIRIO = 6

;; Waits for a character without showing it or looking for control keys.
;; Also: _DIRIN (MSXDOS2F)
DOS_DIRIN = 7

;; Flags of a file on a disk.
FILE_FLAGS = 7

;; The bit of <KeyboardRow> that is mixed with the sound, for the keys' click.
SOUND_BIT = 7

;; Waits for a character without showing it.
;; Also: _INNOE (MSXDOS2F)
DOS_INNOE = 8

;; Writes a text that ends with a dollar sign.
;; Also: _STROUT (MSXDOS2F)
DOS_STROUT = 9

;; Reads a line.
;; Also: _BUFIN (MSXDOS2F)
DOS_BUFIN = 10

;; Tells whether a character waits.
;; Also: _CONST (MSXDOS2F)
DOS_CONST = 11

;; How often a command is tried again, plus 1.
TRIES = 11

;; Gives the version of CP/M that the functions follow.
;; Also: _CPMVER (MSXDOS2F)
DOS_CPMVER = 12

;; The register that chooses which 13 registers show, in bits 0 and 1, and lets the clock run.
CLOCK_MODE = 13

;; Writes the buffers out and goes back to drive A.
;; Also: _DSKRST (MSXDOS2F)
DOS_DSKRST = 13

;; The readings until a key held down first comes again.
KEY_REPEAT_START = 13

;; A line's address less one, which a line number becomes when the jump to it runs.
LINE_POINTER = 13

;; The register for the chip's test.
CLOCK_TEST = 14

;; Selects a drive.
;; Also: _SELDSK (MSXDOS2F)
DOS_SELDSK = 14

;; A line number: two bytes follow.
LINE_NUMBER = 14

;; The register that resets parts of the clock.
CLOCK_RESET = 15

;; Opens a file with a control block.
;; Also: _FOPEN (MSXDOS2F)
DOS_FOPEN = 15

;; Not in a line: it follows <CONSTANT_REREAD>, and sends <Msx:GetNextCharacter> on to the text after the constant.
CONSTANT_SCANNED = 16

;; Closes a file with a control block.
;; Also: _FCLOSE (MSXDOS2F)
DOS_FCLOSE = 16

;; The length of a note, 1 to 64.
VOICE_LENGTH = 16

;; Finds the first file that fits a control block.
;; Also: _SFIRST (MSXDOS2F)
DOS_SFIRST = 17

;; The kanji driver. Its function 0, in E, asks for the kanji mode with 0 in A, and 0 for the answer means characters of
;; one byte.
EXTENDED_KANJI = 17

;; There, the place of the new name.
RENAME_NAME = 17

;; The tempo, 32 to 255.
VOICE_TEMPO = 17

;; Finds the next one.
;; Also: _SNEXT (MSXDOS2F)
DOS_SNEXT = 18

;; Deletes files with a control block.
;; Also: _FDEL (MSXDOS2F)
DOS_FDEL = 19

;; Reads the next record with a control block.
;; Also: _RDSEQ (MSXDOS2F)
DOS_RDSEQ = 20

;; Drive A, its motor on.
DRIVES_A_ON = 20

;; Writes the next record with a control block.
;; Also: _WRSEQ (MSXDOS2F)
DOS_WRSEQ = 21

;; Creates a file with a control block.
;; Also: _FMAKE (MSXDOS2F)
DOS_FMAKE = 22

;; Renames files with a control block.
;; Also: _FREN (MSXDOS2F)
DOS_FREN = 23

;; Gives the drives there are.
;; Also: _LOGIN (MSXDOS2F)
DOS_LOGIN = 24

;; Gives the current drive.
;; Also: _CURDRV (MSXDOS2F)
DOS_CURDRV = 25

;; Sets the address for transfers.
;; Also: _SETDTA (MSXDOS2F)
DOS_SETDTA = 26

;; Gives a disk's clusters and free clusters.
;; Also: _ALLOC (MSXDOS2F)
DOS_ALLOC = 27

;; Not in a line: the text pointer stays at it for a constant that <Msx:GetNextCharacter> has read, to give it again.
CONSTANT_REREAD = 30

;; Reads any record with a control block.
;; Also: _RDRND (MSXDOS2F)
DOS_RDRND = 33

;; Writes any record with a control block.
;; Also: _WRRND (MSXDOS2F)
DOS_WRRND = 34

;; Gives a file's size in records in a control block.
;; Also: _FSIZE (MSXDOS2F)
DOS_FSIZE = 35

;; BASIC's sign for money.
CURRENCY = 36

;; Sets a control block's random record from its sequential one.
;; Also: _SETRND (MSXDOS2F)
DOS_SETRND = 36

;; The last byte of the stack kept.
VOICE_STACK_END = 36

;; Drive B, its motor on.
DRIVES_B_ON = 37

;; Writes any number of records with a control block.
;; Also: _WRBLK (MSXDOS2F)
DOS_WRBLK = 38

;; PRINT USING's sign for a whole string.
WHOLE_STRING = 38

;; Reads any number of records with a control block.
;; Also: _RDBLK (MSXDOS2F)
DOS_RDBLK = 39

;; Writes any record, and fills what is new before it with zeros.
;; Also: _WRZER (MSXDOS2F)
DOS_WRZER = 40

;; Gives the date.
;; Also: _GDATE (MSXDOS2F)
DOS_GDATE = 42

;; Sets the date.
;; Also: _SDATE (MSXDOS2F)
DOS_SDATE = 43

;; Gives the time.
;; Also: _GTIME (MSXDOS2F)
DOS_GTIME = 44

;; Sets the time.
;; Also: _STIME (MSXDOS2F)
DOS_STIME = 45

;; Has writes checked, or not.
;; Also: _VERIFY (MSXDOS2F)
DOS_VERIFY = 46

;; Reads sectors.
;; Also: _RDABS (MSXDOS2F)
DOS_RDABS = 47

;; Writes sectors.
;; Also: _WRABS (MSXDOS2F)
DOS_WRABS = 48

;; Gives a disk's parameters.
;; Also: _DPARM (MSXDOS2F)
DOS_DPARM = 49

;; The file allocation table is wrong.
ERROR_BAD_FAT = 60

;; The file's mode doesn't allow the statement.
ERROR_BAD_FILE_MODE = 61

;; In <ControlBlock::DEVICE>, the file has no changes since it was opened.
CONTROL_CLEAN = 64

;; Finds the first entry that fits a path.
;; Also: _FFIRST (MSXDOS2F)
DOS_FFIRST = 64

;; The file must be closed first.
ERROR_FILE_STILL_OPEN = 64

;; Finds the next one.
;; Also: _FNEXT (MSXDOS2F)
DOS_FNEXT = 65

;; A file has the new name.
ERROR_FILE_ALREADY_EXISTS = 65

;; Finds or makes the entry for a new file.
;; Also: _FNEW (MSXDOS2F)
DOS_FNEW = 66

;; The disk has no room.
ERROR_DISK_FULL = 66

;; Opens a file and gives its handle.
;; Also: _OPEN (MSXDOS2F)
DOS_OPEN = 67

;; The directory has no room.
ERROR_TOO_MANY_FILES = 67

;; Creates a file or directory.
;; Also: _CREATE (MSXDOS2F)
DOS_CREATE = 68

;; Closes a handle.
;; Also: _CLOSE (MSXDOS2F)
DOS_CLOSE = 69

;; Writes a handle's file out to the disk.
;; Also: _ENSURE (MSXDOS2F)
DOS_ENSURE = 70

;; No disk is in the drive.
ERROR_DISK_OFFLINE = 70

;; Makes a second handle for an open file.
;; Also: _DUP (MSXDOS2F)
DOS_DUP = 71

;; Reads from a handle.
;; Also: _READ (MSXDOS2F)
DOS_READ = 72

;; Writes to a handle.
;; Also: _WRITE (MSXDOS2F)
DOS_WRITE = 73

;; Moves a handle's place in its file.
;; Also: _SEEK (MSXDOS2F)
DOS_SEEK = 74

;; Asks about a handle's device, or sets its mode.
;; Also: _IOCTL (MSXDOS2F)
DOS_IOCTL = 75

;; Tells whether a handle is of a certain file.
;; Also: _HTEST (MSXDOS2F)
DOS_HTEST = 76

;; Deletes a file or directory.
;; Also: _DELETE (MSXDOS2F)
DOS_DELETE = 77

;; Renames a file or directory.
;; Also: _RENAME (MSXDOS2F)
DOS_RENAME = 78

;; Moves a file or directory.
;; Also: _MOVE (MSXDOS2F)
DOS_MOVE = 79

;; Gives or sets a file's attributes.
;; Also: _ATTR (MSXDOS2F)
DOS_ATTR = 80

;; Gives or sets a file's date and time.
;; Also: _FTIME (MSXDOS2F)
DOS_FTIME = 81

;; Deletes a handle's file.
;; Also: _HDELETE (MSXDOS2F)
DOS_HDELETE = 82

;; Renames a handle's file.
;; Also: _HRENAME (MSXDOS2F)
DOS_HRENAME = 83

;; Moves a handle's file.
;; Also: _HMOVE (MSXDOS2F)
DOS_HMOVE = 84

;; Gives or sets the attributes of a handle's file.
;; Also: _HATTR (MSXDOS2F)
DOS_HATTR = 85

;; Gives or sets the date and time of a handle's file.
;; Also: _HFTIME (MSXDOS2F)
DOS_HFTIME = 86

;; Gives the address for transfers.
;; Also: _GETDTA (MSXDOS2F)
DOS_GETDTA = 87

;; Tells whether writes are checked.
;; Also: _GETVFY (MSXDOS2F)
DOS_GETVFY = 88

;; Gives a drive's current directory.
;; Also: _GETCD (MSXDOS2F)
DOS_GETCD = 89

;; Changes the current directory.
;; Also: _CHDIR (MSXDOS2F)
DOS_CHDIR = 90

;; Takes a path apart.
;; Also: _PARSE (MSXDOS2F)
DOS_PARSE = 91

;; Takes a file's name apart.
;; Also: _PFILE (MSXDOS2F)
DOS_PFILE = 92

;; PRINT USING's sign at both ends of a string's field.
STRING_FIELD = 92

;; Checks a character of a name.
;; Also: _CHKCHR (MSXDOS2F)
DOS_CHKCHR = 93

;; Gives the whole path of the last file found.
;; Also: _WPATH (MSXDOS2F)
DOS_WPATH = 94

;; Writes the buffers out.
;; Also: _FLUSH (MSXDOS2F)
DOS_FLUSH = 95

;; Starts a child process.
;; Also: _FORK (MSXDOS2F)
DOS_FORK = 96

;; Goes back to the parent process.
;; Also: _JOIN (MSXDOS2F)
DOS_JOIN = 97

;; Ends the program with an error code.
;; Also: _TERM (MSXDOS2F)
DOS_TERM = 98

;; Sets the program's routine for its end.
;; Also: _DEFAB (MSXDOS2F)
DOS_DEFAB = 99

;; Sets the program's routine for disk errors.
;; Also: _DEFER (MSXDOS2F)
DOS_DEFER = 100

;; Gives the last error code.
;; Also: _ERROR (MSXDOS2F)
DOS_ERROR = 101

;; Gives an error code's text.
;; Also: _EXPLAIN (MSXDOS2F)
DOS_EXPLAIN = 102

;; Formats a disk.
;; Also: _FORMAT (MSXDOS2F)
DOS_FORMAT = 103

;; Makes the RAM disk, removes it or tells its size.
;; Also: _RAMD (MSXDOS2F)
DOS_RAMD = 104

;; Sets the number of sector buffers.
;; Also: _BUFFER (MSXDOS2F)
DOS_BUFFER = 105

;; Has a drive's letter mean another drive.
;; Also: _ASSIGN (MSXDOS2F)
DOS_ASSIGN = 106

;; Gives an environment item.
;; Also: _GENV (MSXDOS2F)
DOS_GENV = 107

;; Sets an environment item.
;; Also: _SENV (MSXDOS2F)
DOS_SENV = 108

;; Finds an environment item's name.
;; Also: _FENV (MSXDOS2F)
DOS_FENV = 109

;; Has boot sectors checked, or not.
;; Also: _DSKCHK (MSXDOS2F)
DOS_DSKCHK = 110

;; Gives the versions of MSX-DOS.
;; Also: _DOSVER (MSXDOS2F)
DOS_DOSVER = 111

;; Tells whether the console is redirected, or sets it.
;; Also: _REDIR (MSXDOS2F)
DOS_REDIR = 112

;; In the drive's place of a control block, $FF is for an extended one, and in the extent, a search with this bit takes
;; all files.
SEARCH_ALL = 128

;; The token of `END`.
TOKEN_END = 129

;; The function number of `ABS`.
FUNCTION_ABS = 134

;; Disk operation aborted.
;; Also: ABORT (MSXDOS2P)
DOSERR_ABORT = 157

;; Ctrl+STOP pressed.
;; Also: STOP (MSXDOS2P)
DOSERR_STOP = 159

;; Used inside the kernel: the end of a line.
;; Also: EOL (MSXDOS2P)
DOSERR_EOL = 185

;; File handle has been deleted.
;; Also: HDEAD (MSXDOS2P)
DOSERR_HDEAD = 186

;; Invalid time.
;; Also: ITIME (MSXDOS2P)
DOSERR_ITIME = 189

;; Invalid date.
;; Also: IDATE (MSXDOS2P)
DOSERR_IDATE = 190

;; Environment string too long.
;; Also: ELONG (MSXDOS2P)
DOSERR_ELONG = 191

;; File handle not open.
;; Also: NOPEN (MSXDOS2P)
DOSERR_NOPEN = 194

;; Invalid file handle.
;; Also: IHAND (MSXDOS2P)
DOSERR_IHAND = 195

;; No spare file handles.
;; Also: NHAND (MSXDOS2P)
DOSERR_NHAND = 196

;; End of file.
;; Also: EOF (MSXDOS2P)
DOSERR_EOF = 199

;; File allocation error.
;; Also: FILE (MSXDOS2P)
DOSERR_FILE = 200

;; File already in use.
;; Also: FOPEN (MSXDOS2P)
DOSERR_FOPEN = 202

;; Invalid . or .. operation. The program interface's document calls it `.DOT`.
DOSERR_DOT = 206

;; A program, from `CSAVE`.
TAPE_PROGRAM = 211

;; Disk full.
;; Also: DKFUL (MSXDOS2P)
DOSERR_DKFUL = 212

;; Pathname too long.
;; Also: PLONG (MSXDOS2P)
DOSERR_PLONG = 216

;; Invalid filename.
;; Also: IFNM (MSXDOS2P)
DOSERR_IFNM = 218

;; Invalid drive.
;; Also: IDRV (MSXDOS2P)
DOSERR_IDRV = 219

;; Invalid MSX-DOS call.
;; Also: IBDOS (MSXDOS2P)
DOSERR_IBDOS = 220

;; Not enough memory.
;; Also: NORAM (MSXDOS2P)
DOSERR_NORAM = 222

;; The first character of the name in an entry whose file was deleted.
ENTRY_DELETED = 229

;; Cannot format this drive.
;; Also: IFORM (MSXDOS2P)
DOSERR_IFORM = 240

;; The first of the eight media descriptors: 3.5-inch, one side, 9 sectors. Bit 0 is for two sides, bit 1 for 8 sectors
;; in a track, and bit 2 for 40 cylinders.
MEDIA_FIRST = 248

;; The printer. The other name `LST` is $FC, the device without data `NUL` $FD, and the auxiliary device `AUX` $FE.
DEVICE_PRN = 251

;; The device `CAS:`, the cassette recorder.
DEVICE_CASSETTE = 255

;; The keyboard and the screen.
DEVICE_CON = 255

;; The FAT must be read before it is used.
FAT_UNKNOWN = 255

;; Introduces a function: its FUNCTION_ number follows.
TOKEN_FUNCTION = 255

;; The first year that MSX-DOS knows. Dates are kept as the days since its January 1.
FIRST_YEAR = 1980

;; The first value for the last cluster of a file.
CLUSTER_END = 4088

.scope ControlBlock

;; The drive with <CONTROL_CLEAN>, or a device.
DEVICE = 24

.endscope

.scope DirectoryEntry

;; What kind of file it is.
ATTRIBUTES = 11

;; The date of the last change: years since 1980, month and day in 7, 4 and 5 bits.
DATE = 24

.endscope

.scope DriveTable

;; The directory entries in a sector, less 1.
;; Also: DIRMSK (MSXTDB)
ENTRY_MASK = 4

;; The sectors of a cluster, less 1.
;; Also: CLUSMSK (MSXTDB)
CLUSTER_MASK = 6

;; The address of the FAT in memory. The byte before it is <FAT_UNKNOWN>, <FAT_CLEAN> or <FAT_CHANGED>.
FAT = 19

.endscope

.scope DriverWork

;; In the FS-A1WX, the bits of <DiskDrives> for the motors that ran in the last seconds, which run again with the
;; next transfer's. The FS-A1ST doesn't use it.
MOTORS = 6

;; The cylinder. In <COMMAND_SPECIFY> the head's on time, and in bit 0 that the program moves the bytes itself.
CYLINDER = 12

;; The controller's answer, of up to seven bytes: status 0 or status 3 comes first.
RESULT = 19

.endscope

.scope FormatWork

;; The cylinder to format.
CYLINDER = 10

.endscope

.scope Queue

;; Not 0 if a byte was put back, which then is that byte's place in <QueueReturned>, from 1.
PUT_BACK = 2

.endscope

.scope Voice

;; The characters left of the string.
;; Also: VCXLEN (MSXTDB)
STRING_LENGTH = 2

;; What goes into the voice's queue next.
;; Also: NTICSX (MSXTDB)
PACKET = 8

;; The envelope's period.
;; Also: ENVLPX (MSXTDB)
ENVELOPE_PERIOD = 19

.endscope

.scope Bios

;; Starts the computer. The Z80 begins here at a reset.
;; Also: CHKRAM (MSX2TH)
CheckRam = $00

.endscope


;; Reads sectors to memory below $8000. It runs in RAM, with the program's RAM in page 1 and the disk ROM in page 2.
;;
;; It ends before a sector that reaches $8000.
;; In: B = the number of sectors, C = the cylinder, D = the bits for <NextSector>, HL = the address, IX = the
;;   `DriverWork` with the first sector's place
;; Out: B = the number of sectors left, HL = the address they go on from, carry = set on an error, A = the error's code
RamReadSectors = $00

;; Writes sectors from memory below $8000. It runs in RAM, with the program's RAM in page 1 and the disk ROM in page 2.
;;
;; It ends before a sector that reaches $8000.
;; In: B = the number of sectors, C = the cylinder, D = the bits for <NextSector>, HL = the address, IX = the
;;   `DriverWork` with the first sector's place
;; Out: B = the number of sectors left, HL = the address they go on from, carry = set on an error, A = the error's code
RamWriteSectors = $00

.scope Bios continued

;; The port a program reads video RAM at.
VdpReadPort = $06

;; The port a program writes video RAM at.
VdpWritePort = $07

;; Checks that the character at HL is the one after the `RST`, and goes on as <Bios::NextCharacter>.
;; Also: SYNCHR (MSX2TH)
CheckCharacter = $08

;; Reads a byte in any slot.
;; Also: RDSLT (MSX2TH)
ReadSlot = $0C

;; Reads the next character of BASIC's text.
;; Also: CHRGTR (MSX2TH)
NextCharacter = $10

;; Writes a byte in any slot.
;; Also: WRSLT (MSX2TH)
WriteSlot = $14

;; Outputs a character to the screen, the printer or a file.
;; Also: OUTDO (MSX2TH)
OutputCharacter = $18

;; Calls a routine in any slot.
;; Also: CALSLT (MSX2TH)
CallSlot = $1C

;; Compares HL and DE.
;; Also: DCOMPR (MSX2TH)
CompareWords = $20

;; Puts a slot in one of the four pages.
;; Also: ENASLT (MSX2TH)
SelectSlot = $24

;; Sets the flags for the type of the value in <Accumulator>.
;; Also: GETYPR (MSX2TH)
GetValueType = $28

;; What kind of MSX this is. The first byte has the character set in bits 0 to 3 (1 is the international one), the order
;; of a date in bits 4 to 6 (1 is month, day, year, and 2 day, month, year), and bit 7 set for a frame of 50 Hz. The
;; second has the keyboard in bits 0 to 3 (1 is the international one, and 3 the British) and BASIC's version in the
;; rest. The third is the MSX's generation, 0 for the first.
Version = $2B

;; Calls a routine in any slot, both named after the `RST`.
;; Also: CALLF (MSX2TH)
CallSlotInline = $30

.endscope


;; Four bytes in the main ROM that say which characters start one of two bytes, as those of Japanese do: two ranges,
;; each its first and the one after its last. They are 0 in an MSX without such characters.
MainRomWideCharacters = $34

.scope Bios continued

;; Every interrupt comes here.
;; Also: KEYINT (MSX2TH)
Interrupt = $38

;; Sets the sound chip and the printer up.
;; Also: INITIO (MSX2TH)
InitializeIo = $3B

.endscope


;; Where MSX-DOS has the copy of <RamSecondary>, in place of entries of the BIOS that it doesn't need.
SecondaryInPage0 = $3B

.scope Bios continued

;; Gives the function keys their first texts.
;; Also: INIFNK (MSX2TH)
InitializeFunctionKeys = $3E

;; Turns the picture off.
;; Also: DISSCR (MSX2TH)
ScreenOff = $41

;; Turns the picture on.
;; Also: ENASCR (MSX2TH)
ScreenOn = $44

;; Writes a register of the video chip.
;; Also: WRTVDP (MSX2TH)
WriteVdp = $47

;; Reads a byte of video RAM.
;; Also: RDVRM (MSX2TH)
ReadVram = $4A

;; Writes a byte of video RAM.
;; Also: WRTVRM (MSX2TH)
WriteVram = $4D

;; Readies the video chip for reading.
;; Also: SETRD (MSX2TH)
SetVramRead = $50

;; Readies the video chip for writing.
;; Also: SETWRT (MSX2TH)
SetVramWrite = $53

;; Fills video RAM with a byte.
;; Also: FILVRM (MSX2TH)
FillVram = $56

;; Copies video RAM to memory.
;; Also: LDIRMV (MSX2TH)
CopyFromVram = $59

;; Copies memory to video RAM.
;; Also: LDIRVM (MSX2TH)
CopyToVram = $5C

;; Changes the screen's mode.
;; Also: CHGMOD (MSX2TH)
SetScreenMode = $5F

;; Puts the colors on the screen.
;; Also: CHGCLR (MSX2TH)
SetColors = $62

;; The non-maskable interrupt.
;; Also: NMI (MSX2TH)
Nmi = $66

;; Clears all the sprites.
;; Also: CLRSPR (MSX2TH)
ClearSprites = $69

;; Sets screen 0 up, 40 characters to a line.
;; Also: INITXT (MSX2TH)
StartScreen0 = $6C

.endscope


;; The bytes of <RamReadSectors>. <NextSector> follows it in the copy.
READ_TEMPLATE_BYTES = $6C

.scope Bios continued

;; Sets screen 1 up, 32 characters to a line.
;; Also: INIT32 (MSX2TH)
StartScreen1 = $6F

;; Sets screen 2 up, 256 by 192 pixels.
;; Also: INIGRP (MSX2TH)
StartScreen2 = $72

;; Sets screen 3 up, 64 by 48 blocks.
;; Also: INIMLT (MSX2TH)
StartScreen3 = $75

;; Sets only the video chip to screen 0.
;; Also: SETTXT (MSX2TH)
SetScreen0 = $78

;; Sets only the video chip to screen 1.
;; Also: SETT32 (MSX2TH)
SetScreen1 = $7B

;; Sets only the video chip to screen 2.
;; Also: SETGRP (MSX2TH)
SetScreen2 = $7E

;; Sets only the video chip to screen 3.
;; Also: SETMLT (MSX2TH)
SetScreen3 = $81

;; Finds a sprite's pattern.
;; Also: CALPAT (MSX2TH)
SpritePatternAddress = $84

;; Finds a sprite's entry in the sprite table.
;; Also: CALATR (MSX2TH)
SpriteAddress = $87

;; Gets the bytes in a sprite's pattern.
;; Also: GSPSIZ (MSX2TH)
SpriteSize = $8A

;; Draws a character on a graphic screen.
;; Also: GRPPRT (MSX2TH)
GraphicCharacterOut = $8D

;; Silences the sound chip and empties the queues of `PLAY`.
;; Also: GICINI (MSX2TH)
InitializeSound = $90

.endscope


;; The printer's strobe in bit 0 when written, and its busy line in bit 1 when read.
PrinterStrobe = $90

;; The character for the printer.
PrinterData = $91

.scope Bios continued

;; Writes a register of the sound chip.
;; Also: WRTPSG (MSX2TH)
WritePsg = $93

;; Reads a register of the sound chip.
;; Also: RDPSG (MSX2TH)
ReadPsg = $96

.endscope


;; Video RAM's bytes, one after the other from the address set.
VdpData = $98

.scope Bios continued

;; Starts the music that waits in the queues.
;; Also: STRTMS (MSX2TH)
StartMusic = $99

.endscope


;; The video chip's registers and the address in video RAM when written, and its status when read.
VdpControl = $99

;; The palette of the MSX2's video chip, two bytes for each color.
VdpPalette = $9A

;; The register of the MSX2's video chip that its register 17 has chosen.
VdpIndirect = $9B

.scope Bios continued

;; Asks whether a key waits to be read.
;; Also: CHSNS (MSX2TH)
KeyWaiting = $9C

;; Waits for a key.
;; Also: CHGET (MSX2TH)
CharacterIn = $9F

.endscope


;; Chooses a register of the sound chip.
PsgSelect = $A0

;; Writes the register chosen.
PsgWrite = $A1

.scope Bios continued

;; Puts a character on the screen.
;; Also: CHPUT (MSX2TH)
CharacterOut = $A2

.endscope


;; Reads the register chosen.
PsgRead = $A2

;; The PCM sound's level, when written. Read, bits 0 and 1 count at 15.75 kHz.
PcmLevel = $A4

.scope Bios continued

;; Prints a character.
;; Also: LPTOUT (MSX2TH)
PrinterOut = $A5

.endscope


;; The PCM sound's control: bit 0 for the buffer, 1 for the sound of the whole machine, 2 for the filter's input, 3 for
;; the microphone, 4 to hold the sample. Bit 7 reads whether the level is below the sample's.
PcmControl = $A5

;; The PAUSE key, 1 in bit 0 while it has the machine paused. Written, bit 0 is its light, bit 1 lets it stop the Z80,
;; and bit 7 is the R800's light.
PauseControl = $A7

.scope Bios continued

;; Asks whether the printer is ready.
;; Also: LPTSTT (MSX2TH)
PrinterReady = $A8

.endscope


;; The primary slot of each 16K page, two bits each, page 0's the lowest.
SlotSelect = $A8

;; The keys of the row chosen, 0 for each that is down.
KeyboardColumns = $A9

;; The keyboard's row in bits 0 to 3, and four outputs, which <PpiControl> sets one by one: <MOTOR_BIT>,
;; <CASSETTE_BIT>, <CAPS_LIGHT_BIT> and <SOUND_BIT>.
KeyboardRow = $AA

.scope Bios continued

;; Follows the two bytes of a graphic character.
;; Also: CNVCHR (MSX2TH)
ConvertCharacter = $AB

.endscope


;; The 8255's control register. A byte with bit 7 clear sets one bit of <KeyboardRow>: the bit's number is in bits 1 to
;; 3 and its new value in bit 0.
PpiControl = $AB

.scope Bios continued

;; Has a line of a program typed.
;; Also: PINLIN (MSX2TH)
ReadProgramLine = $AE

;; Has a line typed.
;; Also: INLIN (MSX2TH)
ReadLine = $B1

;; Shows a question mark and has a line typed.
;; Also: QINLIN (MSX2TH)
ReadLineAfterQuestion = $B4

.endscope


;; Chooses a register of the clock chip.
ClockSelect = $B4

;; Reads or writes the register of the clock chip that <ClockSelect> chose, in the low four bits.
ClockData = $B5

.scope Bios continued

;; Asks whether CTRL and STOP are down.
;; Also: BREAKX (MSX2TH)
BreakPressed = $B7

;; Acts on STOP and CTRL+STOP.
;; Also: ISCNTC (MSXTDB)
CheckBreak = $BA

.endscope


;; The light pen's interface. Bit 4 of what it reads is 0 when the pen asked for the interrupt.
LightPenStatus = $BA

;; The bytes of <RamWriteSectors>. <NextSector> follows it in the copy.
WRITE_TEMPLATE_BYTES = $BA

;; Resets the light pen's interrupt: bit 3 is the interface's own reset, and 5 the pen's.
LightPenControl = $BB

.scope Bios continued

;; Acts on STOP and CTRL+STOP while BASIC is in a statement.
;; Also: CKCNTC (MSXTDB)
CheckBreakRunning = $BD

;; Beeps.
;; Also: BEEP (MSX2TH)
Beep = $C0

;; Clears the screen.
;; Also: CLS (MSX2TH)
ClearScreen = $C3

;; Moves the cursor.
;; Also: POSIT (MSX2TH)
MoveCursor = $C6

;; Shows the function keys again if they were shown.
;; Also: FNKSB (MSX2TH)
RefreshFunctionKeys = $C9

;; Takes the function keys off the bottom line.
;; Also: ERAFNK (MSX2TH)
HideFunctionKeys = $CC

;; Shows the function keys on the bottom line.
;; Also: DSPFNK (MSX2TH)
ShowFunctionKeys = $CF

;; Goes back to the last text screen.
;; Also: TOTEXT (MSX2TH)
TextScreen = $D2

;; Reads a joystick or the cursor keys.
;; Also: GTSTCK (MSX2TH)
JoystickDirection = $D5

;; Reads a joystick's button or the space bar.
;; Also: GTTRIG (MSX2TH)
JoystickButton = $D8

;; Reads a touch pad.
;; Also: GTPAD (MSX2TH)
TouchPad = $DB

;; Reads a paddle.
;; Also: GTPDL (MSX2TH)
Paddle = $DE

;; Starts the cassette and finds a header.
;; Also: TAPION (MSX2TH)
StartTapeRead = $E1

;; Reads a byte from tape.
;; Also: TAPIN (MSX2TH)
ReadTape = $E4

.endscope


;; Chooses the register of the system chip, the S1990, that <SystemData> reads and writes.
SystemSelect = $E4

;; The S1990's register.
SystemData = $E5

.scope Bios continued

;; Stops the cassette after reading.
;; Also: TAPIOF (MSX2TH)
StopTapeRead = $E7

;; Starts the cassette and writes a header.
;; Also: TAPOON (MSX2TH)
StartTapeWrite = $EA

;; Writes a byte to tape.
;; Also: TAPOUT (MSX2TH)
WriteTape = $ED

;; Stops the cassette after writing.
;; Also: TAPOOF (MSX2TH)
StopTapeWrite = $F0

;; Starts or stops the cassette's motor.
;; Also: STMOTR (MSX2TH)
SetMotor = $F3

.endscope


;; The video chip's mode, for a cartridge that shows a picture of its own over the screen's: written along with the
;; chip's registers in an MSX2+.
VdpModeMirror = $F3

;; Whether the computer had started before a reset. The bits read back as they were written, or turned over: an MSX2+'s
;; `Bios::ReadResetStatus` and `Bios::WriteResetStatus` hide which.
ResetStatus = $F4

.scope Bios continued

;; Gets the room in a queue.
;; Also: LFTQ (MSXTDB)
QueueRoom = $F6

;; Puts a byte in a queue.
;; Also: PUTQ (MSXTDB)
PutInQueue = $F9

;; Moves the current pixel right.
;; Also: RIGHTC (MSXTDB)
MoveRight = $FC

.endscope


;; The 16K segment of the memory mapper in page 0. The ports of pages 1 to 3 follow it.
MapperPage0 = $FC

;; The mapper's segment in page 1.
MapperPage1 = $FD

;; The mapper's segment in page 2.
MapperPage2 = $FE

.scope Bios continued

;; Moves the current pixel left.
;; Also: LEFTC (MSXTDB)
MoveLeft = $FF

.endscope


;; The mapper's segment in page 3.
MapperPage3 = $FF

;; The program that the boot sector starts, and the stack it has meanwhile.
PROGRAM = $0100

.scope Bios continued

;; Moves the current pixel up.
;; Also: UPC (MSXTDB)
MoveUp = $0102

;; Moves the current pixel up unless it is at the top.
;; Also: TUPC (MSXTDB)
MoveUpInside = $0105

;; Moves the current pixel down.
;; Also: DOWNC (MSXTDB)
MoveDown = $0108

;; Moves the current pixel down unless it is at the bottom.
;; Also: TDOWNC (MSXTDB)
MoveDownInside = $010B

;; Brings a point onto the screen.
;; Also: SCALXY (MSXTDB)
ClipPoint = $010E

;; Makes a point the current pixel.
;; Also: MAPXYC (MSXTDB)
SelectPixel = $0111

;; Gets the current pixel's address and mask.
;; Also: FETCHC (MSXTDB)
GetPixelPlace = $0114

;; Sets the current pixel's address and mask.
;; Also: STOREC (MSXTDB)
SetPixelPlace = $0117

;; Sets the color to draw in.
;; Also: SETATR (MSXTDB)
SetDrawColor = $011A

;; Gets the current pixel's color.
;; Also: READC (MSXTDB)
ReadPixel = $011D

;; Draws the current pixel.
;; Also: SETC (MSXTDB)
SetPixel = $0120

;; Draws a row of pixels.
;; Also: NSETCX (MSXTDB)
SetPixels = $0123

;; Gets the screen's aspect ratio.
;; Also: GTASPC (MSXTDB)
GetAspect = $0126

;; Sets the border's color for `PAINT`.
;; Also: PNTINI (MSXTDB)
StartPaint = $0129

;; Paints to the right up to the border.
;; Also: SCANR (MSXTDB)
PaintRight = $012C

;; Paints to the left up to the border.
;; Also: SCANL (MSXTDB)
PaintLeft = $012F

;; Turns the CAPS LOCK light on or off.
;; Also: CHGCAP (MSX2TH)
SetCapsLight = $0132

;; Turns the one-bit sound output on or off.
;; Also: CHGSND (MSX2TH)
SetSoundBit = $0135

;; Reads the primary slots' register.
;; Also: RSLREG (MSX2TH)
ReadPrimarySlots = $0138

;; Writes the primary slots' register.
;; Also: WSLREG (MSX2TH)
WritePrimarySlots = $013B

;; Reads the video chip's status.
;; Also: RDVDP (MSX2TH)
ReadVdpStatus = $013E

;; Reads a row of the keyboard.
;; Also: SNSMAT (MSX2TH)
ReadKeyRow = $0141

;; Reads or writes disk sectors, with a disk interface.
;; Also: PHYDIO (MSX2TH)
DiskSectors = $0144

;; Formats a disk, with a disk interface.
;; Also: FORMAT (MSXTDB)
FormatDisk = $0147

;; Asks whether output goes to a file.
;; Also: ISFLIO (MSX2TH)
IsFileOutput = $014A

;; Prints a character, with tabs as spaces.
;; Also: OUTDLP (MSX2TH)
PrintFormatted = $014D

;; Finds a voice's control block, past its counter.
;; Also: GETVCP (MSXTDB)
VoiceBuffer = $0150

;; Finds a place in the control block of the voice `PLAY` works on.
;; Also: GETVC2 (MSXTDB)
VoiceField = $0153

;; Forgets the keys typed.
;; Also: KILBUF (MSX2TH)
ClearKeyBuffer = $0156

;; Calls a routine of BASIC from another slot.
;; Also: CALBAS (MSX2TH)
CallBasic = $0159

;; Erases from the cursor to its line's end: EOL in MSX2TH. Only an MSX2 and later has this and what follows.
EraseToLineEnd = $0168

;; Reads whether the computer had started before this reset, in an MSX2+ and after.
;; Also: RDRES (MSXDP)
ReadResetStatus = $017A

;; Notes that the computer has started, in an MSX2+ and after.
;; Also: WRRES (MSXDP)
WriteResetStatus = $017D

;; Turns the Z80 or the R800 on.
;; In:    A = 0 for the Z80, 1 for the R800 with the ROMs, or 2 for the R800 with their copies in RAM, plus bit 7 to
;;   show it on the light
;; Also: CHGCPU (MSXDP, MSXTRH)
ChangeProcessor = $0180

;; Plays samples from memory.
;; Also: PCMPLY (MSXDP, MSXTRH)
PlayPcm = $0186

;; Records samples to memory.
;; Also: PCMREC (MSXDP, MSXTRH)
RecordPcm = $0189

.endscope

.scope Basic

;; Subtracts the <Argument> from the <Accumulator>, both with 14 digits.
;; Also: DECSUB (MSX2TH)
SubtractDouble = $268C

;; Adds the <Argument> to the <Accumulator>, both with 14 digits.
;; Also: DECADD (MSX2TH)
AddDouble = $269A

;; Divides the <Accumulator> by the <Argument>, both with 14 digits.
;; Also: DECDIV (MSX2TH)
DivideDouble = $289F

;; Copies a number of the type in <ValueType> from DE to HL.
;; Also: VMOVE (GWBAS, MSX2TH)
CopyNumber = $2EF3

;; Copies the number at HL to the <Accumulator>.
;; Also: VMOVFM (GWBAS, MSX2TH)
LoadNumber = $2F08

;; Copies the <Accumulator> to HL.
;; Also: VMOVMF (GWBAS, MSX2TH)
StoreNumberAtHl = $2F10

;; Puts the integer HL into the <Accumulator>.
;; Also: MAKINT (GWBAS)
StoreInteger = $2F99

;; Converts the <Accumulator> from 6 digits to 14.
SingleToDouble = $3042

;; Rounds a number down to a whole one, as `INT` does, with carry clear for one of 14 digits.
RoundDown = $30D1

;; Multiplies the <Accumulator> by the number of 6 digits in BC and DE.
MultiplySingle = $325C

;; A zero: also the descriptor of an empty string, of which only the length counts.
EmptyText = $3FD6

.endscope


;; The header by which the computer's start finds the ROM: "AB", the addresses of its start and of its BASIC statements,
;; and none for a device or a program.
DiskHeader = $4000

;; Reads or writes sectors, an entry that every disk interface has: the MSX-DOS of the first interface calls the others'
;; here. See <DriverTransfer>.
;; Also: DSKIO (MSXTDB)
TransferEntry = $4010

;; Tells if a drive's disk was changed. See <DriverCheckChange>.
;; Also: DSKCHG (MSXTDB)
CheckChangeEntry = $4013

;; Fills in a drive's `DriveTable`. See <DriverMakeTable>.
;; Also: GETDPB (MSXTDB)
MakeTableEntry = $4016

;; Gives the text of the choices for formatting. See <DriverMenu>.
;; Also: CHOICE (MSXTDB)
MenuEntry = $4019

;; Formats a disk. See <DriverFormat>.
;; Also: DSKFMT (MSXTDB)
FormatEntry = $401C

;; Stops the drives' motors. See <DriverStopMotors>.
StopMotorsEntry = $401F

;; Starts Disk BASIC, for MSX-DOS's `BASIC` command. See <StartDiskBasic>.
StartBasic = $4022

;; Formats a disk with memory that the caller gives, for MSX-DOS's `FORMAT` command. See `FormatDisk`.
;; In: HL = the memory's address, BC = its length
FormatDiskEntry = $4025

;; Stops the motors of all interfaces' drives. See <StopAllMotors>.
StopAllMotorsEntry = $4029

;; Finds the ROM's own slot. See <GetSlot>.
GetPageSlot = $402D

;; Tells where the memory that MSX-DOS uses starts.
;; Out: HL = <DosBottom>
GetDosBottom = $4030

;; Looks for a key without taking it.
;;
;; Control STOP counts as control C. The key is kept in <KeyAhead> for <TakeKey>.
;; Out: zero = set for no key, A = the key
;; Keeps: BC, DE, HL
CheckKey = $4034

.scope Basic continued

;; Reports the error whose code is in E.
ReportError = $406F

.endscope


;; Notes a key as read ahead, once the caller has set <HasKeyAhead>.
;; In: A = the key
;; Out: zero = clear, A = the key
;; Keeps: BC, DE, HL
KeepKey = $406F

;; Takes the next key, and waits for it if need be.
;; Out: A = the key
;; Keeps: BC, DE, HL
TakeKey = $4078

;; Shows a character on the screen.
;; In: A = the character
;; Keeps: A, BC, DE, HL, IX, IY
ShowCharacter = $408F

.scope Basic continued

;; Goes to BASIC's prompt.
WarmStart = $409B

.endscope


;; Prints a character.
;; In: A = the character
;; Keeps: BC, DE, HL, IX, IY
PrintCharacter = $409B

;; Function $00: ends a program. From Disk BASIC, that is a warm start of BASIC.
;;
;; It goes on in <CallMainRom>.
EndProgram = $40A7

;; Calls a routine of the BIOS or BASIC, in the main ROM's slot.
;; In: IX = the routine
;; Keeps: IY
CallMainRom = $40AB

;; Looks for a clock chip and starts it, on a 24-hour day.
;;
;; Computers that lack one keep only a date that the user enters, in <StoredDate>.
;; Out: HasClock = $FF if there is one
FindClock = $40B8

;; Sets the clock's date, or keeps the date if there is no clock.
;; In: HL = the days since 1980 began; <Year>, <Month> and <Day> = the same date
SetClockDate = $4115

;; Sets the clock's time. Without a clock it does nothing.
;; In: B = the hour, C = the minute, D = the second
SetClockTime = $4130

;; Lets the clock run, in the bank that is chosen.
;; Out: A = what register 13 has now
RunClock = $414E

;; Chooses the clock's bank 0 and stops it, for its registers to be written or read.
StopClock = $4159

;; Writes a number of two digits.
;; In: H = the number, E = the first register, the ones'
;; Out: E = the register after them
WriteClockNumber = $4160

.scope Basic continued

;; Takes the line of text in <LineBuffer> as typed at the prompt.
HaveLine = $4173

.endscope


;; Reads the date and the time.
;; Out: carry = set if there is a clock. With it, <Year>, <Month> and <Day> are set, and B = the hour, C = the minute,
;;   D = the second. Without it, HL = the days since 1980 began, and A, B, C, D and E = 0
ReadClock = $4179

;; Reads a number of two digits.
;; In: E = the register after the tens'
;; Out: A = the number, E = the register of the ones
ReadClockNumber = $41AD

;; Adds the digit in the register before.
;; In: A = a number, E = the register
;; Out: A = the sum, D = the sum, E = the register before
AddClockDigit = $41B5

;; The version, for people who look at the ROM.
VersionText = $41C1

;; Function $0C: gives the version of CP/M that MSX-DOS is like.
;; Out: A = $22, B = 0
GetVersion = $41EF

;; Reads a cluster's entry in the FAT.
;; In: HL = the cluster, IX = the `DriveTable`
;; Out: HL = the entry, zero = set for a free cluster
;; Keeps: BC, IX, IY
ReadFatEntry = $41F4

;; Writes a cluster's entry in the FAT.
;; In: HL = the cluster, BC = the entry, DE = the FAT
;; Keeps: DE, IX, IY
WriteFatEntry = $4221

;; Compares a directory entry's start with <SearchName>.
;; In: HL = the entry, B = the number of characters
;; Out: zero = set if they are the same, HL = the character after the last one compared
;; Keeps: C, IX, IY
CompareName = $424F

.scope Basic continued

;; Sets the links between the program's lines.
;; Also: LINKER (GWBAS)
LinkProgram = $4253

.endscope


;; Checks if <SearchName> is a device: `PRN`, `LST`, `NUL`, `AUX` or `CON`. The extension doesn't matter.
;;
;; A device gets a directory entry of its own with the current date. The attributes there are its code, from
;; <DEVICE_PRN> to <DEVICE_CON>, and with their bit 7 set they tell it from a file.
;; Out: carry = set for a file. For a device zero = clear, and HL and IY = <DeviceEntry>
FindDevice = $425A

;; Finds a control block's file, and clears the low byte of its record size, for records of 128 bytes. It gives what
;; <FindByBlock> gives.
;; In: DE = the control block
;; Keeps: DE
FindFile = $42A5

;; Finds a control block's file in the directory.
;; In: DE = the control block
;; Out: carry = set if there is none, or the drive is wrong. Otherwise HL and IY = the directory entry, and either
;;   zero = clear for a device, or IX = the `DriveTable`
FindByBlock = $42B1

;; Finds the next directory entry that <SearchName> matches, after <EntryNumber>.
;;
;; A question mark matches any character. Entries for hidden and system files, folders and the disk's name are passed
;; over unless <SearchKind> has bit 7 set. The first free entry met goes to <FreeEntry>.
;; Out: carry = set if there is none, or a sector wasn't read. Otherwise HL and IY = the entry, and zero = set but for a
;;   special entry that <FindSpecial> let through
FindNextEntry = $42BC

;; Reads the directory entry after <EntryNumber>.
;; Out: carry = set after the last one, or if its sector wasn't read, HL = the entry, C = the directory's sector
;; Keeps: IX, IY
ReadNextEntry = $430E

;; Reads a directory entry's sector, if it isn't in the <DirectoryBuffer>.
;; In: A = the entry's number, which goes to <EntryNumber>
;; Out: HL = the entry, C = the sector within the directory
;; Keeps: IX, IY
ReadDirectoryEntry = $4317

;; Goes to the next directory entry.
;; In: HL = the entry, C = its sector within the directory
;; Out: carry = set after the last one, or if its sector wasn't read, HL = the next entry, C = its sector
;; Keeps: IX, IY
NextDirectoryEntry = $4348

;; Function $13: deletes the files that a name matches.
;; In: DE = the control block
;; Out: A = 0, or $FF if there was none
DeleteFiles = $436C

;; Function $17: renames the files that a name matches.
;;
;; A question mark in the new name leaves that character as it was.
;; In: DE = the control block, with the new name 17 bytes after its start
;; Out: A = 0, or $FF if there was none or a new name is there already
RenameFiles = $4392

;; Takes the drive and the name from a control block, to <Drive>, <SearchKind> and <SearchName>.
;; In: DE = the control block
;; Out: carry = set for a wrong drive or name, or else HL = the control block's byte after the name
ParseControlBlock = $440E

;; Makes a drive the one at hand.
;; In: A = 0 for the current drive, or the drive from 1
;; Out: carry = set if there is no such drive, or else A = the drive from 0, also in <Drive>
;; Keeps: B, DE, HL, IX, IY
ChooseDrive = $4427

;; Counts a file's records of 128 bytes, as extents of 128 records.
;; In: IY = the directory entry
;; Out: B = the number of full extents, C = the records after them: 0 to 127. Both are at their largest for a file over
;;   4 MB
CountRecords = $4439

;; Function $0F: opens a file.
;; In: DE = the control block
;; Out: A = 0, or $FF if there is no such file, or it lacks the extent the control block asks for
OpenFile = $4462

;; Reports an error from the check for a new disk, and checks again.
DiskNotReady = $44CA

;; Starts a search in the directory at its first entry, after a check for a new disk.
;; Out: IX = the `DriveTable`
StartSearch = $44D3

;; Puts the address of a drive's table in <DriveTables>.
;; In: HL = the table
;; Out: IX = the table
SetDriveTable = $4533

;; Finds the table of the drive at hand.
;; Out: IX = the `DriveTable`, HL = the same
;; Keeps: BC, IY
FindDriveTable = $4553

;; Finds the entry of <DriveTables> for the drive at hand.
;; Out: HL = its address
;; Keeps: BC, DE, IX, IY
FindTablePointer = $4561

;; Function $10: closes a file, and brings its directory entry up to date if it was written to.
;; In: DE = the control block
;; Out: A = 0, or $FF for a wrong drive or name, if the disk isn't the one with the file, or if the FAT in memory was
;;   forgotten
CloseFile = $456F

;; Writes the FAT to the disk, all copies, if it has changes.
;; In: IX = the `DriveTable`
;; Out: A = <FAT_CLEAN>, or <FAT_UNKNOWN> as it was
WriteChangedFats = $45C4

;; Gives what a transfer of the FAT needs.
;; In: IX = the `DriveTable`
;; Out: HL = the FAT in memory, DE = its first sector, B = its number of sectors, A = the number of copies
GetFatParameters = $45FA

.scope Basic continued

;; Goes on with the statement at HL.
NextStatement = $4601

.endscope


;; Gives what a transfer of a directory's sector needs.
;; In: A = the sector within the directory, IX = the `DriveTable`
;; Out: HL = <DirectoryBuffer>, DE = the sector, B = 1
;; Keeps: C
DirectorySectorPlace = $460D

;; Function $16: makes a file, or empties the one with that name.
;; In: DE = the control block
;; Out: A = 0, or $FF if the name is wrong or the directory full
CreateFile = $461D

.scope Basic continued

;; Reads the next character of BASIC's text, as <Bios::NextCharacter> does.
GetNextCharacter = $4666

.endscope


;; Reads a sector of the directory into the <DirectoryBuffer>, after it writes the one there if that has changes.
;; In: C = the sector within the directory, IX = the `DriveTable`
;; Keeps: C, IX, IY
ReadDirectorySector = $46A4

;; Function $2F: reads sectors by their numbers, to the <TransferAddress>.
;; In: DE = the first sector, H = the number of sectors, L = the drive from 0
ReadAbsolute = $46BA

;; Reads sectors, and lets the user choose what to do about an error.
;; In: HL = the address, DE = the first sector, B = the number of sectors, IX = the `DriveTable`
;; Keeps: IX, IY
ReadDiskSectors = $46C5

;; Reads sectors. It takes what <ReadDiskSectors> takes.
;; Out: carry = set for an error, with A = its code and B = the sectors not done. C = the number of sectors
;; Keeps: DE, HL, IX, IY
TryRead = $46D7

;; Goes past the sectors that were transferred, and hands an error to the program's routine for them.
;; In: A = the error's code, B = the sectors not done, C = the sectors asked for, HL = the address, DE = the first
;;   sector, IX = the `DriveTable`
;; Out: A = 0 to go on without the sectors, 1 to try again; HL, DE and B = what is left to do
DiskError = $46E8

.scope Basic continued

;; Puts HL, without a sign, into the <Accumulator> as a number of 6 digits.
;; Also: FLTLIN (GWBAS)
FloatLine = $46FF

.endscope


;; Function $30: writes sectors by their numbers, from the <TransferAddress>.
;; In: DE = the first sector, H = the number of sectors, L = the drive from 0
WriteAbsolute = $4720

;; Writes the <DataBuffer> to the disk, if it has changes.
WriteChangedBuffer = $472D

;; Writes the <DirectoryBuffer> to the disk, if it has changes.
;; In: IX = the `DriveTable`
WriteChangedDirectory = $4743

;; Writes sectors, and lets the user choose what to do about an error.
;; In: HL = the address, DE = the first sector, B = the number of sectors, IX = the `DriveTable`
;; Keeps: IX, IY
WriteDiskSectors = $4755

.scope Basic continued

;; Works out an expression as an integer that isn't negative, in DE.
;; Also: INTID2 (GWBAS)
EvaluateIndex = $4756

;; Reports Illegal function call. The addresses for `USR` are this one at the start.
IllegalFunctionCall = $475A

.endscope


;; Function $14: reads the record that a control block's extent and record tell, and goes to the next one.
;; In: DE = the control block
;; Out: A = 0, or 1 if the file ended
ReadNextRecord = $4775

;; Function $15: writes the record that a control block's extent and record tell, and goes to the next one.
;; In: DE = the control block
;; Out: A = 0, or 1 if the disk is full
WriteNextRecord = $477D

;; Function $21: reads the record with a random record number.
;; In: DE = the control block
;; Out: A = 0, or 1 past the file's end
ReadRandomRecord = $4788

;; Writes the record with a random record number.
;; In: IY = the control block
WriteRandom = $4790

;; Function $27: reads records of any size, from the random record number on, and moves that on.
;; In: DE = the control block, with the record's size, HL = the number of records
;; Out: A = 0, or 1 if the file ended; HL = the number of records read, the last perhaps with zeros after the file's end
ReadRecordBlock = $47B2

;; Function $26: writes records of any size, from the random record number on, and moves that on.
;;
;; For no records it only makes the file as long as the random record number tells.
;; In: DE = the control block, with the record's size, HL = the number of records
;; Out: A = 0, or 1 if the disk is full; HL = the number of records written
WriteRecordBlock = $47BE

;; Function $28: writes the record with a random record number, and zeros into all records between the file's end and
;; it.
;; In: DE = the control block
;; Out: A = 0, or 1 if the disk is full
WriteRandomFilled = $47D1

;; Puts a record's number in a control block, as the random record.
;;
;; The number has 24 bits, and 32 when records are shorter than 64 bytes.
;; In: DE = the high word, HL = the low word, IY = the control block
;; Keeps: HL, IY
PutRandomRecord = $4844

;; Takes the random record's number from a control block, for one record.
;; In: DE = the control block
;; Out: DE and BC = the number, HL = 1, IY = the control block
GetRandomRecord = $4857

;; Goes to the next record, unless nothing was transferred.
;; In: DE = the high word of the record's number, HL = the low word, zero = set for no transfer
;; Out: DE = the high word of the next one's number, HL = the low word
IncrementRecord = $486A

;; Ends a transfer for a drive that isn't there.
;; Out: BC = 0, TransferResult = 1
BadDrive = $4871

;; Works out where in a file a transfer of records starts and how long it is.
;; In: HL = the number of records, DE and BC = the first one's number, IY = the control block
;; Out: BC = the number of bytes, negative = set for a device. For a file <BytePosition>, <SectorPosition>,
;;   <ByteInSector>, <SectorInCluster> and <Cluster> are set, the last to the cluster's place in the file, and IX = the
;;   `DriveTable`
StartTransfer = $487D

;; Multiplies two numbers of 16 bits.
;; In: BC = one, DE = the other
;; Out: HL = the product's high word, BC = its low word
;; Keeps: DE, IX, IY
Multiply = $4916

;; Divides two numbers of 16 bits.
;; In: BC = the number, DE = the divisor
;; Out: BC = the quotient, HL = the remainder
;; Keeps: DE, IX, IY
;; Also: DIV16 (MSXTDB)
Divide = $492F

;; Splits a transfer's length into <FirstBytes>, <WholeSectors> and <LastBytes>.
;; In: BC = the number of bytes, IX = the `DriveTable`
;; Keeps: IX, IY
SplitTransfer = $4953

;; Finds the cluster at a place in a file, from the last one used if that isn't behind it.
;; In: BC = the cluster's place, IY = the control block, IX = the `DriveTable`
;; Out: BC = 0 if it was found. Otherwise the number of clusters that the file lacks. HL = the cluster, or the file's
;;   last one, or 0 without any; DE = its place, -1 without any
FindCluster = $4989

;; Goes on in a file by a number of clusters. It gives what <FindCluster> gives.
;; In: HL = a cluster, DE = its place, BC = the number to go on by, IX = the `DriveTable`
SkipClusters = $49B1

;; Counts the first cluster among those that are lacking.
NoClusters = $49CF

;; Gets a sector into the <DataBuffer>, for a transfer of a part of it.
;;
;; It moves <NextAddress> past that part.
;; In: <Cluster> and SectorInCluster = the sector, A = not 0 if it doesn't have to be read, IX = the `DriveTable`
;; Out: HL = the part in the buffer, DE = its place in memory, BC = its length
PrepareBuffer = $49D2

;; Reads a part of a sector, if there is one.
;; In: IX = the `DriveTable`
ReadPart = $4A36

;; Writes a part of a sector, if there is one, into the <DataBuffer>.
;; In: IX = the `DriveTable`
WritePart = $4A46

;; Makes the last sector's part the next one to transfer.
;; In: IX = the `DriveTable`
;; Out: carry = set if there is none, or the file ends before it
PrepareLastPart = $4A6B

;; Goes to the next sector of a file, unless the transfer hasn't touched any yet.
;; In: IX = the `DriveTable`
;; Out: carry = set if it was past the file's last cluster already
;; Keeps: IX, IY
AdvanceSector = $4A7B

;; Reads from `CON`: hands out a line that the user edits, piece by piece as the program asks for it.
;; In: HL = the rest of the line, DE = where the bytes go, BC = their number, IY = the control block
ReadConsoleText = $4AA8

.scope Basic continued

;; Sends BASIC's output to the screen again.
EndPrint = $4AFF

.endscope


;; Reads records of a file or a device to memory.
;; In: HL = the number of records, DE and BC = the first one's number, IY = the control block
;; Out: BC = the number of records read, DE and HL = the last one's number, zero = set for none, and <TransferResult>
ReadRecords = $4B23

;; Writes to a device: all but `NUL`, up to a control Z.
;; In: A = the device, BC = the number of bytes
WriteDevice = $4C47

.scope Basic continued

;; Works out the expression after an equals sign.
EvaluateAfterEqual = $4C5F

;; Works out the expression at HL.
;; Also: FRMEVL (GWBAS)
EvaluateExpression = $4C64

.endscope


;; Goes on with a write that starts in a cluster the file has and ends in a later one.
ExtendFile = $4C87

;; Ends a write for which the disk has no room.
DiskFull = $4C97

;; Writes records to a file or a device from memory.
;; In: HL = the number of records, DE and BC = the first one's number, IY = the control block
;; Out: BC = the number of records written, DE and HL = the last one's number, zero = set for none, and <TransferResult>
WriteRecords = $4CA3

;; Makes a file as long as <BytePosition> tells: longer with new clusters, or shorter by freeing some.
SetFileSize = $4DDD

;; Finds how many of a file's sectors follow each other on the disk, for one transfer.
;;
;; It moves <NextAddress> past them, and <Cluster>, <ClusterPosition> and <SectorInCluster> to the last one.
;; In: HL = the first sector's cluster, A = the sector in it, BC = the number of sectors wanted, IX = the `DriveTable`
;; Out: A = the number of sectors in the run, DE = the first one, HL = their place in memory, BC = the cluster after the
;;   run's last one, carry = clear if the <DataBuffer>'s sector is in the run
FindRun = $4E48

;; Reads two characters of <HiddenMessage>, packed like entries of a FAT. See <ReadConsoleLine>.
;; In: DE = the message, HL = the pair's number
;; Out: A = the first character less a space, H = the second one less a space
ReadHiddenLetters = $4ED2

;; Finds a sector's place on the disk.
;; In: HL = the cluster, A = the sector in it, IX = the `DriveTable`
;; Out: HL = the sector
;; Keeps: BC, DE, IX, IY
SectorOfCluster = $4EDB

;; Works out a record's number from a control block's extent and record.
;; In: DE = the control block
;; Out: DE and BC = the number, HL = 1, IY = the control block
GetSequentialRecord = $4EF8

;; Adds clusters to a file.
;;
;; It looks for free ones around the file's last cluster, in both directions at once, so that they are near. Entry 0 of
;; the FAT, which isn't a cluster's, stands in for the last cluster of a file that has none.
;; In: HL = the file's last cluster, 0 for none, BC = the number to add, IY = the control block, IX = the `DriveTable`
;; Out: carry = set if the disk has too few, and nothing changes. Otherwise HL = the first new cluster
AllocateClusters = $4F12

;; Takes a cluster if it is free, and then goes on in <AllocateClusters> in place of a return.
;; In: HL = the cluster, IX = the `DriveTable`, IY = the control block
;; Keeps: DE, HL
TryCluster = $4F5E

;; Frees a file's clusters.
;; In: HL = the first one, IX = the `DriveTable`
FreeClusters = $4F9B

;; Function $11: looks for the first file that a name matches.
;; In: DE = the control block
;; Out: A = 0, with the drive and the file's entry at the <TransferAddress>, or $FF if there is none, or if the file
;;   doesn't reach the extent asked for
SearchFirst = $4FB8

;; Function $12: looks for the next file after <SearchFirst> or this found one. It gives what <SearchFirst> gives.
;; In: DE = the control block
SearchNext = $5006

;; Function $23: puts a file's length in records of 128 bytes in the control block's random record number.
;; In: DE = the control block
;; Out: A = 0, or $FF if there is no such file
GetFileSize = $501E

;; Function $18: tells which drives there are.
;; Out: A = a bit for each, bit 0 for drive A
GetDrives = $504E

;; Function $1A: sets the address for the disk's data.
;; In: DE = the address
SetTransferAddress = $5058

;; Function $1B: tells how large a disk is and how much is free.
;; In: E = 0 for the current drive, or the drive from 1
;; Out: A = the sectors in a cluster, BC = a sector's size, DE = the disk's clusters, HL = the free ones, IX = the
;;   `DriveTable`, IY = the FAT; or A = $FF for a drive that isn't there
GetDiskSpace = $505D

;; Function $0D: writes all changes to the disks, and sets the first drive and the transfer address of a program's
;; start.
ResetDisks = $509F

;; Function $19: tells the current drive.
;; Out: A = the drive from 0
GetCurrentDrive = $50C4

;; Function $24: is to make a control block's random record that of its extent and record.
;;
;; It takes the wrong registers for the lower two bytes: <GetSequentialRecord> leaves the number in DE and BC and 1 in
;; HL, so they become 1 and 0, and only the third byte is part of the number.
;; In: DE = the control block
SetRandomRecord = $50C8

;; Function $0E: sets the current drive, if there is such a one.
;; In: E = the drive from 0
;; Out: A = the number of drives
SelectCurrentDrive = $50D5

;; Function $0A: lets the user type a line.
;;
;; The last line in the buffer, if a return ends it, is a template: keys copy its characters to the new line or skip
;; them. <EditKeys> has the keys. The new line is built in <ConsoleWork> and copied to the buffer at the end.
;;
;; In the editor HL = the template's next character and D its number, E = the template's length, IX = the next place in
;; the new line and B its number, and C = the most characters. The buffer's address is on the stack.
;;
;; A line of 127 characters, a line feed and a backspace show <HiddenMessage>, the authors' names. The new line is in
;; the buffer, with a return after it if it isn't full.
;; In: DE = the buffer: the most characters a line can have, the number of characters it has, and the characters
ReadConsoleLine = $50E0

.scope Basic continued

;; Converts the <Accumulator> to the type in A.
;; Also: DOCNVF (GWBAS)
ConvertToType = $517A

.endscope


;; Goes to the start of the console's next line.
NextLine = $5183

;; Ends the line for a return.
EndLine = $518D

;; Takes back the line's last character, and the template's too unless characters are inserted.
Backspace = $51AB

.scope Basic continued

;; Works out the expression at HL as an integer, in DE.
EvaluateInteger = $520F

;; Works out the expression after the next character as a byte, in A and E.
SkipAndEvaluateByte = $521B

;; Works out the expression at HL as a byte, in A and E.
;; Also: GETBYT (GWBAS)
EvaluateByte = $521C

;; Converts the <Accumulator> to a byte, in A and E.
;; Also: CONINT (GWBAS)
ConvertToByte = $521F

.endscope


;; Changes between inserting characters and typing over the template's.
ToggleInsert = $5232

;; Shows <HiddenMessage>, and starts the line again with what was typed as the template.
ShowAuthors = $5244

;; Copies the template's rest.
CopyRest = $5280

;; Passes over the template up to the character of the next key.
SkipToKey = $5284

;; Copies the template up to the character of the next key.
CopyToKey = $5295

;; Passes over a character of the template.
SkipCharacter = $529D

;; Copies a character of the template.
CopyCharacter = $52AE

;; Finds the next character with the next key's code in the template.
;; Out: carry = set if there is none, A = the number of characters before it
;; Keeps: BC, DE, HL, IX
FindTyped = $52E3

;; Finds a character in the template, from the second one from here on.
;; In: A = the character
;; Out: carry = set if it isn't there, A = its distance
;; Keeps: BC, DE, HL
FindInTemplate = $531F

;; Erases the character left of the cursor.
;; Keeps: BC, DE, HL
EraseCharacter = $534F

;; Shows a character as typed: a control character as `^` and a letter.
;; In: A = the character
;; Keeps: BC, DE, HL
ShowTyped = $535D

;; The line editor's keys. <EditRoutines> has their routines, in the opposite order.
EditKeys = $5374

.scope Basic continued

;; Converts the <Accumulator> to text, with HL as the text's address.
NumberToText = $537B

.endscope


;; The routines for <EditKeys> from the last to the first. The first one is for all other keys too.
EditRoutines = $5385

;; Function $02: shows a character.
;; In: E = the character
ShowFunction = $53A7

;; Takes the waiting key if it is control P, N or C.
;; In: A = the waiting key
CheckControlKey = $5405

;; Handles a waiting control key: S stops what is shown until the next key, P and N turn <PrinterEcho> on and off, and C
;; ends the program.
;; Out: zero = set for no key, or one of those, but after S as from <TakeProgramKey>
;; Keeps: BC, DE, HL
CheckConsole = $5412

;; Takes the next key, or waits for it, and handles control P, N and C.
;; Out: zero = set if it was control P or N, and otherwise A = the key
;; Keeps: BC, DE, HL
TakeProgramKey = $541D

.scope Basic continued

;; Works out the expression at HL as an address, in DE.
;; Also: FRMQNT (GWBAS)
EvaluateAddress = $542F

;; Converts the <Accumulator> to an address, in DE.
ConvertToAddress = $5432

.endscope


;; Function $0B: tells if a key waits.
;; Out: A = $FF for a key, 0 for none
GetConsoleStatus = $543C

;; Function $01: reads a character from the keyboard and shows it.
;; Out: A = the character
ReadAndShow = $5445

;; Function $08: reads a character from the keyboard without showing it.
;; Out: A = the character
;; Keeps: BC, DE, HL
ReadQuietly = $544E

;; Function $06: reads or shows a character without any handling of control keys.
;; In: E = the character, or $FF to read
;; Out: A = the key, 0 for none, zero = set for none
DirectConsole = $5454

;; Function $07: reads a character, as function $08 but without any handling of control keys.
;; Out: A = the character
ReadDirectly = $5462

;; Function $05: prints a character.
;; In: E = the character
PrintFunction = $5465

;; Function $03: reads a character from the auxiliary device.
;; Out: A = the character
ReadAuxiliary = $546E

;; Function $04: writes a character to the auxiliary device.
;; In: E = the character
WriteAuxiliary = $5474

;; "MSXDOS BY T PATERSON J SUZUKI", with six bits to a character, for <ShowAuthors>. Tim Paterson wrote MSX-DOS, and Jay
;; Suzuki its drivers.
HiddenMessage = $547D

;; A return that nothing uses.
UnusedReturn = $5495

;; Gives the date and the time as a directory has them.
;; Out: BC = the date: the year from 1980 in bits 9 to 15, the month in 5 to 8 and the day in 0 to 4; DE = the time: the
;;   hour in bits 11 to 15, the minute in 5 to 10 and half the second in 0 to 4
PackDate = $5496

;; Reads the clock, and works out the date from its count of days if there is no clock.
;; Out: B = the hour, C = the minute, D = the second, E = 0; <Year>, <Month>, <Day> and <Weekday> are set
GetDateAndTime = $54C0

.scope Basic continued

;; Changes the addresses of lines in the program's text back to their numbers.
;; Also: SCCPTR (GWBAS)
ToNumbers = $54F7

.endscope


;; Takes the lengths in a table from a number of days, as long as they fit.
;; In: HL = the days, DE = the table, A = a count, B = 0
;; Out: HL = the days left, A = the count and one more for each length, DE = past the length that didn't fit
SubtractPeriods = $5515

;; Sets the year, and February's days.
;; In: A = the year from 1980
SetYear = $5523

;; The days of four years, the first a leap year, in two parts for each year: 200 days, and the rest.
YearParts = $5534

;; Function $2A: gives the date.
;; Out: HL = the year, D = the month, E = the day, A = the day of the week, 0 for Sunday
GetDate = $553C

;; Function $2B: sets the date.
;; In: HL = the year, 1980 to 2099, D = the month, E = the day
;; Out: A = 0, or $FF for a wrong date
SetDate = $5552

.scope Basic continued

;; Sets the flags for the type in <ValueType>, as <Bios::GetValueType> does.
TestValueType = $5597

.endscope


;; Counts the days since January 1, 1980.
;; In: L = the year from 1980, <Month>, <Day>
;; Out: HL = the days, also in <DayCount>
CountDays = $559D

;; Adds the first lengths in a table to a number of days.
;; In: HL = the days, DE = the table, A = the number of lengths and 1 more, B = 0
;; Out: HL = the sum
AddPeriods = $55D2

;; Function $2C: gives the time.
;; Out: H = the hour, L = the minute, D = the second, E = 0
GetTime = $55DB

;; Function $2D: sets the time, if the computer has a clock.
;; In: H = the hour, L = the minute, D = the second, E = its hundredths, which are only checked
;; Out: A = 0, or $FF for a wrong time
SetTime = $55E6

;; Function $2E: tells the drivers whether to check what they write.
;; In: E = not 0 to check
SetVerify = $55FF

;; Copies a file's name from a control block, in capitals.
;;
;; <PutFileNameJump> leads here.
;; In: HL = the name in the control block, DE = where it goes
;; Out: carry = set for a wrong name, or else HL = the byte after the name, which also goes to <SearchExtent>
PutFileName = $5604

;; The characters that a file's name can't have.
NameDelimiters = $5677

;; Checks for the first byte of a character of two bytes: see <WideCharacters>.
;; In: A = the byte
;; Out: carry = set if it is one
;; Keeps: A, BC, DE, HL
IsWideCharacter = $5681

;; The capitals of the characters from $80 to $B9.
AccentCapitals = $5696

;; The functions that MSX-DOS doesn't have.
;; Out: A = 0, B = 0
NoFunction = $56D0

;; Calls a function of MSX-DOS.
;; In: C = the function, DE and more = what it takes
;; Out: A = its result. HL = the same, with B in H, but for functions that return HL, and those past the last one, which
;;   leave it
CallFunction = $56D3

;; Gives a function's result in HL too, unless it returned something there.
PutResult = $5700

;; MSX-DOS's functions, from $00 to $30.
DosFunctionTable = $570D

;; Starts a disk interface, called through <DiskHeader>.
;; Out: carry = set if there is no memory for its work area
StartInterface = $576F

;; What <HookClearForRun> becomes: a call to <StartSystem>, with the ROM's slot to be filled in.
StartHook = $5807

;; Starts an interface after the first one.
StartNextInterface = $580C

;; Starts MSX-DOS or Disk BASIC, once BASIC would start.
StartSystem = $5897

;; Runs the boot sector.
;; In: carry = clear for the first of its two calls, before MSX-DOS is there
RunBootSector = $5ADB

;; Reads the first drive's boot sector to <BOOT_SECTOR>.
;; Out: carry = set for an error, or if it doesn't start with a jump of the 8086
ReadBootSector = $5AE7

;; The BIOS's entries that MSX-DOS has in RAM: each one's address, and how far its routine is after the last one's. Then
;; 0.
PageEntries = $5B0F

;; The start of the control block for a file that BASIC runs at first. Its other bytes, those that follow here, don't
;; matter.
StartFile = $5B1A

;; BASIC's command to run that file.
StartCommand = $5B27

;; The routine for disk errors while that file is looked for.
StartErrorEntry = $5B38

;; Starts Disk BASIC, at the computer's start or for MSX-DOS's `BASIC` command.
StartDiskBasic = $5B3A

;; Sets up what Disk BASIC needs: its control blocks and its memory.
PrepareBasic = $5C16

;; Control C ends the function and goes back to BASIC.
BasicBreakEntry = $5C6C

;; Sets BASIC's hooks to call the ROM's routines.
SetHooks = $5C6E

;; The hooks and the ROM's routines for them, and then 0.
HookTable = $5C96

;; The question for the date, for each <DateForm>: year, month and day with Japan's characters for them.
DatePrompts = $5D24

;; Month, day and year.
MonthFirstPrompt = $5D2F

;; Day, month and year.
DayFirstPrompt = $5D37

;; Gives the media byte of the first drive's table. It takes the place of the text above, which this computer never
;; shows.
;; Out: A = the byte
GetFirstMedia = $5D37

;; Asks for the date at the start, until it is right or left out.
AskForDate = $5D3F

;; Takes the character between two numbers, and the number after it.
;; In: HL = the text
;; Out: B = the character, and as <TakeNumber>
TakeSeparator = $5DE9

;; Takes a number of one or two digits.
;; In: HL = the text
;; Out: C = the number, HL = the text after it
TakeNumber = $5DF8

;; Takes a year of two or four digits.
;; In: HL = the text
;; Out: IX = the year, HL = the text after it
TakeYear = $5E0D

;; Takes a digit.
;; In: HL = the text
;; Out: carry = set if there is none; A = the digit, HL = the text after it
TakeDigit = $5E41

;; Where control C goes while the date is typed.
DateBreakEntry = $5E4B

;; Goes on without a date.
StopDate = $5E4D

;; Finds the slot of the RAM for a page.
;;
;; It checks 16 bytes in each 1K of the page, whose contents stay.
;; In: C = the high byte of the page's address: 0 or $40
;; Out: carry = set if there is none, A = the slot
FindRam = $5E52

.scope Basic continued

;; Finds or makes the variable whose name is at HL, with its address in DE.
;; Also: PTRGET (GWBAS)
FindVariable = $5EA4

.endscope


;; Takes memory below <DosBottom>.
;; In: BC = the number of bytes
;; Out: HL = its address, also in <DosBottom>
TakeDosMemory = $5EAD

;; Takes memory below <HighMemory>.
;; In: BC = the number of bytes
;; Out: HL = its address, also in <HighMemory>
TakeBasicMemory = $5EB8

;; Takes memory while the start's stack and tables are there, or stops the computer for want of it.
;; In: HL = the number of bytes
;; Out: HL = its address
TakeMemoryOrStop = $5EC8

;; Takes memory below <HighMemory> while BASIC runs: it moves the stack, and the file table and buffers with it.
;; In: HL = the number of bytes
;; Out: carry = set if there is too little. Otherwise HL = its address
TakeMemory = $5EE8

;; Sets up BASIC's memory below <HighMemory>: one file, and 200 bytes for strings.
SetBasicMemory = $5F5F

;; Shows the text after the call, up to a 0, and goes on after it.
;; Keeps: BC, DE
PrintInline = $5F86

;; Shows a text.
;; In: HL = the text, with a 0 at its end
;; Out: HL = past the 0, A = 0
PrintText = $5F8C

;; Finds the slot that page 3 has now, where the stack and the work area are.
;; Out: A = the slot
FindSlotOfPage3 = $5F95

;; Finds the slot that page 1 has now, where the ROM itself is.
;; Out: A = the slot, as <Bios::ReadSlot> takes it
;; Keeps: DE, IX, IY
;; Also: GETSLOT (MSXTDB)
GetSlot = $5FB3

;; Finds the driver's work area, in the memory that the start took for it.
;; Out: HL = its address, IX = its address
;; Keeps: DE, IY
;; Also: GETWRK (MSXTDB)
GetDriverWork = $5FC2

;; Finds the ROM's entry in <SlotWork>, of two bytes for each page of a slot. It has the address of the driver's work
;; area.
;; Out: HL = the entry
;; Keeps: DE, IX, IY
FindSlotWork = $5FCD

;; Finds the primary slot that page 1 has now.
;; Out: A = the slot, 0 to 3, HL = its place in <ExpandedSlots>, B = 0
FindPrimary = $5FE7

;; Sets the hook of the interrupt from the picture for a driver, and keeps what was there.
;; In: HL = the driver's routine
;; Also: SETINT (MSXTDB)
SetInterruptHook = $5FF6

;; Calls what was at the hook of the interrupt before <SetInterruptHook> changed it.
;; Keeps: A
;; Also: PRVINT (MSXTDB)
CallOldInterrupt = $6027

;; Reads sectors, through the driver of the drive.
;; In: A = the drive, C = the media's code, B = the number of sectors, DE = the first one, HL = the address
;; Out: carry = set for an error, A = its code, B = the sectors not done
;; Keeps: HL, IX, IY
CallRead = $6052

;; Asks the driver of a drive if its disk was changed. It takes what <CheckChangeEntry> takes.
;; Keeps: HL, IX, IY
CallCheckChange = $6067

;; Has the driver of a drive fill in its `DriveTable`. It takes what <MakeTableEntry> takes.
;; Keeps: HL, IX, IY
CallMakeTable = $606F

;; Finds the interface that has a drive.
;; In: A = the drive
;; Out: A = the drive within the interface, also in <DriverDrive>, IY = the interface's slot in its high byte
;; Keeps: BC, DE, IX
FindInterface = $6086

;; Makes MSX-DOS read a drive's FAT again.
;; In: A = the drive
;; Keeps: A, IX, IY
ForgetFat = $609A

;; Formats a disk in the free memory of BASIC, whose hook for <Bios::FormatDisk> calls this.
FormatForBasic = $60B0

.scope FormatForBasic

;; Formats a disk in the BC bytes at HL when carry is set.
;;
;; It asks for the drive and what the driver wants to know, and shows how it went.
FormatDisk = $60B1

.endscope


;; Waits for a new key.
;; Out: A = the key
WaitForKey = $6166

;; Asks for a key when the disk is ready.
AskForReady = $6174

;; What `FormatDisk` shows for the driver's errors: first a disk that can't be written.
FormatErrors = $61AD

;; The drive has no disk.
NotReadyText = $61BD

;; All other errors.
DiskErrorText = $61C7

;; The driver doesn't know the choice.
BadParameterText = $61D2

;; All went well.
FormatDoneText = $61E0

;; Makes the string that a function of BASIC built its result.
ReturnString = $61F1

;; Has all interfaces' drivers stop their motors.
;; Out: B = 0
StopAllMotors = $620D

;; Sets <HookDefaultTypes> to call <SetFileSpace>, if a cartridge uses <HookClearVariables>, which BASIC calls before
;; it.
;; Out: A = the ROM's slot
SetTypeHook = $622D

;; The texts for the driver's errors, 0 to 16.
FormatErrorTable = $6248

;; Asks for the other drive's disk, when one drive acts as two.
;;
;; The message names the drive in <DriverDrive>.
;; Keeps: DE, IY
;; Also: PROMPT (MSXTDB)
AskForDisk = $625A

;; Shows a character, and goes to the next line.
;; In: A = the character
;; Keeps: A, BC, DE, HL
ShowAndEndLine = $62C6

;; Finds the free memory between BASIC's arrays and the stack, with 256 bytes left for that.
;; Out: HL = its address, BC = its length, 0 for none
FindFreeMemory = $62D6

;; What <HookPossibleDisk> becomes: it drops the call, and goes on in BASIC as if the name had a device, so that a name
;; without one is a disk's and not a cassette's.
PossibleDiskHook = $62E8

;; Loads a file for `BLOAD`: from the cassette as BASIC does, or from a disk.
RamLoadBinary = $62ED

;; Saves a file for `BSAVE`: to the cassette as BASIC does, or to a disk.
RamSaveBinary = $62FB

;; Changes the addresses in code for the place it was copied to.
;; In: DE = the code's place, BC = its address here, HL = the places in it of the addresses less 1, then $FFFF
Relocate = $6306

;; Where <RamInterrupt> has addresses to change, less 1.
RamInterruptAddresses = $632E

;; MSX-DOS's interrupt routine: it calls the one in the main ROM, on a stack of its own unless it is on that already.
RamInterrupt = $6336

;; Copies bytes with RAM in page 1, for <CopyWithRam>.
;; In: HL = from, DE = to, BC = the number of bytes
;; Out: HL and DE = the next addresses, BC = 0
;; Keeps: AF, IX, IY
RamTransfer = $637B

;; Puts the disk ROM that runs MSX-DOS in page 1, for <SelectDiskRom>.
;;
;; Interrupts are off when it returns.
;; Keeps: AF, BC, DE, HL, IX, IY
RamPageSwitches = $63A1

;; Where the code from <RamReadSlot> on has addresses to change, less 1.
RamSlotsAddresses = $63BA

;; MSX-DOS's <Bios::ReadSlot>, with the same registers.
;;
;; It differs from the BIOS's where page 0 is to change and the slot is one of those in the RAM's primary slot: then
;; page 3 has the register for the secondary slots in view already, and must not change.
RamReadSlot = $63F4

;; MSX-DOS's <Bios::WriteSlot>.
RamWriteSlot = $6415

;; MSX-DOS's <Bios::CallSlotInline>.
RamCallInline = $6443

;; MSX-DOS's <Bios::CallSlot>.
RamCallSlot = $6455

;; MSX-DOS's <Bios::SelectSlot>.
RamSelectSlot = $649C

;; Works out the bits of the slot register for a slot and a page.
;; In: A = the slot, HL = an address in the page
;; Out: C = the mask that keeps the other pages' bits, B = the slot's bits, E = the page's mask, D = the slot in all
;;   four places, A = the slot, negative = set for an expanded one
;; Keeps: HL
RamFindSlotBits = $64C2

;; Selects the secondary slot for a page, through page 3.
;; In: A = the slot, and B, C, D and E from <RamFindSlotBits>
;; Out: L = the register before, H and D = the masks for <SecondarySlots>, A = the primary slot
RamSelectSecondary = $64E7

;; Checks if page 0 is to change to a slot in the RAM's primary slot.
;; In: B = the slot's bits and E = the page's mask, from <RamFindSlotBits>
;; Out: zero = set if so, C = A
;; Keeps: A, B, D, E, HL
IsRamPrimary = $6511

;; Reads the byte for <RamReadSlot> from page 0 in such a slot.
ReadSecondary = $651E

;; Writes the byte for <RamWriteSlot>.
WriteSecondary = $6524

;; Calls the routine for <RamCallSlot> in such a slot.
CallSecondary = $652C

;; Selects such a slot for page 0, and notes it in <SecondarySlots>.
;; Out: B = the register before
SelectSecondaryPage0 = $6541

;; Selects such a slot for page 0.
;; In: A = the slot
;; Out: B = the register before, D = what it is now, A = E
SetSecondaryPage0 = $6549

;; The part of <RamSelectSecondary> that must not be in page 3, since it changes that page. The start copies it to
;; <SecondaryInPage0>, where nothing else of the BIOS's is needed.
;; In: A = the primary slots with the slot's in page 3, B = the primary slots, H = the mask, D = the bits
;; Out: L = the register before
RamSecondary = $655C

;; Runs a statement of `CALL`, called through <DiskHeader>: `SYSTEM`, `FORMAT`, or one of the driver's own.
;; In: StatementName = the name, HL = the text after it
;; Out: carry = set for any other name, HL = the text after the statement
HandleStatement = $6576

;; The names of the statements and their routines, and then 0.
StatementTable = $65B1

;; `CALL SYSTEM`: goes back to MSX-DOS.
;; Errors: Illegal function call if it can't run
SystemStatement = $65C4

;; `CALL FORMAT`: formats a disk.
FormatStatement = $65DC

;; Gives the number of a drive from a file's name.
;; In: D = 0 for the current drive, or the drive from 1
;; Out: A = the drive from 0
GetDrive = $65E3

;; Checks if one of BASIC's files has a name and drive.
;; In: FileName = the name, in which a question mark matches all, D = the drive
;; Out: zero = set if a file has them
;; Keeps: BC, DE, HL
IsFileOpen = $65EA

.scope Basic continued

;; Makes room for a string of A characters, with its descriptor in <NewDescriptor>.
;; Also: STRINI (GWBAS)
ReserveString = $6627

.endscope


;; Looks for a file on a disk.
;; In: FileName = the name, D = the drive
;; Out: zero = set if there is none, FoundBlock = the drive and the directory entry
;; Keeps: BC, DE, HL
FindInDirectory = $6636

;; Looks for the first file that <StatementBlock> matches. It gives what <FindInDirectory> gives.
FindFirstFile = $6645

;; Copies <FileName> to the <StatementBlock>.
CopyFileName = $6657

;; Lets a hook's routine take what BASIC's routine has on the stack.
;;
;; It moves the frames of the call between slots, 6 bytes, or 14 when the ROM's slot is expanded, up past those bytes.
;; The call will return to IX in place of BASIC's routine.
;; In: IX = where to return, B in IY = the number of bytes, a high byte
;; Keeps: AF, BC, DE, HL
TakeBasicStack = $6663

.scope Basic continued

;; Makes room for A characters, at DE.
;; Also: GETSPA (GWBAS)
ReserveSpace = $668E

.endscope


;; Takes a file for use, for <HookFileBlock>.
;; Out: HL = the file's block, A = its mode, zero = set if it isn't open
FileBlockHook = $66A4

;; Takes `LEN=` after the file's number in `OPEN`, for <HookOpenNumber>.
;; In: HL = the text, E = the file's number, BASIC's stack = the mode and the device
;; Out: A = the file's number
;; Errors: Syntax error, Illegal function call for a length that isn't 1 to 256
OpenNumberHook = $66B3

;; Opens a file, for <HookOpenFile>.
;; In: carry = clear for a device that isn't a disk drive, E = the mode, D = the drive, FileName = the name, HL = the
;;   file's block, BASIC's stack = the file's number
;; Errors: File already open, Bad file name, Bad file number, File not found, Too many files
OpenFileHook = $66FC

.scope Basic continued

;; Frees the string in the <Accumulator>, with its descriptor's address in HL.
;; Also: FRESTR (GWBAS)
FreeStringOperand = $67D0

.endscope


;; Sets a control block to the file's start, with records of <RecordSize>.
;; In: HL = the control block
StartControlBlock = $67FE

;; Reads a file's next byte, for <HookFileIn>.
FileInHook = $6819

;; Reads a file's next byte.
;; In: HL = the file's block
;; Out: A = the byte, carry = set at the end, with a control Z
;; Errors: Bad file mode
ReadFileByte = $682A

;; Puts a character back into a file, for <HookReturnFileByte>.
;; In: C = the character, HL = the file's block
ReturnByteHook = $6875

;; Writes a byte to a file, for <HookFileOut>.
;; Errors: Bad file mode
FileOutHook = $688E

;; Writes a byte to a file, and the buffer to the disk when it is full.
;; In: A = the byte, HL = the file's block
;; Out: zero = set if the buffer was full
;; Keeps: HL
WriteFileByte = $68A7

;; Writes a file's buffer to the disk.
;; In: HL = the file's block
;; Keeps: HL
WriteFileBuffer = $68B5

;; Closes a file, for <HookCloseFile>.
CloseFileHook = $68D0

;; Saves the program in tokens, for <HookSaveTokens>.
SaveTokensHook = $690E

;; Loads a program in tokens, for <HookLoadTokens>.
;; Errors: Bad file mode, Out of memory
LoadTokensHook = $6939

;; `:CLEAR` in tokens.
ClearLine = $69B9

;; Writes a word to file 0.
;; In: HL = the word, DE = file 0's control block
WriteWord = $69BE

;; Writes a byte to file 0.
;; In: A = the byte
WriteFirstByte = $69C7

;; Reads a byte from file 0.
;; In: DE = its control block
;; Out: A = the byte
;; Keeps: DE
ReadByte = $69D0

;; Transfers one record.
;; In: BC = <ReadRecordBlock> or <WriteRecordBlock>, DE = the control block
TransferOne = $69E2

;; Runs `BSAVE` for a disk, called through <SaveBinaryJump>.
;; In: HL = the text after the name, D = the drive, FileName = the name
;; Errors: Illegal function call if the end is below the start, or for memory below $8000
SaveBinaryFile = $69E7

.scope Basic continued

;; Works out a file's name: the device goes to D, and the rest to <FileName>.
ParseFileName = $6A0E

;; Finds the block of file A, in HL.
FindFile = $6A6D

.endscope


;; Runs `BLOAD` for a disk, called through <LoadBinaryJump>.
;; In: HL = the text after the name, D = the drive, FileName = the name
;; Errors: Bad file mode for a file that isn't a binary one
LoadBinaryFile = $6AA7

.scope Basic continued

;; Opens file A in the mode E on the device D.
OpenFile = $6AFA

;; Closes file A.
CloseFile = $6B24

.endscope


;; Reads an address from file 0 and adds the offset.
;; In: BC = the offset, DE = file 0's control block
;; Out: HL = the address
;; Keeps: BC, DE
ReadAddress = $6B5C

;; Takes a comma and an address.
;; In: HL = the text
;; Out: DE = the address, HL = the text after it
;; Errors: Syntax error
CommaThenAddress = $6B6A

;; Gives `DSKI$(drive,sector)`, for <HookDskiFunction>: reads a sector to <DirectoryBuffer>, and gives an empty string.
;; Errors: Bad drive name, Syntax error
ReadSectorHook = $6B75

;; Runs `DSKO$ drive,sector`, for <HookDskoStatement>: writes a sector from <DirectoryBuffer>.
;; Errors: Bad drive name
WriteSectorHook = $6B96

;; Takes a drive, a comma and a sector.
;; In: HL = the text
;; Out: C = the drive, DE = the sector, HL = the text after them
;; Errors: Syntax error
DriveAndSector = $6BC5

;; Runs `GET` and `PUT`, for <HookGetStatement>.
;; In: HL = the file's block, BASIC's stack = the text and the statement: 0 for `GET`
;; Errors: Bad file mode, Illegal function call for record 0, Input past end, Disk full
GetPutHook = $6BDA

.scope Basic continued

;; Closes all files.
CloseAllFiles = $6C1C

.endscope


;; Runs `FIELD`, for <HookFieldStatement>: sets variables to parts of a file's buffer.
;; Errors: Bad file mode, Bad file number, Field overflow, File not open, Syntax error, Type mismatch
FieldHook = $6C49

;; Runs `RSET`, for <HookRsetStatement>: puts a string at the right of a variable's string.
RightSetHook = $6CD6

;; Runs `LSET`, for <HookLsetStatement>: puts a string at the left of a variable's string, and spaces after it.
;; Errors: Syntax error, Type mismatch
LeftSetHook = $6CD7

;; Gives `MKI$`, for <HookMkiFunction>: the 2 bytes of an integer as a string.
IntegerToStringHook = $6DAF

;; Gives `MKS$`, for <HookMksFunction>: the 4 bytes of a single-precision number.
SingleToStringHook = $6DB2

;; Gives `MKD$`, for <HookMkdFunction>: the 8 bytes of a double-precision number.
DoubleToStringHook = $6DB5

;; Gives `CVI`, for <HookCviFunction>: the integer whose bytes are in a string.
StringToIntegerHook = $6DD7

;; Gives `CVS`, for <HookCvsFunction>.
StringToSingleHook = $6DDA

;; Gives `CVD`, for <HookCvdFunction>.
;; Errors: Illegal function call if the string is too short
StringToDoubleHook = $6DDD

;; Converts BASIC's value to a number of 32 bits.
;; In: Accumulator = the value
;; Out: BC = the low word, HL = the high word
;; Errors: Overflow, Type mismatch
ConvertRecordNumber = $6DFB

.scope Basic continued

;; Where `INPUT #` goes on once it has put the character after an item back into the file.
;; Also: NOSKCR (GWBAS)
RestoreAfterPutBack = $6E41

.endscope


;; 65536 as a double-precision number.
BytesInWord = $6E68

;; Gives `EOF`, for <HookEofFunction>: -1 at the end of a file, or 0.
;; In: HL = the file's block
;; Errors: Bad file mode
EndOfFileHook = $6E70

;; Runs `FILES` and `LFILES`, for <HookFilesStatement>: lists the names of files.
;; Errors: Bad file name, File not found
FilesHook = $6E88

.scope Basic continued

;; Where `BSAVE` goes on once it has the file's name, for the cassette.
SaveBinary = $6E95

;; Where `BLOAD` goes on once it has the file's name, for the cassette.
LoadBinary = $6EC9

;; Where `BLOAD` ends, and runs the program if it was asked to.
FinishBload = $6EF4

.endscope


;; Sends BASIC's output to the screen again, and goes on with the text on the stack.
;; Out: HL = the text
FinishStatement = $6EF8

;; Runs `KILL`, for <HookKillStatement>.
;; Errors: File not found, File still open
KillHook = $6F00

.scope Basic continued

;; Works out an address, for `BSAVE` and `BLOAD`.
EvaluateBinaryAddress = $6F0B

;; Where the routine that looks for a device's name goes on if there may be one.
NameWithoutDevice = $6F1D

.endscope


;; Runs `NAME`, for <HookNameStatement>.
;; Errors: File already exists, File not found, File still open, Rename across disk, Syntax error
NameHook = $6F20

;; Puts a drive and <FileName> into <StatementBlock>.
;; In: D = 0 for the current drive, or the drive from 1
;; Keeps: DE, HL
SetStatementBlock = $6F63

;; Takes a file's name on a disk.
;; In: HL = the text
;; Out: D = the drive, 0 for the current one, FileName = the name, HL = the text after it
;; Errors: Bad drive name for a device that isn't a drive
ParseDriveAndName = $6F72

;; Takes a file's name. A drive alone means all its files. It gives what <ParseDriveAndName> gives.
;; Errors: Bad drive name, Bad file name
NameOrAll = $6F80

;; Takes a file's name, in which `?` matches any character and `*` the rest. It gives what <ParseDriveAndName> gives.
;; Errors: Bad drive name, Bad file name
NameWithWildcards = $6F96

;; Checks <FileName> for characters that a name can't have, and for spaces inside it. No wildcards are allowed.
;; Keeps: DE, HL
;; Errors: Bad file name
CheckFileName = $6FA9

;; The characters that a name can't have. The last is the wildcard.
ForbiddenCharacters = $6FCC

;; Checks that no spaces are at the start of a name or inside it.
;; In: HL = the name
;; Errors: Bad file name
CheckSpaces = $6FD9

;; Changes `*` in a part of a name to question marks up to its end.
;; In: HL = the part, B = its length
;; Out: HL = past the part, B = 0
ExpandStar = $6FF5

;; Sets <FileName> to match all files.
AnyFile = $6FFE

;; Gives `LOF`, for <HookLofFunction>: a file's length.
LengthHook = $7009

;; Gives `LOC`, for <HookLocFunction>: the number of the last record, or of the next one counted from 0.
;; Errors: File not open, Illegal function call
PositionHook = $700D

;; Gives `DSKF`, for <HookDskfFunction>: the number of free clusters on a disk.
;; Errors: Bad drive name
FreeSpaceHook = $7061

;; Runs `COPY`, for <HookCopyStatement>.
;; Errors: Bad file name, Disk full, File not found, File still open, Illegal function call for a copy to itself, Syntax
;;   error, Too many files
CopyHook = $707B

;; Keeps the length and first address for a transfer of the screen's memory, and finds a buffer. It gives what
;; <FindBuffer> gives.
;; In: HL = the number of bytes, BC = the first address
StartScreenTransfer = $7165

;; Finds memory for a buffer: all that is free but 512 bytes, or file 0's buffer if that is less than 256 bytes.
;; Out: HL = its size, TransferAddress = its address
FindBuffer = $716C

;; Writes to file 0.
;; In: HL = the number of records
;; Errors: Disk full
WriteFile0 = $718B

;; Reports Bad FAT.
BadFatError = $7196

;; Reports Bad file mode.
BadFileModeError = $7199

;; Reports Bad drive name.
BadDriveNameError = $719C

;; Reports Bad sector number.
BadSectorNumberError = $719F

;; Reports File still open.
FileStillOpenError = $71A2

;; Reports File already exists.
FileAlreadyExistsError = $71A5

;; Reports Disk full.
DiskFullError = $71A8

;; Reports Too many files.
TooManyFilesError = $71AB

;; Reports Disk write protected.
WriteProtectedError = $71AE

;; Reports Disk I/O error.
DiskIoError = $71B1

;; Reports Disk offline.
DiskOfflineError = $71B4

;; Reports Rename across disk.
RenameAcrossDiskError = $71B7

;; Gives the text of one of Disk BASIC's errors, for <HookShowError>.
;;
;; It copies the text to RAM, and gives BASIC that as its first text.
;; In: E = the error's code
;; Out: E = 1 and HL = the text, for a code of Disk BASIC's
ShowErrorHook = $71D3

;; The texts of the errors from <ERROR_BAD_FAT> up, each between zeros.
ErrorTexts = $71F5

;; The address of <DiskErrorInBasic>, for the errors of a disk while BASIC runs.
BasicErrorEntry = $72AE

;; Reports a disk's error as one of BASIC's.
;; In: C = the error of the disk's driver, bit 0 = set for writing, bit 7 = set for a file allocation table that is
;;   wrong
DiskErrorInBasic = $72B0

;; The routines for the driver's errors, by the error's code.
DriverErrors = $72C2

;; Takes the character that follows the call.
;; In: HL = the text, the byte after the call = the character
;; Out: HL = the text after it, A = the next character
;; Errors: Syntax error
ExpectCharacter = $72D0

;; Gives the character at HL.
;; Out: A = the character, zero = set at the end of a statement, HL = its address
GetCharacter = $72DA

;; Takes the hook out again, and lets BASIC's memory end at <HighMemory>, called through <HookDefaultTypes>.
SetFileSpace = $72E4

;; What <HookDefaultTypes> gets when a disk starts.
DefaultTypesHook = $72F2

;; Reports String formula too complex.
StringFormulaError = $72F7

;; Reports Type mismatch.
TypeMismatchError = $72FA

;; Reports Out of memory.
OutOfMemoryError = $72FD

;; Reports File not open.
FileNotOpenError = $7300

;; Reports Input past end.
InputPastEndError = $7303

;; Reports Field overflow.
FieldOverflowError = $7306

;; Reports File already open.
FileAlreadyOpenError = $7309

;; Reports Bad file number.
BadFileNumberError = $730C

;; Reports Bad file name.
BadFileNameError = $730F

;; Reports File not found.
FileNotFoundError = $7312

;; Reports Illegal function call.
IllegalFunctionCallError = $7315

;; Reports Syntax error.
SyntaxError = $7318

;; Calls a routine of BASIC's. It gives back what the routine does.
;; In: IX = its address
CallBasicIx = $731E

.scope Basic continued

;; Starts a new line unless the screen is at the start of one.
StartNewLine = $7323

.endscope


;; Takes a drive's name from a file's name, for <HookDeviceName>.
;;
;; When `BSAVE` or `BLOAD` asks for the name, it also makes the call return to <SaveBinaryJump> or <LoadBinaryJump>.
;; In: HL = the text of the name, E = its length
;; Out: with a drive, A = the drive from 1, HL = the text after the colon and E = its length, zero = clear
;; Errors: Bad drive name, Bad file name
DeviceNameHook = $7323

.scope Basic continued

;; Starts a new line.
PrintNewLine = $7328

.endscope


;; Gives the current drive for a name without a device, for <HookNoDevice>.
;; Out: A = 0
NoDeviceHook = $737C

;; Makes the call of a hook return past the rest of BASIC's routine.
;;
;; It changes the hook's return address on the stack to <ReturnInRam>.
;; Keeps: AF, BC, DE, HL
SkipBasic = $7380

;; Prints a text up to a dollar sign, for a program that may have the text in any page. It runs at <PrintTextInRam>, and
;; all to <RamRoutinesEnd> is copied with it.
;; In: DE = the text
RamPrintText = $7397

.scope Basic continued

;; Where BASIC goes on once a program is loaded, and runs it if it was asked to.
EndLoad = $739A

.endscope


;; Copies memory with all pages in RAM, at <CopyInRam>. The registers end as after LDIR.
;; In: HL = the source, DE = the target, BC = the number of bytes
RamCopy = $73A7

;; Ends a program by a jump to address 0, at <EndProgramInRam>.
RamEndProgram = $73B0

;; Runs a routine whose address is at HL, with all pages in RAM, at <JumpThroughInRam>.
;; In: HL = the address of the address
RamJumpThrough = $73B6

;; The names of the devices, 4 bytes each: <DeviceNames>.
RamDeviceNames = $73C5

;; The directory entry of a device: <DeviceEntry>. Its last byte is the first of <RamMonthDays>.
RamDeviceEntry = $73D9

;; The lengths of the months, and a 0 for no month: <MonthDays>.
RamMonthDays = $73F8

;; The parameters of the disks with the media descriptors $F8 to $FF, 18 bytes each, for <DriverMakeTable>: descriptor,
;; sector size, mask and shift for directory entries in a sector, mask and shift for sectors in a cluster, first sector
;; of the FAT, number of FATs, directory entries, first sector of data, number of clusters plus 1, sectors of a FAT, and
;; first sector of the directory. The NMS 8250 has only the four for 80 cylinders.
DriverTables = $7405

;; The end of what <RamPrintText> starts.
RamRoutinesEnd = $7405

;; The start sets each drive up with these, whose FAT is the largest. The byte before them stands for the drive.
DriverDefaultTable = $7416

;; Reads or writes sectors. After a write it reads them again, to check them, and drops the bytes.
;; In: A = the drive, B = the number of sectors, C = the media descriptor, DE = the first sector, HL = the address,
;;   carry = set to write
;; Out: carry = set on an error, A = the error's code, B = the number of sectors left, but the whole number if a write
;;   fails
DriverTransfer = $7495

;; Writes sectors.
;; In: A = the drive, B = the number of sectors, C = the media descriptor, DE = the first sector, HL = the address,
;;   carry = set
;; Out: carry = set on an error, A = the error's code, B = the number of sectors left
WriteSectors = $74CF

;; Writes one sector with the controller seeing the drive's own ready line, and then has it take the drive for ready.
;; In: C = the cylinder, HL = the address, IX = the `DriverWork` with the sector's place
;; Out: carry = set on an error, A = the error's code
WriteOneSector = $7505

;; Writes the sectors left, which lie at $8000 or above.
;; In: B = the number of sectors, C = the cylinder, D = the bits for <NextSector>, HL = the address, IX = the
;;   `DriverWork` with the first sector's place
;; Out: carry = set on an error, A = the error's code, B = the number of sectors left
WriteHighSectors = $750E

;; Writes one sector, with up to ten more tries.
;; In: C = the cylinder, HL = the address, IX = the `DriverWork` with the sector's place
;; Out: carry = set on an error, A = the error's code
;; Keeps: HL, BC
WriteSector = $7519

;; The part of <DriverTransfer> that reads.
;; In: A = the drive, B = the number of sectors, C = the media descriptor, DE = the first sector, HL = the address,
;;   carry = clear, on the stack the drive in A
;; Out: carry = set on an error, A = the error's code, B = the number of sectors left
TransferIn = $7584

;; Reads sectors, or reads them to check them, with <WORK_VERIFIES> set.
;; In: A = the drive, B = the number of sectors, C = the media descriptor, DE = the first sector, HL = the address,
;;   carry = clear
;; Out: carry = set on an error, A = the error's code, B = the number of sectors left
ReadSectors = $758A

;; Reads one sector with the controller seeing the drive's own ready line, and drops its bytes.
;; In: C = the cylinder, IX = the `DriverWork` with the sector's place
;; Out: carry = set on an error, A = the error's code
VerifyOneSector = $75D0

;; Reads one sector with the controller seeing the drive's own ready line.
;; In: C = the cylinder, HL = the address, IX = the `DriverWork` with the sector's place
;; Out: carry = set on an error, A = the error's code
ReadOneSector = $75D8

;; Lets the controller take the drive for ready, for what comes after a sector.
;; Keeps: AF, BC, DE, HL
EndOneSector = $75DE

;; Reads the sectors left, which go to $8000 or above, or checks them.
;; In: B = the number of sectors, C = the cylinder, D = the bits for <NextSector>, HL = the address, IX = the
;;   `DriverWork` with the first sector's place
;; Out: carry = set on an error, A = the error's code, B = the number of sectors left
ReadHighSectors = $75E4

;; Reads one sector, or checks it, with up to ten more tries.
;; In: C = the cylinder, HL = the address, IX = the `DriverWork` with the sector's place
;; Out: carry = set on an error, A = the error's code
ReadWithRetries = $75FA

;; Gets the drive ready for a transfer: starts its motor, asks for the disk where one drive takes the place of two,
;; works out where the first sector is, and goes to its cylinder.
;; In: A = the drive, B = the number of sectors, C = the media descriptor, DE = the first sector, carry = set to write
;; Out: IX = the `DriverWork`, C = the cylinder, D = the bits for <NextSector>, carry = set on an error, A = the error's
;;   code
;; Keeps: B, HL
Prepare = $761F

;; Waits about a second on the Z80, for the motor.
;; Keeps: BC, DE, HL
WaitForMotor = $76F4

;; Waits until the drive is ready.
;; In: IX = the `DriverWork` with the drive
;; Out: carry = set if it isn't in time, or else A = status 3
;; Keeps: BC, DE
WaitForDrive = $7702

;; Starts the controller, and moves drive A's head to cylinder 0.
;;
;; The driver has no memory of its own yet, so it makes a `DriverWork` on the stack.
;; Out: carry = set if there is no drive A
;; Also: INIHRD (MSXTDB)
DriverStart = $7724

;; Stops the motors.
;;
;; The FS-A1WX also notes it at `IX+DriverWork::MOTORS`, but a call through <StopMotorsEntry> has the entry's address in
;; IX, so the note goes to the ROM and is lost.
;; Keeps: F, BC, DE, HL
DriverStopMotors = $7746

;; Resets the controller and gives it the drive's times: 3 ms for a step.
;; In: A = 0, IX = the `DriverWork`
StartController = $7749

;; Starts a drive's motor and moves the head to cylinder 0.
;; In: A = the drive's value for <DiskDrives>, whose lowest bit is the drive, IX = the `DriverWork`
;; Out: carry = set if there is no such drive
HomeDrive = $7765

;; Counts the drives.
;; In: zero = set to count only one, clear to let a single drive take the place of two
;; Out: L = the number of drives
;; Keeps: A, BC
;; Also: DRIVES (MSXTDB)
DriverCountDrives = $777A

;; Sets the driver's memory up, and the interrupt that counts its ticks.
;; Also: INIENV (MSXTDB)
DriverInitialize = $77A1

;; Counts the drives' ticks down, at each interrupt.
;; Keeps: A
DriverInterrupt = $77B6

;; Tells whether the disk was changed.
;;
;; MSX-DOS2 reads the drive's change line. MSX-DOS1 takes the disk for unchanged within a second of the last transfer;
;; after that it reads the first sector of the FAT, and if the disk has another media descriptor it says that it was
;; changed, or else that it may have been.
;; In: A = the drive, C = the media descriptor, HL = the `DriveTable`
;; Out: B = 1 if the disk is the same, $FF if it was changed, 0 if that isn't known, carry = set on an error, A = the
;;   error's code
DriverCheckChange = $77CA

;; Fills in the parameters of a disk from its media descriptor.
;; In: B = the media descriptor, HL = the `DriveTable`
;; Out: carry = set for a descriptor below <MEDIA_FIRST>, or else the 18 bytes from HL+1 are set
DriverMakeTable = $780A

;; Gives the text of the formats to choose from.
;; Out: HL = <FormatKinds>
DriverMenu = $7825

;; The formats that <DriverFormat> knows, ending with a 0.
FormatKinds = $7829

;; Has the driver's own statements for `CALL`, of which there are none.
;; Out: carry = set
;; Also: OEMSTATEMENT (MSXTDB)
DriverStatement = $7862

;; Lets the controller see the drive's own ready line.
;; Keeps: F, BC, DE, HL
SelectReadyLine = $7864

;; Makes the controller take the drive for ready.
;; Keeps: F, BC, DE, HL
SelectReady = $7868

;; Stops the motors.
;; Keeps: F, BC, DE, HL
StopMotors = $786C

;; Writes a value to <DiskControl>.
;; In: A = the value
;; Keeps: AF, BC, DE, HL
SetControl = $7872

;; Reads a sector and drops its bytes.
;;
;; <DriverWork::RESULT> gets the outcome.
;; In: IX = the `DriverWork` with the sector's place
;; Keeps: BC, DE, HL
VerifySector = $7876

;; Goes on to the next sector: 512 bytes further in memory, and one further on the disk, with a seek when a cylinder
;; ends.
;;
;; <RunTransferInRam> copies this routine and the ones after it, up to <ReadSector>, to RAM.
;; In: C = the cylinder, D = bit 6 set for two sides and bit 7 for 8 sectors in a track, HL = the address, IX = the
;;   `DriverWork`
;; Out: C = the cylinder, HL = the address
NextSector = $78B3

;; Before every second new try, moves the head to cylinder 5, to cylinder 0 and back.
;; In: E = the number of tries left and the one that failed, C = the cylinder, IX = the `DriverWork`
;; Keeps: BC, DE, HL
Recalibrate = $78E4

;; Moves the head to a cylinder and waits until it rests.
;; In: C = the cylinder, IX = the `DriverWork` with the drive
;; Out: A = 0, carry = clear
;; Keeps: BC, DE, HL
SeekCylinder = $7905

;; Sends a command to the controller.
;; In: B = the number of its bytes, IX = the `DriverWork` with the command
;; Out: carry = set if the controller stays busy
;; Keeps: C, DE, HL
SendCommand = $7926

;; Waits until a movement of the head ends.
;; In: IX = the `DriverWork`
;; Out: carry = set if it went wrong
;; Keeps: BC, DE, HL
WaitForSeek = $795A

;; Asks the controller how a movement of the head ended.
;;
;; <DriverWork::RESULT> gets status 0.
;; In: IX = the `DriverWork`
;; Keeps: BC, DE, HL
SenseInterrupt = $7970

;; Reads the controller's answer to a command, up to its end.
;;
;; <DriverWork::RESULT> gets the answer.
;; In: IX = the `DriverWork`
;; Keeps: BC, DE, HL
ReadResults = $7980

;; Waits about 16 ms on the Z80.
;; Keeps: DE, HL
Wait = $7998

;; Tells the controller that no more bytes follow, which ends the command.
;; Keeps: BC, DE, HL
EndCommand = $79A1

;; Makes an error's code from status 1.
;; In: IX = the `DriverWork`
;; Out: A = the error's code
;; Keeps: BC, D, HL
ErrorFromResult = $79B0

;; Reads a sector.
;;
;; <DriverWork::RESULT> gets the outcome.
;; In: HL = the address, IX = the `DriverWork` with the sector's place
;; Keeps: BC, DE, HL
ReadSector = $79C0

;; Transfers sectors to or from memory below $8000, where the ROM itself is in the way: copies a routine to the
;; <SectorBuffer> and runs it there.
;;
;; The copy is <RamReadSectors> or <RamWriteSectors>, and after it the routines from <NextSector> to <ErrorFromResult>,
;; to read also <ReadSector>. Tables say where the copy holds addresses, which are changed to fit its place. The copy
;; uses the controller's registers in page 2.
;; In: B = the number of sectors, C = the cylinder, D = the bits for <NextSector>, HL = the address, IX = the
;;   `DriverWork` with the first sector's place, carry = set to write
;; Out: B = the number of sectors left, HL = the address they go on from, carry = set on an error, A = the error's code
RunTransferInRam = $7A01

;; Where <RamReadSectors> has its own addresses, ending with a 0.
OwnToRead = $7AC5

;; Where <RamWriteSectors> has its own addresses, ending with a 0.
OwnToWrite = $7AD3

;; Where the shared routines have addresses of their own, counted from <NextSector>.
SharedAddresses = $7AED

SharedAddressesToRead = $7B01

SharedAddressesEnd = $7B0F

;; Where the shared routines use the controller's registers, counted from <NextSector>.
SharedRegisters = $7B0F

SharedRegistersToRead = $7B21

SharedRegistersEnd = $7B27

;; Where <ReadSector> stores the bytes and counts the address, counted from <NextSector>, ending with a 0.
SharedStores = $7B27

;; What <RunTransferInRam> copies to read.
ReadTemplate = $7B31

;; What <RunTransferInRam> copies to write.
WriteTemplate = $7B9D

;; Formats a disk, checks all of its sectors, and writes a boot sector, two empty FATs and an empty directory.
;; In: A = the format, 1 or 2, D = the drive, BC = the bytes of memory, HL = its address
;; Out: carry = set on an error, A = the error's code
DriverFormat = $7C57

.scope Basic continued

;; Where BASIC's start goes on once it has called the cartridges.
AfterCartridges = $7D17

;; The start's call that sets the screen for its first text.
ScreenCall = $7D2E

;; Where the start shows its first text.
Title = $7D31

.endscope


;; Clears the memory of nine sectors.
;; In: HL = its address
;; Keeps: DE, HL
ClearTrack = $7DE8

.scope Basic continued

;; Where the start looks for a BASIC program in a cartridge, and runs it.
FindRomProgram = $7DE9

.endscope


;; For each format the start of its boot sector, its media descriptor and its number of sectors.
Formats = $7DF6

;; The first 30 bytes of the boot sector for one side: a jump, the maker's name, and the disk's parameters: sector size,
;; sectors in a cluster, sectors before the first FAT, number of FATs, directory entries, sectors, media descriptor,
;; sectors of a FAT, sectors in a track, sides, and hidden sectors.
BootOneSide = $7E00

.scope Basic continued

;; Where the start runs a BASIC program in a cartridge.
RunRomProgram = $7E14

.endscope


;; The same for two sides.
BootTwoSides = $7E1E

;; The controller's command to format a track: the drive, 512 bytes, 9 sectors, the gap, and the byte to fill them with.
;; A command to read follows, which nothing uses.
FormatCommand = $7E3C

;; Formats a track.
;; In: B = 0 for the first side, 4 for the second, IX = the `DriverWork`, IY = the `FormatWork`
;; Out: carry = set on an error, A = the error's code
FormatTrack = $7E4B

.scope FormatTrack

NextSector = $7E89

.endscope


;; Sets the second side in the sectors' marks.
;; In: IY = the `FormatWork`
SetSecondSide = $7EFE

;; The part of the boot sector after its parameters, as the disk gets it.
BootSectorCode = $7F10

;; Selects a bank of the ROM for page 1, and stays there: every bank has this at the same address.
;; In: A = the bank
SelectRomBank = $7FD0

;; The interrupt's entry, which every bank has at the same address too.
InterruptEntry = $7FD4

;; The register that chooses the ROM's bank.
RomBank = $7FF0

;; The first of the registers.
DISK_REGISTERS = $7FF2

;; The drive and its motor, when written: <DRIVES_A_ON>, <DRIVES_B_ON> or <DRIVES_OFF>.
DiskDrives = $7FF2

;; Two outputs, when written, each with a bit that says that it changes: the line that ends a command, and one that
;; holds the controller's ready input active.
DiskControl = $7FF3

;; The controller's main status, when read.
DiskStatus = $7FF4

;; The controller's data: commands, results and the disk's bytes.
DiskData = $7FF5

;; Where the boot sector's first 256 bytes go.
BOOT_SECTOR = $C000

;; Where the boot sector's code runs: the start reads the sector to $C000.
BOOT_CODE = $C01E

;; Where the boot sector's program for the MSX starts.
BOOT_ENTRY = $C01E

;; Starts MSX-DOS from the disk: loads MSXDOS.SYS and jumps to it.
;;
;; The start reads the boot sector to $C000 and calls this twice, the first time with carry clear for programs that take
;; the computer over.
;; In: A = 0 if Disk BASIC can start in place of MSX-DOS, DE = the address of a routine that brings the disk ROM into
;;   page 1, HL = the address of the pointer to the disk error handler, carry = set
BootSector = $C01E

;; What <BootSector> shows before it waits for a key.
BootErrorText = $C079

;; The file control block for the system: the drive at hand, and the name.
SystemFcb = $C09F

;; What <BootSector> gets in A.
BasicAllowed = $C0C4

;; The top of the stack while the system starts.
START_STACK = $C200

;; Shows the text at DE up to a dollar sign, function 9: here, since the text can be under the ROM. See <RamPrintText>.
PrintTextInRam = $F1C9

;; Copies BC bytes from HL to DE with RAM in place of the ROM. See <RamCopy>.
CopyInRam = $F1D9

;; Ends a program with RAM in place of the ROM, through address 0. See <RamEndProgram>.
EndProgramInRam = $F1E2

;; Goes to the routine whose address is at HL, with RAM in place of the ROM. See <RamJumpThrough>.
JumpThroughInRam = $F1E8

;; Jumps to <PutFileName>, through RAM so that a program can take it over.
PutFileNameJump = $F1F4

;; The five devices' names, four characters each, copied from <RamDeviceNames>.
DeviceNames = $F1F7

;; The directory entry of a device that was opened as a file.
DeviceEntry = $F20B

;; The days of the months, with a 0 before January's, copied from <RamMonthDays>.
MonthDays = $F22A

;; The column of the console's cursor, as MSX-DOS counts it.
ConsoleColumn = $F237

;; The column where the line being typed starts.
LineColumn = $F238

;; Not 0 while characters typed go between those of the last line.
ConsoleInsertMode = $F239

;; The line's length when control J last started a new line on the screen: part of what shows the authors' names. See
;; <ReadConsoleLine>.
ForgottenLength = $F23A

;; Not 0 while the printer prints what the console shows, after control P.
PrinterEcho = $F23B

;; $FF, or another value that isn't 0, while the directory's sector in memory has changes that the disk lacks.
DirectoryChanged = $F23C

;; Where the disk's data go to and come from, as function $1A sets it.
TransferAddress = $F23D

;; The sector in the <DataBuffer>.
BufferSector = $F23F

;; The drive of the sector in the <DataBuffer>, or $FF for none.
BufferDrive = $F241

;; Not 0 while the <DataBuffer> has changes that the disk lacks.
BufferChanged = $F242

;; The `DriveTable` for the sector in the <DataBuffer>.
BufferParameters = $F243

;; The sector of the directory in the <DirectoryBuffer>, from the directory's start.
DirectorySector = $F245

;; The drive of the sector in the <DirectoryBuffer>, or $FF for none.
DirectoryDrive = $F246

;; The current drive, from 0.
CurrentDrive = $F247

;; The day of the month.
Day = $F248

;; The month, from 1.
Month = $F249

;; The year, from 1980.
Year = $F24A

;; The days since January 1, 1980.
DayCount = $F24C

;; The day of the week, 0 for Sunday.
Weekday = $F24E

;; Called before the message that asks for the other drive's disk, with the drive's letter in A.
HookChangeDisk = $F24F

;; Called by <ReadFatEntry>.
HookReadFat = $F252

;; Called by <FindDevice>.
HookFindDevice = $F255

;; Called by <FindNextEntry>.
HookFindEntry = $F258

;; Called by <ReadDirectoryEntry>.
HookReadEntry = $F25B

;; Called by <NextDirectoryEntry>.
HookNextEntry = $F25E

;; Called by <ParseControlBlock>.
HookParseBlock = $F261

;; Called by <OpenFile>.
HookFillBlock = $F264

;; Called by <StartSearch>.
HookCheckDisk = $F267

;; Called by <FindDriveTable>.
HookFindDrive = $F26A

;; Called by <WriteChangedFats>.
HookWriteFats = $F26D

;; Called by <ReadDiskSectors>.
HookReadSectors = $F270

;; Called by <DiskError>.
HookDiskError = $F273

;; Called by <WriteChangedDirectory>, when the sector has changes.
HookWriteDirectory = $F276

;; Called by <WriteDiskSectors>.
HookWriteSectors = $F279

;; Called by <Multiply>.
HookMultiply = $F27C

;; Called by <Divide>.
HookDivide = $F27F

;; Called by <FindCluster>.
HookFindCluster = $F282

;; Called by <SkipClusters>.
HookSkipClusters = $F285

;; Called by <ReadPart>.
HookReadPart = $F288

;; Called by <WritePart>.
HookWritePart = $F28B

;; Called by <ReadRecords>, once it knows that there is something to read.
HookReadRecords = $F28E

;; Called by <ReadRecords>, after the last read.
HookReadDone = $F291

;; Called by <ReadRecords>.
HookFinishTransfer = $F294

;; Called by <WriteRecords>, when the disk is full.
HookDiskFull = $F297

;; Called by <WriteRecords>, before it finds the cluster.
HookWriteRecords = $F29A

;; Called by <WriteRecords>, after the whole sectors.
HookWriteDone = $F29D

;; Called by <FindRun>.
HookFindRun = $F2A0

;; Called by <SectorOfCluster>.
HookClusterSector = $F2A3

;; Called by <AllocateClusters>.
HookAllocate = $F2A6

;; Called by <FreeClusters>.
HookFreeClusters = $F2A9

;; Called by <ReadConsoleLine>, for each key.
HookReadLine = $F2AC

;; Called by <ShowFunction>.
HookConsoleOut = $F2AF

;; Called by <PackDate>.
HookPackDate = $F2B2

;; Called by <SetYear>.
HookSetYear = $F2B5

;; The number of the directory entry at hand, or $FF before the first.
EntryNumber = $F2B8

;; The name that a directory is searched for, 11 characters.
SearchName = $F2B9

;; The byte before the name in the control block. With bit 7 set (<SEARCH_ALL>) a search finds hidden files and the
;; other special entries too, and a new file gets the attributes of a hidden system file.
SearchKind = $F2C4

;; A file's new name.
NewName = $F2C5

;; The name <RenameFiles> searches for, and its <SearchKind>.
OldName = $F2D0

;; Not 0 to find the entries that an ordinary search passes over. Nothing sets it but a hook.
FindSpecial = $F2DC

;; The sector in the cluster.
SectorInCluster = $F2DD

;; A transfer's result for the program: 0, or 1 when it ended early.
TransferResult = $F2DE

;; Not 0 once the transfer has touched the disk.
TransferStarted = $F2DF

;; Not 0 if the sector doesn't have to be read before the <DataBuffer> changes.
SkipRead = $F2E0

;; The drive at hand, from 0.
Drive = $F2E1

;; Where the transfer goes on in memory.
NextAddress = $F2E2

;; The first record's number, four bytes.
RecordNumber = $F2E4

;; The number of records to transfer.
RecordCount = $F2E8

;; The place in the file of the cluster at hand, from 0.
ClusterPosition = $F2EA

;; The cluster at hand.
Cluster = $F2EC

;; The place in the file of the sector at hand, from 0.
SectorPosition = $F2EE

;; The file's first sector that has nothing yet: a write there needs no read before it.
FirstNewSector = $F2F0

;; The place in the sector of the transfer's first byte.
ByteInSector = $F2F2

;; The place in the file of the transfer's first byte, four bytes.
BytePosition = $F2F4

;; The bytes to transfer in the first sector, when it isn't a whole one.
FirstBytes = $F2F8

;; The bytes to transfer in the last sector.
LastBytes = $F2FA

;; The number of whole sectors to transfer.
WholeSectors = $F2FC

;; The number of the first free directory entry that a search met, or $FF.
FreeEntry = $F2FE

;; What went on when a disk error came up: 0 for a read, 1 for a write.
DiskOperation = $F2FF

;; Where the console's line goes on for a read from CON, or 0 for a new line.
ConsoleNext = $F300

;; The number of clusters on the disk, plus 1.
ClusterLimit = $F302

;; Not 0 for a function that returns A and B, which then go to L and H too, 0 for one that returns HL itself.
ResultGoesToHl = $F306

;; The control block of the last search for a first file, for a search for the next.
SearchBlock = $F307

;; The `DriveTable` of the last search.
SearchDrive = $F309

;; The <EntryNumber> that the last search found, or $FF for none.
SearchEntry = $F30B

;; The byte after the name in the control block: the extent.
SearchExtent = $F30C

;; Not 0 to check each write by reading, as function $2E sets it.
;; Also: RAWFLG (MSXTDB)
VerifyWrites = $F30D

;; The date's form: 0 for year, month and day, 1 for month, day and year, 2 for day, month and year.
DateForm = $F30E

;; The two ranges of the first bytes of two-byte characters: each one's first, and the one after its last.
WideCharacters = $F30F

;; The address of the address of the routine for disk errors.
DiskErrorEntry = $F323

;; The address of the address of the routine for control C.
BreakEntry = $F325

;; Reads a byte from the auxiliary device: five bytes for a cartridge to change, at first an end of file.
HookAuxiliaryIn = $F327

;; Writes a byte to the auxiliary device: five bytes for a cartridge to change, at first a return.
HookAuxiliaryOut = $F32C

;; Goes to <CallFunction>, across the slots.
HookFunctions = $F331

;; Not 0 while <KeyAhead> has a key.
HasKeyAhead = $F336

;; A key that was read ahead.
KeyAhead = $F337

;; $FF if the computer has a clock chip.
HasClock = $F338

;; The stack `FormatDisk` goes back to when it is stopped.
FormatStack = $F339

;; The date as a count of days, for a computer without a clock chip.
StoredDate = $F33B

;; The size of a record of the file that is being opened.
RecordSize = $F33D

;; The drive within its interface: what the drivers call it. At the start, 0 if the control key is down.
DriverDrive = $F33F

;; 0 at the first start, not 0 when BASIC starts again from MSX-DOS.
StartedBefore = $F340

;; The slot of the RAM for page 0.
;; Also: RAMAD0 (MSXTDB)
RamSlot0 = $F341

;; The slot of the RAM for page 1.
;; Also: RAMAD1 (MSXTDB)
RamSlot1 = $F342

;; The slot of the RAM for page 2.
;; Also: RAMAD2 (MSXTDB)
RamSlot2 = $F343

;; The slot of the RAM for page 3.
;; Also: RAMAD3 (MSXTDB)
RamSlot3 = $F344

;; The number of files that Disk BASIC can have open, with file 0.
FileLimit = $F345

;; Not 0 if MSX-DOS can run, or has run.
DosPresent = $F346

;; The number of drives.
DriveCount = $F347

;; The slot of the disk ROM that runs MSX-DOS.
DiskRomSlot = $F348

;; The bottom of what the disk ROMs keep in high memory.
;; Also: HIMSAV (MSX2TH)
WorkBottom = $F349

;; The bottom of that and of the code that MSX-DOS adds.
DosBottom = $F34B

;; A sector's buffer for the drivers, and for any use that is short.
;; Also: _SECBUF (MSXTDB)
SectorBuffer = $F34D

;; The buffer for sectors of which only a part is transferred.
DataBuffer = $F34F

;; The buffer for a sector of a directory.
DirectoryBuffer = $F351

;; Disk BASIC's control blocks, one for each file.
;; Also: FCBBASE (MSX2TH)
ControlBlocks = $F353

;; The addresses of the `DriveTable` of each of up to eight drives.
DriveTables = $F355

;; Reads the primary slots into A: `IN A,[SlotSelect]` and a return, in RAM.
ReadPrimarySlots = $F365

;; Puts the disk ROM at $4000.
SelectDiskRom = $F368

;; Puts RAM at $4000.
SelectRam = $F36B

;; Copies BC bytes from HL to DE with RAM at $4000. Without MSX-DOS it does nothing.
;; Also: XFER (MSXTDB)
CopyWithRam = $F36E

;; Jumps to <HookAuxiliaryIn>.
AuxiliaryIn = $F371

;; Jumps to <HookAuxiliaryOut>.
AuxiliaryOut = $F374

;; Loads a binary file into memory, for `BLOAD`: see <RamLoadBinary>.
;; Also: BLDCHK (MSX2TH)
LoadBinaryJump = $F377

;; Saves memory in a binary file, for `BSAVE`: see <RamSaveBinary>.
SaveBinaryJump = $F37A

;; Calls the function of MSX-DOS whose number is C, from Disk BASIC.
FunctionsJump = $F37D

;; Reads a byte in the slots A selects, a routine the start copies here from `WorkAreaDefaults`, as it switches the
;; ROM out.
;; Also: RDPRIM (MSXTDB)
ReadPrimary = $F380

;; Writes E in the slots A selects, copied here as <ReadPrimary> is.
;; Also: WRPRIM (MSXTDB)
WritePrimary = $F385

;; A return, the end of <WritePrimary>: where a hook's call returns to when BASIC's own routine isn't to go on.
ReturnInRam = $F38B

;; Calls the routine at IX in the slots A selects, copied here as <ReadPrimary> is.
;; Also: CLPRIM (MSXTDB)
CallPrimary = $F38C

;; The addresses of `USR0` to `USR9`, which start as an error's.
;; Also: USRTAB (MSXTDB)
UserFunctions = $F39A

;; The characters to a line in screen 0.
;; Also: LINL40 (MSXTDB)
LineLength40 = $F3AE

;; The characters to a line in screen 1.
;; Also: LINL32 (MSXTDB)
LineLength32 = $F3AF

;; The characters to a line on the screen now.
;; Also: LINLEN (MSXTDB)
LineLength = $F3B0

;; The lines on the screen, with the function keys' line.
;; Also: CRTCNT (MSXTDB)
ScreenLines = $F3B1

;; The column from which a comma in `PRINT` starts a new line.
;; Also: CLMLST (MSXTDB)
LastCommaColumn = $F3B2

;; Screen 0's tables' addresses in video RAM, five words: the name table's is first.
;; Also: TXTNAM (MSXTDB)
Screen0Names = $F3B3

;; Screen 0's color table, for blinking, which an MSX2 and after has with 80 characters to a line. The first MSX has
;; none.
;; Also: TXTCOL (MSXTDB)
Screen0Colors = $F3B5

;; Screen 0's pattern table.
;; Also: TXTCGP (MSXTDB)
Screen0Patterns = $F3B7

;; Unused: screen 0 has no sprites.
;; Also: TXTATR (MSXTDB)
Screen0Sprites = $F3B9

;; Unused: screen 0 has no sprites.
;; Also: TXTPAT (MSXTDB)
Screen0SpritePatterns = $F3BB

;; Screen 1's tables: its name table.
;; Also: T32NAM (MSXTDB)
Screen1Names = $F3BD

;; Screen 1's color table.
;; Also: T32COL (MSXTDB)
Screen1Colors = $F3BF

;; Screen 1's pattern table.
;; Also: T32CGP (MSXTDB)
Screen1Patterns = $F3C1

;; Screen 1's sprite table.
;; Also: T32ATR (MSXTDB)
Screen1Sprites = $F3C3

;; Screen 1's sprite patterns.
;; Also: T32PAT (MSXTDB)
Screen1SpritePatterns = $F3C5

;; Screen 2's tables: its name table.
;; Also: GRPNAM (MSXTDB)
Screen2Names = $F3C7

;; Screen 2's color table.
;; Also: GRPCOL (MSXTDB)
Screen2Colors = $F3C9

;; Screen 2's pattern table.
;; Also: GRPCGP (MSXTDB)
Screen2Patterns = $F3CB

;; Screen 2's sprite table.
;; Also: GRPATR (MSXTDB)
Screen2Sprites = $F3CD

;; Screen 2's sprite patterns.
;; Also: GRPPAT (MSXTDB)
Screen2SpritePatterns = $F3CF

;; Screen 3's tables: its name table.
;; Also: MLTNAM (MSXTDB)
Screen3Names = $F3D1

;; Unused: screen 3 has no color table.
;; Also: MLTCOL (MSXTDB)
Screen3Colors = $F3D3

;; Screen 3's pattern table, which holds its colors.
;; Also: MLTCGP (MSXTDB)
Screen3Patterns = $F3D5

;; Screen 3's sprite table.
;; Also: MLTATR (MSXTDB)
Screen3Sprites = $F3D7

;; Screen 3's sprite patterns.
;; Also: MLTPAT (MSXTDB)
Screen3SpritePatterns = $F3D9

;; Whether a key clicks, 0 for no.
;; Also: CLIKSW (MSXTDB)
KeyClickEnabled = $F3DB

;; The cursor's line, from 1.
;; Also: CSRY (MSXTDB)
CursorRow = $F3DC

;; The cursor's column, from 1.
;; Also: CSRX (MSXTDB)
CursorColumn = $F3DD

;; $FF while the bottom line shows the function keys, 0 while it does not.
;; Also: CNSDFG (MSXTDB)
FunctionKeysShown = $F3DE

;; What was last written to the video chip's register 0. Registers 1 to 7 follow.
;; Also: RG0SAV (MSXTDB)
VdpRegister0 = $F3DF

;; What was last written to register 1.
;; Also: RG1SAV (MSXTDB)
VdpRegister1 = $F3E0

;; What was last written to register 2.
;; Also: RG2SAV (MSXTDB)
VdpRegister2 = $F3E1

;; What was last written to register 3.
;; Also: RG3SAV (MSXTDB)
VdpRegister3 = $F3E2

;; What was last written to register 4.
;; Also: RG4SAV (MSXTDB)
VdpRegister4 = $F3E3

;; What was last written to register 5.
;; Also: RG5SAV (MSXTDB)
VdpRegister5 = $F3E4

;; What was last written to register 6.
;; Also: RG6SAV (MSXTDB)
VdpRegister6 = $F3E5

;; What was last written to register 7.
;; Also: RG7SAV (MSXTDB)
VdpRegister7 = $F3E6

;; The video chip's status, as the last interrupt read it.
;; Also: STATFL (MSXTDB)
VdpStatus = $F3E7

;; The space bar's and the joysticks' buttons as the last interrupts read them, a 0 bit for one that is down.
;; Also: TRGFLG (MSXTDB)
TriggerState = $F3E8

;; The foreground color.
;; Also: FORCLR (MSXTDB)
ForegroundColor = $F3E9

;; The background color.
;; Also: BAKCLR (MSXTDB)
BackgroundColor = $F3EA

;; The border's color.
;; Also: BDRCLR (MSXTDB)
BorderColor = $F3EB

;; A `JP` that `DrawLine` points at the step along the longer axis.
;; Also: MAXUPD (MSXTDB)
LineMajorStep = $F3EC

;; A `JP` that `DrawLine` points at the step along the shorter axis.
;; Also: MINUPD (MSXTDB)
LineMinorStep = $F3EF

;; The color graphics are drawn in.
;; Also: ATRBYT (MSXTDB)
DrawColor = $F3F2

;; The address of the queues' control blocks, <Queues>.
;; Also: QUEUES (MSXTDB)
QueueTables = $F3F3

;; 0 while `CLOAD` loads a program, $FF while `CLOAD?` checks one.
;; Also: FRCNEW (MSXTDB)
TapeVerify = $F3F5

;; The interrupts until the next look at the keyboard.
;; Also: SCNCNT (MSXTDB)
KeyScanCount = $F3F6

;; The looks at the keyboard until a held key repeats.
;; Also: REPCNT (MSXTDB)
KeyRepeatCount = $F3F7

;; Where the next key goes in <KeyBuffer>.
;; Also: PUTPNT (MSXTDB)
KeyBufferIn = $F3F8

;; Where the next key comes from in <KeyBuffer>.
;; Also: GETPNT (MSXTDB)
KeyBufferOut = $F3FA

;; The lengths of a bit's halves for writing at 1200 baud, then the header's length: <CassetteZero>, <CassetteOne> and
;; <CassetteHeader> for that speed.
;; Also: CS120 (MSXTDB)
Baud1200 = $F3FC

;; The same for 2400 baud.
Baud2400 = $F401

;; The lengths of a 0's low and high halves at the speed in use.
;; Also: LOW (MSXTDB)
CassetteZero = $F406

;; The lengths of a 1's low and high halves at the speed in use.
;; Also: HIGH (MSXTDB)
CassetteOne = $F408

;; The length of a short header at the speed in use, in 256s of cycles.
;; Also: HEADER (MSXTDB)
CassetteHeader = $F40A

;; 256 divided by the screen's aspect ratio, for `CIRCLE`.
;; Also: ASPCT1 (MSXTDB)
AspectWide = $F40B

;; 256 times the screen's aspect ratio, for `CIRCLE`.
;; Also: ASPCT2 (MSXTDB)
AspectTall = $F40D

;; The end of a line that is no program's, which `RESUME NEXT` runs into after an error in a direct statement.
;; Also: ENDPRG (MSXTDB)
DirectEnd = $F40F

;; The last error's number, `ERR`.
;; Also: ERRFLG (MSXTDB)
ErrorNumber = $F414

;; The printer's column.
;; Also: LPTPOS (MSXTDB)
PrinterColumn = $F415

;; Not 0 while <Msx:OutputCharacter> prints.
;; Also: PRTFLG (MSXTDB)
PrinterOutput = $F416

;; Not 0 for a printer that is not an MSX one, which lacks the graphic characters.
;; Also: NTMSXP (MSXTDB)
PlainPrinter = $F417

;; Not 0 to print every byte as it is.
;; Also: RAWPRT (MSXTDB)
RawPrinter = $F418

;; Where `VAL` put a 0 after its string.
;; Also: VLZADR (MSXTDB)
ValAddress = $F419

;; The character `VAL` replaced with a 0.
;; Also: VLZDAT (MSXTDB)
ValCharacter = $F41B

;; The number of the line running, or $FFFF for a direct statement.
;; Also: CURLIN (MSXTDB)
CurrentLine = $F41C

;; A colon before <CrunchBuffer>, for a direct statement's start.
CrunchBufferColon = $F41E

;; The line typed, with its words as tokens.
;; Also: KBUF (MSXTDB)
CrunchBuffer = $F41F

;; Where <ReadConsoleLine> builds the new line, in BASIC's <CrunchBuffer>.
ConsoleWork = $F459

;; The buffer for a line that a program reads from `CON`, there too.
ConsoleLine = $F4D9

BOOT_STACK = $F51F

;; A comma before <LineBuffer>, for `INPUT`.
;; Also: BUFMIN (MSXTDB)
LineBufferComma = $F55D

;; The line typed, as text.
;; Also: BUF (MSXTDB)
LineBuffer = $F55E

;; The bytes of a record in `FIELD`.
FieldLimit = $F568

;; The command that Disk BASIC runs at its start, in BASIC's <LineBuffer> as the next blocks are.
StartLine = $F568

;; The control block that statements of Disk BASIC make from a file's name.
StatementBlock = $F568

;; The bytes of the record that `FIELD` gave to variables so far.
FieldCount = $F56A

;; The control block for the file of that command.
StartBlock = $F579

;; The control block of the second name, for `NAME` and `COPY`.
SecondBlock = $F58D

;; Two instructions that go on in BASIC at Disk BASIC's start.
StartReturn = $F59E

;; A directory entry that a search found, with the drive before it: `COPY`'s control block for the file it reads.
FoundBlock = $F5B2

;; The stack to go back to when the user stops while the date is typed.
DateStack = $F5C0

;; The buffer for the date.
DateLine = $F5C2

;; `COPY`'s control block for the file that it writes.
TargetBlock = $F5D7

;; A number's copy, for `GET` and `PUT` with a record number.
RecordArgument = $F5FC

;; Where an error's text goes.
ErrorTextBuffer = $F604

;; A byte after <LineBuffer>.
;; Also: ENDBUF (MSXTDB)
LineBufferEnd = $F660

;; The column BASIC keeps for `PRINT` and `POS`.
;; Also: TTYPOS (MSXTDB)
ScreenColumn = $F661

;; Not 0 while `DIM` looks an array up.
;; Also: DIMFLG (MSXTDB)
DimFlag = $F662

;; The type of the value in <Accumulator>, as its size in bytes: 2 for an integer, 3 for a string, 4 for a single and
;; 8 for a double.
;; Also: VALTYP (MSXTDB)
ValueType = $F663

;; Not 0 while the tokenizer keeps words as text, as in DATA; also the operator's precedence and the listing's state.
;; Also: DORES (MSXTDB)
KeepText = $F664

;; How the tokenizer takes a number: 1 for a line number, 0 for a constant, $FF inside a name.
;; Also: DONUM (MSXTDB)
NumberKind = $F665

;; The text after a constant `NextCharacter` has read.
;; Also: CONTXT (MSXTDB)
ConstantText = $F666

;; The token of that constant.
;; Also: CONSAV (MSXTDB)
ConstantToken = $F668

;; The type of that constant.
;; Also: CONTYP (MSXTDB)
ConstantType = $F669

;; The value of that constant.
;; Also: CONLO (MSXTDB)
ConstantValue = $F66A

;; The top of BASIC's string space.
;; Also: MEMSIZ (MSXTDB)
MemoryTop = $F672

;; The top of BASIC's stack, the bottom of its string space.
;; Also: STKTOP (MSXTDB)
StackTop = $F674

;; The start of BASIC's program.
;; Also: TXTTAB (MSXTDB)
ProgramStart = $F676

;; The next free descriptor in <TemporaryDescriptors>.
;; Also: TEMPPT (MSXTDB)
TemporaryPointer = $F678

;; Ten descriptors of temporary strings.
;; Also: TEMPST (MSXTDB)
TemporaryDescriptors = $F67A

;; The descriptor of the string just made.
;; Also: DSCTMP (MSXTDB)
NewDescriptor = $F698

;; The next free byte of string space, which is used from the top down.
;; Also: FRETOP (MSXTDB)
StringsBottom = $F69B

;; A working word for expressions, arrays, and numbers' text and functions.
;; Also: TEMP3 (MSXTDB)
Scratch3 = $F69D

;; A working word for garbage collection.
;; Also: TEMP8 (MSXTDB)
Scratch8 = $F69F

;; The text after the FOR statement running.
;; Also: ENDFOR (MSXTDB)
ForEnd = $F6A1

;; The line of the DATA statement being read.
;; Also: DATLIN (MSXTDB)
DataLine = $F6A3

;; How the variable search takes a parenthesis.
;; Also: SUBFLG (MSXTDB)
SubscriptFlag = $F6A5

;; 0 while `INPUT` reads, or not 0 for READ.
;; Also: FLGINP (MSXTDB)
InputFlag = $F6A6

;; A working word.
;; Also: TEMP (MSXTDB)
Scratch = $F6A7

;; Not 0 while the program's line numbers are addresses.
;; Also: PTRFLG (MSXTDB)
LinesArePointers = $F6A9

;; Not 0 while AUTO numbers lines.
;; Also: AUTFLG (MSXTDB)
AutoFlag = $F6AA

;; The line AUTO gives next.
;; Also: AUTLIN (MSXTDB)
AutoLine = $F6AB

;; The step between AUTO's lines.
;; Also: AUTINC (MSXTDB)
AutoStep = $F6AD

;; The text of the statement running.
;; Also: SAVTXT (MSXTDB)
SavedText = $F6AF

;; The stack at the start of the statement running.
;; Also: SAVSTK (MSXTDB)
SavedStack = $F6B1

;; The line of the last error.
;; Also: ERRLIN (MSXTDB)
ErrorLine = $F6B3

;; The line a period stands for.
;; Also: DOT (MSXTDB)
DotLine = $F6B5

;; The text of the statement with the last error.
;; Also: ERRTXT (MSXTDB)
ErrorText = $F6B7

;; The address of ON ERROR GOTO's line, or 0.
;; Also: ONELIN (MSXTDB)
OnErrorLine = $F6B9

;; Not 0 while ON ERROR GOTO's lines run.
;; Also: ONEFLG (MSXTDB)
InErrorHandler = $F6BB

;; A working word for the formula evaluator.
;; Also: TEMP2 (MSXTDB)
Scratch2 = $F6BC

;; The line where the program stopped.
;; Also: OLDLIN (MSXTDB)
OldLine = $F6BE

;; The text where the program stopped, or 0 if it cannot go on.
;; Also: OLDTXT (MSXTDB)
OldText = $F6C0

;; The start of the simple variables, the end of the program.
;; Also: VARTAB (MSXTDB)
VariablesStart = $F6C2

;; The start of the arrays.
;; Also: ARYTAB (MSXTDB)
ArraysStart = $F6C4

;; The end of the arrays, and of the memory in use.
;; Also: STREND (MSXTDB)
ArraysEnd = $F6C6

;; The text READ takes next.
;; Also: DATPTR (MSXTDB)
DataText = $F6C8

;; The type of variables without a suffix, by their first letter.
;; Also: DEFTBL (MSXTDB)
DefaultTypes = $F6CA

;; The last block of a function's parameters saved on the stack.
;; Also: PRMSTK (MSXTDB)
ParameterChain = $F6E4

;; The length of the function's parameters in <Parameters>.
;; Also: PRMLEN (MSXTDB)
ParametersLength = $F6E6

;; The parameters of the function being evaluated.
;; Also: PARM1 (MSXTDB)
Parameters = $F6E8

;; The block before <Parameters>, for garbage collection.
;; Also: PRMPRV (MSXTDB)
ParameterPrevious = $F74C

;; The length of the parameters in <NewParameters>.
;; Also: PRMLN2 (MSXTDB)
NewParametersLength = $F74E

;; The parameters of the function about to be evaluated.
;; Also: PARM2 (MSXTDB)
NewParameters = $F750

;; Not 0 while <Parameters> is searched for a variable, before the program's.
;; Also: PRMFLG (MSXTDB)
SearchingParameters = $F7B4

;; Where the variable search ends.
;; Also: ARYTA2 (MSXTDB)
SearchEnd = $F7B5

;; Not 0 while a function is evaluated.
;; Also: NOFUNS (MSXTDB)
InFunction = $F7B7

;; A working word for garbage collection.
;; Also: TEMP9 (MSXTDB)
Scratch9 = $F7B8

;; How many functions are being evaluated.
;; Also: FUNACT (MSXTDB)
FunctionDepth = $F7BA

;; The first variable's value in SWAP.
;; Also: SWPTMP (MSXTDB)
SwapValue = $F7BC

;; Not 0 after TRON.
;; Also: TRCFLG (MSXTDB)
TraceFlag = $F7C4

;; A number as text.
;; Also: FBUFFR (MSXTDB)
NumberBuffer = $F7C5

;; A working word for conversions.
;; Also: DECTMP (MSXTDB)
DecimalWork = $F7F0

;; A working word for division.
;; Also: DECTM2 (MSXTDB)
DecimalWork2 = $F7F2

;; A count for division.
;; Also: DECCNT (MSXTDB)
DecimalCount = $F7F4

;; The decimal accumulator: the value an operation takes and leaves. An integer or a string's descriptor address is at
;; its third byte.
;; Also: DAC (MSXTDB)
Accumulator = $F7F6

;; The multiplicand times 80, 40, 20, 10, 8, 4, 2 and 1.
;; Also: HOLD8 (MSXTDB)
Multiples = $F806

;; A working number.
;; Also: HOLD2 (MSXTDB)
Hold2 = $F836

;; A working number, the last of <Multiples>.
;; Also: HOLD (MSXTDB)
Hold = $F83E

;; The second operand.
;; Also: ARG (MSXTDB)
Argument = $F847

;; The last random number.
;; Also: RNDX (MSXTDB)
RandomNumber = $F857

;; The highest file number, from `MAXFILES`.
;; Also: MAXFIL (MSXTDB)
LastFile = $F85F

;; The table of the file control blocks' addresses.
;; Also: FILTAB (MSXTDB)
FileTable = $F860

;; The buffer of file 0, which SAVE and LOAD use.
;; Also: NULBUF (MSXTDB)
File0Buffer = $F862

;; The control block of the file output goes to, or 0 for the screen.
;; Also: PTRFIL (MSXTDB)
CurrentFile = $F864

;; A file's name. Its first bytes are also working bytes of the graphics and of the touch pad.
;; Also: FILNAM (MSXTDB)
FileName = $F866

;; A second file's name.
;; Also: FILNM2 (MSXTDB)
FileName2 = $F871

;; Bit 0 while a program loads; bit 7 keeps the files open.
;; Also: NLONLY (MSXTDB)
LoadFlags = $F87C

;; The end of the memory `BSAVE` saves.
;; Also: SAVEND (MSXTDB)
SaveEnd = $F87D

;; The text of the ten function keys, 16 bytes each.
;; Also: FNKSTR (MSXTDB)
FunctionKeys = $F87F

;; The slot of the character font.
;; Also: CGPNT (MSXTDB)
FontSlot = $F91F

;; The address of the character font.
FontAddress = $F920

;; The name table of the screen now.
;; Also: NAMBAS (MSXTDB)
NameTable = $F922

;; The pattern table of the screen now.
;; Also: CGPBAS (MSXTDB)
PatternTable = $F924

;; The sprite patterns of the screen now.
;; Also: PATBAS (MSXTDB)
SpritePatterns = $F926

;; The sprite table of the screen now.
;; Also: ATRBAS (MSXTDB)
SpriteTable = $F928

;; The video RAM address of the current pixel, or on the screens from 5 up its X.
;; Also: CLOC (MSXTDB)
PixelAddress = $F92A

;; The current pixel's bits in its byte, or on the screens from 5 up its Y.
;; Also: CMASK (MSXTDB)
PixelMask = $F92C

;; The shorter of a line's two lengths.
;; Also: MINDEL (MSXTDB)
MinorDelta = $F92D

;; The longer of a line's two lengths, negated.
;; Also: MAXDEL (MSXTDB)
MajorDelta = $F92F

;; A circle's aspect ratio, times 256.
;; Also: ASPECT (MSXTDB)
CircleAspect = $F931

;; The point count of a circle's end angle.
;; Also: CENCNT (MSXTDB)
CircleEndCount = $F933

;; Whether lines join a circle's ends to its center: bit 0 the start's, bit 7 the end's.
;; Also: CLINEF (MSXTDB)
CircleLines = $F935

;; The points in an eighth of a circle.
;; Also: CNPNTS (MSXTDB)
CirclePoints = $F936

;; Whether a circle's arc goes past the 0 angle.
;; Also: CPLOTF (MSXTDB)
CirclePlotOutside = $F938

;; The point of the eighth being drawn.
;; Also: CPCNT (MSXTDB)
CircleCount = $F939

;; The points of the eighths before.
;; Also: CPCNT8 (MSXTDB)
CircleCount8 = $F93B

;; The circle's error term.
;; Also: CRCSUM (MSXTDB)
CircleSum = $F93D

;; The point count of a circle's start angle.
;; Also: CSTCNT (MSXTDB)
CircleStartCount = $F93F

;; Whether the aspect ratio scales a circle's X or its Y.
;; Also: CSCLXY (MSXTDB)
CircleScaleX = $F941

;; A pixel's address, saved.
;; Also: CSAVEA (MSXTDB)
SavedPixelAddress = $F942

;; A pixel's mask, saved.
;; Also: CSAVEM (MSXTDB)
SavedPixelMask = $F944

;; A circle's point's X from the center.
;; Also: CXOFF (MSXTDB)
CircleX = $F945

;; A circle's point's Y from the center.
;; Also: CYOFF (MSXTDB)
CircleY = $F947

;; The mask of the leftmost pixel of a paint's line to come back to.
;; Also: LOHMSK (MSXTDB)
PaintHeldMask = $F949

;; The direction of the paint's line to come back to.
;; Also: LOHDIR (MSXTDB)
PaintHeldDirection = $F94A

;; The address of that pixel.
;; Also: LOHADR (MSXTDB)
PaintHeldAddress = $F94B

;; The pixels of the line to come back to.
;; Also: LOHCNT (MSXTDB)
PaintHeldCount = $F94D

;; One more than the pixels a scan to the right could still have passed over, or 0 if it painted none.
;; Also: SKPCNT (MSXTDB)
PaintSkip = $F94F

;; The pixels a scan to the right painted.
;; Also: MOVCNT (MSXTDB)
PaintMoved = $F951

;; The direction the paint goes: $40 down, $C0 up, 0 at its end.
;; Also: PDIREC (MSXTDB)
PaintDirection = $F953

;; Whether a scan to the left painted.
;; Also: LFPROG (MSXTDB)
PaintedLeft = $F954

;; Whether a scan to the right painted.
;; Also: RTPROG (MSXTDB)
PaintedRight = $F955

;; The table of the commands of `PLAY` or `DRAW`.
;; Also: MCLTAB (MSXTDB)
MacroCommands = $F956

;; Not 0 for `PLAY`, 0 for `DRAW`.
;; Also: MCLFLG (MSXTDB)
MacroIsPlay = $F958

;; The control blocks of the queues, 6 bytes each: the place last put, the place last got, a returned byte's flag, the
;; size less one, and the address.
;; Also: QUETAB (MSXTDB)
Queues = $F959

;; The byte returned to each queue.
;; Also: QUEBAK (MSXTDB)
QueueReturned = $F971

;; Voice A's queue of sounds.
;; Also: VOICAQ (MSXTDB)
VoiceQueueA = $F975

;; Voice B's queue of sounds.
;; Also: VOICBQ (MSXTDB)
VoiceQueueB = $F9F5

;; Voice C's queue of sounds.
;; Also: VOICCQ (MSXTDB)
VoiceQueueC = $FA75

;; The page of video RAM on the screen.
;; Also: DPPAGE (MSX2TH)
DisplayPage = $FAF5

;; Room for a serial interface's queue.
;; Also: RS2IQ (MSXTDB)
SerialQueue = $FAF5

;; The page of video RAM that BASIC draws on.
;; Also: ACPAGE (MSX2TH)
ActivePage = $FAF6

;; What the picture's control port holds.
;; Also: AVCSAV (MSX2TH)
PictureControl = $FAF7

;; The slot of the extension ROM, as <Bios::ReadSlot> takes it, or 0 on a computer without one.
;; Also: EXBRSA (MSX2TH)
ExtensionSlot = $FAF8

;; The letters typed so far of a kana written in Roman letters, 0 to 2, in the Japanese ROMs.
;; Also: CHRCNT (MSX2TH)
RomanCount = $FAF9

;; The letters.
;; Also: ROMA (MSX2TH)
RomanLetters = $FAFA

;; Bits 1 and 2 are the size of video RAM: 0 for 16K, 1 for 64K and 2 for 128K. While bit 3 is clear, <Msx:CopyFromVram>
;; and <Msx:CopyToVram> keep to its first 16K on screens 0 to 3; the turbo R's handbook has that the other way around.
;; In an MSX2+ and after, bit 0 is set while letters typed become kana, bit 4 for a screen of 256 lines, bit 5 for
;; screen 11, clear for 10, bit 6 when the rarer kanji are there, and bit 7 for katakana, not hiragana.
;; Also: MODE (MSX2TH)
ScreenFlags = $FAFC

;; Unused in an MSX2.
;; Also: NORUSE (MSX2TH)
Unused2 = $FAFD

;; Where the light pen is across, in the low byte. The high byte has the offset to subtract, and in bit 7 whether the
;; pen asked for the interrupt.
;; Also: XSAVE (MSX2TH)
LightPenX = $FAFE

;; Where the light pen is down, in the low byte. The high byte has the offset to subtract.
;; Also: YSAVE (MSX2TH)
LightPenY = $FB00

;; How the video chip combines the color it draws with what is there.
;; Also: LOGOPR (MSX2TH)
LogicalOperation = $FB02

;; What the extended BIOS has set up: bit 0 is set once its hook, <HookExtended>, can be called.
;; Also: HOKVLD (MSXDP)
HooksReady = $FB20

;; Up to four disk interfaces: the number of drives and the slot of each.
Interfaces = $FB21

;; What was at <HookTimer> before each interface set it: a slot and an address, 0 for none.
TimerCalls = $FB29

;; How many of PLAY's strings have ended, and bit 7 after the first pass.
;; Also: PRSCNT (MSXTDB)
PlayStringCount = $FB35

;; `PLAY`'s stack.
;; Also: SAVSP (MSXTDB)
PlaySavedStack = $FB36

;; The voice `PLAY` works on.
;; Also: VOICEN (MSXTDB)
PlayVoice = $FB38

;; A voice's volume during a rest.
;; Also: SAVVOL (MSX2TH)
PlaySavedVolume = $FB39

;; The characters left in a macro string.
;; Also: MCLLEN (MSXTDB)
MacroLength = $FB3B

;; The next character of a macro string.
;; Also: MCLPTR (MSXTDB)
MacroText = $FB3C

;; The queue whose voice the interrupt works on.
;; Also: QUEUEN (MSXTDB)
MusicQueue = $FB3E

;; A bit for each voice the interrupt is playing.
;; Also: MUSICF (MSXTDB)
MusicPlaying = $FB3F

;; How many `PLAY` statements wait in the queues.
;; Also: PLYCNT (MSXTDB)
PlaysWaiting = $FB40

;; Voice A's control block.
;; Also: VCBA (MSXTDB)
VoiceA = $FB41

;; Voice B's control block.
;; Also: VCBB (MSXTDB)
VoiceB = $FB66

;; Voice C's control block.
;; Also: VCBC (MSXTDB)
VoiceC = $FB8B

;; Not 0 to let SHIFT, CTRL, GRAPH and CODE together stop a program.
;; Also: ENSTOP (MSXTDB)
WarmStartEnabled = $FBB0

;; Not 0 while the BASIC program is a cartridge's, which CTRL+STOP must not stop.
;; Also: BASROM (MSXTDB)
ProgramInRom = $FBB1

;; For each screen line, 0 if it goes on in the next one.
;; Also: LINTTB (MSXTDB)
LineEnds = $FBB2

;; Where the line being typed started: its line, then its column.
;; Also: FSTPOS (MSXTDB)
InputStart = $FBCA

;; The character under the cursor.
;; Also: CODSAV (MSXTDB)
CursorCharacter = $FBCC

;; 1 while the bottom line shows keys 1 to 5, 0 for keys 6 to 10.
;; Also: FNKSWI (MSXTDB)
FunctionKeysHalf = $FBCD

;; For each function key, not 0 if ON KEY GOSUB traps it.
;; Also: FNKFLG (MSXTDB)
FunctionKeyTraps = $FBCE

;; How many of <KeyTraps> have an event to handle.
;; Also: ONGSBF (MSXTDB)
EventsWaiting = $FBD8

;; Not 0 once a key has clicked in this interrupt.
;; Also: CLIKFL (MSXTDB)
KeyClicked = $FBD9

;; The keyboard's rows as last acted on, a 0 bit for a key that is down.
;; Also: OLDKEY (MSXTDB)
OldKeys = $FBDA

;; The keyboard's rows as last read.
;; Also: NEWKEY (MSXTDB)
NewKeys = $FBE5

;; The keys typed and not yet read.
;; Also: KEYBUF (MSXTDB)
KeyBuffer = $FBF0

;; A line of the screen on its way.
;; Also: LINWRK (MSXTDB)
LineWork = $FC18

;; A character's pattern.
;; Also: PATWRK (MSXTDB)
PatternWork = $FC40

;; The lowest address of the RAM BASIC uses.
;; Also: BOTTOM (MSXTDB)
RamStart = $FC48

;; The first address above the memory BASIC may use, from CLEAR.
;; Also: HIMEM (MSXTDB)
HighMemory = $FC4A

;; The traps of events, a `Trap` each: the function keys' first, `ON KEY GOSUB`'s.
;; Also: TRPTBL (MSXTDB)
KeyTraps = $FC4C

;; The trap of CTRL+STOP, `ON STOP GOSUB`'s.
StopTrap = $FC6A

;; The trap of sprites that touch, `ON SPRITE GOSUB`'s.
SpriteTrap = $FC6D

;; The traps of the space bar and the joysticks' four buttons, `ON STRIG GOSUB`'s.
TriggerTraps = $FC70

;; The trap of the interval, `ON INTERVAL GOSUB`'s.
IntervalTrap = $FC7F

;; Room for eight more traps, for a cartridge's.
UnusedTraps = $FC82

;; Unused by this ROM.
;; Also: RTYCNT (MSXTDB)
RetryCount = $FC9A

;; 3 after CTRL+STOP, 4 after STOP, else 0.
;; Also: INTFLG (MSXTDB)
BreakFlag = $FC9B

;; The touch pad's Y.
;; Also: PADY (MSXTDB)
PadY = $FC9C

;; The touch pad's X.
;; Also: PADX (MSXTDB)
PadX = $FC9D

;; The count of interrupts, `TIME`.
;; Also: JIFFY (MSXTDB)
TickCount = $FC9E

;; ON INTERVAL's interrupts.
;; Also: INTVAL (MSXTDB)
IntervalLength = $FCA0

;; The interrupts left of ON INTERVAL's.
;; Also: INTCNT (MSXTDB)
IntervalCount = $FCA2

;; The time over which a wave read from tape is a 0's.
;; Also: LOWLIM (MSX2TH)
CassetteThreshold = $FCA4

;; The time in which a bit's half cycles are counted.
;; Also: WINWID (MSXTDB)
CassetteWindow = $FCA5

;; 1 after the byte that starts a graphic character.
;; Also: GRPHED (MSXTDB)
GraphicHeader = $FCA6

;; Where in an escape sequence the screen output is.
;; Also: ESCCNT (MSXTDB)
EscapeState = $FCA7

;; Not 0 while the editor inserts.
;; Also: INSFLG (MSXTDB)
InsertMode = $FCA8

;; Not 0 to show the cursor all the time.
;; Also: CSRSW (MSXTDB)
CursorShown = $FCA9

;; 0 for a block cursor, else an underline.
;; Also: CSTYLE (MSXTDB)
CursorStyle = $FCAA

;; Not 0 while CAPS LOCK is on.
;; Also: CAPST (MSXTDB)
CapsLock = $FCAB

;; The accent typed before a letter, 1 to 4, or 0.
;; Also: KANAST (MSXTDB)
DeadKey = $FCAC

;; Which layout a Japanese keyboard has.
;; Also: KANAMD (MSXTDB)
KeyboardLayout = $FCAD

;; Set to 0 when a file's error ends the loading of a program; this ROM never reads it.
;; Also: FLBMEM (MSXTDB)
ProgramLoadFlag = $FCAE

;; The screen's mode: 0 to 3 in the first MSXs, and 0 to 8 in an MSX2 and after. Screens 10 to 12 of an MSX2+ are 8 here
;; too.
;; Also: SCRMOD (MSXTDB)
ScreenMode = $FCAF

;; The last text mode, 0 or 1.
;; Also: OLDSCR (MSXTDB)
TextMode = $FCB0

;; A character returned to the cassette's file, or 0.
;; Also: CASPRV (MSXTDB)
CassetteReturned = $FCB1

;; What the turbo R keeps of <PauseControl>, in the place of <CassetteReturned>, which a machine without a cassette
;; doesn't need: bit 7 for the R800's light.
PauseSettings = $FCB1

;; The color of the border `PAINT` stops at.
;; Also: BRDATR (MSXTDB)
PaintBorder = $FCB2

;; A position's X.
;; Also: GXPOS (MSXTDB)
GraphicX = $FCB3

;; A position's Y.
;; Also: GYPOS (MSXTDB)
GraphicY = $FCB5

;; The last point's X.
;; Also: GRPACX (MSXTDB)
GraphicCursorX = $FCB7

;; The last point's Y.
;; Also: GRPACY (MSXTDB)
GraphicCursorY = $FCB9

;; DRAW's N in bit 6 and B in bit 7.
;; Also: DRWFLG (MSXTDB)
DrawFlags = $FCBB

;; DRAW's scale, in quarters, or 0 for none.
;; Also: DRWSCL (MSXTDB)
DrawScale = $FCBC

;; DRAW's angle, 0 to 3.
;; Also: DRWANG (MSXTDB)
DrawAngle = $FCBD

;; Whether `BLOAD` runs what it loads.
;; Also: RUNBNF (MSXTDB)
BinaryRun = $FCBE

;; The entry address of `BLOAD` and `BSAVE`.
;; Also: SAVENT (MSXTDB)
SaveEntry = $FCBF

;; For each primary slot, $80 if it is expanded.
;; Also: EXPTBL (MSXTDB)
ExpandedSlots = $FCC1

;; For each expanded slot, what its secondary slot register holds.
;; Also: SLTTBL (MSXTDB)
SecondarySlots = $FCC5

;; For each page of each slot, what a cartridge there has: bit 5 statements, bit 6 a device, bit 7 a BASIC program.
;; Also: SLTATR (MSXTDB)
SlotAttributes = $FCC9

;; Two bytes for each page of each slot, for its cartridge.
;; Also: SLTWRK (MSXTDB)
SlotWork = $FD09

;; The name of a cartridge's statement or device.
;; Also: PROCNM (MSXTDB)
StatementName = $FD89

;; Which of a cartridge's devices is meant.
;; Also: DEVICE (MSXTDB)
DeviceId = $FD99

;; Called at the start of every interrupt.
;; Also: H_KEYI (MSXTDB)
HookInterrupt = $FD9A

;; Called in every interrupt of the video chip.
;; Also: H_TIMI (MSXTDB)
HookTimer = $FD9F

;; Called before a character goes to the screen.
;; Also: H_CHPU (MSXTDB)
HookCharacterOut = $FDA4

;; Called before the cursor is shown.
;; Also: H_DSPC (MSXTDB)
HookShowCursor = $FDA9

;; Called before the cursor is taken away.
;; Also: H_ERAC (MSXTDB)
HookHideCursor = $FDAE

;; Called before the function keys are shown.
;; Also: H_DSPF (MSXTDB)
HookShowFunctionKeys = $FDB3

;; Called before the function keys are taken away.
;; Also: H_ERAF (MSXTDB)
HookHideFunctionKeys = $FDB8

;; Called before the screen goes back to text.
;; Also: H_TOTE (MSXTDB)
HookTextScreen = $FDBD

;; Called before a key is waited for.
;; Also: H_CHGE (MSXTDB)
HookCharacterIn = $FDC2

;; Called before the font goes to video RAM.
;; Also: H_INIP (MSXTDB)
HookLoadFont = $FDC7

;; Called for each key that goes down, with its number in A.
;; Also: H_KEYC (MSXTDB)
HookKeyDown = $FDCC

;; Called for a key that `PlainKey` takes.
;; Also: H_KYEA (MSXTDB)
HookKeyEasy = $FDD1

;; Called by the non-maskable interrupt.
;; Also: H_NMI (MSX2TH)
HookNmi = $FDD6

;; Called before a program line is typed.
;; Also: H_PINL (MSXTDB)
HookProgramLine = $FDDB

;; Called before a line is typed after a question mark.
;; Also: H_QINL (MSXTDB)
HookQuestionLine = $FDE0

;; Called before a line is typed.
;; Also: H_INLI (MSXTDB)
HookInputLine = $FDE5

;; Called for `ON` without ERROR, before the word after it is looked at.
;; Also: H_ONGO (MSXTDB)
HookOnEvent = $FDEA

;; Called by `DSKO$`.
;; Also: H_DSKO (MSXTDB)
HookDskoStatement = $FDEF

;; Called by SET.
;; Also: H_SETS (MSXTDB)
HookSetStatement = $FDF4

;; Called by NAME.
;; Also: H_NAME (MSXTDB)
HookNameStatement = $FDF9

;; Called by KILL.
;; Also: H_KILL (MSXTDB)
HookKillStatement = $FDFE

;; Called by IPL.
;; Also: H_IPL (MSXTDB)
HookIplStatement = $FE03

;; Called by COPY.
;; Also: H_COPY (MSXTDB)
HookCopyStatement = $FE08

;; Called by CMD.
;; Also: H_CMD (MSXTDB)
HookCmdStatement = $FE0D

;; Called by DSKF.
;; Also: H_DSKF (MSXTDB)
HookDskfFunction = $FE12

;; Called by `DSKI$`.
;; Also: H_DSKI (MSXTDB)
HookDskiFunction = $FE17

;; Called by `ATTR$`.
;; Also: H_ATTR (MSXTDB)
HookAttrFunction = $FE1C

;; Called by LSET.
;; Also: H_LSET (MSXTDB)
HookLsetStatement = $FE21

;; Called by RSET.
;; Also: H_RSET (MSXTDB)
HookRsetStatement = $FE26

;; Called by FIELD.
;; Also: H_FIEL (MSXTDB)
HookFieldStatement = $FE2B

;; Called by `MKI$`.
;; Also: H_MKI (MSXTDB)
HookMkiFunction = $FE30

;; Called by `MKS$`.
;; Also: H_MKS (MSXTDB)
HookMksFunction = $FE35

;; Called by `MKD$`.
;; Also: H_MKD (MSXTDB)
HookMkdFunction = $FE3A

;; Called by CVI.
;; Also: H_CVI (MSXTDB)
HookCviFunction = $FE3F

;; Called by CVS.
;; Also: H_CVS (MSXTDB)
HookCvsFunction = $FE44

;; Called by CVD.
;; Also: H_CVD (MSXTDB)
HookCvdFunction = $FE49

;; Called when a disk's file is taken for use.
;; Also: H_GETP (MSXTDB)
HookFileBlock = $FE4E

;; Called when output is sent to a file.
;; Also: H_SETF (MSXTDB)
HookSelectFile = $FE53

;; Called when OPEN has read its file's number.
;; Also: H_NOFO (MSXTDB)
HookOpenNumber = $FE58

;; Called when a file is opened.
;; Also: H_NULO (MSXTDB)
HookOpenFile = $FE5D

;; Called when a disk's file is closed.
;; Also: H_NTFL (MSXTDB)
HookCloseFile = $FE62

;; Called by MERGE and LOAD.
;; Also: H_MERG (MSXTDB)
HookMergeStatement = $FE67

;; Called by SAVE.
;; Also: H_SAVE (MSXTDB)
HookSaveStatement = $FE6C

;; Called when a program is saved as tokens.
;; Also: H_BINS (MSXTDB)
HookSaveTokens = $FE71

;; Called when a program is loaded as tokens.
;; Also: H_BINL (MSXTDB)
HookLoadTokens = $FE76

;; Called by FILES.
;; Also: H_FILE (MSXTDB)
HookFilesStatement = $FE7B

;; Called by GET and PUT for a disk's file.
;; Also: H_DGET (MSXTDB)
HookGetStatement = $FE80

;; Called when a byte goes to a disk's file.
;; Also: H_FILO (MSXTDB)
HookFileOut = $FE85

;; Called when a byte comes from a disk's file.
;; Also: H_INDS (MSXTDB)
HookFileIn = $FE8A

;; Called to go back to the drive in use before.
;; Also: H_RSLF (MSXTDB)
HookSelectOldDrive = $FE8F

;; Called to remember the drive in use, before LOC, LOF, EOF and FPOS.
;; Also: H_SAVD (MSXTDB)
HookSaveDrive = $FE94

;; Called by LOC.
;; Also: H_LOC (MSXTDB)
HookLocFunction = $FE99

;; Called by LOF.
;; Also: H_LOF (MSXTDB)
HookLofFunction = $FE9E

;; Called by EOF.
;; Also: H_EOF (MSXTDB)
HookEofFunction = $FEA3

;; Called by FPOS.
;; Also: H_FPOS (MSXTDB)
HookFposFunction = $FEA8

;; Called when a byte read from a disk's file is given back.
;; Also: H_BAKU (MSXTDB)
HookReturnFileByte = $FEAD

;; Called when a file name is read for its device.
;; Also: H_PARD (MSXTDB)
HookDeviceName = $FEB2

;; Called when a file name has no device.
;; Also: H_NODE (MSXTDB)
HookNoDevice = $FEB7

;; Called when a device's name may be a disk's.
;; Also: H_POSD (MSXTDB)
HookPossibleDisk = $FEBC

;; For a device's name that is not one of the ROM's; nothing in this ROM calls it.
;; Also: H_DEVN (MSXTDB)
HookUnknownDevice = $FEC1

;; Called when a device's routine is called.
;; Also: H_GEND (MSXTDB)
HookDeviceCall = $FEC6

;; Called when RUN and NEW clear the variables.
;; Also: H_RUNC (MSXTDB)
HookClearForRun = $FECB

;; Called when the variables are cleared.
;; Also: H_CLEA (MSXTDB)
HookClearVariables = $FED0

;; Called when the variables' types are set to double.
;; Also: H_LOPD (MSXTDB)
HookDefaultTypes = $FED5

;; Called when the stack is reset.
;; Also: H_STKE (MSXTDB)
HookResetStack = $FEDA

;; Called when output's destination is asked for.
;; Also: H_ISFL (MSXTDB)
HookIsFileOutput = $FEDF

;; Called before a character is output.
;; Also: H_OUTD (MSXTDB)
HookOutputCharacter = $FEE4

;; Called before a new line is output.
;; Also: H_CRDO (MSXTDB)
HookNewLine = $FEE9

;; Called before a program's line is read from a file.
;; Also: H_DSKC (MSXTDB)
HookReadFileLine = $FEEE

;; Called before a line is drawn.
;; Also: H_DOGR (MSXTDB)
HookDrawLine = $FEF3

;; Called when a program ends.
;; Also: H_PRGE (MSXTDB)
HookProgramEnd = $FEF8

;; Called before an error's message.
;; Also: H_ERRP (MSXTDB)
HookShowError = $FEFD

;; Called before an error's message.
;; Also: H_ERRF (MSXTDB)
HookErrorMessage = $FF02

;; Called before the prompt.
;; Also: H_READ (MSXTDB)
HookReady = $FF07

;; Called when a line is about to be typed.
;; Also: H_MAIN (MSXTDB)
HookMainLoop = $FF0C

;; Called for a typed or loaded line made into tokens, before it is stored or runs.
;; Also: H_DIRD (MSXTDB)
HookLineEntered = $FF11

;; Called after a program line changes.
;; Also: H_FINI (MSXTDB)
HookAfterLineChange = $FF16

;; Called after the program is linked again.
;; Also: H_FINE (MSXTDB)
HookLineChanged = $FF1B

;; Called before a line is made tokens.
;; Also: H_CRUN (MSXTDB)
HookCrunch = $FF20

;; Called when the tokenizer looks a word up.
;; Also: H_CRUS (MSXTDB)
HookCrunchWord = $FF25

;; Called when the tokenizer has found a word.
;; Also: H_ISRE (MSXTDB)
HookCrunchToken = $FF2A

;; Called for a word's token, before it is looked up among those that a line number may follow.
;; Also: H_NTFN (MSXTDB)
HookCrunchLineToken = $FF2F

;; Called when no word fits.
;; Also: H_NOTR (MSXTDB)
HookCrunchName = $FF34

;; Called by FOR.
;; Also: H_SNGF (MSXTDB)
HookForStatement = $FF39

;; Called before each statement.
;; Also: H_NEWS (MSXTDB)
HookNewStatement = $FF3E

;; Called when a statement is run.
;; Also: H_GONE (MSXTDB)
HookExecute = $FF43

;; Called when the next character is read.
;; Also: H_CHRG (MSXTDB)
HookNextCharacter = $FF48

;; Called by RETURN.
;; Also: H_RETU (MSXTDB)
HookReturnStatement = $FF4D

;; Called by PRINT.
;; Also: H_PRTF (MSXTDB)
HookPrintStatement = $FF52

;; Called at a comma in `PRINT`.
;; Also: H_COMP (MSXTDB)
HookPrintComma = $FF57

;; Called when PRINT ends.
;; Also: H_FINP (MSXTDB)
HookPrintEnd = $FF5C

;; Called when INPUT's reply is wrong.
;; Also: H_TRMN (MSXTDB)
HookInputError = $FF61

;; Called before each operand of an expression.
;; Also: H_FRME (MSXTDB)
HookFormula = $FF66

;; Called after an operand.
;; Also: H_NTPL (MSXTDB)
HookFormulaOperator = $FF6B

;; Called before an operand.
;; Also: H_EVAL (MSXTDB)
HookFormulaOperand = $FF70

;; Called before a function of one value other than SGN, INT and ABS.
;; Also: H_OKNO (MSXTDB)
HookMathFunction = $FF75

;; Called before a function's routine is found in BASIC's table of them.
;; Also: H_FING (MSXTDB)
HookFunctionCall = $FF7A

;; Called when a statement starts with a function's word other than `MID$`, STRIG and INTERVAL.
;; Also: H_ISMI (MSXTDB)
HookFunctionStatement = $FF7F

;; Called by WIDTH.
;; Also: H_WIDT (MSXTDB)
HookWidthStatement = $FF84

;; Called by LIST.
;; Also: H_LIST (MSXTDB)
HookListStatement = $FF89

;; Called before a word is listed.
;; Also: H_BUFL (MSXTDB)
HookListWord = $FF8E

;; Called before a value becomes an integer.
;; Also: H_FRQI (MSXTDB)
HookToInteger = $FF93

;; Called before line numbers become addresses.
;; Also: H_SCNE (MSXTDB)
HookLinesToPointers = $FF98

;; Called before a temporary string is freed.
;; Also: H_FRET (MSXTDB)
HookFreeTemporary = $FF9D

;; Called before a variable is looked up.
;; Also: H_PTRG (MSXTDB)
HookFindVariable = $FFA2

;; Called by the entry for reading and writing disk sectors.
;; Also: H_PHYD (MSXTDB)
HookDiskSectors = $FFA7

;; Called by the entry for formatting a disk.
;; Also: H_FORM (MSXTDB)
HookFormatDisk = $FFAC

;; Called by every error.
;; Also: H_ERRO (MSXTDB)
HookError = $FFB1

;; Called before a character goes to the printer.
;; Also: H_LPTO (MSXTDB)
HookPrinterOut = $FFB6

;; Called before the printer is asked if it is ready.
;; Also: H_LPTS (MSXTDB)
HookPrinterStatus = $FFBB

;; Called by SCREEN.
;; Also: H_SCRE (MSXTDB)
HookScreenStatement = $FFC0

;; Called by PLAY.
;; Also: H_PLAY (MSXTDB)
HookPlayStatement = $FFC5

;; The entry of the extended BIOS, by which programs reach a cartridge's services, with a device in D and a function in
;; E: five bytes, as for the hooks after it.
;; Also: FCALL (MSX2TH), EXTBIO (MSXDP)
HookExtended = $FFCA

;; Called before a disk transfer that needs the interrupts off for long.
;; Also: DISINT (MSX2TH)
HookStopInterrupts = $FFCF

;; Called after such a transfer.
;; Also: ENAINT (MSX2TH)
HookStartInterrupts = $FFD4

;; What the V9938's registers 8 to 23 hold.
;; Also: RG8SAV (MSX2TH)
VdpRegister8 = $FFE7

;; What the V9958's register 25 holds.
;; Also: RG25SA (MSXTRH)
VdpRegister25 = $FFFA

;; Where the turbo R's change of the processor keeps the stack pointer.
SavedProcessorStack = $FFFD

;; An expanded slot's secondary slot register, which reads back inverted.
SecondarySlotRegister = $FFFF

