; retrocore: style=strict
;; What the functions call in slot 4's ROM page. Its source is Apple2gsSlots.asm.

;; Inherit: <Apple2gsSlots:MouseSlot::SetMouse>
SetMouse = $C459

;; Inherit: <Apple2gsSlots:MouseSlot::InitMouse>
InitMouse = $C491

;; Inherit: <Apple2gsSlots:MouseSlot::ReadMouseData>
ReadMouseData = $C4D2

;; Inherit: <Apple2gsSlots:PrintMessage8Far>
PrintMessage8Far = $FFC4F3

;; Inherit: <Apple2gsSlots:PrintMessage16Far>
PrintMessage16Far = $FFC4F7
