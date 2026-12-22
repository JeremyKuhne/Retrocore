// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  The Macintosh's trap words: a program calls the Toolbox and the Operating System with a word from <c>$A000</c> to
///  <c>$AFFF</c>, which the 68000 has no instruction for, and the ROM's trap dispatcher runs the routine it numbers.
/// </summary>
/// <remarks>
///  <para>
///   The names are the trap macros' of <em>Inside Macintosh</em>, Volume III, appendix C, and Volume IV, appendix B,
///   for the 128K ROM's. A word below <c>$A800</c> calls the Operating System: its low byte is the routine's number,
///   bit 8 has the dispatcher leave A0 to the routine, and bits 9 and 10 mean what the routine says they do. One from
///   <c>$A800</c> calls the Toolbox: its low nine bits are the number, and bit 10, set by the Pascal interface's words,
///   returns to the caller of the routine that holds the word.
///  </para>
///  <para>
///   What bits 9 and 10 mean is Volume II's for the File and Device Managers and Volumes III and IV's for the strings,
///   the trap addresses and the newer heap calls; for the heap's older calls, it is what the 64K ROM does: bit 9 clears
///   a new block, and bit 10 has the call use the system heap.
///  </para>
/// </remarks>
internal static class MacTraps
{
    private const int FirstToolboxWord = 0xA800;
    private const int OperatingSystemNumbers = 0xFF;
    private const int ToolboxNumbers = 0x1FF;
    private const int KeepsA0 = 0x0100;
    private const int Bit9 = 0x0200;
    private const int Bit10 = 0x0400;

    // Each row's first trap word, then the names of the eight numbers from it, a dash for one with none. An Operating
    // System word is given without its bits 8 to 10.
    private const string Table = """
        $A000: Open Close Read Write Control Status KillIO GetVolInfo
        $A008: Create Delete OpenRF Rename GetFileInfo SetFileInfo UnmountVol MountVol
        $A010: Allocate GetEOF SetEOF FlushVol GetVol SetVol InitQueue Eject
        $A018: GetFPos InitZone GetZone SetZone FreeMem MaxMem NewPtr DisposPtr
        $A020: SetPtrSize GetPtrSize NewHandle DisposHandle SetHandleSize GetHandleSize HandleZone ReallocHandle
        $A028: RecoverHandle HLock HUnlock EmptyHandle InitApplZone SetApplLimit BlockMove PostEvent
        $A030: OSEventAvail GetOSEvent FlushEvents VInstall VRemove Offline MoreMasters -
        $A038: WriteParam ReadDateTime SetDateTime Delay CmpString DrvrInstall DrvrRemove InitUtil
        $A040: ResrvMem SetFilLock RstFilLock SetFilType SetFPos FlushFile GetTrapAddress SetTrapAddress
        $A048: PtrZone HPurge HNoPurge SetGrowZone CompactMem PurgeMem AddDrive RDrvrInstall
        $A050: RelString - - - UprString - - SetAppBase
        $A060: HFSDispatch MaxBlock PurgeSpace MaxApplZone MoveHHi StackSpace NewEmptyHandle HSetRBit
        $A068: HClrRBit HGetState HSetState - - - - -
        $A808: - - - - - Count1Resources Get1IxResource Get1IxType
        $A810: Unique1ID TESelView TEPinScroll TEAutoView - SCSIDispatch Pack8 CopyMask
        $A818: FixAtan2 - - - Count1Types - - Get1Resource
        $A820: Get1NamedResource MaxSizeRsrc - - - - InsMenuItem HideDItem
        $A828: ShowDItem - - Pack9 Pack10 Pack11 Pack12 Pack13
        $A830: Pack14 Pack15 - - SetFScaleDisable FontMetrics GetMaskTable MeasureText
        $A838: CalcMask SeedFill ZoomWindow TrackBox - - - Long2Fix
        $A840: Fix2Long Fix2Frac Frac2Fix Fix2X X2Fix Frac2X X2Frac FracCos
        $A848: FracSin FracSqrt FracMul FracDiv - FixDiv - -
        $A850: InitCursor SetCursor HideCursor ShowCursor - ShieldCursor ObscureCursor -
        $A858: BitAnd BitXor BitNot BitOr BitShift BitTst BitSet BitClr
        $A860: - Random ForeColor BackColor ColorBit GetPixel StuffHex LongMul
        $A868: FixMul FixRatio HiWord LoWord FixRound InitPort InitGraf OpenPort
        $A870: LocalToGlobal GlobalToLocal GrafDevice SetPort GetPort SetPBits PortSize MovePortTo
        $A878: SetOrigin SetClip GetClip ClipRect BackPat ClosePort AddPt SubPt
        $A880: SetPt EqualPt StdText DrawChar DrawString DrawText TextWidth TextFont
        $A888: TextFace TextMode TextSize GetFontInfo StringWidth CharWidth SpaceExtra -
        $A890: StdLine LineTo Line MoveTo Move - HidePen ShowPen
        $A898: GetPenState SetPenState GetPen PenSize PenMode PenPat PenNormal -
        $A8A0: StdRect FrameRect PaintRect EraseRect InverRect FillRect EqualRect SetRect
        $A8A8: OffsetRect InsetRect SectRect UnionRect Pt2Rect PtInRect EmptyRect StdRRect
        $A8B0: FrameRoundRect PaintRoundRect EraseRoundRect InverRoundRect FillRoundRect - StdOval FrameOval
        $A8B8: PaintOval EraseOval InvertOval FillOval SlopeFromAngle StdArc FrameArc PaintArc
        $A8C0: EraseArc InvertArc FillArc PtToAngle AngleFromSlope StdPoly FramePoly PaintPoly
        $A8C8: ErasePoly InvertPoly FillPoly OpenPoly ClosePgon KillPoly OffsetPoly PackBits
        $A8D0: UnpackBits StdRgn FrameRgn PaintRgn EraseRgn InverRgn FillRgn -
        $A8D8: NewRgn DisposRgn OpenRgn CloseRgn CopyRgn SetEmptyRgn SetRecRgn RectRgn
        $A8E0: OfsetRgn InsetRgn EmptyRgn EqualRgn SectRgn UnionRgn DiffRgn XorRgn
        $A8E8: PtInRgn RectInRgn SetStdProcs StdBits CopyBits StdTxMeas StdGetPic ScrollRect
        $A8F0: StdPutPic StdComment PicComment OpenPicture ClosePicture KillPicture DrawPicture -
        $A8F8: ScalePt MapPt MapRect MapRgn MapPoly - InitFonts GetFName
        $A900: GetFNum FMSwapFont RealFont SetFontLock DrawGrowIcon DragGrayRgn NewString SetString
        $A908: ShowHide CalcVis CalcVBehind ClipAbove PaintOne PaintBehind SaveOld DrawNew
        $A910: GetWMgrPort CheckUpdate InitWindows NewWindow DisposWindow ShowWindow HideWindow GetWRefCon
        $A918: SetWRefCon GetWTitle SetWTitle MoveWindow HiliteWindow SizeWindow TrackGoAway SelectWindow
        $A920: BringToFront SendBehind BeginUpdate EndUpdate FrontWindow DragWindow DragTheRgn InvalRgn
        $A928: InvalRect ValidRgn ValidRect GrowWindow FindWindow CloseWindow SetWindowPic GetWindowPic
        $A930: InitMenus NewMenu DisposMenu AppendMenu ClearMenuBar InsertMenu DeleteMenu DrawMenuBar
        $A938: HiliteMenu EnableItem DisableItem GetMenuBar SetMenuBar MenuSelect MenuKey GetItmIcon
        $A940: SetItmIcon GetItmStyle SetItmStyle GetItmMark SetItmMark CheckItem GetItem SetItem
        $A948: CalcMenuSize GetMHandle SetMFlash PlotIcon FlashMenuBar AddResMenu PinRect DeltaPoint
        $A950: CountMItems InsertResMenu DelMenuItem UpdtControl NewControl DisposControl KillControls ShowControl
        $A958: HideControl MoveControl GetCRefCon SetCRefCon SizeControl HiliteControl GetCTitle SetCTitle
        $A960: GetCtlValue GetMinCtl GetMaxCtl SetCtlValue SetMinCtl SetMaxCtl TestControl DragControl
        $A968: TrackControl DrawControls GetCtlAction SetCtlAction FindControl Draw1Control Dequeue Enqueue
        $A970: GetNextEvent EventAvail GetMouse StillDown Button TickCount GetKeys WaitMouseUp
        $A978: UpdtDialog CouldDialog FreeDialog InitDialogs GetNewDialog NewDialog SelIText IsDialogEvent
        $A980: DialogSelect DrawDialog CloseDialog DisposDialog FindDItem Alert StopAlert NoteAlert
        $A988: CautionAlert CouldAlert FreeAlert ParamText ErrorSound GetDItem SetDItem SetIText
        $A990: GetIText ModalDialog DetachResource SetResPurge CurResFile InitResources RsrcZoneInit OpenResFile
        $A998: UseResFile UpdateResFile CloseResFile SetResLoad CountResources GetIndResource CountTypes GetIndType
        $A9A0: GetResource GetNamedResource LoadResource ReleaseResource HomeResFile SizeRsrc GetResAttrs SetResAttrs
        $A9A8: GetResInfo SetResInfo ChangedResource AddResource - RmveResource - ResError
        $A9B0: WriteResource CreateResFile SystemEvent SystemClick SystemTask SystemMenu OpenDeskAcc CloseDeskAcc
        $A9B8: GetPattern GetCursor GetString GetIcon GetPicture GetNewWindow GetNewControl GetRMenu
        $A9C0: GetNewMBar UniqueID SysEdit - OpenRFPerm RsrcMapEntry Secs2Date Date2Secs
        $A9C8: SysBeep SysError - TEGetText TEInit TEDispose TextBox TESetText
        $A9D0: TECalText TESetSelect TENew TEUpdate TEClick TECopy TECut TEDelete
        $A9D8: TEActivate TEDeactivate TEIdle TEPaste TEKey TEScroll TEInsert TESetJust
        $A9E0: Munger HandToHand PtrToXHand PtrToHand HandAndHand InitPack InitAllPacks Pack0
        $A9E8: Pack1 Pack2 Pack3 FP68K Elems68K Pack6 Pack7 PtrAndHand
        $A9F0: LoadSeg UnloadSeg Launch Chain ExitToShell GetAppParms GetResFileAttrs SetResFileAttrs
        $A9F8: - InfoScrap UnlodeScrap LodeScrap ZeroScrap GetScrap PutScrap -
        """;

    private static readonly Dictionary<int, string> s_names = ReadTable();

    // The Operating System calls bits 9 and 10 mean something to, with the words their macros take for them.
    private static readonly Dictionary<string, (string? Nine, string? Ten)> s_flags = ReadFlags();

    // The File Manager's calls that bit 9 makes others, with those: the hierarchical file system's, and
    // AllocContig. Volume IV describes the first by the bit, and prints none of their words.
    private static readonly Dictionary<string, string> s_variants = new()
    {
        ["Open"] = "HOpen",
        ["OpenRF"] = "HOpenRF",
        ["Create"] = "HCreate",
        ["Delete"] = "HDelete",
        ["Rename"] = "HRename",
        ["GetFileInfo"] = "HGetFileInfo",
        ["SetFileInfo"] = "HSetFileInfo",
        ["GetVolInfo"] = "HGetVInfo",
        ["GetVol"] = "HGetVol",
        ["SetVol"] = "HSetVol",
        ["SetFilLock"] = "HSetFLock",
        ["RstFilLock"] = "HRstFLock",
        ["Allocate"] = "AllocContig"
    };

    /// <summary>
    ///  Gets whether a word is a trap word.
    /// </summary>
    /// <param name="word">An instruction's first word.</param>
    /// <returns>Whether it is.</returns>
    public static bool IsTrap(ushort word) => (word & 0xF000) == 0xA000;

    /// <summary>
    ///  Writes a trap word as its macro, such as <c>_GetNextEvent</c>, with its flags, such as <c>_NewHandle
    ///  ,SYS,CLEAR</c>.
    /// </summary>
    /// <param name="word">The word.</param>
    /// <returns>The macro, or null when the word is not a trap word or its number has no name.</returns>
    public static string? Name(ushort word)
    {
        if (!IsTrap(word)) { return null; }
        if (word >= FirstToolboxWord)
        {
            string? toolbox = s_names.GetValueOrDefault(FirstToolboxWord | (word & ToolboxNumbers));
            return toolbox is null ? null : Written(toolbox, (word & Bit10) != 0 ? "AUTOPOP" : null);
        }

        int number = word & OperatingSystemNumbers;
        if (s_names.GetValueOrDefault(0xA000 | number) is not { } name) { return null; }

        // The one routine with a name of its own for its word with bit 8 set, which returns its queue element in A0.
        if (name == "PostEvent" && (word & KeepsA0) != 0) { name = "PPostEvent"; }
        bool nine = (word & Bit9) != 0, ten = (word & Bit10) != 0;
        if (nine && s_variants.TryGetValue(name, out string? variant))
        {
            name = variant;
            nine = false;
        }

        // The flags are written in the order Inside Macintosh writes them, a new block's with the heap's first.
        (string? Nine, string? Ten) flags = s_flags.GetValueOrDefault(name);
        return name switch
        {
            "GetTrapAddress" or "SetTrapAddress" => Written(name, nine ? (ten ? "NEWTOOL" : "NEWOS") : null),
            "NewPtr" or "NewHandle" => Written(name, ten ? flags.Ten : null, nine ? flags.Nine : null),
            _ => Written(name, nine ? flags.Nine : null, ten ? flags.Ten : null)
        };
    }

    private static string Written(string name, string? first, string? second = null)
    {
        string flags = $"{(first is null ? "" : $",{first}")}{(second is null ? "" : $",{second}")}";
        return flags.Length == 0 ? $"_{name}" : $"_{name} {flags}";
    }

    private static Dictionary<string, (string? Nine, string? Ten)> ReadFlags()
    {
        Dictionary<string, (string? Nine, string? Ten)> flags = [];
        Add("IMMED", "ASYNC", """
            Open Close Read Write Control Status KillIO GetVolInfo Create Delete OpenRF Rename GetFileInfo SetFileInfo
            UnmountVol MountVol Allocate GetEOF SetEOF FlushVol GetVol SetVol Eject GetFPos Offline SetFilLock
            RstFilLock SetFilType SetFPos FlushFile
            """);

        Add(nine: null, "ASYNC", """
            HOpen HOpenRF HCreate HDelete HRename HGetFileInfo HSetFileInfo HGetVInfo HGetVol HSetVol HSetFLock
            HRstFLock AllocContig HFSDispatch
            """);

        Add("CLEAR", "SYS", "NewPtr NewHandle");
        Add(nine: null, "SYS", """
            FreeMem MaxMem ResrvMem CompactMem PurgeMem RecoverHandle MaxBlock PurgeSpace NewEmptyHandle
            """);

        Add("MARKS", "CASE", "CmpString RelString");
        Add("MARKS", ten: null, "UprString");
        return flags;

        void Add(string? nine, string? ten, string names)
        {
            foreach (string name in names.Split(separator: (char[]?)null, StringSplitOptions.RemoveEmptyEntries))
            {
                flags.Add(name, (nine, ten));
            }
        }
    }

    private static Dictionary<int, string> ReadTable()
    {
        Dictionary<int, string> names = [];
        foreach (string row in Table.Split('\n', StringSplitOptions.TrimEntries))
        {
            int word = Convert.ToInt32(row[1..5], 16);
            foreach (string name in row[6..].Split(' ', StringSplitOptions.RemoveEmptyEntries))
            {
                if (name != "-") { names.Add(word, name); }
                word++;
            }
        }

        return names;
    }
}
