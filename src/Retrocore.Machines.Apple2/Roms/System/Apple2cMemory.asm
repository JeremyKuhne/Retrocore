; retrocore: style=strict
;; The Apple IIc's locations that its Monitor and its firmware share: the video firmware's bytes in the screen holes,
;; the owner of the serial buffer, and the ROM bank switch, by ROM_VERSION where they differ.

; Page zero.

;; The machine's memory state when a program stopped at a BRK, as the firmware's interrupt handler saves it:
;; <Address5>'s byte.
;;
;; Bit 7 is set for auxiliary page zero, 6 for page two under 80STORE, 5 for reading auxiliary memory, 4 for writing it,
;; and 3 for reading language card RAM, when bit 2 is set for its bank 1 or bit 1 for its bank 2. From the second ROM
;; on, bit 0 is set for the second ROM bank, but only with bit 7: a BRK there with the main stack in runs again in the
;; first bank, without it.
;; See: <Address5>
SavedMachineState = Address5

;; The IIc video firmware's state, in port 3's screen holes: bytes of the text screen's first page that the display does
;; not show.
.scope EightyColumns

;; The <CursorColumn at ::CursorColumn> the firmware last stored, so that it can tell when a program has changed
;; <CursorColumn at ::CursorColumn> itself.
;; Also: OLDCH (IICREF84)
LastCursorColumn = $047B

;; The video firmware's mode: bit 7 set for `BASIC` and clear for Pascal, 5 set when an escape sequence turned the
;; control characters off, 3 set (<MODE_NO_ESCAPES>) while escapes are not taken and control characters are, and 0 set
;; for no MouseText.
;; Also: VMODE (IICREF84)
Mode = $04FB

;; The column of the cursor, 0-79, which the firmware copies to <::CursorColumn> in 40 columns.
;; Also: OURCH (IICREF84)
CursorColumn = $057B

;; The line of the cursor, 0-23: the firmware's copy of <CV>.
;; Also: OURCV (IICREF84)
CursorLine = $05FB

;; Bit 7 is set while the video firmware is off, so that <ScreenOut> prints as the older Apple IIs do.
;; Also: VFACTV (IICREF84)
FirmwareOff = $067B

;; The character that shows the cursor, or 0 for the character under it in inverse, as the firmware shows it.
;; Also: CURSOR (IICREF84)
CursorCharacter = $07FB

.endscope

;; <EightyColumns::Mode>'s bit 3: the character being read or printed is a program's, so an escape is read as any other
;; key, and the firmware performs its control characters when they are printed.
;;
;; It is clear while the Monitor reads or echoes a line: an escape sequence is then taken, and a control character typed
;; into the line only echoes. Those of the oldest Apple IIs (Return, line feed, backspace and the bell) are performed
;; either way.
;; Also: M_CTL (IICREF84)
MODE_NO_ESCAPES = %00001000

;; Which serial port owns the serial buffer in auxiliary memory. The IIc has it in port 7's screen holes until its
;; third ROM ($03), where it is in port 4's.
;; Also: ACIABUF (IICREF84)
.if ROM_VERSION >= 3 && ROM_VERSION <= 5
SerialBufferOwner = $04FC
.else
SerialBufferOwner = $04FF
.endif
.if ROM_VERSION != $FF

;; Swaps the two ROM banks: any access to $C028.
;; Also: ROMBANK (IICTRM89)
RomBankToggle = $C028
.endif
