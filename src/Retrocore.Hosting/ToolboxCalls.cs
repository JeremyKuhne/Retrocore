// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  The Apple IIgs Toolbox's calls: a program makes one with the call's number in X and a <c>JSL</c> to the tool
///  dispatcher.
/// </summary>
/// <remarks>
///  <para>
///   A number's low byte is the tool set's and its high byte the function's. The names and numbers are the Apple IIGS C
///   Toolbox Quick Reference's (Apple, 1989) and the Apple IIGS Toolbox Reference: Volume 3's; a function that neither
///   of them numbers has no name here, nor has <c>TECompactRecord</c>, whose number volume 3 gives as <c>$1728</c>, of
///   no tool set.
///  </para>
/// </remarks>
internal static class ToolboxCalls
{
    // Each tool set's functions by name, from function 1.
    private static readonly Dictionary<int, string?[]> s_toolSets = new()
    {
        // Tool Locator
        [0x01] =
        [
            null, "TLStartUp", "TLShutDown", "TLVersion", null, "TLStatus", null, null, "GetTSPtr", "SetTSPtr",
            "GetFuncPtr", "GetWAP", "SetWAP", "LoadTools", "LoadOneTool", "UnloadOneTool", "TLMountVolume",
            "TLTextMountVolume", "SaveTextState", "RestoreTextState", "MessageCenter", "SetDefaultTPT", "MessageByName",
            "StartUpTools", "ShutDownTools"
        ],
        // Memory Manager
        [0x02] =
        [
            null, "MMStartUp", "MMShutDown", "MMVersion", null, "MMStatus", null, null, "NewHandle", "ReallocHandle",
            "RestoreHandle", "AddToOOMQueue", "RemoveFromOOMQueue", null, null, "DisposeHandle", "DisposeAll",
            "PurgeHandle", "PurgeAll", null, null, null, null, "GetHandleSize", "SetHandleSize", "FindHandle",
            "FreeMem", "MaxBlock", "TotalMem", "CheckHandle", "CompactMem", "HLock", "HLockAll", "HUnlock",
            "HUnlockAll", "SetPurge", "SetPurgeAll", null, null, "PtrToHand", "HandToPtr", "HandToHand", "BlockMove",
            null, null, null, "RealFreeMem"
        ],
        // Miscellaneous Tool Set
        [0x03] =
        [
            null, "MTStartUp", "MTShutDown", "MTVersion", null, "MTStatus", null, null, "WriteBRam", "ReadBRam",
            "WriteBParam", "ReadBParam", "ReadTimeHex", "WriteTimeHex", "ReadAsciiTime", "SetVector", "GetVector",
            "SetHeartBeat", "DelHeartBeat", null, "SysFailMgr", "GetAddr", "ReadMouse", "InitMouse", "SetMouse",
            "HomeMouse", "ClearMouse", "ClampMouse", "GetMouseClamp", "PosMouse", "ServeMouse", "GetNewID", "DeleteID",
            "StatusID", "IntSource", "FWEntry", "GetTick", "PackBytes", "UnPackBytes", "Munger", "GetIRQEnable",
            "SetAbsClamp", "GetAbsClamp", "SysBeep", null, "AddToQueue", "DeleteFromQueue", "SetInterruptState",
            "GetInterruptState", "GetIntStateRecSize", "ReadMouse2", "GetCodeResConverter", "GetROMResource",
            "ReleaseROMResource"
        ],
        // QuickDraw II
        [0x04] =
        [
            null, "QDStartUp", "QDShutDown", "QDVersion", null, "QDStatus", null, null, "GetAddress", "GrafOn",
            "GrafOff", "GetStandardSCB", "InitColorTable", "SetColorTable", "GetColorTable", "SetColorEntry",
            "GetColorEntry", "SetSCB", "GetSCB", "SetAllSCBs", "ClearScreen", "SetMasterSCB", "GetMasterSCB",
            "OpenPort", "InitPort", "ClosePort", "SetPort", "GetPort", "SetPortLoc", "GetPortLoc", "SetPortRect",
            "GetPortRect", "SetPortSize", "MovePortTo", "SetOrigin", "SetClip", "GetClip", "ClipRect", "HidePen",
            "ShowPen", "GetPen", "SetPenState", "GetPenState", "SetPenSize", "GetPenSize", "SetPenMode", "GetPenMode",
            "SetPenPat", "GetPenPat", "SetPenMask", "GetPenMask", "SetBackPat", "GetBackPat", "PenNormal",
            "SetSolidPenPat", "SetSolidBackPat", "SolidPattern", "MoveTo", "Move", "LineTo", "Line", "SetPicSave",
            "GetPicSave", "SetRgnSave", "GetRgnSave", "SetPolySave", "GetPolySave", "SetGrafProcs", "GetGrafProcs",
            "SetUserField", "GetUserField", "SetSysField", "GetSysField", "SetRect", "OffsetRect", "InsetRect",
            "SectRect", "UnionRect", "PtInRect", "Pt2Rect", "EqualRect", "NotEmptyRect", "FrameRect", "PaintRect",
            "EraseRect", "InvertRect", "FillRect", "FrameOval", "PaintOval", "EraseOval", "InvertOval", "FillOval",
            "FrameRRect", "PaintRRect", "EraseRRect", "InvertRRect", "FillRRect", "FrameArc", "PaintArc", "EraseArc",
            "InvertArc", "FillArc", "NewRgn", "DisposeRgn", "CopyRgn", "SetEmptyRgn", "SetRectRgn", "RectRgn",
            "OpenRgn", "CloseRgn", "OffsetRgn", "InsetRgn", "SectRgn", "UnionRgn", "DiffRgn", "XorRgn", "PtInRgn",
            "RectInRgn", "EqualRgn", "EmptyRgn", "FrameRgn", "PaintRgn", "EraseRgn", "InvertRgn", "FillRgn",
            "ScrollRect", "PaintPixels", "AddPt", "SubPt", "SetPt", "EqualPt", "LocalToGlobal", "GlobalToLocal",
            "Random", "SetRandSeed", "GetPixel", "ScalePt", "MapPt", "MapRect", "MapRgn", "SetStdProcs", "SetCursor",
            "GetCursorAdr", "HideCursor", "ShowCursor", "ObscureCursor", null, "SetFont", "GetFont", "GetFontInfo",
            "GetFontGlobals", "SetFontFlags", "GetFontFlags", "SetTextFace", "GetTextFace", "SetTextMode",
            "GetTextMode", "SetSpaceExtra", "GetSpaceExtra", "SetForeColor", "GetForeColor", "SetBackColor",
            "GetBackColor", "DrawChar", "DrawString", "DrawCString", "DrawText", "CharWidth", "StringWidth",
            "CStringWidth", "TextWidth", "CharBounds", "StringBounds", "CStringBounds", "TextBounds", "SetArcRot",
            "GetArcRot", "SetSysFont", "GetSysFont", "SetVisRgn", "GetVisRgn", "SetIntUse", "OpenPicture", "PicComment",
            "ClosePicture", "DrawPicture", "KillPicture", "FramePoly", "PaintPoly", "ErasePoly", "InvertPoly",
            "FillPoly", "OpenPoly", "ClosePoly", "KillPoly", "OffsetPoly", "MapPoly", "SetClipHandle", "GetClipHandle",
            "SetVisHandle", "GetVisHandle", "InitCursor", "SetBufDims", "ForceBufDims", "SaveBufDims", "RestoreBufDims",
            "GetFGSize", "SetFontID", "GetFontID", "SetTextSize", "GetTextSize", "SetCharExtra", "GetCharExtra",
            "PPToPort", "InflateTextBuffer", "GetROMFont", "GetFontLore"
        ],
        // Desk Manager
        [0x05] =
        [
            null, "DeskStartUp", "DeskShutDown", "DeskVersion", null, "DeskStatus", null, null, null, null, null, null,
            null, "InstallNDA", "InstallCDA", null, null, null, "SetDAStrPtr", "GetDAStrPtr", "OpenNDA", "CloseNDA",
            "SystemClick", "SystemEdit", "SystemTask", null, "GetNumNDAs", "CloseNDAByWinPtr", "CloseAllNDAs",
            "FixAppleMenu", "AddToRunQ", "RemoveFromRunQ", "RemoveCDA", "RemoveNDA"
        ],
        // Event Manager
        [0x06] =
        [
            null, "EMStartUp", "EMShutDown", "EMVersion", null, "EMStatus", null, null, null, "GetNextEvent",
            "EventAvail", "GetMouse", "Button", "StillDown", "WaitMouseUp", "TickCount", "GetDblTime", "GetCaretTime",
            "SetSwitch", "PostEvent", "FlushEvents", "GetOSEvent", "OSEventAvail", "SetEventMask", "FakeMouse",
            "SetAutoKeyLimit", "GetKeyTranslation", "SetKeyTranslation"
        ],
        // Scheduler
        [0x07] =
        [
            null, "SchStartUp", "SchShutDown", "SchVersion", null, "SchStatus", null, null, "SchAddTask"
        ],
        // Sound Tool Set
        [0x08] =
        [
            null, "SoundStartUp", "SoundShutDown", "SoundVersion", null, "SoundToolStatus", null, null, "WriteRamBlock",
            "ReadRamBlock", "GetTableAddress", "GetSoundVolume", "SetSoundVolume", "FFStartSound", "FFStopSound",
            "FFSoundStatus", "FFGeneratorStatus", "SetSoundMIRQV", "SetUserSoundIRQV", "FFSoundDoneStatus",
            "FFSetUpSound", "FFStartPlaying", "SetDOCReg", "ReadDOCReg"
        ],
        // Apple Desktop Bus Tool Set
        [0x09] =
        [
            null, "ADBStartUp", "ADBShutDown", "ADBVersion", null, "ADBStatus", null, null, "SendInfo",
            "ReadKeyMicroData", "ReadKeyMicroMem", null, "AsyncADBReceive", "SyncADBReceive", null, null, "ReadAbs",
            "SetAbsScale", "GetAbsScale", "SRQPoll", "SRQRemove", "ClearSRQTable"
        ],
        // SANE Tool Set
        [0x0A] =
        [
            null, "SANEStartUp", "SANEShutDown", "SANEVersion", null, "SANEStatus", null, null, "SANEFP816",
            "SANEDecStr816", "SANEElems816"
        ],
        // Integer Math Tool Set
        [0x0B] =
        [
            null, "IMStartUp", "IMShutDown", "IMVersion", null, "IMStatus", null, null, "Multiply", "SDivide",
            "UDivide", "LongMul", "LongDivide", "FixRatio", "FixMul", "FracMul", "FixDiv", "FracDiv", "FixRound",
            "FracSqrt", "FracCos", "FracSin", "FixATan2", "HiWord", "LoWord", "Long2Fix", "Fix2Long", "Fix2Frac",
            "Frac2Fix", "Fix2X", "Frac2X", "X2Fix", "X2Frac", "Int2Hex", "Long2Hex", "Hex2Int", "Hex2Long", "Int2Dec",
            "Long2Dec", "Dec2Int", "Dec2Long", "HexIt"
        ],
        // Text Tool Set
        [0x0C] =
        [
            null, "TextStartUp", "TextShutDown", "TextVersion", null, "TextStatus", null, null, "SetInGlobals",
            "SetOutGlobals", "SetErrGlobals", "GetInGlobals", "GetOutGlobals", "GetErrGlobals", "SetInputDevice",
            "SetOutputDevice", "SetErrorDevice", "GetInputDevice", "GetOutputDevice", "GetErrorDevice", "InitTextDev",
            "CtlTextDev", "StatusTextDev", "WriteChar", "ErrWriteChar", "WriteLine", "ErrWriteLine", "WriteString",
            "ErrWriteString", "TextWriteBlock", "ErrWriteBlock", "WriteCString", "ErrWriteCString", "ReadChar",
            "TextReadBlock", "ReadLine"
        ],
        // Window Manager
        [0x0E] =
        [
            null, "WindStartUp", "WindShutDown", "WindVersion", null, "WindStatus", null, null, "NewWindow",
            "CheckUpdate", "CloseWindow", "Desktop", "SetWTitle", "GetWTitle", "SetFrameColor", "GetFrameColor",
            "SelectWindow", "HideWindow", "ShowWindow", "SendBehind", "FrontWindow", "SetInfoDraw", "FindWindow",
            "TrackGoAway", "MoveWindow", "DragWindow", "GrowWindow", "SizeWindow", "TaskMaster", "BeginUpdate",
            "EndUpdate", "GetWMgrPort", "PinRect", "HiliteWindow", "ShowHide", "BringToFront", "WindNewRes",
            "TrackZoom", "ZoomWindow", "SetWRefCon", "GetWRefCon", "GetNextWindow", "GetWKind", "GetWFrame",
            "SetWFrame", "GetStructRgn", "GetContentRgn", "GetUpdateRgn", "GetDefProc", "SetDefProc", "GetWControls",
            "SetOriginMask", "GetInfoRefCon", "SetInfoRefCon", "GetZoomRect", "SetZoomRect", "RefreshDesktop",
            "InvalRect", "InvalRgn", "ValidRect", "ValidRgn", "GetContentOrigin", "SetContentOrigin", "GetDataSize",
            "SetDataSize", "GetMaxGrow", "SetMaxGrow", "GetScroll", "SetScroll", "GetPage", "SetPage", "GetContentDraw",
            "SetContentDraw", "GetInfoDraw", "SetSysWindow", "GetSysWFlag", "StartDrawing", "SetWindowIcons",
            "GetRectInfo", "StartInfoDrawing", "EndInfoDrawing", "GetFirstWindow", "WindDragRect", "GDRPrivate",
            "DrawInfoBar", "WindowGlobal", "SetContentOrigin2", "GetWindowMgrGlobals", "AlertWindow", "StartFrameDrawing",
            "EndFrameDrawing", "ResizeWindow", "TaskMasterContent", "TaskMasterKey", "TaskMasterDA", "CompileText",
            "NewWindow2", "ErrorWindow"
        ],
        // Menu Manager
        [0x0F] =
        [
            null, "MenuStartUp", "MenuShutDown", "MenuVersion", null, "MenuStatus", null, null, "MenuKey", "GetMenuBar",
            "MenuRefresh", "FlashMenuBar", "InsertMenu", "DeleteMenu", "InsertMItem", "DeleteMItem", "GetSysBar",
            "SetSysBar", "FixMenuBar", "CountMItems", "NewMenuBar", "GetMHandle", "SetBarColors", "GetBarColors",
            "SetMTitleStart", "GetMTitleStart", "GetMenuMgrPort", "CalcMenuSize", "SetMTitleWidth", "GetMTitleWidth",
            "SetMenuFlag", "GetMenuFlag", "SetMenuTitle", "GetMenuTitle", "MenuGlobal", "SetMItem", "GetMItem",
            "SetMItemFlag", "GetMItemFlag", "SetMItemBlink", "MenuNewRes", "DrawMenuBar", "MenuSelect", "HiliteMenu",
            "NewMenu", "DisposeMenu", "InitPalette", "EnableMItem", "DisableMItem", "CheckMItem", "SetMItemMark",
            "GetMItemMark", "SetMItemStyle", "GetMItemStyle", "SetMenuID", "SetMItemID", "SetMenuBar", "SetMItemName",
            "GetPopUpDefProc", "PopUpMenuSelect", null, "NewMenu2", "InsertMItem2", "SetMenuTitle2", "SetMItem2",
            "SetMItemName2", "NewMenuBar2", null, "HideMenuBar", "ShowMenuBar"
        ],
        // Control Manager
        [0x10] =
        [
            null, "CtlStartUp", "CtlShutDown", "CtlVersion", null, "CtlStatus", null, null, "NewControl",
            "DisposeControl", "KillControls", "SetCtlTitle", "GetCtlTitle", "HideControl", "ShowControl",
            "DrawControls", "HiliteControl", "CtlNewRes", "FindControl", "TestControl", "TrackControl", "MoveControl",
            "DragControl", "SetCtlIcons", "SetCtlValue", "GetCtlValue", "SetCtlParams", "GetCtlParams", "DragRect",
            "GrowSize", "GetCtlDPage", "SetCtlAction", "GetCtlAction", "SetCtlRefCon", "GetCtlRefCon", "EraseControl",
            "DrawOneCtl", "FindTargetCtl", "MakeNextCtlTarget", "MakeThisCtlTarget", "SendEventToCtl", "GetCtlID",
            "SetCtlID", "CallCtlDefProc", "NotifyCtls", "GetCtlMoreFlags", "SetCtlMoreFlags", "GetCtlHandleFromID",
            "NewControl2", "CMLoadResource", "CMReleaseResource", "SetCtlParamPtr", "GetCtlParamPtr", null, "InvalCtls"
        ],
        // System Loader
        [0x11] =
        [
            null, null, null, "LoaderVersion", null, "LoaderStatus", null, null, "InitialLoad", "Restart", "LoadSegNum",
            "UnloadSegNum", "LoadSegName", "UnloadSeg", "GetLoadSegInfo", "GetUserID", "GetPathname", "UserShutDown"
        ],
        // QuickDraw II Auxiliary
        [0x12] =
        [
            null, "QDAuxStartUp", "QDAuxShutDown", "QDAuxVersion", null, "QDAuxStatus", null, null, "CopyPixels",
            "WaitCursor", "DrawIcon", "SpecialRect", "SeedFill", "CalcMask"
        ],
        // Print Manager
        [0x13] =
        [
            null, "PMStartUp", "PMShutDown", "PMVersion", null, "PMStatus", null, null, "PrDefault", "PrValidate",
            "PrStlDialog", "PrJobDialog", "PrPixelMap", "PrOpenDoc", "PrCloseDoc", "PrOpenPage", "PrClosePage",
            "PrPicFile", null, "PrError", "PrSetError", "PrChooser", null, "PrGetPrinterSpecs", null, null, null, null,
            null, null, null, null, null, null, "PrDriverVer", "PrPortVer", "PrGetZoneName", null, null,
            "PrGetPrinterDvrName", "PrGetPortDvrName", "PrGetUserName", "PrGetNetworkName", null, null, null, null,
            null, null, null, null, "PMUnloadDriver", "PMLoadDriver", "PrGetDocName", "PrSetDocName",
            "PrGetPgOrientation"
        ],
        // LineEdit Tool Set
        [0x14] =
        [
            null, "LEStartUp", "LEShutDown", "LEVersion", null, "LEStatus", null, null, "LENew", "LEDispose",
            "LESetText", "LEIdle", "LEClick", "LESetSelect", "LEActivate", "LEDeactivate", "LEKey", "LECut", "LECopy",
            "LEPaste", "LEDelete", "LEInsert", "LEUpdate", "LETextBox", "LEFromScrap", "LEToScrap", "LEScrapHandle",
            "LEGetScrapLen", "LESetScrapLen", "LESetHilite", "LESetCaret", "LETextBox2", "LESetJust", "LEGetTextHand",
            "LEGetTextLen", "GetLEDefProc"
        ],
        // Dialog Manager
        [0x15] =
        [
            null, "DialogStartUp", "DialogShutDown", "DialogVersion", null, "DialogStatus", null, null, "ErrorSound",
            "NewModalDialog", "NewModelessDialog", "CloseDialog", "NewDItem", "RemoveDItem", "ModalDialog",
            "IsDialogEvent", "DialogSelect", "DlgCut", "DlgCopy", "DlgPaste", "DlgDelete", "DrawDialog", "Alert",
            "StopAlert", "NoteAlert", "CautionAlert", "ParamText", "SetDAFont", null, "GetControlDItem", "GetIText",
            "SetIText", "SelectIText", "HideDItem", "ShowDItem", "FindDItem", "UpdateDialog", "GetDItemType",
            "SetDItemType", "GetDItemBox", "SetDItemBox", "GetFirstDItem", "GetNextDItem", "ModalDialog2", null,
            "GetDItemValue", "SetDItemValue", null, null, "GetNewModalDialog", "GetNewDItem", "GetAlertStage",
            "ResetAlertStage", "DefaultFilter", "GetDefButton", "SetDefButton", "DisableDItem", "EnableDItem"
        ],
        // Scrap Manager
        [0x16] =
        [
            null, "ScrapStartUp", "ScrapShutDown", "ScrapVersion", null, "ScrapStatus", null, null, "UnloadScrap",
            "LoadScrap", "ZeroScrap", "PutScrap", "GetScrap", "GetScrapHandle", "GetScrapSize", "GetScrapPath",
            "SetScrapPath", "GetScrapCount", "GetScrapState"
        ],
        // Standard File Operations Tool Set
        [0x17] =
        [
            null, "SFStartUp", "SFShutDown", "SFVersion", null, "SFStatus", null, null, "SFGetFile", "SFPutFile",
            "SFPGetFile", "SFPPutFile", "SFAllCaps", "SFGetFile2", "SFPutFile2", "SFPGetFile2", "SFPPutFile2",
            "SFShowInvisible", "SFReScan", "SFMultiGet2", "SFPMultiGet2"
        ],
        // Note Synthesizer
        [0x19] =
        [
            "NSBootInit", "NSStartUp", "NSShutDown", "NSVersion", "NSReset", "NSStatus", null, null, "AllocGen",
            "DeallocGen", "NoteOn", "NoteOff", "AllNotesOff", "NSSetUpdateRate", "NSSetUserUpdateRtn"
        ],
        // Note Sequencer
        [0x1A] =
        [
            "SeqBootInit", "SeqStartUp", "SeqShutDown", "SeqVersion", "SeqReset", "SeqStatus", null, null, "SetIncr",
            "ClearIncr", "GetTimer", "GetLoc", "SeqAllNotesOff", "SetTrkInfo", "StartSeq", "StepSeq", "StopSeq",
            "SetInstTable", "StartInts", "StopInts", "StartSeqRel"
        ],
        // Font Manager
        [0x1B] =
        [
            null, "FMStartUp", "FMShutDown", "FMVersion", null, "FMStatus", null, null, "CountFamilies", "FindFamily",
            "GetFamInfo", "GetFamNum", "AddFamily", "InstallFont", "SetPurgeStat", "CountFonts", "FindFontStats",
            "LoadFont", "LoadSysFont", "AddFontVar", "FixFontMenu", "ChooseFont", "ItemID2FamNum", "FMSetSysFont",
            "FMGetSysFID", "FMGetCurFID", "FamNum2ItemID", "InstallWithStats"
        ],
        // List Manager
        [0x1C] =
        [
            null, "ListStartup", "ListShutDown", "ListVersion", null, "ListStatus", null, null, "CreateList",
            "SortList", "NextMember", "DrawMember", "SelectMember", "GetListDefProc", "ResetMember", "NewList",
            "DrawMember2", "NextMember2", "ResetMember2", "SelectMember2", "SortList2", "NewList2"
        ],
        // Audio Compression and Expansion Tool Set
        [0x1D] =
        [
            "ACEBootInit", "ACEStartUp", "ACEShutDown", "ACEVersion", "ACEReset", "ACEStatus", "ACEInfo", null,
            "ACECompress", "ACEExpand", "ACECompBegin", "ACEExpBegin"
        ],
        // Resource Manager
        [0x1E] =
        [
            "ResourceBootInit", "ResourceStartUp", "ResourceShutDown", "ResourceVersion", "ResourceReset",
            "ResourceStatus", null, null, "CreateResourceFile", "OpenResourceFile", "CloseResourceFile", "AddResource",
            "UpdateResourceFile", "LoadResource", "RemoveResource", "MarkResourceChange", "SetCurResourceFile",
            "GetCurResourceFile", "SetCurResourceApp", "GetCurResourceApp", "HomeResourceFile", "WriteResource",
            "ReleaseResource", "DetachResource", "UniqueResourceID", "SetResourceID", "GetResourceAttr",
            "SetResourceAttr", "GetResourceSize", "MatchResourceHandle", "GetOpenFileRefNum", "CountTypes",
            "GetIndType", "CountResources", "GetIndResource", "SetResourceLoad", "SetResourceFileDepth", "GetMapHandle",
            "LoadAbsResource", "ResourceConverter"
        ],
        // MIDI Tool Set
        [0x20] =
        [
            "MidiBootInit", "MidiStartUp", "MidiShutDown", "MidiVersion", "MidiReset", "MidiStatus", null, null,
            "MidiControl", "MidiDevice", "MidiClock", "MidiInfo", "MidiReadPacket", "MidiWritePacket"
        ],
        // TextEdit Tool Set
        [0x22] =
        [
            "TEBootInit", "TEStartUp", "TEShutDown", "TEVersion", "TEReset", "TEStatus", null, null, "TENew", "TEKill",
            "TESetText", "TEGetText", "TEGetTextInfo", "TEIdle", "TEActivate", "TEDeactivate", "TEClick", "TEUpdate",
            "TEPaintText", "TEKey", null, "TECut", "TECopy", "TEPaste", "TEClear", "TEInsert", "TEReplace",
            "TEGetSelection", "TESetSelection", "TEGetSelectionStyle", "TEStyleChange", "TEOffsetToPoint",
            "TEPointToOffset", "TEGetDefProc", "TEGetRuler", "TESetRuler", "TEScroll", "TEGetInternalProc",
            "TEGetLastError"
        ]
    };

    /// <summary>
    ///  Gets the Toolbox's calls, as breakpoints and log messages name them.
    /// </summary>
    public static SystemCallSet Set { get; } = new(
        "tool",
        "Toolbox",
        "NewWindow or $090E",
        digits: 4,
        takesAnyNumber: true,
        Names());

    private static Dictionary<int, string> Names()
    {
        Dictionary<int, string> names = [];
        foreach ((int toolSet, string?[] functions) in s_toolSets)
        {
            for (int index = 0; index < functions.Length; index++)
            {
                if (functions[index] is { } name) { names.Add(((index + 1) << 8) | toolSet, name); }
            }
        }

        return names;
    }
}
