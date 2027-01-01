; retrocore: style=strict
;; The Processor Technology Sol-20's and Sol-10's ports, memory map and SOLOS 1.3 entry points
;;
;; A project includes it as <machine.inc> on the Sol-20 or Sol-10. The Sol has an 8080A at 2.045 MHz,
;; a plug-in personality module ROM at $C000-$C7FF (SOLOS by default), 1 KB of system RAM at $C800-$CBFF,
;; 1 KB of 64x16 display RAM at $CC00-$CFFF, and ports $F8-$FF for the serial UART, parallel port, CUTS
;; cassette interface, keyboard, display scroll register, and sense switches.

.ifndef RC_MACHINE_INC

;; Set once a build has included the target's machine header, so its body is assembled once, however many sources
;; include it.
RC_MACHINE_INC = 1

.assert .defined(RC_MACHINE_SOL), "machine.inc for the Sol is for targets whose machine is a Sol-20 or Sol-10."

.include <ascii.inc>

; Hardware ports ($F8-$FF).

;; Inherit: <Solos:SerialStatus>
;; Also: SERST (SOLSM78)
SerialStatus = $F8

;; Inherit: <Solos:SerialData>
;; Also: SDATA (SOLSM78)
SerialData = $F9

;; Inherit: <Solos:SystemStatus>
;; Also: STAPT (SOLSM78)
SystemStatus = $FA

;; Inherit: <Solos:TapeControl>
;; Also: TAPPT (SOLSM78)
TapeControl = $FA

;; Inherit: <Solos:TapeData>
;; Also: TDATA (SOLSM78)
TapeData = $FB

;; Inherit: <Solos:KeyboardData>
;; Also: KDATA (SOLSM78)
KeyboardData = $FC

;; Inherit: <Solos:ParallelData>
;; Also: PDATA (SOLSM78)
ParallelData = $FD

;; Inherit: <Solos:DisplayControl>
;; Also: DSTAT (SOLSM78)
DisplayControl = $FE

;; Inherit: <Solos:SenseSwitches>
;; Also: SENSE (SOLSM78)
SenseSwitches = $FF

; Memory and screen geometry.

;; Inherit: <Solos:Rom>
Rom = $C000

;; Inherit: <Solos:SystemRam>
;; Also: SYSRAM (SOLSM78)
SystemRam = $C800

;; Inherit: <Solos:UserArea>
;; Also: USARE (SOLSM78)
UserArea = $CAB4

;; Inherit: <Solos:StackTop>
;; Also: SYSTP (SOLSM78)
StackTop = $CBFF

;; Inherit: <Solos:ScreenMemory>
;; Also: VDMEM (SOLSM78)
ScreenMemory = $CC00

;; The characters in a display row.
SCREEN_COLUMNS = 64

;; The rows on the display.
SCREEN_ROWS = 16

; SOLOS 1.3 standard entry points ($C000-$C022).

;; Inherit: <Solos:Start>
;; Also: START (SOLSM78, SOLOSUM77)
Start = $C000

;; Inherit: <Solos:Restart>
;; Also: INIT (SOLSM78, SOLOSUM77)
Restart = $C001

;; Inherit: <Solos:ReturnToCommands>
;; Also: RETRN (SOLSM78, SOLOSUM77)
ReturnToCommands = $C004

;; Inherit: <Solos:OpenFile>
;; Also: FOPEN (SOLSM78, SOLOSUM77)
OpenFile = $C007

;; Inherit: <Solos:CloseFile>
;; Also: FCLOS (SOLSM78, SOLOSUM77)
CloseFile = $C00A

;; Inherit: <Solos:ReadFileByte>
;; Also: RDBYT (SOLSM78, SOLOSUM77)
ReadFileByte = $C00D

;; Inherit: <Solos:WriteFileByte>
;; Also: WRBYT (SOLSM78, SOLOSUM77)
WriteFileByte = $C010

;; Inherit: <Solos:ReadTapeBlock>
;; Also: RDBLK (SOLSM78, SOLOSUM77)
ReadTapeBlock = $C013

;; Inherit: <Solos:WriteTapeBlock>
;; Also: WRBLK (SOLSM78, SOLOSUM77)
WriteTapeBlock = $C016

;; Inherit: <Solos:CharacterOut>
;; Also: SOUT (SOLSM78, SOLOSUM77)
CharacterOut = $C019

;; Inherit: <Solos:CharacterOutTo>
;; Also: AOUT (SOLSM78, SOLOSUM77)
CharacterOutTo = $C01C

;; Inherit: <Solos:CharacterIn>
;; Also: SINP (SOLSM78, SOLOSUM77)
CharacterIn = $C01F

;; Inherit: <Solos:CharacterInFrom>
;; Also: AINP (SOLSM78, SOLOSUM77)
CharacterInFrom = $C022

.endif
