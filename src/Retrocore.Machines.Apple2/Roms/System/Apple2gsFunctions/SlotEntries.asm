; retrocore: style=strict
;; What the functions call in slot 4's ROM page. Its source is Apple2gsSlots.asm.

.if ROM_VERSION = 3
;; Inherit: <Apple2gsSlots:MouseSlot::SetMouse>
SetMouse = $C460
.else
;; Inherit: <Apple2gsSlots:MouseSlot::SetMouse>
SetMouse = $C459
.endif

.if ROM_VERSION = 3
;; Inherit: <Apple2gsSlots:MouseSlot::InitMouse>
InitMouse = $C476
.else
;; Inherit: <Apple2gsSlots:MouseSlot::InitMouse>
InitMouse = $C491
.endif

.if ROM_VERSION != 3
;; Inherit: <Apple2gsSlots:MouseSlot::ReadMouseData>
ReadMouseData = $C4D2
.endif

.if ROM_VERSION = 3
;; Inherit: <Apple2gsSlots:PrintMessage8Far>
PrintMessage8Far = $FFC4E7
.else
;; Inherit: <Apple2gsSlots:PrintMessage8Far>
PrintMessage8Far = $FFC4F3
.endif

.if ROM_VERSION = 3
;; Inherit: <Apple2gsSlots:PrintMessage16Far>
PrintMessage16Far = $FFC4EB
.else
;; Inherit: <Apple2gsSlots:PrintMessage16Far>
PrintMessage16Far = $FFC4F7
.endif
