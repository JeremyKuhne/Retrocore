; retrocore: style=strict
;; Macintosh 64K ROM: its own variables
;;
;; Low memory that this ROM uses for something else than the Macintosh Plus's does. PlusRom.Variables.asm has the
;; others.

;; Not 0 for a processor that isn't a 68000, by the name of the later ROMs' variable: a byte. This ROM never sets it, so
;; only <PassBlock> looks at what the system has put there.
CPUFlag = $012F

;; The type of the keyboard that was used last: a byte.
KbdType = $021E

;; The next block of a flat volume's directory for <NextListBlock> to read: a word.
ListNext = $0342

;; The disk's block that a volume's information is in: a word. This ROM only reads it.
InformationBlock = $034C

;; The registers of the call that the File Manager runs while it waits for the disk, D1 to D7 and A0 to A6: see
;; <KeepCallRegisters>.
FileRegisters = $036A

;; Above 0 while <FindRoomAndWait> waits for <FindListRoom>, and then what that gave: a word.
RoomResult = $03A2

;; What the File Manager keeps in memory while it waits for the disk: where <FindFileToChange> goes back to, the room
;; that <FindListRoom> found, or how many bytes <ReadFile> is to read.
FileKept = $03DE

;; The routine that gives <InitGraf> the screen's address, <GetScreenAddress>.
ScreenAddressRoutine = $080C

;; The routine that gives <InitGraf> the screen's size, <GetScreenSize>.
ScreenSizeRoutine = $0810
