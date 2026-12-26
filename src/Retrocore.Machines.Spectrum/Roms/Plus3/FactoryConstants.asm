; retrocore: style=strict

;; The constants of the factory's tests, and of the editor ROM's start on the +2A and +3.

;; Reads the state of the printer, 0 in bit 0 when it can take a character. Writes a character for it.
PrinterDataPort = $0FFD
;; <PRINTER_STROBE>'s number.
PRINTER_STROBE_BIT = 4
;; <OTHER_SCREEN>'s number.
OTHER_SCREEN_BIT = 3
;; <SPEAKER>'s number.
SPEAKER_BIT = 4
;; <TAPE_OUTPUT>'s number.
TAPE_OUTPUT_BIT = 3
;; The address's high byte for the half row from Q to T.
Q_ROW = $FB

;; ENTER's number, as <ScanKeys> gives it.
ENTER_KEY = $21
;; SPACE's number.
SPACE_KEY = $20
;; A's number.
A_KEY = $26

;; Where <TestRomsCode> runs.
TestRoms = $D000
;; Where <RunDiskTestCode> runs.
RunDiskTest = $5F00
;; Where the disk drive's test runs.
DiskTestCopy = $6000
;; Where the disk drive's test is in ROM 2: <FactoryDiskTest>.
DISK_TEST = $245C
;; How much is copied for it, more than it has.
DISK_TEST_SIZE = $0C00
