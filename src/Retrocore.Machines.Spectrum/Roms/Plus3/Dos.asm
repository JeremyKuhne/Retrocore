; retrocore: style=strict

;; What +3DOS in ROM 2 does for the other ROMs and for programs: its jump table, with the names of the +3's manual, and
;; the macro that calls it from ROM 1.
;;
;; The addresses are those of `Plus3Dos.asm`. A test checks them.
.scope Dos

;; Sets +3DOS up.
;; Also: DOS_INITIALISE (SPECP3)
InitializeDos = $0100

;; Gives the version of +3DOS.
;; Also: DOS_VERSION (SPECP3)
GetVersion = $0103

;; Opens or creates a file.
;; Also: DOS_OPEN (SPECP3)
OpenFile = $0106

;; Closes a file.
;; Also: DOS_CLOSE (SPECP3)
CloseFile = $0109

;; Gives a file up, without writing what is left.
;; Also: DOS_ABANDON (SPECP3)
AbandonFile = $010C

;; Gives the address of a file's header.
;; Also: DOS_REF_HEAD (SPECP3)
GetHeader = $010F

;; Reads bytes from a file.
;; Also: DOS_READ (SPECP3)
ReadFile = $0112

;; Writes bytes to a file.
;; Also: DOS_WRITE (SPECP3)
WriteFile = $0115

;; Reads a byte from a file.
;; Also: DOS_BYTE_READ (SPECP3)
ReadByte = $0118

;; Writes a byte to a file.
;; Also: DOS_BYTE_WRITE (SPECP3)
WriteByte = $011B

;; Reads entries of the directory.
;; Also: DOS_CATALOG (SPECP3)
ReadCatalog = $011E

;; Gives how much room a disk has left.
;; Also: DOS_FREE_SPACE (SPECP3)
GetFreeSpace = $0121

;; Deletes files.
;; Also: DOS_DELETE (SPECP3)
DeleteFiles = $0124

;; Renames a file.
;; Also: DOS_RENAME (SPECP3)
RenameFile = $0127

;; Runs the program in the first sector of the disk in drive A.
;; Also: DOS_BOOT (SPECP3)
StartDisk = $012A

;; Sets the drive for names without one.
;; Also: DOS_SET_DRIVE (SPECP3)
SetDrive = $012D

;; Sets the user area for names without one.
;; Also: DOS_SET_USER (SPECP3)
SetUser = $0130

;; Gives the place in a file.
;; Also: DOS_GET_POSITION (SPECP3)
GetPosition = $0133

;; Sets the place in a file.
;; Also: DOS_SET_POSITION (SPECP3)
SetPosition = $0136

;; Gives where a file ends.
;; Also: DOS_GET_EOF (SPECP3)
GetEnd = $0139

;; Gives the buffers of the cache and drive M in pages 1, 3, 4 and 6.
;; Also: DOS_GET_1346 (SPECP3)
GetMemoryUse = $013C

;; Sets the buffers of the cache and drive M in pages 1, 3, 4 and 6.
;; Also: DOS_SET_1346 (SPECP3)
SetMemoryUse = $013F

;; Writes what the cache has for a drive.
;; Also: DOS_FLUSH (SPECP3)
FlushDrive = $0142

;; Changes how an open file can be used.
;; Also: DOS_SET_ACCESS (SPECP3)
SetAccess = $0145

;; Changes files' attributes.
;; Also: DOS_SET_ATTRIBUTES (SPECP3)
SetAttributes = $0148

;; Opens a drive as one file.
;; Also: DOS_OPEN_DRIVE (SPECP3)
OpenDrive = $014B

;; Sets the routine that asks about an error.
;; Also: DOS_SET_MESSAGE (SPECP3)
SetMessage = $014E

;; Gives the address of a drive's parameter block.
;; Also: DOS_REF_XDPB (SPECP3)
GetDriveBlock = $0151

;; Makes drive B unit 0 or 1.
;; Also: DOS_MAP_B (SPECP3)
MapDriveB = $0154

;; Tests whether there is a disk interface.
;; Also: DD_INTERFACE (SPECP3)
TestInterface = $0157

;; Sets the disk driver up.
;; Also: DD_INIT (SPECP3)
InitializeDriver = $015A

;; Sets the drives' times.
;; Also: DD_SETUP (SPECP3)
SetTimes = $015D

;; Sets how often a sector is tried.
;; Also: DD_SET_RETRY (SPECP3)
SetRetries = $0160

;; Reads a sector.
;; Also: DD_READ_SECTOR (SPECP3)
ReadSector = $0163

;; Writes a sector.
;; Also: DD_WRITE_SECTOR (SPECP3)
WriteSector = $0166

;; Compares a sector with the memory.
;; Also: DD_CHECK_SECTOR (SPECP3)
CheckSector = $0169

;; Formats a track.
;; Also: DD_FORMAT (SPECP3)
FormatTrack = $016C

;; Reads a sector's identifier.
;; Also: DD_READ_ID (SPECP3)
ReadSectorId = $016F

;; Tests whether a disk fits the drive.
;; Also: DD_TEST_UNSUITABLE (SPECP3)
TestUnsuitable = $0172

;; Finds out a disk's format.
;; Also: DD_LOGIN (SPECP3)
LogIn = $0175

;; Sets a standard format in a parameter block.
;; Also: DD_SEL_FORMAT (SPECP3)
SelectFormat = $0178

;; Tests whether there is a second drive.
;; Also: DD_ASK_1 (SPECP3)
TestDriveB = $017B

;; Gives a drive's status.
;; Also: DD_DRIVE_STATUS (SPECP3)
GetDriveStatus = $017E

;; Gives what kind a drive is.
;; Also: DD_EQUIPMENT (SPECP3)
GetEquipment = $0181

;; Sets a routine that changes sectors' identifiers.
;; Also: DD_ENCODE (SPECP3)
SetEncoder = $0184

;; Makes a parameter block from a disk specification.
;; Also: DD_L_XDPB (SPECP3)
MakeDriveBlock = $0187

;; Makes CP/M's part of a parameter block from a disk specification.
;; Also: DD_L_DPB (SPECP3)
MakeShortDriveBlock = $018A

;; Moves a drive to a track.
;; Also: DD_L_SEEK (SPECP3)
SeekTrack = $018D

;; Does a command of the controller that reads.
;; Also: DD_L_READ (SPECP3)
ReadController = $0190

;; Does a command of the controller that writes.
;; Also: DD_L_WRITE (SPECP3)
WriteController = $0193

;; Turns the motors on, and waits.
;; Also: DD_L_ON_MOTOR (SPECP3)
MotorOn = $0196

;; Has the motors turned off after a time.
;; Also: DD_L_T_OFF_MOTOR (SPECP3)
StartMotorTimer = $0199

;; Turns the motors off.
;; Also: DD_L_OFF_MOTOR (SPECP3)
MotorOff = $019C

;; Asks what to do about an error, for <SetMessage>. It isn't in the jump table.
AskAboutError = $244E

;; Asks for a disk to be put in drive A for the other drive, for <MapDriveB>. It isn't in the jump table.
AskForDisk = $2455

.endscope

;; Calls a routine of +3DOS from ROM 1, which comes back with that in place. `UseDosStack` has been called before.
;; Parameters:
;; - routine: the routine, of <Dos>
.macro CallDos routine
    CALL CallDosRom
    .word routine
.endmacro
