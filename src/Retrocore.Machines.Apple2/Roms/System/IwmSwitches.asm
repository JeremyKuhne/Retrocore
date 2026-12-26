; retrocore: style=strict
;; The switches of the disk controller that the Apple IIgs and the IIc Plus have in slot 6's place, the IWM.

;; The switches of the built-in IWM, in slot 6. Reading one, or writing it, turns it.
.scope Iwm

;; Turns phase 0 off: CA0.
Phase0Off = $C0E0

;; Turns phase 0 on: CA0.
Phase0On = $C0E1

;; Turns phase 1 off: CA1.
Phase1Off = $C0E2

;; Turns phase 1 on: CA1.
Phase1On = $C0E3

;; Turns phase 2 off: CA2.
Phase2Off = $C0E4

;; Turns phase 2 on: CA2.
Phase2On = $C0E5

;; Turns phase 3 off: LSTRB.
Phase3Off = $C0E6

;; Turns phase 3 on: LSTRB, which gives the drive the command.
Phase3On = $C0E7

;; Turns the drive line off.
MotorOff = $C0E8

;; Turns the drive line on.
MotorOn = $C0E9

;; Selects drive 1.
SelectDrive1 = $C0EA

;; Selects drive 2.
SelectDrive2 = $C0EB

;; Turns Q6 off: the data register, or the handshake with Q7 on, whose bit 7 is set when the IWM can take a byte, and
;; bit 6 while it has one to write.
DataLatch = $C0EC

;; Turns Q6 on: the status register, or with Q7 on the data to write.
LoadLatch = $C0ED

;; Turns Q7 off.
ReadMode = $C0EE

;; Turns Q7 on.
WriteMode = $C0EF

.endscope
