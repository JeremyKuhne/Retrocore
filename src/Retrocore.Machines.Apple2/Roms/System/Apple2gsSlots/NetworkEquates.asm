; retrocore: style=strict
;; The names that the network's entries in a slot's page use, for the pages of the slots and the serial ports.

; AppleTalk. The start of the machine copies a table of jumps to $E11000: until the network's code is loaded, the first
; two return at once, and the third goes to a page's `NoNetworkPascal` in ROM 00 and ROM 01, and returns at once too in
; ROM 03.

;; The jump for the page's call at $Cn14 in ROM 00 and ROM 01. Nothing in ROM 03 uses it.
NetworkControlVector = $E11000

;; The jump for BASIC's characters.
NetworkBasicVector = $E11004

;; The jump for Pascal's calls.
NetworkPascalVector = $E11008

;; The jump for a call to the network with a list of parameters, in native mode with 16-bit registers.
;; In: X = the list's address, Y = its bank
NetworkCallVector = $E11014

;; The jump that says one more routine is not to be interrupted by the network's work.
NetworkEnterVector = $E11018

;; The jump that says such a routine has ended, and does the work that waits.
NetworkLeaveVector = $E1101C

;; The address less 1 that <NetworkRunVector>'s code gives to go to.
NetworkContinuation = $E11020

;; A jump that the start of the machine does not make.
;; Out: overflow = set to go on at <NetworkContinuation>
NetworkRunVector = $E11022

;; The memory for the list of the call that starts from the network.
NetworkStartList = $E11100

;; The first two bytes of the list for the call that starts from the network: 0 and the call's number, 6.
NETWORK_START_CALL = $0600

;; The routine that a page's `CallNetworkRoutine` goes to, with its bank.
NetworkRoutine = $84

.if ROM_VERSION = 3
;; Inherit: <Apple2gsSerial:SerialEntries::Basic>
SerialBasic = $FF0000

;; Inherit: <Apple2gsSerial:SerialEntries::Pascal>
SerialPascal = $FF0003
.elseif ROM_VERSION = 1
;; Inherit: <Apple2gsSerial:SerialEntries::Basic>
SerialBasic = $FF4800

;; Inherit: <Apple2gsSerial:SerialEntries::Pascal>
SerialPascal = $FF4803
.endif
