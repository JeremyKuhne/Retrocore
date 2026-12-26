; retrocore: style=strict

;; What +3DOS in ROM 2 does for the other ROMs and for programs: its jump table, with the names of the +3's manual, and the
;; macro that calls it from ROM 1.
;;
;; The addresses are those of `Plus3Dos.asm`. A test checks them.
.scope Dos

;; Sets +3DOS up.
;; Also: DOS INITIALISE (SPECP3)
InitializeDos = $0100

;; Gives the version of +3DOS.
;; Also: DOS VERSION (SPECP3)
GetVersion = $0103

;; Opens or creates a file.
;; Also: DOS OPEN (SPECP3)
OpenFile = $0106

;; Closes a file.
;; Also: DOS CLOSE (SPECP3)
CloseFile = $0109

;; Gives a file up, without writing what is left.
;; Also: DOS ABANDON (SPECP3)
AbandonFile = $010C

;; Gives the address of a file's header.
;; Also: DOS REF HEAD (SPECP3)
GetHeader = $010F

;; Reads bytes from a file.
;; Also: DOS READ (SPECP3)
ReadFile = $0112

;; Writes bytes to a file.
;; Also: DOS WRITE (SPECP3)
WriteFile = $0115

;; Reads a byte from a file.
;; Also: DOS BYTE READ (SPECP3)
ReadByte = $0118

;; Writes a byte to a file.
;; Also: DOS BYTE WRITE (SPECP3)
WriteByte = $011B

;; Reads entries of the directory.
;; Also: DOS CATALOG (SPECP3)
ReadCatalog = $011E

;; Gives how much room a disk has left.
;; Also: DOS FREE SPACE (SPECP3)
GetFreeSpace = $0121

;; Deletes files.
;; Also: DOS DELETE (SPECP3)
DeleteFiles = $0124

;; Renames a file.
;; Also: DOS RENAME (SPECP3)
RenameFile = $0127

;; Runs the program in the first sector of the disk in drive A.
;; Also: DOS BOOT (SPECP3)
StartDisk = $012A

;; Sets the drive for names without one.
;; Also: DOS SET DRIVE (SPECP3)
SetDrive = $012D

;; Sets the user area for names without one.
;; Also: DOS SET USER (SPECP3)
SetUser = $0130

;; Gives the place in a file.
;; Also: DOS GET POSITION (SPECP3)
GetPosition = $0133

;; Sets the place in a file.
;; Also: DOS SET POSITION (SPECP3)
SetPosition = $0136

;; Gives where a file ends.
;; Also: DOS GET EOF (SPECP3)
GetEnd = $0139

;; Gives the pages for the cache and drive M.
;; Also: DOS GET 1346 (SPECP3)
GetMemoryUse = $013C

;; Sets the pages for the cache and drive M.
;; Also: DOS SET 1346 (SPECP3)
SetMemoryUse = $013F

;; Writes what the cache has for a drive.
;; Also: DOS FLUSH (SPECP3)
FlushDrive = $0142

;; Changes how an open file can be used.
;; Also: DOS SET ACCESS (SPECP3)
SetAccess = $0145

;; Changes files' attributes.
;; Also: DOS SET ATTRIBUTES (SPECP3)
SetAttributes = $0148

;; Opens a drive as one file.
;; Also: DOS OPEN DRIVE (SPECP3)
OpenDrive = $014B

;; Sets the routine that asks about an error.
;; Also: DOS SET MESSAGE (SPECP3)
SetMessage = $014E

;; Gives the address of a drive's parameter block.
;; Also: DOS REF XDPB (SPECP3)
GetDriveBlock = $0151

;; Makes drive B unit 0 or 1.
;; Also: DOS MAP B (SPECP3)
MapDriveB = $0154

;; Tests whether there is a disk interface.
;; Also: DD INTERFACE (SPECP3)
TestInterface = $0157

;; Sets the disk driver up.
;; Also: DD INIT (SPECP3)
InitializeDriver = $015A

;; Sets the drives' times.
;; Also: DD SETUP (SPECP3)
SetTimes = $015D

;; Sets how often a sector is tried.
;; Also: DD SET RETRY (SPECP3)
SetRetries = $0160

;; Reads a sector.
;; Also: DD READ SECTOR (SPECP3)
ReadSector = $0163

;; Writes a sector.
;; Also: DD WRITE SECTOR (SPECP3)
WriteSector = $0166

;; Compares a sector with the memory.
;; Also: DD CHECK SECTOR (SPECP3)
CheckSector = $0169

;; Formats a track.
;; Also: DD FORMAT (SPECP3)
FormatTrack = $016C

;; Reads a sector's identifier.
;; Also: DD READ ID (SPECP3)
ReadSectorId = $016F

;; Tests whether a disk fits the drive.
;; Also: DD TEST UNSUITABLE (SPECP3)
TestUnsuitable = $0172

;; Finds out a disk's format.
;; Also: DD LOGIN (SPECP3)
LogIn = $0175

;; Sets a standard format in a parameter block.
;; Also: DD SEL FORMAT (SPECP3)
SelectFormat = $0178

;; Tests whether there is a second drive.
;; Also: DD ASK 1 (SPECP3)
TestDriveB = $017B

;; Gives a drive's status.
;; Also: DD DRIVE STATUS (SPECP3)
GetDriveStatus = $017E

;; Gives what kind a drive is.
;; Also: DD EQUIPMENT (SPECP3)
GetEquipment = $0181

;; Sets a routine that changes sectors' identifiers.
;; Also: DD ENCODE (SPECP3)
SetEncoder = $0184

;; Makes a parameter block from a disk specification.
;; Also: DD L XDPB (SPECP3)
MakeDriveBlock = $0187

;; Makes CP/M's part of a parameter block from a disk specification.
;; Also: DD L DPB (SPECP3)
MakeShortDriveBlock = $018A

;; Moves a drive to a track.
;; Also: DD L SEEK (SPECP3)
SeekTrack = $018D

;; Does a command of the controller that reads.
;; Also: DD L READ (SPECP3)
ReadController = $0190

;; Does a command of the controller that writes.
;; Also: DD L WRITE (SPECP3)
WriteController = $0193

;; Turns the motors on, and waits.
;; Also: DD L ON MOTOR (SPECP3)
MotorOn = $0196

;; Has the motors turned off after a time.
;; Also: DD L T OFF MOTOR (SPECP3)
StartMotorTimer = $0199

;; Turns the motors off.
;; Also: DD L OFF MOTOR (SPECP3)
MotorOff = $019C

;; Asks what to do about an error, for <SetMessage>. It isn't in the jump table.
AskAboutError = $244E

;; Asks for a disk to be put in drive A for the other drive, for <MapDriveB>. It isn't in the jump table.
AskForDisk = $2455

.endscope

;; Calls a routine of +3DOS from ROM 1, which comes back with that in place. <UseDosStack> has been called before.
;; Parameters:
;; - routine: the routine, of <Dos>
.macro CallDos routine
    CALL CallDosRom
    .word routine
.endmacro
