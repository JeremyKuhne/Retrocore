; retrocore: style=strict
;; Macintosh 64K ROM: the traps' routines ($40509A-$405339)
;;
;; Where each trap's routine is, for <StartSystem>, which makes the table at <TrapTable> from it. The system's traps
;; from $A000 on and the Toolbox's from $A850 on share its 512 entries: the low nine bits of the trap word are the
;; entry's number.

;; An entry of <PackedTraps>: a word, how many words the routine is after the ROM's start.
;; Parameters:
;;   routine = the trap's routine
.macro Routine routine
    .dbyt (routine - RomStart) / 2
.endmacro

;; An entry of <PackedTraps>: a byte, for a routine 2 to 254 bytes after the last one.
;; Parameters:
;;   last = the last routine
;;   routine = the trap's routine
.macro NearRoutine last, routine
    .byte $80 | (routine - last) / 2
.endmacro

;; Entries of <PackedTraps>: bytes, for traps that have no routine.
;; Parameters:
;;   count = how many traps
.macro NoRoutine count
    .repeat count
        .byte $80
    .endrepeat
.endmacro

;; The places of the traps' routines, packed.
PackedTraps:
    Routine OpenFileOrDriver ; $A000
    Routine CloseFileOrDriver ; $A001
    NearRoutine CloseFileOrDriver, ReadFileOrDriver ; $A002
    NearRoutine ReadFileOrDriver, WriteFileOrDriver ; $A003
    NearRoutine WriteFileOrDriver, ControlDriver ; $A004
    NearRoutine ControlDriver, GetDriverStatus ; $A005
    NearRoutine GetDriverStatus, KillRequests ; $A006
    Routine GetVolumeInformation ; $A007
    Routine CreateFile ; $A008
    NearRoutine CreateFile, DeleteFile ; $A009
    Routine OpenResourceFork ; $A00A
    Routine RenameFile ; $A00B
    Routine GetFileInformation ; $A00C
    Routine SetFileInformation ; $A00D
    Routine UnmountVolume ; $A00E
    Routine MountVolume ; $A00F
    Routine AllocateFile ; $A010
    Routine GetFileEnd ; $A011
    NearRoutine GetFileEnd, SetFileEnd ; $A012
    Routine FlushVolume ; $A013
    Routine GetVolume ; $A014
    Routine SetVolume ; $A015
    Routine InitQueue ; $A016
    Routine EjectVolume ; $A017
    Routine GetPosition ; $A018
    Routine InitZoneRoutine ; $A019
    NearRoutine InitZoneRoutine, GetZone ; $A01A
    NearRoutine GetZone, SetZone ; $A01B
    NearRoutine SetZone, FreeMem ; $A01C
    NearRoutine FreeMem, MaxMem ; $A01D
    NearRoutine MaxMem, NewPtrRoutine ; $A01E
    NearRoutine NewPtrRoutine, DisposPtrRoutine ; $A01F
    NearRoutine DisposPtrRoutine, SetPtrSizeRoutine ; $A020
    Routine GetPtrSize ; $A021
    NearRoutine GetPtrSize, NewHandleRoutine ; $A022
    NearRoutine NewHandleRoutine, NewHandleRoutine::DisposHandleRoutine ; $A023
    NearRoutine NewHandleRoutine::DisposHandleRoutine, SetHandleSizeRoutine ; $A024
    Routine GetHandleSizeRoutine ; $A025
    NearRoutine GetHandleSizeRoutine, HandleZone ; $A026
    NearRoutine HandleZone, ReallocHandleRoutine ; $A027
    Routine RecoverHandle ; $A028
    NearRoutine RecoverHandle, HLockRoutine ; $A029
    NearRoutine HLockRoutine, HLockRoutine::HUnlockRoutine ; $A02A
    Routine EmptyHandleRoutine ; $A02B
    Routine MakeApplicationZone ; $A02C
    Routine SetGrowZoneRoutine::SetApplLimitRoutine ; $A02D
    Routine BlockMoveRoutine ; $A02E
    Routine PostEvent ; $A02F
    NearRoutine PostEvent, OSEventAvail ; $A030
    NearRoutine OSEventAvail, GetOSEvent ; $A031
    NearRoutine GetOSEvent, FlushEvents ; $A032
    Routine VInstall ; $A033
    NearRoutine VInstall, VRemove ; $A034
    NoRoutine 2
    Routine CopySettings ; $A037
    NearRoutine CopySettings, WriteParam ; $A038
    NearRoutine WriteParam, ReadDateTime ; $A039
    NearRoutine ReadDateTime, SetDateTime ; $A03A
    NearRoutine SetDateTime, DelayRoutine ; $A03B
    NearRoutine DelayRoutine, CmpStringRoutine ; $A03C
    Routine DrvrInstall ; $A03D
    NearRoutine DrvrInstall, DrvrRemove ; $A03E
    Routine InitUtilRoutine ; $A03F
    Routine ResrvMemRoutine ; $A040
    Routine LockFile ; $A041
    NearRoutine LockFile, UnlockFile ; $A042
    Routine SetFileType ; $A043
    Routine SetPosition ; $A044
    Routine FlushFile ; $A045
    Routine GetTrapAddress ; $A046
    NearRoutine GetTrapAddress, SetTrapAddress ; $A047
    Routine PtrZone ; $A048
    NearRoutine PtrZone, HLockRoutine::HPurge ; $A049
    NearRoutine HLockRoutine::HPurge, HLockRoutine::HNoPurge ; $A04A
    Routine SetGrowZoneRoutine ; $A04B
    Routine CompactMemRoutine ; $A04C
    NearRoutine CompactMemRoutine, CompactMemRoutine::PurgeMemRoutine ; $A04D
    Routine AddDrive ; $A04E
    Routine RDrvrInstallRoutine ; $A04F
    Routine InitCursorTrap ; $A850
    NearRoutine InitCursorTrap, SetCursorTrap ; $A851
    NearRoutine SetCursorTrap, HideCursorTrap ; $A852
    NearRoutine HideCursorTrap, ShowCursorTrap ; $A853
    Routine UprString ; $A054
    Routine ShieldCursorTrap ; $A855
    NearRoutine ShieldCursorTrap, ObscureCursorTrap ; $A856
    Routine SetAppBaseRoutine ; $A057
    Routine BitAnd ; $A858
    NearRoutine BitAnd, BitXor ; $A859
    NearRoutine BitXor, BitNot ; $A85A
    NearRoutine BitNot, BitOr ; $A85B
    NearRoutine BitOr, BitShift ; $A85C
    NearRoutine BitShift, BitTst ; $A85D
    NearRoutine BitTst, BitSet ; $A85E
    NearRoutine BitSet, BitClr ; $A85F
    NoRoutine 1
    NearRoutine BitClr, RandomNumber ; $A861
    NearRoutine RandomNumber, ForeColor ; $A862
    NearRoutine ForeColor, BackColor ; $A863
    NearRoutine BackColor, ColorBit ; $A864
    Routine GetPixel ; $A865
    NearRoutine GetPixel, StuffHex ; $A866
    NearRoutine StuffHex, LongMulRoutine ; $A867
    NearRoutine LongMulRoutine, FixMulRoutine ; $A868
    NearRoutine FixMulRoutine, FixRatioRoutine ; $A869
    NearRoutine FixRatioRoutine, HiWord ; $A86A
    NearRoutine HiWord, LoWord ; $A86B
    NearRoutine LoWord, FixRound ; $A86C
    Routine InitPort ; $A86D
    Routine InitGraf ; $A86E
    NearRoutine InitGraf, OpenPort ; $A86F
    Routine LocalToGlobal ; $A870
    NearRoutine LocalToGlobal, GlobalToLocal ; $A871
    NearRoutine GlobalToLocal, GrafDevice ; $A872
    NearRoutine GrafDevice, SetPort ; $A873
    NearRoutine SetPort, GetPort ; $A874
    NearRoutine GetPort, SetPBits ; $A875
    NearRoutine SetPBits, PortSize ; $A876
    NearRoutine PortSize, MovePortTo ; $A877
    NearRoutine MovePortTo, SetOrigin ; $A878
    NearRoutine SetOrigin, SetClip ; $A879
    NearRoutine SetClip, GetClip ; $A87A
    NearRoutine GetClip, ClipRect ; $A87B
    NearRoutine ClipRect, BackPat ; $A87C
    Routine ClosePort ; $A87D
    Routine AddPt ; $A87E
    NearRoutine AddPt, SubPt ; $A87F
    NearRoutine SubPt, SetPt ; $A880
    NearRoutine SetPt, EqualPt ; $A881
    NearRoutine EqualPt, StdText ; $A882
    Routine DrawChar ; $A883
    NearRoutine DrawChar, DrawString ; $A884
    NearRoutine DrawString, DrawText ; $A885
    NearRoutine DrawText, TextWidth ; $A886
    Routine TextFont ; $A887
    NearRoutine TextFont, TextFace ; $A888
    NearRoutine TextFace, TextMode ; $A889
    NearRoutine TextMode, TextSize ; $A88A
    Routine GetFontInfo ; $A88B
    Routine StringWidth ; $A88C
    Routine CharWidth ; $A88D
    Routine SpaceExtra ; $A88E
    NoRoutine 1
    Routine StdLine ; $A890
    NearRoutine StdLine, LineTo ; $A891
    NearRoutine LineTo, LineBy ; $A892
    NearRoutine LineBy, MoveTo ; $A893
    NearRoutine MoveTo, MoveBy ; $A894
    NoRoutine 1
    NearRoutine MoveBy, HidePen ; $A896
    NearRoutine HidePen, ShowPen ; $A897
    NearRoutine ShowPen, GetPenState ; $A898
    NearRoutine GetPenState, SetPenState ; $A899
    NearRoutine SetPenState, GetPen ; $A89A
    NearRoutine GetPen, PenSize ; $A89B
    NearRoutine PenSize, PenMode ; $A89C
    NearRoutine PenMode, PenPat ; $A89D
    NearRoutine PenPat, PenNormal ; $A89E
    NoRoutine 1
    Routine StdRect ; $A8A0
    NearRoutine StdRect, FrameRect ; $A8A1
    NearRoutine FrameRect, PaintRect ; $A8A2
    NearRoutine PaintRect, EraseRect ; $A8A3
    NearRoutine EraseRect, InverRect ; $A8A4
    NearRoutine InverRect, FillRect ; $A8A5
    Routine EqualRect ; $A8A6
    Routine SetRect ; $A8A7
    NearRoutine SetRect, OffsetRect ; $A8A8
    NearRoutine OffsetRect, InsetRect ; $A8A9
    NearRoutine InsetRect, SectRect ; $A8AA
    NearRoutine SectRect, UnionRect ; $A8AB
    NearRoutine UnionRect, Pt2Rect ; $A8AC
    NearRoutine Pt2Rect, PtInRect ; $A8AD
    Routine EmptyRect ; $A8AE
    Routine StdRRect ; $A8AF
    NearRoutine StdRRect, FrameRoundRect ; $A8B0
    NearRoutine FrameRoundRect, PaintRoundRect ; $A8B1
    NearRoutine PaintRoundRect, EraseRoundRect ; $A8B2
    NearRoutine EraseRoundRect, InverRoundRect ; $A8B3
    NearRoutine InverRoundRect, FillRoundRect ; $A8B4
    NoRoutine 1
    NearRoutine FillRoundRect, StdOval ; $A8B6
    NearRoutine StdOval, FrameOval ; $A8B7
    NearRoutine FrameOval, PaintOval ; $A8B8
    NearRoutine PaintOval, EraseOval ; $A8B9
    NearRoutine EraseOval, InverOval ; $A8BA
    NearRoutine InverOval, FillOval ; $A8BB
    NoRoutine 1
    Routine StdArc ; $A8BD
    NearRoutine StdArc, FrameArc ; $A8BE
    NearRoutine FrameArc, PaintArc ; $A8BF
    NearRoutine PaintArc, EraseArc ; $A8C0
    NearRoutine EraseArc, InverArc ; $A8C1
    NearRoutine InverArc, FillArc ; $A8C2
    Routine PtToAngle ; $A8C3
    NoRoutine 1
    NearRoutine PtToAngle, StdPoly ; $A8C5
    NearRoutine StdPoly, FramePoly ; $A8C6
    NearRoutine FramePoly, PaintPoly ; $A8C7
    NearRoutine PaintPoly, ErasePoly ; $A8C8
    NearRoutine ErasePoly, InverPoly ; $A8C9
    NearRoutine InverPoly, FillPoly ; $A8CA
    NearRoutine FillPoly, OpenPoly ; $A8CB
    NearRoutine OpenPoly, ClosePoly ; $A8CC
    NearRoutine ClosePoly, KillPoly ; $A8CD
    NearRoutine KillPoly, OffsetPoly ; $A8CE
    Routine PackBits ; $A8CF
    NearRoutine PackBits, UnpackBits ; $A8D0
    Routine StdRgn ; $A8D1
    NearRoutine StdRgn, FrameRgn ; $A8D2
    NearRoutine FrameRgn, PaintRgn ; $A8D3
    NearRoutine PaintRgn, EraseRgn ; $A8D4
    NearRoutine EraseRgn, InverRgn ; $A8D5
    NearRoutine InverRgn, FillRgn ; $A8D6
    NoRoutine 1
    NearRoutine FillRgn, NewRgn ; $A8D8
    NearRoutine NewRgn, DisposRgn ; $A8D9
    NearRoutine DisposRgn, OpenRgn ; $A8DA
    NearRoutine OpenRgn, CloseRgn ; $A8DB
    NearRoutine CloseRgn, CopyRgn ; $A8DC
    NearRoutine CopyRgn, SetEmptyRgn ; $A8DD
    NearRoutine SetEmptyRgn, SetRectRgn ; $A8DE
    NearRoutine SetRectRgn, RectRgn ; $A8DF
    NearRoutine RectRgn, OfsetRgn ; $A8E0
    NearRoutine OfsetRgn, InsetRgn ; $A8E1
    NearRoutine InsetRgn, EmptyRgn ; $A8E2
    NearRoutine EmptyRgn, EqualRgn ; $A8E3
    NearRoutine EqualRgn, SectRgn ; $A8E4
    NearRoutine SectRgn, UnionRgn ; $A8E5
    NearRoutine UnionRgn, DiffRgn ; $A8E6
    NearRoutine DiffRgn, XOrRgn ; $A8E7
    NearRoutine XOrRgn, PtInRgn ; $A8E8
    NearRoutine PtInRgn, RectInRgn ; $A8E9
    Routine SetStdProcs ; $A8EA
    Routine StdBits ; $A8EB
    Routine CopyBits ; $A8EC
    Routine StdTxMeas ; $A8ED
    Routine StdGetPic ; $A8EE
    Routine ScrollRect ; $A8EF
    Routine StdPutPic ; $A8F0
    Routine StdComment ; $A8F1
    NearRoutine StdComment, PicComment ; $A8F2
    NearRoutine PicComment, OpenPicture ; $A8F3
    NearRoutine OpenPicture, ClosePicture ; $A8F4
    NearRoutine ClosePicture, KillPicture ; $A8F5
    NearRoutine KillPicture, DrawPicture ; $A8F6
    NoRoutine 1
    Routine ScalePt ; $A8F8
    NearRoutine ScalePt, MapPt ; $A8F9
    NearRoutine MapPt, MapRect ; $A8FA
    Routine MapRgn ; $A8FB
    Routine MapPoly ; $A8FC
    NoRoutine 1
    Routine InitFonts ; $A8FE
    Routine GetFontName ; $A8FF
    NearRoutine GetFontName, GetFNum ; $A900
    Routine FMSwapFont ; $A901
    Routine RealFont ; $A902
    Routine SetFontLock ; $A903
    Routine DrawGrowIcon ; $A904
    Routine DragGrayRgn ; $A905
    Routine NewString ; $A906
    NearRoutine NewString, SetString ; $A907
    Routine ShowHide ; $A908
    Routine CalcVis ; $A909
    NearRoutine CalcVis, CalcVBehind ; $A90A
    NearRoutine CalcVBehind, ClipAbove ; $A90B
    NearRoutine ClipAbove, PaintOne ; $A90C
    NearRoutine PaintOne, PaintBehind ; $A90D
    NearRoutine PaintBehind, SaveOld ; $A90E
    NearRoutine SaveOld, DrawNew ; $A90F
    NearRoutine DrawNew, GetWMgrPort ; $A910
    NearRoutine GetWMgrPort, CheckUpdate ; $A911
    NearRoutine CheckUpdate, InitWindows ; $A912
    NearRoutine InitWindows, NewWindow ; $A913
    Routine DisposWindow ; $A914
    NearRoutine DisposWindow, ShowWindow ; $A915
    NearRoutine ShowWindow, HideWindow ; $A916
    NearRoutine HideWindow, GetWRefCon ; $A917
    NearRoutine GetWRefCon, SetWRefCon ; $A918
    NearRoutine SetWRefCon, GetWTitle ; $A919
    NearRoutine GetWTitle, SetWTitle ; $A91A
    NearRoutine SetWTitle, MoveWindow ; $A91B
    Routine HiliteWindow ; $A91C
    NearRoutine HiliteWindow, SizeWindow ; $A91D
    NearRoutine SizeWindow, TrackGoAway ; $A91E
    NearRoutine TrackGoAway, SelectWindow ; $A91F
    NearRoutine SelectWindow, BringToFront ; $A920
    NearRoutine BringToFront, SendBehind ; $A921
    NearRoutine SendBehind, BeginUpdate ; $A922
    NearRoutine BeginUpdate, EndUpdate ; $A923
    NearRoutine EndUpdate, FrontWindow ; $A924
    NearRoutine FrontWindow, DragWindow ; $A925
    NearRoutine DragWindow, DragTheRgn ; $A926
    Routine InvalRgn ; $A927
    NearRoutine InvalRgn, InvalRect ; $A928
    NearRoutine InvalRect, ValidRgn ; $A929
    NearRoutine ValidRgn, ValidRect ; $A92A
    NearRoutine ValidRect, GrowWindow ; $A92B
    Routine FindWindow ; $A92C
    Routine CloseWindow ; $A92D
    Routine SetWindowPic ; $A92E
    NearRoutine SetWindowPic, GetWindowPic ; $A92F
    Routine InitMenus ; $A930
    Routine NewMenu ; $A931
    Routine DisposMenu ; $A932
    Routine AppendMenu ; $A933
    Routine ClearMenuBar ; $A934
    NearRoutine ClearMenuBar, InsertMenu ; $A935
    NearRoutine InsertMenu, DeleteMenu ; $A936
    NearRoutine DeleteMenu, DrawMenuBar ; $A937
    NearRoutine DrawMenuBar, HiliteMenu ; $A938
    NearRoutine HiliteMenu, EnableItem ; $A939
    NearRoutine EnableItem, DisableItem ; $A93A
    Routine GetMenuBar ; $A93B
    NearRoutine GetMenuBar, SetMenuBar ; $A93C
    Routine MenuSelect ; $A93D
    Routine MenuKey ; $A93E
    Routine GetItmIcon ; $A93F
    NearRoutine GetItmIcon, SetItmIcon ; $A940
    NearRoutine SetItmIcon, GetItmStyle ; $A941
    NearRoutine GetItmStyle, SetItmStyle ; $A942
    NearRoutine SetItmStyle, GetItmMark ; $A943
    NearRoutine GetItmMark, SetItmMark ; $A944
    NearRoutine SetItmMark, CheckItem ; $A945
    NearRoutine CheckItem, GetItem ; $A946
    Routine SetItem ; $A947
    Routine CalcMenuSize ; $A948
    Routine GetMHandle ; $A949
    NearRoutine GetMHandle, SetMFlash ; $A94A
    NearRoutine SetMFlash, PlotIconRoutine ; $A94B
    Routine FlashMenuBarRoutine ; $A94C
    Routine AddResMenu ; $A94D
    Routine PinRect ; $A94E
    Routine DeltaPoint ; $A94F
    Routine CountMItems ; $A950
    Routine InsertResMenu ; $A951
    NoRoutine 2
    Routine NewControl ; $A954
    Routine DisposControl ; $A955
    NearRoutine DisposControl, KillControls ; $A956
    NearRoutine KillControls, ShowControl ; $A957
    NearRoutine ShowControl, HideControl ; $A958
    NearRoutine HideControl, MoveControl ; $A959
    NearRoutine MoveControl, GetCRefCon ; $A95A
    NearRoutine GetCRefCon, SetCRefCon ; $A95B
    NearRoutine SetCRefCon, SizeControl ; $A95C
    NearRoutine SizeControl, HiliteControl ; $A95D
    NearRoutine HiliteControl, GetCTitle ; $A95E
    NearRoutine GetCTitle, SetCTitle ; $A95F
    NearRoutine SetCTitle, GetCtlValue ; $A960
    NearRoutine GetCtlValue, GetMinCtl ; $A961
    NearRoutine GetMinCtl, GetMaxCtl ; $A962
    NearRoutine GetMaxCtl, SetCtlValue ; $A963
    NearRoutine SetCtlValue, SetMinCtl ; $A964
    NearRoutine SetMinCtl, SetMaxCtl ; $A965
    NearRoutine SetMaxCtl, TestControl ; $A966
    NearRoutine TestControl, DragControl ; $A967
    NearRoutine DragControl, TrackControl ; $A968
    NearRoutine TrackControl, DrawControls ; $A969
    Routine GetCtlAction ; $A96A
    NearRoutine GetCtlAction, SetCtlAction ; $A96B
    Routine FindControl ; $A96C
    NoRoutine 3
    Routine GetNextEventRoutine ; $A970
    Routine EventAvail ; $A971
    Routine GetMouse ; $A972
    NearRoutine GetMouse, StillDown ; $A973
    Routine ButtonRoutine ; $A974
    NearRoutine ButtonRoutine, TickCount ; $A975
    Routine GetKeys ; $A976
    NearRoutine GetKeys, WaitMouseUp ; $A977
    NoRoutine 3
    Routine InitDialogsRoutine ; $A97B
    Routine GetNewDialog ; $A97C
    NearRoutine GetNewDialog, NewDialogRoutine ; $A97D
    Routine SelIText ; $A97E
    Routine IsDialogEventRoutine ; $A97F
    NearRoutine IsDialogEventRoutine, DialogSelectRoutine ; $A980
    NearRoutine DialogSelectRoutine, DrawDialogRoutine ; $A981
    NearRoutine DrawDialogRoutine, CloseDialogRoutine ; $A982
    NearRoutine CloseDialogRoutine, DisposDialogRoutine ; $A983
    NoRoutine 1
    Routine AlertRoutine ; $A985
    Routine StopAlert ; $A986
    NearRoutine StopAlert, NoteAlert ; $A987
    NearRoutine NoteAlert, CautionAlert ; $A988
    Routine CouldAlert ; $A989
    NearRoutine CouldAlert, FreeAlert ; $A98A
    NearRoutine FreeAlert, ParamText ; $A98B
    NearRoutine ParamText, ErrorSound ; $A98C
    NearRoutine ErrorSound, GetDItemRoutine ; $A98D
    NearRoutine GetDItemRoutine, SetDItem ; $A98E
    NearRoutine SetDItem, SetIText ; $A98F
    Routine GetIText ; $A990
    Routine ModalDialogRoutine ; $A991
    Routine DetachResourceRoutine ; $A992
    Routine SetResPurge ; $A993
    Routine CurResFile ; $A994
    Routine InitResourcesRoutine ; $A995
    NearRoutine InitResourcesRoutine, RsrcZoneInitRoutine ; $A996
    NearRoutine RsrcZoneInitRoutine, OpenResFileRoutine ; $A997
    NearRoutine OpenResFileRoutine, UseResFile ; $A998
    NearRoutine UseResFile, UpdateResFileRoutine ; $A999
    NearRoutine UpdateResFileRoutine, CloseResFileRoutine ; $A99A
    NearRoutine CloseResFileRoutine, SetResLoadRoutine ; $A99B
    NearRoutine SetResLoadRoutine, CountResourcesRoutine ; $A99C
    NearRoutine CountResourcesRoutine, GetIndResourceRoutine ; $A99D
    NearRoutine GetIndResourceRoutine, CountTypes ; $A99E
    NearRoutine CountTypes, GetIndType ; $A99F
    NearRoutine GetIndType, GetResourceRoutine ; $A9A0
    NearRoutine GetResourceRoutine, GetNamedResourceRoutine ; $A9A1
    Routine LoadResourceRoutine ; $A9A2
    NearRoutine LoadResourceRoutine, ReleaseResourceRoutine ; $A9A3
    NearRoutine ReleaseResourceRoutine, HomeResFile ; $A9A4
    NoRoutine 1
    NearRoutine HomeResFile, GetResAttrsRoutine ; $A9A6
    NearRoutine GetResAttrsRoutine, SetResAttrs ; $A9A7
    NearRoutine SetResAttrs, GetResInfoRoutine ; $A9A8
    NearRoutine GetResInfoRoutine, SetResInfo ; $A9A9
    Routine ChangedResource ; $A9AA
    Routine AddResource ; $A9AB
    NearRoutine AddResource, AddReference ; $A9AC
    NearRoutine AddReference, RmveResource ; $A9AD
    NearRoutine RmveResource, RemoveReference ; $A9AE
    NearRoutine RemoveReference, ResError ; $A9AF
    Routine WriteResourceRoutine ; $A9B0
    Routine CreateResFile ; $A9B1
    Routine SystemEventRoutine ; $A9B2
    NearRoutine SystemEventRoutine, SystemClick ; $A9B3
    NearRoutine SystemClick, SystemTaskRoutine ; $A9B4
    NearRoutine SystemTaskRoutine, SystemMenuRoutine ; $A9B5
    NearRoutine SystemMenuRoutine, OpenDeskAcc ; $A9B6
    NearRoutine OpenDeskAcc, CloseDeskAccRoutine ; $A9B7
    NearRoutine CloseDeskAccRoutine, GetPatternRoutine ; $A9B8
    NearRoutine GetPatternRoutine, GetCursor ; $A9B9
    NearRoutine GetCursor, GetString ; $A9BA
    NearRoutine GetString, GetIconRoutine ; $A9BB
    NearRoutine GetIconRoutine, GetPicture ; $A9BC
    NearRoutine GetPicture, GetNewWindow ; $A9BD
    NearRoutine GetNewWindow, GetNewControlRoutine ; $A9BE
    NearRoutine GetNewControlRoutine, GetRMenu ; $A9BF
    NearRoutine GetRMenu, GetNewMBar ; $A9C0
    Routine UniqueID ; $A9C1
    Routine SysEdit ; $A9C2
    NoRoutine 3
    Routine Secs2Date ; $A9C6
    NearRoutine Secs2Date, Date2Secs ; $A9C7
    Routine SysBeep ; $A9C8
    NearRoutine SysBeep, SysError ; $A9C9
    Routine DrawIcon ; $A9CA
    Routine TEGetText ; $A9CB
    NearRoutine TEGetText, TEInit ; $A9CC
    NearRoutine TEInit, TEDisposeRoutine ; $A9CD
    NearRoutine TEDisposeRoutine, TextBoxRoutine ; $A9CE
    NearRoutine TextBoxRoutine, TESetTextRoutine ; $A9CF
    NearRoutine TESetTextRoutine, TECalTextRoutine ; $A9D0
    NearRoutine TECalTextRoutine, TESetSelect ; $A9D1
    NearRoutine TESetSelect, TENewRoutine ; $A9D2
    NearRoutine TENewRoutine, TEUpdateRoutine ; $A9D3
    NearRoutine TEUpdateRoutine, TEClickRoutine ; $A9D4
    Routine TECopyRoutine ; $A9D5
    NearRoutine TECopyRoutine, TECut ; $A9D6
    NearRoutine TECut, TEDeleteRoutine ; $A9D7
    Routine TEActivateRoutine ; $A9D8
    NearRoutine TEActivateRoutine, TEDeactivateRoutine ; $A9D9
    NearRoutine TEDeactivateRoutine, TEIdleRoutine ; $A9DA
    NearRoutine TEIdleRoutine, TEPaste ; $A9DB
    NearRoutine TEPaste, TEKeyRoutine ; $A9DC
    NearRoutine TEKeyRoutine, TEScrollRoutine ; $A9DD
    Routine TEInsert ; $A9DE
    NearRoutine TEInsert, TESetJust ; $A9DF
    Routine MungerRoutine ; $A9E0
    NearRoutine MungerRoutine, HandToHandRoutine ; $A9E1
    NearRoutine HandToHandRoutine, PtrToXHandRoutine ; $A9E2
    NearRoutine PtrToXHandRoutine, PtrToHandRoutine ; $A9E3
    NearRoutine PtrToHandRoutine, HandAndHand ; $A9E4
    Routine InitPack ; $A9E5
    NearRoutine InitPack, InitAllPacksRoutine ; $A9E6
    NearRoutine InitAllPacksRoutine, Pack0 ; $A9E7
    NearRoutine Pack0, Pack1 ; $A9E8
    NearRoutine Pack1, Pack2 ; $A9E9
    NearRoutine Pack2, Pack3 ; $A9EA
    NearRoutine Pack3, FP68K ; $A9EB
    NearRoutine FP68K, Elems68K ; $A9EC
    NearRoutine Elems68K, Pack6 ; $A9ED
    NearRoutine Pack6, Pack7 ; $A9EE
    Routine PtrAndHandRoutine ; $A9EF
    Routine LoadSeg ; $A9F0
    NearRoutine LoadSeg, UnloadSeg ; $A9F1
    NearRoutine UnloadSeg, ChainRoutine::LaunchRoutine ; $A9F2
    Routine ChainRoutine ; $A9F3
    Routine ExitToShell ; $A9F4
    NearRoutine ExitToShell, GetAppParms ; $A9F5
    Routine GetResFileAttrs ; $A9F6
    NearRoutine GetResFileAttrs, SetResFileAttrs ; $A9F7
    NoRoutine 1
    Routine InfoScrap ; $A9F9
    NearRoutine InfoScrap, UnlodeScrap ; $A9FA
    NearRoutine UnlodeScrap, LodeScrapRoutine ; $A9FB
    NearRoutine LodeScrapRoutine, ZeroScrapRoutine ; $A9FC
    NearRoutine ZeroScrapRoutine, GetScrapRoutine ; $A9FD
    NearRoutine GetScrapRoutine, PutScrap ; $A9FE
    .dbyt 0
