; retrocore: style=strict
;; Macintosh Plus ROM: the traps' routines ($407E58-$4082C5)
;;
;; Where each trap's routine is, for <StartSystem>, which makes <ToolboxTable> and <SystemTable> from it. Most routines
;; are in the order of their traps, so an entry only says how far a routine is from the last one.

;; An entry of <PackedTraps>: a byte, for a routine 2 to 252 bytes after the last one.
;; Parameters:
;;   last = the last routine
;;   routine = the trap's routine
.macro NearRoutine last, routine
    .byte $80 | (routine - last) / 2
.endmacro

;; An entry of <PackedTraps>: a word, for a routine 254 to 32,766 bytes after the last one, or up to 32,768 before it.
;; Parameters:
;;   last = the last routine
;;   routine = the trap's routine
.macro NextRoutine last, routine
    .dbyt ((routine - last) >> 1) & $7FFF
.endmacro

;; An entry of <PackedTraps>: a byte of $FF and a long, for a routine farther away.
;; Parameters:
;;   routine = the trap's routine
.macro FarRoutine routine
    .byte $FF
    .dbyt (routine - RomStart) >> 16, (routine - RomStart) & $FFFF
.endmacro

;; Entries of <PackedTraps>: bytes, for traps that have no routine.
;; Parameters:
;;   count = how many traps
.macro NoRoutine count
    .repeat count
        .byte $80
    .endrepeat
.endmacro

;; The addresses of the traps' routines, packed.
PackedTraps:
    ; The Toolbox's, from $A800.
    NoRoutine 13
    FarRoutine Count1Resources ; $A80D
    NearRoutine Count1Resources, Get1IxResource ; $A80E
    NearRoutine Get1IxResource, Get1IxType ; $A80F
    NearRoutine Get1IxType, Unique1ID ; $A810
    NextRoutine Unique1ID, TESelView ; $A811
    NextRoutine TESelView, TEPinScroll ; $A812
    NearRoutine TEPinScroll, TEAutoViewRoutine ; $A813
    NoRoutine 1
    NextRoutine TEAutoViewRoutine, SCSIDispatchRoutine ; $A815
    NextRoutine SCSIDispatchRoutine, Pack8 ; $A816
    FarRoutine CopyMask ; $A817
    FarRoutine FixAtan2 ; $A818
    NextRoutine FixAtan2, MungeUsedBytes ; $A819
    NextRoutine MungeUsedBytes, GetZone ; $A81A
    NearRoutine GetZone, SetZone ; $A81B
    NextRoutine SetZone, Count1Types ; $A81C
    NextRoutine Count1Types, MaxMem ; $A81D
    NearRoutine MaxMem, NewPtrRoutine ; $A81E
    NextRoutine NewPtrRoutine, Get1Resource ; $A81F
    NearRoutine Get1Resource, Get1NamedResource ; $A820
    NextRoutine Get1NamedResource, MaxSizeRsrc ; $A821
    NextRoutine MaxSizeRsrc, NewHandleRoutine ; $A822
    NearRoutine NewHandleRoutine, NewHandleRoutine::DisposHandleRoutine ; $A823
    NearRoutine NewHandleRoutine::DisposHandleRoutine, SetHandleSizeRoutine ; $A824
    NextRoutine SetHandleSizeRoutine, GetHandleSizeRoutine ; $A825
    NextRoutine GetHandleSizeRoutine, InsMenuItem ; $A826
    NextRoutine InsMenuItem, HideDItem ; $A827
    NearRoutine HideDItem, ShowDItem ; $A828
    NextRoutine ShowDItem, HLockRoutine ; $A829
    NearRoutine HLockRoutine, HLockRoutine::HUnlockRoutine ; $A82A
    NextRoutine HLockRoutine::HUnlockRoutine, Pack9 ; $A82B
    NearRoutine Pack9, Pack10 ; $A82C
    NearRoutine Pack10, Pack11 ; $A82D
    NearRoutine Pack11, Pack12 ; $A82E
    NearRoutine Pack12, Pack13 ; $A82F
    NearRoutine Pack13, Pack14 ; $A830
    NearRoutine Pack14, Pack15 ; $A831
    FarRoutine FlushEvents ; $A832
    NextRoutine FlushEvents, GetScreenBits ; $A833
    FarRoutine SetFScaleDisable ; $A834
    NearRoutine SetFScaleDisable, FontMetrics ; $A835
    NextRoutine FontMetrics, GetMaskTable ; $A836
    NextRoutine GetMaskTable, MeasureText ; $A837
    NextRoutine MeasureText, CalcMask ; $A838
    NextRoutine CalcMask, SeedFill ; $A839
    NextRoutine SeedFill, ZoomWindow ; $A83A
    NearRoutine ZoomWindow, TrackBox ; $A83B
    NoRoutine 3
    NextRoutine TrackBox, Long2Fix ; $A83F
    NextRoutine Long2Fix, Fix2Long ; $A840
    NearRoutine Fix2Long, Fix2Frac ; $A841
    NextRoutine Fix2Frac, Frac2Fix ; $A842
    NextRoutine Frac2Fix, Fix2X ; $A843
    NearRoutine Fix2X, X2Fix ; $A844
    NextRoutine X2Fix, Frac2X ; $A845
    NearRoutine Frac2X, X2Frac ; $A846
    NextRoutine X2Frac, FracCos ; $A847
    NearRoutine FracCos, FracSin ; $A848
    NextRoutine FracSin, FracSqrt ; $A849
    NextRoutine FracSqrt, FracMul ; $A84A
    NearRoutine FracMul, FracDiv ; $A84B
    NextRoutine FracDiv, MaxBlock::CompactMemRoutine ; $A84C
    NextRoutine MaxBlock::CompactMemRoutine, FixDiv ; $A84D
    NoRoutine 2
    FarRoutine InitCursorTrap ; $A850
    NearRoutine InitCursorTrap, SetCursorTrap ; $A851
    NearRoutine SetCursorTrap, HideCursorTrap ; $A852
    NearRoutine HideCursorTrap, ShowCursorTrap ; $A853
    NextRoutine ShowCursorTrap, UprString ; $A854
    NextRoutine UprString, ShieldCursorTrap ; $A855
    NearRoutine ShieldCursorTrap, ObscureCursorTrap ; $A856
    NoRoutine 1
    NearRoutine ObscureCursorTrap, BitAnd ; $A858
    NearRoutine BitAnd, BitXor ; $A859
    NextRoutine BitXor, BitNot ; $A85A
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
    NextRoutine ColorBit, GetPixel ; $A865
    NearRoutine GetPixel, StuffHex ; $A866
    FarRoutine LongMulRoutine ; $A867
    NearRoutine LongMulRoutine, FixMulRoutine ; $A868
    NextRoutine FixMulRoutine, FixRatioRoutine ; $A869
    NearRoutine FixRatioRoutine, HiWord ; $A86A
    NextRoutine HiWord, LoWord ; $A86B
    NearRoutine LoWord, FixRound ; $A86C
    FarRoutine InitPort ; $A86D
    NextRoutine InitPort, InitGraf ; $A86E
    NearRoutine InitGraf, OpenPort ; $A86F
    NearRoutine OpenPort, LocalToGlobal ; $A870
    NearRoutine LocalToGlobal, GlobalToLocal ; $A871
    NearRoutine GlobalToLocal, GrafDevice ; $A872
    NextRoutine GrafDevice, SetPort ; $A873
    NearRoutine SetPort, GetPort ; $A874
    NearRoutine GetPort, SetPBits ; $A875
    NearRoutine SetPBits, PortSize ; $A876
    NearRoutine PortSize, MovePortTo ; $A877
    NearRoutine MovePortTo, SetOrigin ; $A878
    NearRoutine SetOrigin, SetClip ; $A879
    NearRoutine SetClip, GetClip ; $A87A
    NextRoutine GetClip, ClipRect ; $A87B
    NextRoutine ClipRect, BackPat ; $A87C
    NextRoutine BackPat, ClosePort ; $A87D
    NearRoutine ClosePort, AddPt ; $A87E
    NearRoutine AddPt, SubPt ; $A87F
    NextRoutine SubPt, SetPt ; $A880
    NearRoutine SetPt, EqualPt ; $A881
    NearRoutine EqualPt, StdText ; $A882
    NextRoutine StdText, DrawChar ; $A883
    NearRoutine DrawChar, DrawString ; $A884
    NearRoutine DrawString, DrawText ; $A885
    NearRoutine DrawText, TextWidth ; $A886
    NextRoutine TextWidth, TextFont ; $A887
    NextRoutine TextFont, TextFace ; $A888
    NearRoutine TextFace, TextMode ; $A889
    NearRoutine TextMode, TextSize ; $A88A
    NextRoutine TextSize, GetFontInfo ; $A88B
    NextRoutine GetFontInfo, StringWidth ; $A88C
    NextRoutine StringWidth, CharWidth ; $A88D
    NearRoutine CharWidth, SpaceExtra ; $A88E
    NoRoutine 1
    NextRoutine SpaceExtra, StdLine ; $A890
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
    NextRoutine PenNormal, StdRect ; $A8A0
    NearRoutine StdRect, FrameRect ; $A8A1
    NearRoutine FrameRect, PaintRect ; $A8A2
    NearRoutine PaintRect, EraseRect ; $A8A3
    NearRoutine EraseRect, InverRect ; $A8A4
    NextRoutine InverRect, FillRect ; $A8A5
    NextRoutine FillRect, EqualRect ; $A8A6
    NextRoutine EqualRect, SetRect ; $A8A7
    NearRoutine SetRect, OffsetRect ; $A8A8
    NearRoutine OffsetRect, InsetRect ; $A8A9
    NearRoutine InsetRect, SectRect ; $A8AA
    NearRoutine SectRect, UnionRect ; $A8AB
    NearRoutine UnionRect, Pt2Rect ; $A8AC
    NearRoutine Pt2Rect, PtInRect ; $A8AD
    NextRoutine PtInRect, EmptyRect ; $A8AE
    NextRoutine EmptyRect, StdRRect ; $A8AF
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
    NextRoutine FillOval, SlopeFromAngle ; $A8BC
    NextRoutine SlopeFromAngle, StdArc ; $A8BD
    NearRoutine StdArc, FrameArc ; $A8BE
    NearRoutine FrameArc, PaintArc ; $A8BF
    NearRoutine PaintArc, EraseArc ; $A8C0
    NearRoutine EraseArc, InverArc ; $A8C1
    NearRoutine InverArc, FillArc ; $A8C2
    NextRoutine FillArc, PtToAngle ; $A8C3
    NextRoutine PtToAngle, AngleFromSlope ; $A8C4
    NextRoutine AngleFromSlope, StdPoly ; $A8C5
    NearRoutine StdPoly, FramePoly ; $A8C6
    NearRoutine FramePoly, PaintPoly ; $A8C7
    NearRoutine PaintPoly, ErasePoly ; $A8C8
    NearRoutine ErasePoly, InverPoly ; $A8C9
    NearRoutine InverPoly, FillPoly ; $A8CA
    NearRoutine FillPoly, OpenPoly ; $A8CB
    NearRoutine OpenPoly, ClosePoly ; $A8CC
    NearRoutine ClosePoly, KillPoly ; $A8CD
    NearRoutine KillPoly, OffsetPoly ; $A8CE
    NextRoutine OffsetPoly, PackBits ; $A8CF
    NearRoutine PackBits, UnpackBits ; $A8D0
    NextRoutine UnpackBits, StdRgn ; $A8D1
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
    NextRoutine RectInRgn, SetStdProcs ; $A8EA
    NextRoutine SetStdProcs, StdBits ; $A8EB
    NextRoutine StdBits, CopyBits ; $A8EC
    NextRoutine CopyBits, StdTxMeas ; $A8ED
    NextRoutine StdTxMeas, StdGetPic ; $A8EE
    NextRoutine StdGetPic, ScrollRect ; $A8EF
    NextRoutine ScrollRect, StdPutPic ; $A8F0
    NextRoutine StdPutPic, StdComment ; $A8F1
    NextRoutine StdComment, PicComment ; $A8F2
    NearRoutine PicComment, OpenPicture ; $A8F3
    NearRoutine OpenPicture, ClosePicture ; $A8F4
    NearRoutine ClosePicture, KillPicture ; $A8F5
    NearRoutine KillPicture, DrawPicture ; $A8F6
    NoRoutine 1
    NextRoutine DrawPicture, ScalePt ; $A8F8
    NearRoutine ScalePt, MapPt ; $A8F9
    NearRoutine MapPt, MapRect ; $A8FA
    NextRoutine MapRect, MapRgn ; $A8FB
    NextRoutine MapRgn, MapPoly ; $A8FC
    NoRoutine 1
    NextRoutine MapPoly, InitFonts ; $A8FE
    NextRoutine InitFonts, GetFontName ; $A8FF
    NearRoutine GetFontName, GetFNum ; $A900
    NextRoutine GetFNum, FMSwapFont ; $A901
    NextRoutine FMSwapFont, RealFont ; $A902
    NextRoutine RealFont, SetFontLock ; $A903
    NextRoutine SetFontLock, DrawGrowIcon ; $A904
    NextRoutine DrawGrowIcon, DragGrayRgn ; $A905
    NextRoutine DragGrayRgn, NewString ; $A906
    NearRoutine NewString, SetString ; $A907
    NextRoutine SetString, ShowHide ; $A908
    NextRoutine ShowHide, CalcVis ; $A909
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
    NextRoutine NewWindow, DisposWindow ; $A914
    NearRoutine DisposWindow, ShowWindow ; $A915
    NearRoutine ShowWindow, HideWindow ; $A916
    NearRoutine HideWindow, GetWRefCon ; $A917
    NearRoutine GetWRefCon, SetWRefCon ; $A918
    NearRoutine SetWRefCon, GetWTitle ; $A919
    NearRoutine GetWTitle, SetWTitle ; $A91A
    NearRoutine SetWTitle, MoveWindow ; $A91B
    NextRoutine MoveWindow, HiliteWindow ; $A91C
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
    NextRoutine DragTheRgn, InvalRgn ; $A927
    NearRoutine InvalRgn, InvalRect ; $A928
    NearRoutine InvalRect, ValidRgn ; $A929
    NearRoutine ValidRgn, ValidRect ; $A92A
    NearRoutine ValidRect, GrowWindow ; $A92B
    NextRoutine GrowWindow, FindWindow ; $A92C
    NextRoutine FindWindow, CloseWindow ; $A92D
    NextRoutine CloseWindow, SetWindowPic ; $A92E
    NearRoutine SetWindowPic, GetWindowPic ; $A92F
    NextRoutine GetWindowPic, InitMenus ; $A930
    NextRoutine InitMenus, NewMenu ; $A931
    NextRoutine NewMenu, DisposMenu ; $A932
    NextRoutine DisposMenu, AppendMenu ; $A933
    NextRoutine AppendMenu, ClearMenuBar ; $A934
    NearRoutine ClearMenuBar, InsertMenu ; $A935
    NearRoutine InsertMenu, DeleteMenu ; $A936
    NearRoutine DeleteMenu, DrawMenuBar ; $A937
    NearRoutine DrawMenuBar, HiliteMenu ; $A938
    NearRoutine HiliteMenu, EnableItem ; $A939
    NearRoutine EnableItem, DisableItem ; $A93A
    NextRoutine DisableItem, GetMenuBar ; $A93B
    NearRoutine GetMenuBar, SetMenuBar ; $A93C
    NextRoutine SetMenuBar, MenuSelect ; $A93D
    NextRoutine MenuSelect, MenuKey ; $A93E
    NextRoutine MenuKey, GetItmIcon ; $A93F
    NearRoutine GetItmIcon, SetItmIcon ; $A940
    NearRoutine SetItmIcon, GetItmStyle ; $A941
    NearRoutine GetItmStyle, SetItmStyle ; $A942
    NearRoutine SetItmStyle, GetItmMark ; $A943
    NearRoutine GetItmMark, SetItmMark ; $A944
    NearRoutine SetItmMark, CheckItem ; $A945
    NearRoutine CheckItem, GetItem ; $A946
    NextRoutine GetItem, SetItem ; $A947
    NextRoutine SetItem, CalcMenuSize ; $A948
    NextRoutine CalcMenuSize, GetMHandle ; $A949
    NearRoutine GetMHandle, SetMFlash ; $A94A
    NextRoutine SetMFlash, PlotIconRoutine ; $A94B
    NextRoutine PlotIconRoutine, FlashMenuBarRoutine ; $A94C
    NextRoutine FlashMenuBarRoutine, AddResMenu ; $A94D
    FarRoutine PinRect ; $A94E
    FarRoutine DeltaPoint ; $A94F
    NextRoutine DeltaPoint, CountMItems ; $A950
    NextRoutine CountMItems, InsertResMenu ; $A951
    NextRoutine InsertResMenu, DelMenuItem ; $A952
    NextRoutine DelMenuItem, UpdtControl ; $A953
    NextRoutine UpdtControl, NewControl ; $A954
    NextRoutine NewControl, DisposControl ; $A955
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
    NextRoutine TrackControl, DrawControls ; $A969
    NextRoutine DrawControls, GetCtlAction ; $A96A
    NearRoutine GetCtlAction, SetCtlAction ; $A96B
    NextRoutine SetCtlAction, FindControl ; $A96C
    NextRoutine FindControl, Draw1Control ; $A96D
    FarRoutine Dequeue ; $A96E
    NextRoutine Dequeue, Enqueue ; $A96F
    FarRoutine GetNextEventRoutine ; $A970
    NextRoutine GetNextEventRoutine, EventAvail ; $A971
    NextRoutine EventAvail, GetMouse ; $A972
    NearRoutine GetMouse, StillDown ; $A973
    NextRoutine StillDown, ButtonRoutine ; $A974
    NearRoutine ButtonRoutine, TickCount ; $A975
    NextRoutine TickCount, GetKeys ; $A976
    NearRoutine GetKeys, WaitMouseUp ; $A977
    NextRoutine WaitMouseUp, UpdtDialog ; $A978
    NearRoutine UpdtDialog, CouldDialog ; $A979
    NearRoutine CouldDialog, FreeDialog ; $A97A
    NextRoutine FreeDialog, InitDialogsRoutine ; $A97B
    NextRoutine InitDialogsRoutine, GetNewDialog ; $A97C
    NearRoutine GetNewDialog, NewDialogRoutine ; $A97D
    NextRoutine NewDialogRoutine, SelIText ; $A97E
    NextRoutine SelIText, IsDialogEventRoutine ; $A97F
    NearRoutine IsDialogEventRoutine, DialogSelectRoutine ; $A980
    NearRoutine DialogSelectRoutine, DrawDialogRoutine ; $A981
    NearRoutine DrawDialogRoutine, CloseDialogRoutine ; $A982
    NearRoutine CloseDialogRoutine, DisposDialogRoutine ; $A983
    NextRoutine DisposDialogRoutine, FindDItem ; $A984
    NextRoutine FindDItem, AlertRoutine ; $A985
    NextRoutine AlertRoutine, StopAlert ; $A986
    NearRoutine StopAlert, NoteAlert ; $A987
    NearRoutine NoteAlert, CautionAlert ; $A988
    NextRoutine CautionAlert, CouldAlert ; $A989
    NearRoutine CouldAlert, FreeAlert ; $A98A
    NearRoutine FreeAlert, ParamText ; $A98B
    NearRoutine ParamText, ErrorSound ; $A98C
    NearRoutine ErrorSound, GetDItemRoutine ; $A98D
    NearRoutine GetDItemRoutine, SetDItem ; $A98E
    NearRoutine SetDItem, SetIText ; $A98F
    NextRoutine SetIText, GetIText ; $A990
    NextRoutine GetIText, ModalDialogRoutine ; $A991
    NextRoutine ModalDialogRoutine, DetachResourceRoutine ; $A992
    NearRoutine DetachResourceRoutine, SetResPurge ; $A993
    NearRoutine SetResPurge, CurResFile ; $A994
    NextRoutine CurResFile, InitResourcesRoutine ; $A995
    NextRoutine InitResourcesRoutine, RsrcZoneInitRoutine ; $A996
    NearRoutine RsrcZoneInitRoutine, OpenResFileRoutine ; $A997
    NearRoutine OpenResFileRoutine, UseResFile ; $A998
    NearRoutine UseResFile, UpdateResFileRoutine ; $A999
    NextRoutine UpdateResFileRoutine, CloseResFileRoutine ; $A99A
    NextRoutine CloseResFileRoutine, SetResLoadRoutine ; $A99B
    NextRoutine SetResLoadRoutine, CountResourcesRoutine ; $A99C
    NearRoutine CountResourcesRoutine, GetIndResourceRoutine ; $A99D
    NearRoutine GetIndResourceRoutine, CountTypes ; $A99E
    NearRoutine CountTypes, GetIndType ; $A99F
    NearRoutine GetIndType, GetResourceRoutine ; $A9A0
    NearRoutine GetResourceRoutine, GetNamedResourceRoutine ; $A9A1
    NextRoutine GetNamedResourceRoutine, LoadResourceRoutine ; $A9A2
    NearRoutine LoadResourceRoutine, ReleaseResourceRoutine ; $A9A3
    NearRoutine ReleaseResourceRoutine, HomeResFile ; $A9A4
    NextRoutine HomeResFile, SizeRsrc ; $A9A5
    NextRoutine SizeRsrc, GetResAttrsRoutine ; $A9A6
    NearRoutine GetResAttrsRoutine, SetResAttrs ; $A9A7
    NearRoutine SetResAttrs, GetResInfoRoutine ; $A9A8
    NearRoutine GetResInfoRoutine, SetResInfo ; $A9A9
    NextRoutine SetResInfo, ChangedResource ; $A9AA
    NextRoutine ChangedResource, AddResource ; $A9AB
    NextRoutine AddResource, AddReference ; $A9AC
    NextRoutine AddReference, RmveResource ; $A9AD
    NextRoutine RmveResource, RemoveReference ; $A9AE
    NextRoutine RemoveReference, ResError ; $A9AF
    NextRoutine ResError, WriteResourceRoutine ; $A9B0
    NextRoutine WriteResourceRoutine, CreateResFile ; $A9B1
    NextRoutine CreateResFile, SystemEventRoutine ; $A9B2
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
    NextRoutine GetNewMBar, UniqueID ; $A9C1
    NextRoutine UniqueID, SysEdit ; $A9C2
    NoRoutine 1
    NextRoutine SysEdit, OpenRFPerm ; $A9C4
    NextRoutine OpenRFPerm, RsrcMapEntry ; $A9C5
    NextRoutine RsrcMapEntry, Secs2Date ; $A9C6
    NearRoutine Secs2Date, Date2Secs ; $A9C7
    FarRoutine SysBeep ; $A9C8
    NextRoutine SysBeep, SysError ; $A9C9
    NextRoutine SysError, DrawIcon ; $A9CA
    FarRoutine TEGetText ; $A9CB
    NearRoutine TEGetText, TEInit ; $A9CC
    NearRoutine TEInit, TEDisposeRoutine ; $A9CD
    NearRoutine TEDisposeRoutine, TextBoxRoutine ; $A9CE
    NearRoutine TextBoxRoutine, TESetTextRoutine ; $A9CF
    NearRoutine TESetTextRoutine, TECalTextRoutine ; $A9D0
    NearRoutine TECalTextRoutine, TESetSelect ; $A9D1
    NearRoutine TESetSelect, TENewRoutine ; $A9D2
    NearRoutine TENewRoutine, TEUpdateRoutine ; $A9D3
    NearRoutine TEUpdateRoutine, TEClickRoutine ; $A9D4
    NextRoutine TEClickRoutine, TECopyRoutine ; $A9D5
    NearRoutine TECopyRoutine, TECut ; $A9D6
    NearRoutine TECut, TEDeleteRoutine ; $A9D7
    NextRoutine TEDeleteRoutine, TEActivateRoutine ; $A9D8
    NearRoutine TEActivateRoutine, TEDeactivateRoutine ; $A9D9
    NearRoutine TEDeactivateRoutine, TEIdleRoutine ; $A9DA
    NearRoutine TEIdleRoutine, TEPaste ; $A9DB
    NearRoutine TEPaste, TEKeyRoutine ; $A9DC
    NearRoutine TEKeyRoutine, TEScrollRoutine ; $A9DD
    NextRoutine TEScrollRoutine, TEInsert ; $A9DE
    NearRoutine TEInsert, TESetJust ; $A9DF
    NextRoutine TESetJust, MungerRoutine ; $A9E0
    NextRoutine MungerRoutine, HandToHandRoutine ; $A9E1
    NearRoutine HandToHandRoutine, PtrToXHandRoutine ; $A9E2
    NearRoutine PtrToXHandRoutine, PtrToHandRoutine ; $A9E3
    NearRoutine PtrToHandRoutine, HandAndHand ; $A9E4
    NextRoutine HandAndHand, InitPack ; $A9E5
    NearRoutine InitPack, InitAllPacksRoutine ; $A9E6
    NearRoutine InitAllPacksRoutine, Pack0 ; $A9E7
    NearRoutine Pack0, Pack1 ; $A9E8
    NearRoutine Pack1, Pack2 ; $A9E9
    NearRoutine Pack2, Pack3 ; $A9EA
    NearRoutine Pack3, FP68K ; $A9EB
    NearRoutine FP68K, Elems68K ; $A9EC
    NearRoutine Elems68K, Pack6 ; $A9ED
    NearRoutine Pack6, Pack7 ; $A9EE
    NextRoutine Pack7, PtrAndHandRoutine ; $A9EF
    NextRoutine PtrAndHandRoutine, LoadSeg ; $A9F0
    NearRoutine LoadSeg, UnloadSeg ; $A9F1
    NearRoutine UnloadSeg, ChainRoutine::LaunchRoutine ; $A9F2
    NextRoutine ChainRoutine::LaunchRoutine, ChainRoutine ; $A9F3
    NextRoutine ChainRoutine, ExitToShell ; $A9F4
    NearRoutine ExitToShell, GetAppParms ; $A9F5
    NextRoutine GetAppParms, GetResFileAttrs ; $A9F6
    NearRoutine GetResFileAttrs, SetResFileAttrs ; $A9F7
    NextRoutine SetResFileAttrs, CallMethod ; $A9F8
    NextRoutine CallMethod, InfoScrap ; $A9F9
    NearRoutine InfoScrap, UnlodeScrap ; $A9FA
    NearRoutine UnlodeScrap, LodeScrapRoutine ; $A9FB
    NearRoutine LodeScrapRoutine, ZeroScrapRoutine ; $A9FC
    NearRoutine ZeroScrapRoutine, GetScrapRoutine ; $A9FD
    NearRoutine GetScrapRoutine, PutScrap ; $A9FE
    NoRoutine 1

    ; The Operating System's, from $A000.
    FarRoutine OpenFileOrDriver ; $A000
    NextRoutine OpenFileOrDriver, CloseFileOrDriver ; $A001
    NearRoutine CloseFileOrDriver, ReadFileOrDriver ; $A002
    NearRoutine ReadFileOrDriver, WriteFileOrDriver ; $A003
    NearRoutine WriteFileOrDriver, ControlDriver ; $A004
    NearRoutine ControlDriver, GetDriverStatus ; $A005
    NearRoutine GetDriverStatus, KillRequests ; $A006
    NextRoutine KillRequests, GetVolumeInformation ; $A007
    NextRoutine GetVolumeInformation, CreateFile ; $A008
    NextRoutine CreateFile, DeleteFile ; $A009
    NextRoutine DeleteFile, OpenResourceFork ; $A00A
    NextRoutine OpenResourceFork, RenameFile ; $A00B
    NextRoutine RenameFile, GetFileInformation ; $A00C
    NextRoutine GetFileInformation, SetFileInformation ; $A00D
    NextRoutine SetFileInformation, UnmountVolume ; $A00E
    NextRoutine UnmountVolume, MountVolumeWithSpace ; $A00F
    NextRoutine MountVolumeWithSpace, AllocateFile ; $A010
    NextRoutine AllocateFile, GetFileEnd ; $A011
    NextRoutine GetFileEnd, SetFileEnd ; $A012
    NextRoutine SetFileEnd, FlushVolumeCall ; $A013
    NextRoutine FlushVolumeCall, GetVolume ; $A014
    NearRoutine GetVolume, SetVolume ; $A015
    NextRoutine SetVolume, InitQueue ; $A016
    NextRoutine InitQueue, EjectVolume ; $A017
    NextRoutine EjectVolume, GetPosition ; $A018
    FarRoutine InitZoneRoutine ; $A019
    NearRoutine InitZoneRoutine, GetZone ; $A01A
    NearRoutine GetZone, SetZone ; $A01B
    NearRoutine SetZone, FreeMem ; $A01C
    NearRoutine FreeMem, MaxMem ; $A01D
    NearRoutine MaxMem, NewPtrRoutine ; $A01E
    NearRoutine NewPtrRoutine, DisposPtrRoutine ; $A01F
    NearRoutine DisposPtrRoutine, SetPtrSizeRoutine ; $A020
    NextRoutine SetPtrSizeRoutine, GetPtrSize ; $A021
    NearRoutine GetPtrSize, NewHandleRoutine ; $A022
    NearRoutine NewHandleRoutine, NewHandleRoutine::DisposHandleRoutine ; $A023
    NearRoutine NewHandleRoutine::DisposHandleRoutine, SetHandleSizeRoutine ; $A024
    NextRoutine SetHandleSizeRoutine, GetHandleSizeRoutine ; $A025
    NearRoutine GetHandleSizeRoutine, HandleZone ; $A026
    NearRoutine HandleZone, ReallocHandleRoutine ; $A027
    NextRoutine ReallocHandleRoutine, RecoverHandle ; $A028
    NearRoutine RecoverHandle, HLockRoutine ; $A029
    NearRoutine HLockRoutine, HLockRoutine::HUnlockRoutine ; $A02A
    NextRoutine HLockRoutine::HUnlockRoutine, EmptyHandleRoutine ; $A02B
    NextRoutine EmptyHandleRoutine, InitApplZoneRoutine ; $A02C
    NextRoutine InitApplZoneRoutine, SetGrowZoneRoutine::SetApplLimitRoutine ; $A02D
    NextRoutine SetGrowZoneRoutine::SetApplLimitRoutine, BlockMoveRoutine ; $A02E
    FarRoutine PostEvent ; $A02F
    NearRoutine PostEvent, OSEventAvail ; $A030
    NearRoutine OSEventAvail, GetOSEvent ; $A031
    NearRoutine GetOSEvent, FlushEvents ; $A032
    NextRoutine FlushEvents, VInstall ; $A033
    NearRoutine VInstall, VRemove ; $A034
    NextRoutine VRemove, PutVolumeOffline ; $A035
    FarRoutine MoreMasters ; $A036
    NextRoutine MoreMasters, CopySettings ; $A037
    NearRoutine CopySettings, WriteParam ; $A038
    NearRoutine WriteParam, ReadDateTime ; $A039
    NearRoutine ReadDateTime, SetDateTime ; $A03A
    NearRoutine SetDateTime, DelayRoutine ; $A03B
    NearRoutine DelayRoutine, CmpStringRoutine ; $A03C
    FarRoutine DrvrInstall ; $A03D
    NearRoutine DrvrInstall, DrvrRemove ; $A03E
    FarRoutine InitUtilRoutine ; $A03F
    NextRoutine InitUtilRoutine, ResrvMemRoutine ; $A040
    FarRoutine LockFile ; $A041
    NearRoutine LockFile, UnlockFile ; $A042
    NextRoutine UnlockFile, SetFileType ; $A043
    NextRoutine SetFileType, SetPosition ; $A044
    NextRoutine SetPosition, FlushFile ; $A045
    NextRoutine FlushFile, GetTrapAddress ; $A046
    NextRoutine GetTrapAddress, SetTrapAddress ; $A047
    FarRoutine PtrZone ; $A048
    NextRoutine PtrZone, HLockRoutine::HPurge ; $A049
    NearRoutine HLockRoutine::HPurge, HLockRoutine::HNoPurge ; $A04A
    NextRoutine HLockRoutine::HNoPurge, SetGrowZoneRoutine ; $A04B
    NextRoutine SetGrowZoneRoutine, MaxBlock::CompactMemRoutine ; $A04C
    NearRoutine MaxBlock::CompactMemRoutine, MaxBlock::PurgeMemRoutine ; $A04D
    FarRoutine AddDrive ; $A04E
    FarRoutine RDrvrInstallRoutine ; $A04F
    NearRoutine RDrvrInstallRoutine, RelStringRoutine ; $A050
    NextRoutine RelStringRoutine, ReadMoreSettings ; $A051
    NearRoutine ReadMoreSettings, ReadMoreSettings::WriteMoreSettings ; $A052
    FarRoutine ClockCommand ; $A053
    FarRoutine UprString ; $A054
    NoRoutine 2
    NextRoutine UprString, SetAppBaseRoutine ; $A057
    NextRoutine SetAppBaseRoutine, InsTimeRoutine ; $A058
    NearRoutine InsTimeRoutine, RmvTimeRoutine ; $A059
    NearRoutine RmvTimeRoutine, PrimeTimeRoutine ; $A05A
    NoRoutine 5
    FarRoutine HfsDispatch ; $A060
    FarRoutine MaxBlock ; $A061
    NearRoutine MaxBlock, PurgeSpace ; $A062
    NearRoutine PurgeSpace, MaxApplZone ; $A063
    NextRoutine MaxApplZone, MoveHHiRoutine ; $A064
    NextRoutine MoveHHiRoutine, StackSpace ; $A065
    NearRoutine StackSpace, NewEmptyHandle ; $A066
    NoRoutine 5
    FarRoutine InitFileSystem ; $A06C
    NearRoutine InitFileSystem, InitEventQueue ; $A06D
    NoRoutine 81
    NextRoutine InitEventQueue, FindBlocks::Routine ; $A0BF
    NextRoutine FindBlocks::Routine, FlushCache::Routine ; $A0C0
    NearRoutine FlushCache::Routine, GetCacheBlock::Routine ; $A0C1
    NextRoutine GetCacheBlock::Routine, MarkCacheBlockChanged::Routine ; $A0C2
    NearRoutine MarkCacheBlockChanged::Routine, ReleaseCacheBlock::Routine ; $A0C3
    NearRoutine ReleaseCacheBlock::Routine, ForgetBlocks::Routine ; $A0C4
    NextRoutine ForgetBlocks::Routine, ForgetCache::Routine ; $A0C5
    NearRoutine ForgetCache::Routine, WriteBlocks::Routine ; $A0C6
    NextRoutine WriteBlocks::Routine, ReadBlocks::Routine ; $A0C7
    NearRoutine ReadBlocks::Routine, TransferBlocks::Routine ; $A0C8
    NearRoutine TransferBlocks::Routine, ReadDiskBlocks::Routine ; $A0C9
    NearRoutine ReadDiskBlocks::Routine, WriteDiskBlocks::Routine ; $A0CA
    NearRoutine WriteDiskBlocks::Routine, SetTags::Routine ; $A0CB
    NextRoutine SetTags::Routine, CloseTree::Routine ; $A0CC
    NearRoutine CloseTree::Routine, RemoveTreeRecord::Routine ; $A0CD
    NextRoutine RemoveTreeRecord::Routine, FlushTree::Routine ; $A0CE
    NearRoutine FlushTree::Routine, GetTreeRecord::Routine ; $A0CF
    NearRoutine GetTreeRecord::Routine, AddTreeRecord::Routine ; $A0D0
    NextRoutine AddTreeRecord::Routine, OpenTree::Routine ; $A0D1
    NearRoutine OpenTree::Routine, FindTreeRecord::Routine ; $A0D2
    NearRoutine FindTreeRecord::Routine, UpdateTreeRecord::Routine ; $A0D3
    NextRoutine UpdateTreeRecord::Routine, GetTreeNode::Routine ; $A0D4
    NextRoutine GetTreeNode::Routine, ReleaseTreeNode::Routine ; $A0D5
    NextRoutine ReleaseTreeNode::Routine, AllocateTreeNode::Routine ; $A0D6
    NextRoutine AllocateTreeNode::Routine, FreeTreeNode::Routine ; $A0D7
    NextRoutine FreeTreeNode::Routine, ExtendTree::Routine ; $A0D8
    NextRoutine ExtendTree::Routine, FreeFileExtents::Routine ; $A0D9
    NearRoutine FreeFileExtents::Routine, AddExtents::Routine ; $A0DA
    NextRoutine AddExtents::Routine, SetFileSpace::Routine ; $A0DB
    NextRoutine SetFileSpace::Routine, TakeCatalogWork::Routine ; $A0DC
    NoRoutine 1
    NextRoutine TakeCatalogWork::Routine, FindVolumeByNumber ; $A0DE
    NextRoutine FindVolumeByNumber, AllocateBits::Routine ; $A0DF
    NextRoutine AllocateBits::Routine, FreeBits::Routine ; $A0E0
    NextRoutine FreeBits::Routine, OpenFile::Routine ; $A0E1
    NextRoutine OpenFile::Routine, CheckOpenPermission::Routine ; $A0E2
    NextRoutine CheckOpenPermission::Routine, FindFile::Routine ; $A0E3
    NextRoutine FindFile::Routine, FindCallFile::Routine ; $A0E4
    NextRoutine FindCallFile::Routine, ShareFileState::Routine ; $A0E5
    NoRoutine 18
    FarRoutine StartProgram ; $A0F8
    NextRoutine StartProgram, LoadAtOnce::Standard ; $A0F9
    NextRoutine LoadAtOnce::Standard, UpdateResFileRoutine::CopyNext ; $A0FA
    NextRoutine UpdateResFileRoutine::CopyNext, OpenResourceMap::Standard ; $A0FB
    NextRoutine OpenResourceMap::Standard, LoadData::Standard ; $A0FC
    NextRoutine LoadData::Standard, MeasureLine::Standard ; $A0FD
    NextRoutine MeasureLine::Standard, FindWord::Standard ; $A0FE
    NearRoutine FindWord::Standard, FindLineEnd::Standard ; $A0FF

    ; The end, and a byte to make the length even.
    .dbyt 0
    .byte 0
