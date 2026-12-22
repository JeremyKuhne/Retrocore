// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  CP/M 2.2's BDOS functions: a program calls one with its number in C, through the jump at <c>$0005</c>.
/// </summary>
/// <remarks>
///  <para>
///   The names are the CP/M 2.2 Operating System Manual's, as <c>CpmEquates.asm</c>'s <c>BdosFunction</c> writes them.
///  </para>
/// </remarks>
internal static class CpmBdos
{
    /// <summary>
    ///  Where a program calls the BDOS.
    /// </summary>
    public const ushort Entry = 0x0005;

    private const byte JumpOpcode = 0xC3;

    private static readonly string?[] s_names =
    [
        "SYSTEM_RESET", "CONSOLE_INPUT", "CONSOLE_OUTPUT", "READER_INPUT", "PUNCH_OUTPUT", "LIST_OUTPUT",
        "DIRECT_CONSOLE_IO", "GET_IO_BYTE", "SET_IO_BYTE", "PRINT_STRING", "READ_CONSOLE_BUFFER", "GET_CONSOLE_STATUS",
        "RETURN_VERSION_NUMBER", "RESET_DISK_SYSTEM", "SELECT_DISK", "OPEN_FILE", "CLOSE_FILE", "SEARCH_FOR_FIRST",
        "SEARCH_FOR_NEXT", "DELETE_FILE", "READ_SEQUENTIAL", "WRITE_SEQUENTIAL", "MAKE_FILE", "RENAME_FILE",
        "RETURN_LOGIN_VECTOR", "RETURN_CURRENT_DISK", "SET_DMA_ADDRESS", "GET_ALLOCATION_ADDRESS", "WRITE_PROTECT_DISK",
        "GET_READ_ONLY_VECTOR", "SET_FILE_ATTRIBUTES", "GET_DISK_PARAMETERS", "SET_USER_CODE", "READ_RANDOM",
        "WRITE_RANDOM", "COMPUTE_FILE_SIZE", "SET_RANDOM_RECORD", "RESET_DRIVE", null, null, "WRITE_RANDOM_ZERO_FILL"
    ];

    /// <summary>
    ///  Gets a function's name.
    /// </summary>
    /// <param name="number">The function's number.</param>
    /// <returns>Its name, or null when CP/M 2.2 has no such function.</returns>
    public static string? Name(byte number) => number < s_names.Length ? s_names[number] : null;

    /// <summary>
    ///  Names the BDOS call an instruction makes, such as <c>BDOS 15, OPEN_FILE</c>.
    /// </summary>
    /// <param name="address">The instruction's address.</param>
    /// <param name="function">C, the function's number.</param>
    /// <param name="read">Reads a byte of the program's memory.</param>
    /// <returns>
    ///  The name, or null when the instruction is not a call of <c>$0005</c> or page zero does not have CP/M's jump there.
    /// </returns>
    public static string? Call(ushort address, byte function, Func<ushort, byte> read)
    {
        if (Z80CallStack.CallLength(read(address)) != 3
            || read((ushort)(address + 1)) != Entry
            || read((ushort)(address + 2)) != 0
            || read(Entry) != JumpOpcode)
        {
            return null;
        }

        return Name(function) is { } name ? $"BDOS {function}, {name}" : $"BDOS {function}";
    }
}
