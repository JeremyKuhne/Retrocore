; retrocore: style=strict
;; What the two banks of the IIc's ROMs from the third on share for the memory expansion card in port 4.

;; Port 4's memory expansion card as a disk, for `BASIC`, ProDOS, SmartPort and DOS 3.3: the first bank has its entries,
;; $C400-$C4FF, and the second bank does the work.
.scope MemoryCard

;; ProDOS's command, or SmartPort's.
Command = Address4

;; ProDOS's unit: bit 7 is set for the second drive.
Unit = Address4High

;; How many bytes from <MemoryCard::Command> a call saves and puts back.
SAVED_SIZE = 10

;; The page of the port.
PORT_PAGE = $C4

;; Where a disk's boot block goes.
BootBlock = $0800

;; There is no such call.
BAD_CALL = $01

;; The low byte of the switch that brings back what the language card had before the call.
LanguageCardSwitch = $0678

;; The second bank's result: the error.
ReturnedError = $04F8

;; The second bank's result for X.
ReturnedX = $0578

;; The second bank's result for Y.
ReturnedY = $05F8

; The calls that the second bank knows. SmartPort's come first, two for each command: one for unit 0, one for unit 1.

;; What a call of ProDOS's commands, 0 to 3, is numbered from.
FIRST_PRODOS_CALL = 20

;; The number after ProDOS's commands, for DOS's sectors.
DOS_SECTOR = 4

;; The number after it, for the card's test.
TEST_CARD = 5

;; DOS's pointer to the parameters of its sector reader and writer, RWTS.
DosParameters = SavedStatus

.endscope
