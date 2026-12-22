// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  GS/OS's calls on the Apple IIgs: a program makes one with a <c>JSL</c> to the inline entry point, followed by the
///  call's number and its parameter block's address, or to the stack entry point with both pushed.
/// </summary>
/// <remarks>
///  <para>
///   The names, numbers and parameter blocks are the GS/OS Reference: Volume 1's. A number of <c>$20xx</c> is a standard
///   call, and <c>$00xx</c> one as ProDOS 16 took it, whose parameter blocks that draft of the reference does not
///   reach, so they are named without their parameters.
///  </para>
/// </remarks>
internal static class GsOsCalls
{
    // The longest text of a string to show: a length that is not a string's could be up to 64 KB.
    private const int LongestText = 128;

    private static readonly Dictionary<int, string> s_names = new()
    {
        [0x2001] = "Create",
        [0x2002] = "Destroy",
        [0x2003] = "OSShutdown",
        [0x2004] = "ChangePath",
        [0x2005] = "SetFileInfo",
        [0x2006] = "GetFileInfo",
        [0x2008] = "Volume",
        [0x2009] = "SetPrefix",
        [0x200A] = "GetPrefix",
        [0x200B] = "ClearBackup",
        [0x200C] = "SetSysPrefs",
        [0x200D] = "Null",
        [0x200E] = "ExpandPath",
        [0x200F] = "GetSysPrefs",
        [0x2010] = "Open",
        [0x2011] = "Newline",
        [0x2012] = "Read",
        [0x2013] = "Write",
        [0x2014] = "Close",
        [0x2015] = "Flush",
        [0x2016] = "SetMark",
        [0x2017] = "GetMark",
        [0x2018] = "SetEOF",
        [0x2019] = "GetEOF",
        [0x201A] = "SetLevel",
        [0x201B] = "GetLevel",
        [0x201C] = "GetDirEntry",
        [0x201D] = "BeginSession",
        [0x201E] = "EndSession",
        [0x201F] = "SessionStatus",
        [0x2020] = "GetDevNumber",
        [0x2024] = "Format",
        [0x2025] = "EraseDisk",
        [0x2026] = "ResetCache",
        [0x2027] = "GetName",
        [0x2028] = "GetBootVol",
        [0x2029] = "Quit",
        [0x202A] = "GetVersion",
        [0x202B] = "GetFSTInfo",
        [0x202C] = "DInfo",
        [0x202D] = "DStatus",
        [0x202E] = "DControl",
        [0x202F] = "DRead",
        [0x2030] = "DWrite",
        [0x2031] = "BindInt",
        [0x2032] = "UnbindInt",
        [0x2033] = "FSTSpecific",

        // Calls as ProDOS 16 took them.
        [0x0001] = "ProDOS 16 CREATE",
        [0x0002] = "ProDOS 16 DESTROY",
        [0x0004] = "ProDOS 16 CHANGE_PATH",
        [0x0005] = "ProDOS 16 SET_FILE_INFO",
        [0x0006] = "ProDOS 16 GET_FILE_INFO",
        [0x0008] = "ProDOS 16 VOLUME",
        [0x0009] = "ProDOS 16 SET_PREFIX",
        [0x000A] = "ProDOS 16 GET_PREFIX",
        [0x000B] = "ProDOS 16 CLEAR_BACKUP_BIT",
        [0x000E] = "ProDOS 16 EXPAND_PATH",
        [0x0010] = "ProDOS 16 OPEN",
        [0x0011] = "ProDOS 16 NEWLINE",
        [0x0012] = "ProDOS 16 READ",
        [0x0013] = "ProDOS 16 WRITE",
        [0x0014] = "ProDOS 16 CLOSE",
        [0x0015] = "ProDOS 16 FLUSH",
        [0x0016] = "ProDOS 16 SET_MARK",
        [0x0017] = "ProDOS 16 GET_MARK",
        [0x0018] = "ProDOS 16 SET_EOF",
        [0x0019] = "ProDOS 16 GET_EOF",
        [0x001A] = "ProDOS 16 SET_LEVEL",
        [0x001B] = "ProDOS 16 GET_LEVEL",
        [0x001C] = "ProDOS 16 GET_DIR_ENTRY",
        [0x0020] = "ProDOS 16 GET_DEV_NUM",
        [0x0021] = "ProDOS 16 GET_LAST_DEV",
        [0x0022] = "ProDOS 16 READ_BLOCK",
        [0x0023] = "ProDOS 16 WRITE_BLOCK",
        [0x0024] = "ProDOS 16 FORMAT",
        [0x0025] = "ProDOS 16 ERASE_DISK",
        [0x0027] = "ProDOS 16 GET_NAME",
        [0x0028] = "ProDOS 16 GET_BOOT_VOL",
        [0x0029] = "ProDOS 16 QUIT",
        [0x002A] = "ProDOS 16 GET_VERSION",
        [0x002C] = "ProDOS 16 D_INFO",
        [0x0031] = "ProDOS 16 ALLOC_INTERRUPT",
        [0x0032] = "ProDOS 16 DEALLOC_INTERRUPT"
    };

    /// <summary>
    ///  Gets GS/OS's calls, as breakpoints and log messages name them.
    /// </summary>
    public static SystemCallSet Set { get; } = new(
        "gsos",
        "GS/OS",
        "Open or $2010",
        digits: 4,
        takesAnyNumber: true,
        s_names);

    /// <summary>
    ///  Describes a call with its main parameters, such as <c>Open ":HARD.DISK:NOTES"</c> or <c>Read ref 1, 512
    ///  bytes</c>.
    /// </summary>
    /// <param name="call">The call.</param>
    /// <param name="block">Its parameter block's address.</param>
    /// <param name="peek">Reads a byte of the program's memory.</param>
    /// <returns>The description.</returns>
    /// <remarks>
    ///  <para>
    ///   A parameter block starts with its parameters' count, a word, then holds each parameter: a word, or a long value
    ///   or address. A string starts with its length, a word.
    ///  </para>
    /// </remarks>
    public static string Describe(SystemCall call, uint block, Func<uint, byte> peek)
    {
        string? parameters = call.Number switch
        {
            0x2001 or 0x2002 or 0x2005 or 0x2006 or 0x2008 or 0x200E or 0x2020 or 0x2024 or 0x2025 => Text(2),
            0x2029 => Word(0) == 0 || Long(2) == 0 ? null : Text(2),
            0x2004 => $"{Text(2)} to {Text(6)}",
            0x2009 => $"prefix {Word(2)}, {Text(4)}",
            0x200A => $"prefix {Word(2)}",
            0x2010 => Text(4),
            0x2012 or 0x2013 => $"ref {Word(2)}, {Long(8)} bytes",
            0x2011 or (>= 0x2014 and <= 0x2019) or 0x201C => $"ref {Word(2)}",
            0x202C => $"device {Word(2)}",
            0x202D or 0x202E => $"device {Word(2)}, code {Word(4)}",
            0x202F or 0x2030 => $"device {Word(2)}, {Long(8)} bytes, block {Long(12)}",
            _ => null
        };

        return parameters is null ? call.Name : $"{call.Name} {parameters}";

        int Word(uint offset) => WordAt(block + offset);
        uint Long(uint offset) => (uint)(Word(offset) | (Word(offset + 2) << 16));
        int WordAt(uint address) => Byte(address) | (Byte(address + 1) << 8);
        byte Byte(uint address) => peek(address & 0xFF_FFFF);

        string Text(uint offset)
        {
            uint text = Long(offset);
            int length = WordAt(text);
            char[] characters = new char[Math.Min(length, LongestText)];
            for (int index = 0; index < characters.Length; index++)
            {
                char character = (char)(Byte(text + 2 + (uint)index) & 0x7F);
                characters[index] = character is < ' ' or '\x7F' ? '?' : character;
            }

            return $"\"{new string(characters)}{(length > LongestText ? "..." : "")}\"";
        }
    }
}
