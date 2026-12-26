; retrocore: style=strict
;; The IIc disk drive firmware's equates: what it keeps in page zero, its tables and its nibbles, and the drive's
;; switches.

.include "../../DiskII/Switches.asm"

;; Starting from a disk: the firmware of port 6, and in the first ROM port 7's for the external drive.
.scope DiskBoot

;; What <DiskBoot::ReadSector> counts down from 0 (256) before it gives up: each 255 nibbles that pass, and each time it
;; starts to look for a field.
Retries = $03

;; The pointer to the page the sector goes to, low byte first (2 bytes).
BufferPointer = LowResBase

;; The disk port's slot times 16, $60: added to the switches' addresses to reach the port's.
;; Also: SLOTZ (IICREF84)
SlotTimes16 = ScrollBaseHigh

;; Scratch: the nibble being tested, the odd bits of a 4-and-4 pair, or a count.
;; Also: BOOTTMP (IICREF84)
Scratch = Address1

;; The sector <DiskBoot::ReadSector> looks for.
Sector = Address1High

;; The byte of the address field just read: at its end, the track.
FoundTrack = Address3

;; The track <DiskBoot::ReadSector> looks for.
Track = Address3High

;; X for the boot sector, which programs take as the slot times 16: <DISK_SLOT> for the built-in drive and
;; <EXTERNAL_DRIVE> for the external one. The firmware's own switches are always at <DiskBoot::SlotTimes16>.
;; Also: BOOTDEV (IICREF84)
BootDevice = $4F

;; 86 values, each the low bit pairs of three bytes, $0300-$0355.
;; Also: NBUF1 (IICREF84)
LowBits = $0300

;; The six-bit value of each nibble from $96, stored from here and indexed by the nibble less $80.
;; Also: DNIBL (IICREF84)
NibbleValues = $0356

;; <DiskBoot::NibbleValues> indexed by the nibble itself.
ReadTranslate = NibbleValues - $80

;; Where the message that the disk does not start goes on the text screen: line 23, from the 12th column.
;; Also: BOOTSCRN (IICREF84)
MessageLine = $07DB

;; Where the boot sector goes; its first byte is the number of sectors to read.
BootSector = $0800

;; The disk port's slot times 16.
DISK_SLOT = $60

;; <DiskBoot::BootDevice> for the external drive.
EXTERNAL_DRIVE = $E0

;; The first nibble of every field's prologue, D5.
PROLOGUE_FIRST = $D5

;; The second nibble of every field's prologue, AA.
PROLOGUE_SECOND = $AA

;; The third nibble of an address field's prologue.
ADDRESS_MARK = $96

;; The third nibble of a data field's prologue.
DATA_MARK = $AD

;; The nibbles of low bits in a data field: 256 pairs, three to a nibble.
LOW_BITS_SIZE = 86

;; The delay between steps of the head, about 20 milliseconds, for <Delay>.
STEP_DELAY = $56

;; The count of the half-track steps out to track 0: 81, down to 0.
STEP_COUNT = 80

.endscope
