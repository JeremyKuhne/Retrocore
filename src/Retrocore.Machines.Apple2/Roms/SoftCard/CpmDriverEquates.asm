; retrocore: style=strict
;; SoftCard CP/M 2.20 and 2.20B: the disk driver's variables
;;
;; The driver includes DOS 3.3's nibble routines (../Dos), so its variables have the names those routines use, and lie
;; where DOS's do: in zero-page bytes the Monitor also uses, which the Z80 sees from $F000, and in slot 0's "screen
;; holes", bytes of the text screen's memory that it never shows. Dos/RwtsEquates.asm is DOS's version of this file; it
;; has the formatter's variables too, which this driver doesn't need.

; The Disk II controller's switches, from <Phase0Off> to <WriteMode>.
.include "../DiskII/Switches.asm"

;; The pointer to the sector's 256 bytes (2 bytes), which <Cpm::Rwts> copies from the request.
;; Also: BUF (DOS33, DOS31)
SectorBuffer = Address2

;; The address field just read, four bytes from $2C: the checksum, the sector, the track and the volume.
;;
;; <DiskII::ReadAddressField> stores them from the volume down.
;; See: <Cpm::FoundSector>, <Cpm::FoundTrack>, <Cpm::FoundVolume>
;; Also: CSSTV (DOS33, DOS31)
AddressField = HorizontalLineEnd

;; The half-track the selected drive's head is on, while <DiskII::MoveHead> moves it; after <Cpm::SeekTrack>, the
;; track. It is slot 0's screen-hole byte at $0478.
;; Also: CURTRK (DOS33, DOS31)
CurrentTrack = $0478

;; The low byte of the motor's count, to which <DiskII::Wait> adds 1 for every 100 microseconds it waits.
;;
;; <Cpm::Rwts> starts the count below zero when it turns a motor on, so that the time spent seeking counts toward the
;; motor's start.
;; Also: MONTIMEL (DOS33, DOS31)
MotorTime = SavedX

;; The high byte of the motor's count at <MotorTime>, which is 0 once the motor is up to speed.
;; Also: MONTIMEH (DOS33, DOS31)
MotorTimeHigh = SavedY

;; The half-track <DiskII::MoveHead> is moving the head to, and after the seek the half-track it is on.
;; Also: TRKN (DOS33, DOS31)
TargetHalfTrack = ScrollBase

;; DOS's count of the bytes <DiskII::PostNibble> rebuilds. The driver doesn't use it: it always rebuilds 256.
;; Also: T0 (DOS33, DOS31)
RebuildCount = LowResBase
