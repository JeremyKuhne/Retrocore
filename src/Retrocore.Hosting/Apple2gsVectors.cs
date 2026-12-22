// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  The jump vectors at the start of the Apple IIgs's bank <c>$E1</c>, by the names of the Apple IIGS Firmware
///  Reference's appendix D.
/// </summary>
internal static class Apple2gsVectors
{
    /// <summary>
    ///  The tool dispatcher.
    /// </summary>
    public const uint ToolDispatcher = 0xE1_0000;

    /// <summary>
    ///  The tool dispatcher for a caller that pushed another return address first.
    /// </summary>
    public const uint ToolDispatcherAfterReturn = 0xE1_0004;

    /// <summary>
    ///  GS/OS's inline entry point: the call's number and its parameter block's address follow the <c>JSL</c>.
    /// </summary>
    public const uint GsOsInline = 0xE1_00A8;

    /// <summary>
    ///  GS/OS's stack entry point: the caller pushes the parameter block's address, then the call's number.
    /// </summary>
    public const uint GsOsStack = 0xE1_00B0;

    private static readonly Dictionary<uint, string> s_names = new()
    {
        [0xE1_0000] = "DISPATCH1",
        [0xE1_0004] = "DISPATCH2",
        [0xE1_0008] = "UDISPATCH1",
        [0xE1_000C] = "UDISPATCH2",
        [0xE1_0010] = "INTMGRV",
        [0xE1_0014] = "COPMGRV",
        [0xE1_0018] = "ABORTMGRV",
        [0xE1_001C] = "SYSDMGRV",
        [0xE1_0020] = "IRQ.APTALK",
        [0xE1_0024] = "IRQ.SERIAL",
        [0xE1_0028] = "IRQ.SCAN",
        [0xE1_002C] = "IRQ.SOUND",
        [0xE1_0030] = "IRQ.VBL",
        [0xE1_0034] = "IRQ.MOUSE",
        [0xE1_0038] = "IRQ.QTR",
        [0xE1_003C] = "IRQ.KBD",
        [0xE1_0040] = "IRQ.RESPONSE",
        [0xE1_0044] = "IRQ.SRQ",
        [0xE1_0048] = "IRQ.DSKACC",
        [0xE1_004C] = "IRQ.FLUSH",
        [0xE1_0050] = "IRQ.MICRO",
        [0xE1_0054] = "IRQ.1SEC",
        [0xE1_0058] = "IRQ.EXT",
        [0xE1_005C] = "IRQ.OTHER",
        [0xE1_0060] = "CUPDATE",
        [0xE1_0064] = "INCBUSYFLG",
        [0xE1_0068] = "DECBUSYFLG",
        [0xE1_006C] = "BELLVECTOR",
        [0xE1_0070] = "BREAKVECTOR",
        [0xE1_0074] = "TRACEVECTOR",
        [0xE1_0078] = "STEPVECTOR",
        [0xE1_0080] = "TOWRITEBR",
        [0xE1_0084] = "TOREADBR",
        [0xE1_0088] = "TOWRITETIME",
        [0xE1_008C] = "TOREADTIME",
        [0xE1_0090] = "TOCTRL.PANEL",
        [0xE1_0094] = "TOBRAMSETUP",
        [0xE1_0098] = "TOPRINTMSG8",
        [0xE1_009C] = "TOPRINTMSG16",
        [0xE1_00A0] = "CTRLYVECTOR",
        [0xE1_00A4] = "TOTEXTPG2DA",
        [0xE1_00A8] = "PRO16.MLI"
    };

    /// <summary>
    ///  Gets a vector's name.
    /// </summary>
    /// <param name="address">Its address.</param>
    /// <returns>The name, or null when none is there.</returns>
    public static string? Name(uint address) => s_names.GetValueOrDefault(address);
}
