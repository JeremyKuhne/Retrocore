; rom: $FAEB-$FF81 sha256=3da5d62fe080eff1951c176bd3ce815e5f1e3d8643b9388ee9a050fbe951f320
; bank: $FC
; a16: $FE53-$FF7B
; i16: $FE94-$FF66
; data: $FAEB-$FE52
; data: $FE80-$FE85
;; The names of the Apple IIgs's ToolCalls, ROM 03, $FAEB-$FF81
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu W65C816

;; The bytes of the interrupts' state.
INTERRUPT_STATE_SIZE = 24

;; The number of the Toolbox's call DisposeHandle.
TOOL_DISPOSE_HANDLE = 4098

;; The number of the Toolbox's call GetHandleSize.
TOOL_GET_HANDLE_SIZE = 6146

;; GS/OS's call Read, with its parameters on the stack.
READ_FILE = 8210

;; GS/OS's call to write a file, as <READ_FILE>.
WRITE_FILE = 8211

;; The bank that the code runs in, for the addresses that need it: the source assembles in bank $00.
FIRMWARE_BANK = 16515072

.scope GetInterruptState

;; The caller's direct page.
KeptPage = $01

.endscope

.scope SetInterruptState

;; The caller's direct page.
KeptPage = $01

.endscope

.scope ConvertCodeResource

;; The return address.
ReturnAddress = $03

;; The address of the resource's record.
Record = $06

.endscope

.scope GetCodeResConverter

;; The caller's result.
Result = $07

.endscope

.scope GetIntStateRecSize

;; The caller's result.
Result = $07

.endscope

.scope GetInterruptState continued

;; The bytes that the caller wants.
Size = $09

.endscope

.scope SetInterruptState continued

;; The bytes that the caller has.
Size = $09

.endscope

.scope ConvertCodeResource continued

;; The address of the parameters for <READ_FILE> or <WRITE_FILE>.
FileParameters = $0A

.endscope

.scope GetInterruptState continued

;; The caller's record.
Record = $0B

.endscope

.scope SetInterruptState continued

;; The caller's record.
Record = $0B

.endscope

.scope ConvertCodeResource continued

;; What to do: 0, 2 or 4.
Action = $0E

;; The size for the caller. <ReadCode> has a handle here first.
Result = $10

.endscope


;; QuickDraw II's vectors: 127 `jml` instructions and the address that <Apple2gsToolbox:KeptCursorVector> holds.
QuickDrawVectors = $E01E00

;; The vector of <Apple2gsToolbox:OpenPicture>.
OpenPictureVector = $E01F00

;; The vector of <Apple2gsToolbox:PicComment>.
PicCommentVector = $E01F04

;; The vector of <Apple2gsToolbox:ClosePicture>.
ClosePictureVector = $E01F08

;; The vector of <Apple2gsToolbox:DrawPicture>.
DrawPictureVector = $E01F0C

;; The vector of <Apple2gsToolbox:KillPicture>.
KillPictureVector = $E01F10

;; The vector that goes to a function of a system tool set. A program calls it with the function's number in X, whose
;; low byte is the tool set's.
ToolDispatcher = $E10000

;; The operating system's entry for calls whose parameters are on the stack: the pointer to the parameter block and
;; the call's number.
SystemStackEntry = $E100B0

;; The state of the interrupts and of the machine that an interrupt's handler gives back.
InterruptState = $E10108

;; The function pointer table of the Memory Manager, tool set 2.
MemoryFunctions = $FC0000

;; The functions of QuickDraw II: the count of entries with this one, and each function's address less one. Those of
;; pictures are vectors, which tool set 18 sets, the auxiliary part of QuickDraw II.
QuickDrawFunctions = $FCFAEB

;; GetCodeResConverter: puts the address of <ConvertCodeResource> in the caller's result.
;; Out: A = 0, carry = clear
GetCodeResConverter = $FCFE53

;; Reads, writes or measures a resource that is code, for the Resource Manager. The parameters and the result are on
;; the stack.
;; Out: A = 0 or the error, carry = set for an error
ConvertCodeResource = $FCFE62

;; The routine for each action: to read, to write and to measure.
ConverterActions = $FCFE80

;; Reads the file and has the System Loader make a program of it in memory. The program's first segment is the
;; resource.
;; Out: A = 0 or the error, carry = set for an error
ReadCode = $FCFE86

;; Writes the resource as it is.
;; Out: A = 0 or the error
WriteCode = $FCFF08

;; Gets the size of the resource.
;; Out: ConvertCodeResource::Result = the size
MeasureCode = $FCFF14

;; GetInterruptState: copies the start of <InterruptState> to the caller's record.
;; Out: A = 0, carry = clear
GetInterruptState = $FCFF2F

;; SetInterruptState: copies the caller's record to the start of <InterruptState>.
;; Out: A = 0, carry = clear
SetInterruptState = $FCFF54

;; GetIntStateRecSize: puts the size of <InterruptState> in the caller's result.
;; Out: A = 0, carry = clear
GetIntStateRecSize = $FCFF79

;; Inherit: <Apple2gsToolbox:QDBootInit>
QDBootInit = $FE0B89

;; Inherit: <Apple2gsToolbox:QDStartUp>
QDStartUp = $FE0BB5

;; Inherit: <Apple2gsToolbox:QDShutDown>
QDShutDown = $FE0D7E

;; Inherit: <Apple2gsToolbox:QDVersion>
QDVersion = $FE0E43

;; Inherit: <Apple2gsToolbox:QDReset>
QDReset = $FE0E54

;; Inherit: <Apple2gsToolbox:QDStatus>
QDStatus = $FE0E5E

;; Inherit: <Apple2gsToolbox:SetStdProcs>
SetStdProcs = $FE0FF8

;; Inherit: <Apple2gsToolbox:GetAddress>
GetAddress = $FE101C

;; Inherit: <Apple2gsToolbox:SetSysFont>
SetSysFont = $FE103F

;; Inherit: <Apple2gsToolbox:GetSysFont>
GetSysFont = $FE1050

;; Inherit: <Apple2gsToolbox:SetBufDims>
SetBufDims = $FE1061

;; Inherit: <Apple2gsToolbox:ForceBufDims>
ForceBufDims = $FE1099

;; Inherit: <Apple2gsToolbox:SaveBufDims>
SaveBufDims = $FE10A3

;; Inherit: <Apple2gsToolbox:RestoreBufDims>
RestoreBufDims = $FE10CB

;; Inherit: <Apple2gsToolbox:GrafOn>
GrafOn = $FE155F

;; Inherit: <Apple2gsToolbox:GrafOff>
GrafOff = $FE1570

;; Inherit: <Apple2gsToolbox:GetStandardSCB>
GetStandardSCB = $FE1581

;; Inherit: <Apple2gsToolbox:InitColorTable>
InitColorTable = $FE1589

;; Inherit: <Apple2gsToolbox:SetColorTable>
SetColorTable = $FE15B9

;; Inherit: <Apple2gsToolbox:GetColorTable>
GetColorTable = $FE15E8

;; Inherit: <Apple2gsToolbox:SetColorEntry>
SetColorEntry = $FE1617

;; Inherit: <Apple2gsToolbox:GetColorEntry>
GetColorEntry = $FE164E

;; Inherit: <Apple2gsToolbox:SetSCB>
SetSCB = $FE1685

;; Inherit: <Apple2gsToolbox:GetSCB>
GetSCB = $FE16A5

;; Inherit: <Apple2gsToolbox:SetAllSCBs>
SetAllSCBs = $FE16C5

;; Inherit: <Apple2gsToolbox:ClearScreen>
ClearScreen = $FE16D8

;; Inherit: <Apple2gsToolbox:SetMasterSCB>
SetMasterSCB = $FE1708

;; Inherit: <Apple2gsToolbox:GetMasterSCB>
GetMasterSCB = $FE1712

;; Inherit: <Apple2gsToolbox:OpenPort>
OpenPort = $FE171C

;; Inherit: <Apple2gsToolbox:InitPort>
InitPort = $FE1761

;; Inherit: <Apple2gsToolbox:ClosePort>
ClosePort = $FE1808

;; Inherit: <Apple2gsToolbox:SetPort>
SetPort = $FE1832

;; Inherit: <Apple2gsToolbox:GetPort>
GetPort = $FE184A

;; Inherit: <Apple2gsToolbox:SetPortLoc>
SetPortLoc = $FE185B

;; Inherit: <Apple2gsToolbox:GetPortLoc>
GetPortLoc = $FE187E

;; Inherit: <Apple2gsToolbox:SetPortRect>
SetPortRect = $FE1897

;; Inherit: <Apple2gsToolbox:GetPortRect>
GetPortRect = $FE18C2

;; Inherit: <Apple2gsToolbox:SetPortSize>
SetPortSize = $FE18E3

;; Inherit: <Apple2gsToolbox:MovePortTo>
MovePortTo = $FE1909

;; Inherit: <Apple2gsToolbox:SetOrigin>
SetOrigin = $FE193D

;; Inherit: <Apple2gsToolbox:SetClip>
SetClip = $FE19B2

;; Inherit: <Apple2gsToolbox:GetClip>
GetClip = $FE19D2

;; Inherit: <Apple2gsToolbox:ClipRect>
ClipRect = $FE19F2

;; Inherit: <Apple2gsToolbox:SetVisRgn>
SetVisRgn = $FE1A12

;; Inherit: <Apple2gsToolbox:GetVisRgn>
GetVisRgn = $FE1A32

;; Inherit: <Apple2gsToolbox:HidePen>
HidePen = $FE1A52

;; Inherit: <Apple2gsToolbox:ShowPen>
ShowPen = $FE1A6C

;; Inherit: <Apple2gsToolbox:GetPen>
GetPen = $FE1A7A

;; Inherit: <Apple2gsToolbox:GetPenState>
GetPenState = $FE1A98

;; Inherit: <Apple2gsToolbox:SetPenState>
SetPenState = $FE1AB9

;; Inherit: <Apple2gsToolbox:SetPenPat>
SetPenPat = $FE1AE4

;; Inherit: <Apple2gsToolbox:GetPenPat>
GetPenPat = $FE1AF2

;; Inherit: <Apple2gsToolbox:SetSolidPenPat>
SetSolidPenPat = $FE1B00

;; Inherit: <Apple2gsToolbox:SetPenMask>
SetPenMask = $FE1B12

;; Inherit: <Apple2gsToolbox:GetPenMask>
GetPenMask = $FE1B2A

;; Inherit: <Apple2gsToolbox:SetBackPat>
SetBackPat = $FE1B38

;; Inherit: <Apple2gsToolbox:GetBackPat>
GetBackPat = $FE1B46

;; Inherit: <Apple2gsToolbox:SetSolidBackPat>
SetSolidBackPat = $FE1B54

;; Inherit: <Apple2gsToolbox:SolidPattern>
SolidPattern = $FE1B66

;; Inherit: <Apple2gsToolbox:SetPenSize>
SetPenSize = $FE1BD9

;; Inherit: <Apple2gsToolbox:GetPenSize>
GetPenSize = $FE1BEC

;; Inherit: <Apple2gsToolbox:PenNormal>
PenNormal = $FE1C0A

;; Inherit: <Apple2gsToolbox:MoveTo>
MoveTo = $FE1C2F

;; Inherit: <Apple2gsToolbox:Move>
Move = $FE1C42

;; Inherit: <Apple2gsToolbox:SetFont>
SetFont = $FE1C5B

;; Inherit: <Apple2gsToolbox:SetPenMode>
SetPenMode = $FE1C9F

;; Inherit: <Apple2gsToolbox:SetTextSize>
SetTextSize = $FE1CA4

;; Inherit: <Apple2gsToolbox:SetFontFlags>
SetFontFlags = $FE1CA9

;; Inherit: <Apple2gsToolbox:SetTextFace>
SetTextFace = $FE1CAE

;; Inherit: <Apple2gsToolbox:SetTextMode>
SetTextMode = $FE1CB3

;; Inherit: <Apple2gsToolbox:SetForeColor>
SetForeColor = $FE1CB8

;; Inherit: <Apple2gsToolbox:SetBackColor>
SetBackColor = $FE1CBD

;; Inherit: <Apple2gsToolbox:SetArcRot>
SetArcRot = $FE1CC2

;; Inherit: <Apple2gsToolbox:SetSpaceExtra>
SetSpaceExtra = $FE1CCF

;; Inherit: <Apple2gsToolbox:SetCharExtra>
SetCharExtra = $FE1CD4

;; Inherit: <Apple2gsToolbox:SetPicSave>
SetPicSave = $FE1CD9

;; Inherit: <Apple2gsToolbox:SetRgnSave>
SetRgnSave = $FE1CDE

;; Inherit: <Apple2gsToolbox:SetPolySave>
SetPolySave = $FE1CE3

;; Inherit: <Apple2gsToolbox:SetGrafProcs>
SetGrafProcs = $FE1CE8

;; Inherit: <Apple2gsToolbox:SetUserField>
SetUserField = $FE1CFA

;; Inherit: <Apple2gsToolbox:SetSysField>
SetSysField = $FE1CFF

;; Inherit: <Apple2gsToolbox:SetClipHandle>
SetClipHandle = $FE1D04

;; Inherit: <Apple2gsToolbox:SetVisHandle>
SetVisHandle = $FE1D09

;; Inherit: <Apple2gsToolbox:SetFontID>
SetFontID = $FE1D0E

;; Inherit: <Apple2gsToolbox:GetPenMode>
GetPenMode = $FE1D21

;; Inherit: <Apple2gsToolbox:GetTextSize>
GetTextSize = $FE1D26

;; Inherit: <Apple2gsToolbox:GetFontFlags>
GetFontFlags = $FE1D2B

;; Inherit: <Apple2gsToolbox:GetTextFace>
GetTextFace = $FE1D30

;; Inherit: <Apple2gsToolbox:GetTextMode>
GetTextMode = $FE1D35

;; Inherit: <Apple2gsToolbox:GetForeColor>
GetForeColor = $FE1D3A

;; Inherit: <Apple2gsToolbox:GetBackColor>
GetBackColor = $FE1D3F

;; Inherit: <Apple2gsToolbox:GetArcRot>
GetArcRot = $FE1D44

;; Inherit: <Apple2gsToolbox:GetFont>
GetFont = $FE1D51

;; Inherit: <Apple2gsToolbox:GetFontID>
GetFontID = $FE1D56

;; Inherit: <Apple2gsToolbox:GetSpaceExtra>
GetSpaceExtra = $FE1D5B

;; Inherit: <Apple2gsToolbox:GetCharExtra>
GetCharExtra = $FE1D60

;; Inherit: <Apple2gsToolbox:GetPicSave>
GetPicSave = $FE1D65

;; Inherit: <Apple2gsToolbox:GetRgnSave>
GetRgnSave = $FE1D6A

;; Inherit: <Apple2gsToolbox:GetPolySave>
GetPolySave = $FE1D6F

;; Inherit: <Apple2gsToolbox:GetGrafProcs>
GetGrafProcs = $FE1D74

;; Inherit: <Apple2gsToolbox:GetUserField>
GetUserField = $FE1D79

;; Inherit: <Apple2gsToolbox:GetSysField>
GetSysField = $FE1D7E

;; Inherit: <Apple2gsToolbox:GetClipHandle>
GetClipHandle = $FE1D83

;; Inherit: <Apple2gsToolbox:GetVisHandle>
GetVisHandle = $FE1D88

;; Inherit: <Apple2gsToolbox:SetRect>
SetRect = $FE212C

;; Inherit: <Apple2gsToolbox:OffsetRect>
OffsetRect = $FE2149

;; Inherit: <Apple2gsToolbox:InsetRect>
InsetRect = $FE2166

;; Inherit: <Apple2gsToolbox:SectRect>
SectRect = $FE218F

;; Inherit: <Apple2gsToolbox:UnionRect>
UnionRect = $FE21E1

;; Inherit: <Apple2gsToolbox:PtInRect>
PtInRect = $FE220C

;; Inherit: <Apple2gsToolbox:Pt2Rect>
Pt2Rect = $FE2238

;; Inherit: <Apple2gsToolbox:EqualRect>
EqualRect = $FE2256

;; Inherit: <Apple2gsToolbox:NotEmptyRect>
NotEmptyRect = $FE2273

;; Inherit: <Apple2gsToolbox:Random>
Random = $FE2297

;; Inherit: <Apple2gsToolbox:SetRandSeed>
SetRandSeed = $FE231C

;; Inherit: <Apple2gsToolbox:AddPt>
AddPt = $FE232D

;; Inherit: <Apple2gsToolbox:SubPt>
SubPt = $FE2341

;; Inherit: <Apple2gsToolbox:SetPt>
SetPt = $FE2355

;; Inherit: <Apple2gsToolbox:EqualPt>
EqualPt = $FE2366

;; Inherit: <Apple2gsToolbox:LocalToGlobal>
LocalToGlobal = $FE2383

;; Inherit: <Apple2gsToolbox:GlobalToLocal>
GlobalToLocal = $FE23AA

;; Inherit: <Apple2gsToolbox:GetPixel>
GetPixel = $FE23D1

;; Inherit: <Apple2gsToolbox:ScalePt>
ScalePt = $FE2431

;; Inherit: <Apple2gsToolbox:FrameRect>
FrameRect = $FE2F5A

;; Inherit: <Apple2gsToolbox:PaintRect>
PaintRect = $FE2F5F

;; Inherit: <Apple2gsToolbox:EraseRect>
EraseRect = $FE2F64

;; Inherit: <Apple2gsToolbox:InvertRect>
InvertRect = $FE2F69

;; Inherit: <Apple2gsToolbox:FillRect>
FillRect = $FE2F87

;; Inherit: <Apple2gsToolbox:LineTo>
LineTo = $FE3505

;; Inherit: <Apple2gsToolbox:Line>
Line = $FE3522

;; Inherit: <Apple2gsToolbox:PPToPort>
PPToPort = $FE46CE

;; Inherit: <Apple2gsToolbox:ScrollRect>
ScrollRect = $FE4747

;; Inherit: <Apple2gsToolbox:PaintPixels>
PaintPixels = $FE494D

;; Inherit: <Apple2gsToolbox:InitCursor>
InitCursor = $FE4F6B

;; Inherit: <Apple2gsToolbox:SetCursor>
SetCursor = $FE508E

;; Inherit: <Apple2gsToolbox:GetCursorAdr>
GetCursorAdr = $FE5179

;; Inherit: <Apple2gsToolbox:ShowCursor>
ShowCursor = $FE518C

;; Inherit: <Apple2gsToolbox:HideCursor>
HideCursor = $FE51B4

;; Inherit: <Apple2gsToolbox:ObscureCursor>
ObscureCursor = $FE51D0

;; Inherit: <Apple2gsToolbox:MoveCursor>
MoveCursor = $FE527C

;; Inherit: <Apple2gsToolbox:SetIntUse>
SetIntUse = $FE52A9

;; Inherit: <Apple2gsToolbox:FrameRgn>
FrameRgn = $FE56CC

;; Inherit: <Apple2gsToolbox:PaintRgn>
PaintRgn = $FE56D1

;; Inherit: <Apple2gsToolbox:EraseRgn>
EraseRgn = $FE56D6

;; Inherit: <Apple2gsToolbox:InvertRgn>
InvertRgn = $FE56DB

;; Inherit: <Apple2gsToolbox:FillRgn>
FillRgn = $FE56F1

;; Inherit: <Apple2gsToolbox:NewRgn>
NewRgn = $FE5859

;; Inherit: <Apple2gsToolbox:DisposeRgn>
DisposeRgn = $FE5888

;; Inherit: <Apple2gsToolbox:SetEmptyRgn>
SetEmptyRgn = $FE589D

;; Inherit: <Apple2gsToolbox:SetRectRgn>
SetRectRgn = $FE58D4

;; Inherit: <Apple2gsToolbox:RectRgn>
RectRgn = $FE5932

;; Inherit: <Apple2gsToolbox:CopyRgn>
CopyRgn = $FE596F

;; Inherit: <Apple2gsToolbox:EqualRgn>
EqualRgn = $FE59DC

;; Inherit: <Apple2gsToolbox:EmptyRgn>
EmptyRgn = $FE5A1B

;; Inherit: <Apple2gsToolbox:PtInRgn>
PtInRgn = $FE6972

;; Inherit: <Apple2gsToolbox:RectInRgn>
RectInRgn = $FE69EC

;; Inherit: <Apple2gsToolbox:OpenRgn>
OpenRgn = $FE70EA

;; Inherit: <Apple2gsToolbox:CloseRgn>
CloseRgn = $FE7138

;; Inherit: <Apple2gsToolbox:SectRgn>
SectRgn = $FE764A

;; Inherit: <Apple2gsToolbox:UnionRgn>
UnionRgn = $FE7653

;; Inherit: <Apple2gsToolbox:DiffRgn>
DiffRgn = $FE765C

;; Inherit: <Apple2gsToolbox:XorRgn>
XorRgn = $FE7665

;; Inherit: <Apple2gsToolbox:InsetRgn>
InsetRgn = $FE77DF

;; Inherit: <Apple2gsToolbox:OffsetRgn>
OffsetRgn = $FE791E

;; Inherit: <Apple2gsToolbox:MapRgn>
MapRgn = $FE799F

;; Inherit: <Apple2gsToolbox:MapRect>
MapRect = $FE7BEF

;; Inherit: <Apple2gsToolbox:MapPt>
MapPt = $FE7C10

;; Inherit: <Apple2gsToolbox:CharWidth>
CharWidth = $FE7C2B

;; Inherit: <Apple2gsToolbox:StringWidth>
StringWidth = $FE7C43

;; Inherit: <Apple2gsToolbox:TextWidth>
TextWidth = $FE7C69

;; Inherit: <Apple2gsToolbox:CStringWidth>
CStringWidth = $FE7C86

;; Inherit: <Apple2gsToolbox:DrawChar>
DrawChar = $FE7CED

;; Inherit: <Apple2gsToolbox:DrawString>
DrawString = $FE7CFE

;; Inherit: <Apple2gsToolbox:DrawText>
DrawText = $FE7D20

;; Inherit: <Apple2gsToolbox:DrawCString>
DrawCString = $FE7D39

;; Inherit: <Apple2gsToolbox:CharBounds>
CharBounds = $FE83B9

;; Inherit: <Apple2gsToolbox:StringBounds>
StringBounds = $FE83D2

;; Inherit: <Apple2gsToolbox:TextBounds>
TextBounds = $FE83FC

;; Inherit: <Apple2gsToolbox:CStringBounds>
CStringBounds = $FE841D

;; Inherit: <Apple2gsToolbox:GetFontInfo>
GetFontInfo = $FE8577

;; Inherit: <Apple2gsToolbox:GetFGSize>
GetFGSize = $FE85AD

;; Inherit: <Apple2gsToolbox:GetROMFont>
GetROMFont = $FE85CA

;; Inherit: <Apple2gsToolbox:GetFontLore>
GetFontLore = $FE8664

;; Inherit: <Apple2gsToolbox:InflateTextBuffer>
InflateTextBuffer = $FE872C

;; Inherit: <Apple2gsToolbox:GetFontGlobals>
GetFontGlobals = $FE879D

;; Inherit: <Apple2gsToolbox:FrameOval>
FrameOval = $FE9607

;; Inherit: <Apple2gsToolbox:PaintOval>
PaintOval = $FE9629

;; Inherit: <Apple2gsToolbox:EraseOval>
EraseOval = $FE963D

;; Inherit: <Apple2gsToolbox:InvertOval>
InvertOval = $FE9651

;; Inherit: <Apple2gsToolbox:FillOval>
FillOval = $FE9665

;; Inherit: <Apple2gsToolbox:FrameRRect>
FrameRRect = $FE96EC

;; Inherit: <Apple2gsToolbox:PaintRRect>
PaintRRect = $FE9716

;; Inherit: <Apple2gsToolbox:EraseRRect>
EraseRRect = $FE9735

;; Inherit: <Apple2gsToolbox:InvertRRect>
InvertRRect = $FE9754

;; Inherit: <Apple2gsToolbox:FillRRect>
FillRRect = $FE9773

;; Inherit: <Apple2gsToolbox:FrameArc>
FrameArc = $FE97BD

;; Inherit: <Apple2gsToolbox:PaintArc>
PaintArc = $FE97DC

;; Inherit: <Apple2gsToolbox:EraseArc>
EraseArc = $FE97FB

;; Inherit: <Apple2gsToolbox:InvertArc>
InvertArc = $FE981A

;; Inherit: <Apple2gsToolbox:FillArc>
FillArc = $FE9839

;; Inherit: <Apple2gsToolbox:FramePoly>
FramePoly = $FEA144

;; Inherit: <Apple2gsToolbox:PaintPoly>
PaintPoly = $FEA149

;; Inherit: <Apple2gsToolbox:ErasePoly>
ErasePoly = $FEA14E

;; Inherit: <Apple2gsToolbox:InvertPoly>
InvertPoly = $FEA153

;; Inherit: <Apple2gsToolbox:FillPoly>
FillPoly = $FEA169

;; Inherit: <Apple2gsToolbox:OpenPoly>
OpenPoly = $FEA350

;; Inherit: <Apple2gsToolbox:ClosePoly>
ClosePoly = $FEA3B1

;; Inherit: <Apple2gsToolbox:KillPoly>
KillPoly = $FEA45D

;; Inherit: <Apple2gsToolbox:OffsetPoly>
OffsetPoly = $FEA46F

;; Inherit: <Apple2gsToolbox:MapPoly>
MapPoly = $FEA49D

;; Inherit: <Apple2gsToolbox:Return0>
Return0 = $FEFBDF

;; Inherit: <Apple2gsToolbox:Return6::PullPage>
Return6PullPage = $FEFC24

