; rom: $FE00-$FEFF sha256=041e7316ebd945f4f31534e2d332bc5338fa6cd20e44484edc7fb506fb218b3b
; data: $FED6-$FED6
; data: $FEEB-$FEFF
;; The names of the Altair 8800's MBL PROM, $FE00-$FEFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu I8080

;; JNZ, before its address.
OPCODE_JNZ = 194

;; JZ, before its address.
OPCODE_JZ = 202

;; The 88-SIO's data.
SioData = $01

;; The 88-PIO's data.
PioData = $05

;; The data of the 88-ACR, the cassette interface.
AcrData = $07

;; The 88-2SIO's first port's control register, an MC6850 ACIA's.
Sio2Control = $10

;; The 88-2SIO's first port's data.
Sio2Data = $11

;; Port 0's section A's control register, and its status when read.
Pio4ControlA0 = $20

;; Port 0's section A's data, where a tape reader is.
Pio4DataA0 = $21

;; Port 0's section B's control register.
Pio4ControlB0 = $22

;; Port 0's section B's data, where a terminal's output goes.
Pio4DataB0 = $23

;; Port 1's section A's control register, and its status when read.
Pio4ControlA1 = $24

;; Port 1's section A's data, where the high-speed paper tape reader's bytes come.
Pio4DataA1 = $25

;; Port 1's section B's control register.
Pio4ControlB1 = $26

;; Port 1's section B's data. It probably takes commands to the high-speed paper tape reader, whose bytes come in the
;; port's section A.
Pio4DataB1 = $27

;; The sense switches, A15 to A8.
SenseSwitches = $FF

;; Sets up the boards, finds the top of RAM, builds the reading routine for the device that the sense switches say, then
;; loads the tape and runs the program.
;;
;; The routine is built by pushing it, so its last bytes go first. It adds each byte to a checksum in B:
;;
;;     Wait:
;;         in status
;;         ani mask
;;         jz Wait         ; or jnz
;;         in data
;;         push psw
;;         add b
;;         mov b,a
;;         pop psw
;;         ret
LoadTape = $FE00

.scope LoadTape

;; Looks for the top of RAM: the first byte, from $0000, that doesn't keep its complement.
;; Also: SCANRAM (MBLGH)
ScanRam = $FE2C

;; Skips the rest of the leader, to the first byte that differs, which is the checksum loader's first.
;; Also: LEADINSKIP (MBLGH)
SkipLeader = $FE80

;; Skips the rest of the checksum loader.
;; Also: STAGE2SKIP (MBLGH)
SkipLoader = $FE88

;; Looks for the next record. What comes between records is skipped.
;; Also: FINDTOKEN (MBLGH)
FindRecord = $FE8F

;; Reads the program's start address into HL, for <ReadByte> to jump to.
;; Also: EOF (MBLGH)
EndOfTape = $FE9C

.endscope


;; Reads a byte from the tape, by jumping to the routine that <LoadTape> built. At the end of the tape, where HL is the
;; program's start address, this runs the program.
;; In: HL = the reading routine, B = the checksum so far
;; Out: A = the byte, B = the checksum with it added
;; Keeps: C, D, E, H, L
;; Also: LINK (MBLGH)
ReadByte = $FEA5

;; Reads a load record after its first byte, and goes back to <LoadTape::FindRecord> for the next.
;; In: HL = the reading routine
;; Entry:
;;   CheckStored = where zero is clear, gives up with 'M', for the address in HL
;; Also: LOADRECORD (MBLGH)
LoadRecord = $FEA6

.scope LoadRecord

;; Loads the next byte, unless it would go in the reading routine's page.
;; Also: LOADREC2 (MBLGH)
NextByte = $FEB4

;; Gives up if memory did not keep the byte.
;; Also: MERROR (MBLGH)
CheckStored = $FEC1

.endscope


;; Gives up on a device number that <TapeDevices> doesn't have: stores 'I' at $0000 and HL after it, lights the INTE
;; lamp and sends the code to every terminal board, forever.
;; In: HL = the address to store
;; Entry:
;;   GiveUp = does so with the code in A
;; Also: IERROR (MBLGH)
DeviceError = $FED7

.scope DeviceError

;; Stores the code in A, and HL.
;; Also: ERREXIT (MBLGH)
GiveUp = $FED9

;; Sends the code.
;; Also: FOREVER (MBLGH)
SendForever = $FEE0

.endscope


;; The devices a tape can be on, by the number in the sense switches: each a `TapeDevice`.
;;
;; Numbers 0 and 1 are the same here, as <LoadTape> sets the 88-2SIO for two stop bits either way.
;; Also: TABLE1 (MBLGH)
TapeDevices = $FEEB

