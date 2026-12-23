; retrocore: style=strict
;; The routines and tables of the Macintosh Plus's ROM that its source doesn't have yet
;;
;; Each moves to its own module as the source reaches it.

;; The routine of the LoadSeg trap, $A9F0.
LoadSeg = $40F456

;; The routine of the UnloadSeg trap, $A9F1.
UnloadSeg = $40F4E0

;; The routine of the Chain trap, $A9F3.
ChainRoutine = $40F556

;; The routine of the Launch trap, $A9F2.
LaunchRoutine = $40F55C

;; The routine of the unnamed trap, $A0F8.
TrapA0F8 = $40F67A

;; The routine of the ExitToShell trap, $A9F4.
ExitToShell = $40F6D8

;; The routine of the GetAppParms trap, $A9F5.
GetAppParms = $40F710

;; The routine of the RDrvrInstall trap, $A04F.
RDrvrInstallRoutine = $40F72C

;; The routine of the unnamed trap, $A037.
TrapA037 = $40F790

;; The routine of the WriteParam trap, $A038.
WriteParam = $40F7AA

;; The routine of the ReadDateTime trap, $A039.
ReadDateTime = $40F7CA

;; The routine of the SetDateTime trap, $A03A.
SetDateTime = $40F7D4

;; The routine of the Delay trap, $A03B.
DelayRoutine = $40F7DC

;; The routine of the CmpString trap, $A03C.
CmpStringRoutine = $40F7EE

;; The routine of the RelString trap, $A050.
RelStringRoutine = $40F804

;; The routine of the unnamed trap, $A854.
UprString = $40F878

;; The routine of the InitUtil trap, $A03F.
InitUtilRoutine = $40FCC2

;; The routine of the unnamed trap, $A051.
TrapA051 = $40FE18

;; The routine of the unnamed trap, $A052.
TrapA052 = $40FE22

;; The routine of the SetAppBase trap, $A057.
SetAppBaseRoutine = $40FE76

;; The routine of the InitApplZone trap, $A02C.
InitApplZoneRoutine = $40FEE4

;; The routine of the InitZone trap, $A019.
InitZoneRoutine = $40FF38

;; The routine of the unnamed trap, $A81A.
GetZone = $40FFA4

;; The routine of the unnamed trap, $A81B.
SetZone = $40FFAA

;; The routine of the MaxBlock trap, $A061.
MaxBlock = $40FFB0

;; The routine of the unnamed trap, $A84C.
CompactMem = $40FFBE

;; The routine of the PurgeMem trap, $A04D.
PurgeMemRoutine = $40FFEE

;; The routine of the PurgeSpace trap, $A062.
PurgeSpace = $41000A

;; The routine of the FreeMem trap, $A01C.
FreeMem = $410014

;; The routine of the ResrvMem trap, $A040.
ResrvMemRoutine = $41001E

;; The routine of the unnamed trap, $A81D.
MaxMem = $41003C

;; The routine of the SetGrowZone trap, $A04B.
SetGrowZone = $410070

;; The routine of the SetApplLimit trap, $A02D.
SetApplLimit = $41007A

;; The routine of the StackSpace trap, $A065.
StackSpace = $41009E

;; The routine of the MaxApplZone trap, $A063.
MaxApplZone = $4100AE

;; The routine of the unnamed trap, $A81E.
NewPtrRoutine = $4100D6

;; The routine of the DisposPtr trap, $A01F.
DisposPtrRoutine = $4100F2

;; The routine of the GetPtrSize trap, $A021.
GetPtrSize = $410108

;; The routine of the SetPtrSize trap, $A020.
SetPtrSizeRoutine = $410112

;; The routine of the PtrZone trap, $A048.
PtrZone = $41011C

;; The routine of the NewEmptyHandle trap, $A066.
NewEmptyHandle = $41013A

;; The routine of the unnamed trap, $A822.
NewHandleRoutine = $41014E

;; The routine of the unnamed trap, $A823.
DisposHandleRoutine = $410170

;; The routine of the unnamed trap, $A825.
GetHandleSize = $410190

;; The routine of the unnamed trap, $A824.
SetHandleSizeRoutine = $41019C

;; The routine of the HandleZone trap, $A026.
HandleZone = $4101AE

;; The routine of the RecoverHandle trap, $A028.
RecoverHandle = $4101B6

;; The routine of the EmptyHandle trap, $A02B.
EmptyHandle = $4101DC

;; The routine of the ReallocHandle trap, $A027.
ReallocHandleRoutine = $4101EC

;; The routine of the unnamed trap, $A829.
HLockRoutine = $410230

;; The routine of the unnamed trap, $A82A.
HUnlockRoutine = $41023A

;; The routine of the HPurge trap, $A049.
HPurge = $410244

;; The routine of the HNoPurge trap, $A04A.
HNoPurge = $41024E

;; The routine of the MoreMasters trap, $A036.
MoreMasters = $410274

;; The routine of the MoveHHi trap, $A064.
MoveHHi = $41028C

;; The routine of the BlockMove trap, $A02E.
BlockMoveRoutine = $410CC0

;; The routine of the GetKeys trap, $A976.
GetKeys = $410F30

;; The routine of the Button trap, $A974.
ButtonRoutine = $410F4C

;; The routine of the TickCount trap, $A975.
TickCount = $410F5E

;; The routine of the GetMouse trap, $A972.
GetMouse = $410FA0

;; The routine of the StillDown trap, $A973.
StillDown = $410FB6

;; The routine of the WaitMouseUp trap, $A977.
WaitMouseUp = $410FDE

;; The routine of the EventAvail trap, $A971.
EventAvail = $410FFC

;; The routine of the GetNextEvent trap, $A970.
GetNextEventRoutine = $411000

;; The routine of the NewString trap, $A906.
NewString = $4111AC

;; The routine of the SetString trap, $A907.
SetString = $4111C4

;; The routine of the CalcVis trap, $A909.
CalcVis = $411238

;; The routine of the CalcVBehind trap, $A90A.
CalcVBehind = $411290

;; The routine of the ClipAbove trap, $A90B.
ClipAbove = $4112D4

;; The routine of the PaintOne trap, $A90C.
PaintOne = $4112F8

;; The routine of the PaintBehind trap, $A90D.
PaintBehind = $4113A2

;; The routine of the SaveOld trap, $A90E.
SaveOld = $41140E

;; The routine of the DrawNew trap, $A90F.
DrawNew = $41143C

;; The routine of the ShowHide trap, $A908.
ShowHide = $41149C

;; The routine of the GetWMgrPort trap, $A910.
GetWMgrPort = $4114DE

;; The routine of the CheckUpdate trap, $A911.
CheckUpdate = $4114E8

;; The routine of the InitWindows trap, $A912.
InitWindows = $41157C

;; The routine of the NewWindow trap, $A913.
NewWindow = $411642

;; The routine of the CloseWindow trap, $A92D.
CloseWindow = $411776

;; The routine of the DisposWindow trap, $A914.
DisposWindow = $411804

;; The routine of the ShowWindow trap, $A915.
ShowWindow = $411812

;; The routine of the HideWindow trap, $A916.
HideWindow = $41183A

;; The routine of the GetWRefCon trap, $A917.
GetWRefCon = $411864

;; The routine of the SetWRefCon trap, $A918.
SetWRefCon = $411872

;; The routine of the SetWindowPic trap, $A92E.
SetWindowPic = $411882

;; The routine of the GetWindowPic trap, $A92F.
GetWindowPic = $411888

;; The routine of the GetWTitle trap, $A919.
GetWTitle = $41188E

;; The routine of the SetWTitle trap, $A91A.
SetWTitle = $4118A6

;; The routine of the DeltaPoint trap, $A94F.
DeltaPoint = $411924

;; The routine of the MoveWindow trap, $A91B.
MoveWindow = $411974

;; The routine of the HiliteWindow trap, $A91C.
HiliteWindow = $411A84

;; The routine of the SizeWindow trap, $A91D.
SizeWindow = $411AC4

;; The routine of the ZoomWindow trap, $A83A.
ZoomWindow = $411B18

;; The routine of the TrackGoAway trap, $A91E.
TrackGoAway = $411B7E

;; The routine of the TrackBox trap, $A83B.
TrackBox = $411B86

;; The routine of the SelectWindow trap, $A91F.
SelectWindow = $411BF4

;; The routine of the BringToFront trap, $A920.
BringToFront = $411C24

;; The routine of the SendBehind trap, $A921.
SendBehind = $411CC0

;; The routine of the BeginUpdate trap, $A922.
BeginUpdate = $411D16

;; The routine of the EndUpdate trap, $A923.
EndUpdate = $411D50

;; The routine of the FrontWindow trap, $A924.
FrontWindow = $411D72

;; The routine of the DragWindow trap, $A925.
DragWindow = $411D9C

;; The routine of the DragGrayRgn trap, $A905.
DragGrayRgn = $411E5A

;; The routine of the DragTheRgn trap, $A926.
DragTheRgn = $411E66

;; The routine of the InvalRgn trap, $A927.
InvalRgn = $411F8E

;; The routine of the InvalRect trap, $A928.
InvalRect = $411FCE

;; The routine of the ValidRgn trap, $A929.
ValidRgn = $411FEC

;; The routine of the ValidRect trap, $A92A.
ValidRect = $411FF0

;; The routine of the GrowWindow trap, $A92B.
GrowWindow = $411FF4

;; The routine of the FindWindow trap, $A92C.
FindWindow = $4120F6

;; The routine of the DrawGrowIcon trap, $A904.
DrawGrowIcon = $41217A

;; The routine of the InitMenus trap, $A930.
InitMenus = $412198

;; The routine of the ClearMenuBar trap, $A934.
ClearMenuBar = $4121FE

;; The routine of the InsertMenu trap, $A935.
InsertMenu = $41220E

;; The routine of the DeleteMenu trap, $A936.
DeleteMenu = $4122AE

;; The routine of the DrawMenuBar trap, $A937.
DrawMenuBar = $412350

;; The routine of the HiliteMenu trap, $A938.
HiliteMenu = $4123DA

;; The routine of the EnableItem trap, $A939.
EnableItem = $412404

;; The routine of the DisableItem trap, $A93A.
DisableItem = $412420

;; The routine of the MenuSelect trap, $A93D.
MenuSelect = $41246E

;; The routine of the GetMenuBar trap, $A93B.
GetMenuBar = $41279E

;; The routine of the SetMenuBar trap, $A93C.
SetMenuBar = $4127B2

;; The routine of the DisposMenu trap, $A932.
DisposMenu = $4127C2

;; The routine of the FlashMenuBar trap, $A94C.
FlashMenuBarRoutine = $4127D8

;; The routine of the GetItmIcon trap, $A93F.
GetItmIcon = $4128AC

;; The routine of the SetItmIcon trap, $A940.
SetItmIcon = $4128B0

;; The routine of the GetItmStyle trap, $A941.
GetItmStyle = $4128B4

;; The routine of the SetItmStyle trap, $A942.
SetItmStyle = $4128B8

;; The routine of the GetItmMark trap, $A943.
GetItmMark = $4128BC

;; The routine of the SetItmMark trap, $A944.
SetItmMark = $4128C0

;; The routine of the CheckItem trap, $A945.
CheckItem = $4128C4

;; The routine of the MenuKey trap, $A93E.
MenuKey = $4128E4

;; The routine of the GetItem trap, $A946.
GetItem = $412960

;; The routine of the CalcMenuSize trap, $A948.
CalcMenuSize = $412994

;; The routine of the NewMenu trap, $A931.
NewMenu = $4129CA

;; The routine of the AppendMenu trap, $A933.
AppendMenu = $412A1A

;; The routine of the InsMenuItem trap, $A826.
InsMenuItem = $412A22

;; The routine of the GetMHandle trap, $A949.
GetMHandle = $412B7E

;; The routine of the DelMenuItem trap, $A952.
DelMenuItem = $412B9E

;; The routine of the SetItem trap, $A947.
SetItem = $412BD0

;; The routine of the SetMFlash trap, $A94A.
SetMFlash = $412C16

;; The routine of the AddResMenu trap, $A94D.
AddResMenu = $412C20

;; The routine of the InsertResMenu trap, $A951.
InsertResMenu = $412C28

;; The routine of the CountMItems trap, $A950.
CountMItems = $412CFC

;; The routine of the PlotIcon trap, $A94B.
PlotIconRoutine = $412D18

;; The routine of the NewControl trap, $A954.
NewControl = $412D54

;; The routine of the DisposControl trap, $A955.
DisposControl = $412E96

;; The routine of the KillControls trap, $A956.
KillControls = $412EBA

;; The routine of the Draw1Control trap, $A96D.
Draw1Control = $412ECC

;; The routine of the ShowControl trap, $A957.
ShowControl = $412ED6

;; The routine of the HideControl trap, $A958.
HideControl = $412EF4

;; The routine of the MoveControl trap, $A959.
MoveControl = $412F0E

;; The routine of the GetCRefCon trap, $A95A.
GetCRefCon = $412F4C

;; The routine of the SetCRefCon trap, $A95B.
SetCRefCon = $412F5A

;; The routine of the GetCtlAction trap, $A96A.
GetCtlAction = $412F6A

;; The routine of the SetCtlAction trap, $A96B.
SetCtlAction = $412F6E

;; The routine of the SizeControl trap, $A95C.
SizeControl = $412F72

;; The routine of the HiliteControl trap, $A95D.
HiliteControl = $412F9A

;; The routine of the GetCTitle trap, $A95E.
GetCTitle = $412FC6

;; The routine of the SetCTitle trap, $A95F.
SetCTitle = $412FDE

;; The routine of the GetCtlValue trap, $A960.
GetCtlValue = $413020

;; The routine of the GetMinCtl trap, $A961.
GetMinCtl = $41302E

;; The routine of the GetMaxCtl trap, $A962.
GetMaxCtl = $413032

;; The routine of the SetCtlValue trap, $A963.
SetCtlValue = $413036

;; The routine of the SetMinCtl trap, $A964.
SetMinCtl = $413078

;; The routine of the SetMaxCtl trap, $A965.
SetMaxCtl = $41307C

;; The routine of the TestControl trap, $A966.
TestControl = $413080

;; The routine of the DragControl trap, $A967.
DragControl = $4130AE

;; The routine of the TrackControl trap, $A968.
TrackControl = $413160

;; The routine of the UpdtControl trap, $A953.
UpdtControl = $41324E

;; The routine of the DrawControls trap, $A969.
DrawControls = $41325E

;; The routine of the FindControl trap, $A96C.
FindControl = $4132E6

;; The routine of the InitResources trap, $A995.
InitResourcesRoutine = $413376

;; The routine of the unnamed trap, $A0F9.
TrapA0F9 = $4134D4

;; The routine of the unnamed trap, $A0FB.
TrapA0FB = $413618

;; The routine of the RsrcZoneInit trap, $A996.
RsrcZoneInit = $413708

;; The routine of the CreateResFile trap, $A9B1.
CreateResFile = $4137A6

;; The routine of the OpenResFile trap, $A997.
OpenResFile = $4137F0

;; The routine of the OpenRFPerm trap, $A9C4.
OpenRFPerm = $41381A

;; The routine of the UseResFile trap, $A998.
UseResFile = $41382E

;; The routine of the GetResFileAttrs trap, $A9F6.
GetResFileAttrs = $413838

;; The routine of the SetResFileAttrs trap, $A9F7.
SetResFileAttrs = $413844

;; The routine of the UpdateResFile trap, $A999.
UpdateResFile = $413910

;; The routine of the unnamed trap, $A0FA.
TrapA0FA = $4139DC

;; The routine of the CloseResFile trap, $A99A.
CloseResFile = $413BD2

;; The routine of the Count1Resources trap, $A80D.
Count1Resources = $413C76

;; The routine of the CountResources trap, $A99C.
CountResources = $413C7A

;; The routine of the Get1IxResource trap, $A80E.
Get1IxResource = $413CA0

;; The routine of the GetIndResource trap, $A99D.
GetIndResource = $413CA4

;; The routine of the Count1Types trap, $A81C.
Count1Types = $413D3C

;; The routine of the CountTypes trap, $A99E.
CountTypes = $413D40

;; The routine of the Get1IxType trap, $A80F.
Get1IxType = $413D86

;; The routine of the GetIndType trap, $A99F.
GetIndType = $413D8A

;; The routine of the Unique1ID trap, $A810.
Unique1ID = $413DAC

;; The routine of the UniqueID trap, $A9C1.
UniqueID = $413DB0

;; The routine of the Get1Resource trap, $A81F.
Get1Resource = $413DEA

;; The routine of the GetResource trap, $A9A0.
GetResourceRoutine = $413DEE

;; The routine of the Get1NamedResource trap, $A820.
Get1NamedResource = $413E2E

;; The routine of the GetNamedResource trap, $A9A1.
GetNamedResourceRoutine = $413E32

;; The routine of the unnamed trap, $A0FC.
TrapA0FC = $414136

;; The routine of the LoadResource trap, $A9A2.
LoadResourceRoutine = $4143CC

;; The routine of the ReleaseResource trap, $A9A3.
ReleaseResourceRoutine = $41440A

;; The routine of the DetachResource trap, $A992.
DetachResourceRoutine = $414434

;; The routine of the ChangedResource trap, $A9AA.
ChangedResource = $41444C

;; The routine of the WriteResource trap, $A9B0.
WriteResource = $414482

;; The routine of the HomeResFile trap, $A9A4.
HomeResFile = $4144BC

;; The routine of the SetResPurge trap, $A993.
SetResPurge = $4144E4

;; The routine of the SetResLoad trap, $A99B.
SetResLoad = $414504

;; The routine of the CurResFile trap, $A994.
CurResFile = $41450E

;; The routine of the ResError trap, $A9AF.
ResError = $414516

;; The routine of the unnamed trap, $A9AC.
TrapA9AC = $41451E

;; The routine of the unnamed trap, $A9AE.
TrapA9AE = $41452E

;; The routine of the GetResAttrs trap, $A9A6.
GetResAttrs = $414538

;; The routine of the SetResAttrs trap, $A9A7.
SetResAttrs = $41454C

;; The routine of the GetResInfo trap, $A9A8.
GetResInfoRoutine = $41457E

;; The routine of the SetResInfo trap, $A9A9.
SetResInfo = $4145C4

;; The routine of the AddResource trap, $A9AB.
AddResource = $41460E

;; The routine of the RmveResource trap, $A9AD.
RmveResource = $4146E8

;; The routine of the SizeRsrc trap, $A9A5.
SizeRsrc = $414864

;; The routine of the MaxSizeRsrc trap, $A821.
MaxSizeRsrc = $414886

;; The routine of the RsrcMapEntry trap, $A9C5.
RsrcMapEntry = $41489A

;; The routine of the InitDialogs trap, $A97B.
InitDialogs = $4148B2

;; The routine of the StopAlert trap, $A986.
StopAlert = $414968

;; The routine of the NoteAlert trap, $A987.
NoteAlert = $41496C

;; The routine of the CautionAlert trap, $A988.
CautionAlert = $414970

;; The routine of the Alert trap, $A985.
AlertRoutine = $414974

;; The routine of the GetNewDialog trap, $A97C.
GetNewDialog = $414A90

;; The routine of the NewDialog trap, $A97D.
NewDialog = $414AC8

;; The routine of the IsDialogEvent trap, $A97F.
IsDialogEvent = $414B60

;; The routine of the DialogSelect trap, $A980.
DialogSelect = $414B9A

;; The routine of the ModalDialog trap, $A991.
ModalDialog = $414BDA

;; The routine of the DrawDialog trap, $A981.
DrawDialog = $414C68

;; The routine of the UpdtDialog trap, $A978.
UpdtDialog = $414C80

;; The routine of the CloseDialog trap, $A982.
CloseDialog = $414C9E

;; The routine of the DisposDialog trap, $A983.
DisposDialog = $414D24

;; The routine of the CouldDialog trap, $A979.
CouldDialog = $414D5A

;; The routine of the CouldAlert trap, $A989.
CouldAlert = $414D68

;; The routine of the FreeDialog trap, $A97A.
FreeDialog = $414DB4

;; The routine of the FreeAlert trap, $A98A.
FreeAlert = $414DC2

;; The routine of the ParamText trap, $A98B.
ParamText = $414E0E

;; The routine of the ErrorSound trap, $A98C.
ErrorSound = $414E32

;; The routine of the GetDItem trap, $A98D.
GetDItem = $414E3A

;; The routine of the SetDItem trap, $A98E.
SetDItem = $414E80

;; The routine of the GetIText trap, $A990.
GetIText = $414EB6

;; The routine of the SetIText trap, $A98F.
SetIText = $414ED6

;; The routine of the SelIText trap, $A97E.
SelIText = $414F38

;; The routine of the HideDItem trap, $A827.
HideDItem = $414F92

;; The routine of the ShowDItem trap, $A828.
ShowDItem = $414FF0

;; The routine of the FindDItem trap, $A984.
FindDItem = $415064

;; The routine of the Munger trap, $A9E0.
MungerRoutine = $415588

;; The routine of the unnamed trap, $A819.
TrapA819 = $4155B6

;; The routine of the HandToHand trap, $A9E1.
HandToHand = $4156EC

;; The routine of the PtrToXHand trap, $A9E2.
PtrToXHand = $41570A

;; The routine of the PtrToHand trap, $A9E3.
PtrToHand = $415712

;; The routine of the HandAndHand trap, $A9E4.
HandAndHand = $41572C

;; The routine of the PtrAndHand trap, $A9EF.
PtrAndHand = $415750

;; The routine of the unnamed trap, $A9F8.
TrapA9F8 = $415760

;; The routine of the LongMul trap, $A867.
LongMulRoutine = $4157B2

;; The routine of the FracMul trap, $A84A.
FracMul = $4157DE

;; The routine of the FixMul trap, $A868.
FixMulRoutine = $4157E6

;; The routine of the FracDiv trap, $A84B.
FracDiv = $4158B0

;; The routine of the FixDiv trap, $A84D.
FixDiv = $4158B6

;; The routine of the FracSqrt trap, $A849.
FracSqrt = $415900

;; The routine of the FixRatio trap, $A869.
FixRatioRoutine = $41593A

;; The routine of the LoWord trap, $A86B.
LoWord = $415974

;; The routine of the HiWord trap, $A86A.
HiWord = $41597C

;; The routine of the FixRound trap, $A86C.
FixRound = $415986

;; The routine of the FracCos trap, $A847.
FracCos = $4159A6

;; The routine of the FracSin trap, $A848.
FracSin = $4159AE

;; The routine of the FixAtan2 trap, $A818.
FixAtan2 = $415A56

;; The routine of the Fix2X trap, $A843.
Fix2X = $415B18

;; The routine of the Frac2X trap, $A845.
Frac2X = $415B1E

;; The routine of the X2Fix trap, $A844.
X2Fix = $415B4A

;; The routine of the X2Frac trap, $A846.
X2Frac = $415B50

;; The routine of the Fix2Long trap, $A840.
Fix2Long = $415BAC

;; The routine of the Frac2Fix trap, $A842.
Frac2Fix = $415BB0

;; The routine of the Long2Fix trap, $A83F.
Long2Fix = $415BCC

;; The routine of the Fix2Frac trap, $A841.
Fix2Frac = $415BD0

;; The routine of the SystemEvent trap, $A9B2.
SystemEvent = $415BE0

;; The routine of the SystemClick trap, $A9B3.
SystemClick = $415CA0

;; The routine of the SystemTask trap, $A9B4.
SystemTask = $415D72

;; The routine of the SystemMenu trap, $A9B5.
SystemMenu = $415DEE

;; The routine of the SysEdit trap, $A9C2.
SysEdit = $415E36

;; The routine of the OpenDeskAcc trap, $A9B6.
OpenDeskAcc = $415E64

;; The routine of the CloseDeskAcc trap, $A9B7.
CloseDeskAcc = $415EB2

;; The routine of the GetPattern trap, $A9B8.
GetPattern = $415ECC

;; The routine of the GetCursor trap, $A9B9.
GetCursor = $415EE6

;; The routine of the GetString trap, $A9BA.
GetString = $415EEE

;; The routine of the GetIcon trap, $A9BB.
GetIcon = $415EF6

;; The routine of the GetPicture trap, $A9BC.
GetPicture = $415EFE

;; The routine of the GetNewWindow trap, $A9BD.
GetNewWindow = $415F06

;; The routine of the GetNewControl trap, $A9BE.
GetNewControl = $415F5C

;; The routine of the GetRMenu trap, $A9BF.
GetRMenu = $415FAC

;; The routine of the GetNewMBar trap, $A9C0.
GetNewMBar = $41602A

;; The routine of the TEGetText trap, $A9CB.
TEGetText = $41608E

;; The routine of the TEInit trap, $A9CC.
TEInit = $41609A

;; The routine of the TEDispose trap, $A9CD.
TEDispose = $4160C0

;; The routine of the TextBox trap, $A9CE.
TextBox = $4160DE

;; The routine of the TESetText trap, $A9CF.
TESetText = $4161BC

;; The routine of the TECalText trap, $A9D0.
TECalText = $416200

;; The routine of the TESetSelect trap, $A9D1.
TESetSelect = $41623A

;; The routine of the TENew trap, $A9D2.
TENew = $416266

;; The routine of the TEUpdate trap, $A9D3.
TEUpdate = $4162E0

;; The routine of the TEClick trap, $A9D4.
TEClick = $41630E

;; The routine of the unnamed trap, $A0FD.
TrapA0FD = $4165FA

;; The routine of the TECopy trap, $A9D5.
TECopy = $4167AE

;; The routine of the TECut trap, $A9D6.
TECut = $4167D4

;; The routine of the TEDelete trap, $A9D7.
TEDelete = $4167E2

;; The routine of the unnamed trap, $A0FE.
TrapA0FE = $416854

;; The routine of the unnamed trap, $A0FF.
TrapA0FF = $4168C8

;; The routine of the TEActivate trap, $A9D8.
TEActivate = $416A62

;; The routine of the TEDeactivate trap, $A9D9.
TEDeactivate = $416A84

;; The routine of the TEIdle trap, $A9DA.
TEIdle = $416A9A

;; The routine of the TEPaste trap, $A9DB.
TEPaste = $416AC2

;; The routine of the TEInsert trap, $A9DE.
TEInsert = $416B80

;; The routine of the TEKey trap, $A9DC.
TEKey = $416BAE

;; The routine of the TESetJust trap, $A9DF.
TESetJust = $416BEC

;; The routine of the TEScroll trap, $A9DD.
TEScroll = $416C12

;; The routine of the TEPinScroll trap, $A812.
TEPinScroll = $416C54

;; The routine of the TESelView trap, $A811.
TESelView = $416CC0

;; The routine of the TEAutoView trap, $A813.
TEAutoView = $416D2C

;; The routine of the InfoScrap trap, $A9F9.
InfoScrap = $416DAC

;; The routine of the UnlodeScrap trap, $A9FA.
UnlodeScrap = $416E26

;; The routine of the LodeScrap trap, $A9FB.
LodeScrap = $416E5A

;; The routine of the ZeroScrap trap, $A9FC.
ZeroScrap = $416E8E

;; The routine of the GetScrap trap, $A9FD.
GetScrap = $416EDA

;; The routine of the PutScrap trap, $A9FE.
PutScrap = $416F4A

;; The routine of the InitPack trap, $A9E5.
InitPack = $416F90

;; The routine of the InitAllPacks trap, $A9E6.
InitAllPacks = $416FB2

;; The routine of the Pack0 trap, $A9E7.
Pack0 = $417032

;; The routine of the Pack1 trap, $A9E8.
Pack1 = $417034

;; The routine of the Pack2 trap, $A9E9.
Pack2 = $417036

;; The routine of the Pack3 trap, $A9EA.
Pack3 = $417038

;; The routine of the FP68K trap, $A9EB.
FP68K = $41703A

;; The routine of the Elems68K trap, $A9EC.
Elems68K = $41703C

;; The routine of the Pack6 trap, $A9ED.
Pack6 = $41703E

;; The routine of the Pack7 trap, $A9EE.
Pack7 = $417040

;; The routine of the Pack8 trap, $A816.
Pack8 = $417042

;; The routine of the Pack9 trap, $A82B.
Pack9 = $417044

;; The routine of the Pack10 trap, $A82C.
Pack10 = $417046

;; The routine of the Pack11 trap, $A82D.
Pack11 = $417048

;; The routine of the Pack12 trap, $A82E.
Pack12 = $41704A

;; The routine of the Pack13 trap, $A82F.
Pack13 = $41704C

;; The routine of the Pack14 trap, $A830.
Pack14 = $41704E

;; The routine of the Pack15 trap, $A831.
Pack15 = $417050

;; The routine of the Secs2Date trap, $A9C6.
Secs2Date = $417052

;; The routine of the Date2Secs trap, $A9C7.
Date2Secs = $4170CA

;; The routine of the SCSIDispatch trap, $A815.
SCSIDispatchRoutine = $41712C

;; The routine of the unnamed trap, $A058.
TrapA058 = $4175D2

;; The routine of the unnamed trap, $A059.
TrapA059 = $4175E0

;; The routine of the unnamed trap, $A05A.
TrapA05A = $4175FA

;; Sets up the SCSI Manager, and starts the disks' drivers.
InitScsi = $41FFC0
