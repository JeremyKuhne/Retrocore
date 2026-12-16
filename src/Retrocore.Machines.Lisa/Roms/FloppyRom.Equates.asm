; retrocore: style=strict
;; LISA FLOPPY DISK CONTROLLER: THE SHARED RAM AND THE LATCHES
;;
;; What the controller's 6504 sees below its ROM: the 1K of RAM it shares with the 68000 at $0000-$03FF, which the
;; 68000 sees at the odd bytes of $FCC001-$FCC7FF, and the board's sixteen latches at $0400-$041F. The I/O block's
;; names follow the Lisa Hardware Reference Manual (LHRM83), figure 6-6a, as far as the Lisa 2's ROM uses them.

; The I/O block, where the 68000 gives the controller a command and finds its results (LHRM83, figure 6-6a).

;; The command: bit 7 set when one waits. $81 runs the function in <Function>; $83-$89 are commands of their own
;; (<Commands>). The controller clears it when it takes the command.
;; Also: GOBYTE (LHRM83)
GoByte = $0000

;; The function <GoByte> $81 runs: 0 read, 1 write, 2 unclamp, 3 format, 4 verify, 5 format track, 6 verify track, 7
;; read brute force, 8 write brute force, 9 clamp (<Functions>).
Function = $0001

;; The drive: $80, the Lisa 2's one drive. The functions but clamp, and the seek command, answer any other with error
;; 7, no disk.
Drive = $0002

;; The side: 0 or 1.
Side = $0003

;; The sector.
Sector = $0004

;; The track.
Track = $0005

;; The speed.
Speed = $0006

;; The confirmation byte a format needs, $FF.
Confirm = $0007

;; The command's result: 0 for no error, else an error code (LHRM83, figure 6-9).
;; Also: ERRSTAT (LHRM83)
Status = $0008

;; The sector buffer: 12 tag bytes, then the 512 bytes of data from $0200.
Buffer = $01F4

; The latches. Each address sets or clears one of the board's sixteen latches, whichever the 6504 reads or writes: an
; even address clears it, the odd one after it sets it. A write also gives the disk state machine the byte to load,
; and a read of an even address from $0400 to $040E returns the state machine's data register.

;; Clears latch 0, the stepper phase PH0, the Sony drive's CA0.
Phase0Off = $0400

;; Sets latch 0, the stepper phase PH0, the Sony drive's CA0.
;; Also: PH0 (LHRM83)
Phase0On = $0401

;; Clears latch 1, the stepper phase PH1, the Sony drive's CA1.
Phase1Off = $0402

;; Sets latch 1, the stepper phase PH1, the Sony drive's CA1.
;; Also: PH1 (LHRM83)
Phase1On = $0403

;; Clears latch 2, the stepper phase PH2, the Sony drive's CA2.
Phase2Off = $0404

;; Sets latch 2, the stepper phase PH2, the Sony drive's CA2.
;; Also: PH2 (LHRM83)
Phase2On = $0405

;; Clears latch 3, the stepper phase PH3, the Sony drive's LSTRB.
Phase3Off = $0406

;; Sets latch 3, the stepper phase PH3, the Sony drive's LSTRB.
;; Also: PH3 (LHRM83)
Phase3On = $0407

;; Clears latch 4, the head select, which is the Sony drive's SEL inverted.
HeadSelectOff = $0408

;; Sets latch 4, the head select, which is the Sony drive's SEL inverted.
;; Also: HDS (LHRM83)
HeadSelectOn = $0409

;; Clears latch 5, the drive's write request; the drive writes what the state machine sends while it is set.
WriteRequestOff = $040A

;; Sets latch 5, the drive's write request; the drive writes what the state machine sends while it is set.
;; Also: WRQ (LHRM83)
WriteRequestOn = $040B

;; Clears latch 6, the state machine's PROM's A2: sense mode while reading, loading while writing.
SenseModeOff = $040C

;; Sets latch 6, the state machine's PROM's A2: sense mode while reading, loading while writing.
SenseModeOn = $040D

;; Clears latch 7, the state machine's PROM's A3: writing.
WriteModeOff = $040E

;; Sets latch 7, the state machine's PROM's A3: writing.
WriteModeOn = $040F

;; Clears latch 8, not named yet.
Latch8Off = $0410

;; Sets latch 8, not named yet.
Latch8On = $0411

;; Clears latch 9, which enables the drive.
DriveEnableOff = $0412

;; Sets latch 9, which enables the drive.
DriveEnableOn = $0413

;; Clears latch 10, not named yet.
Latch10Off = $0414

;; Sets latch 10, not named yet.
Latch10On = $0415

;; Clears latch 11, ending the pulse that clocks a bit from PH0 into the board's speed register.
SpeedClockOff = $0416

;; Sets latch 11, which clocks a bit from PH0 into the board's speed register, which sets the drive's speed.
SpeedClockOn = $0417

;; Clears latch 12, DIS, which shuts the 68000 out of the shared RAM.
DisableOff = $0418

;; Sets latch 12, DIS, which shuts the 68000 out of the shared RAM.
;; Also: DIS (LHRM83)
DisableOn = $0419

;; Clears latch 13, not named yet.
Latch13Off = $041A

;; Sets latch 13, not named yet.
Latch13On = $041B

;; Clears latch 14, DSKDIAG, which the parallel port VIA reads on PB6.
DiagnosticOff = $041C

;; Sets latch 14, DSKDIAG, which the parallel port VIA reads on PB6.
;; Also: DSKDIAG (LHRM83)
DiagnosticOn = $041D

;; Clears latch 15, FDIR, the interrupt request, which the keyboard VIA reads on PB4.
InterruptOff = $041E

;; Sets latch 15, FDIR, the interrupt request, which the keyboard VIA reads on PB4.
;; Also: FDIR (LHRM83)
InterruptOn = $041F
