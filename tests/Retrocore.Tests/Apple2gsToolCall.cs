// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Machines.Apple2gs;

namespace Retrocore.Tests;

/// <summary>
///  What a call of the Apple IIgs's Toolbox gave.
/// </summary>
/// <param name="Error">A after the call, which is 0 or the error.</param>
/// <param name="Carry">The carry, which is set for an error.</param>
/// <param name="Results">The words of the result, the low word of a long first.</param>
/// <param name="BytesLeft">The bytes that the call left on the stack.</param>
internal readonly record struct Apple2gsToolCall(ushort Error, bool Carry, ushort[] Results, int BytesLeft)
{
    // The place of the program's results in bank $00.
    private const int Outcome = 0x2F80;

    // The top of the stack for the call. A window with a title takes more than the 512 bytes that a reset leaves.
    private const int Stack = 0x1FFF;

    /// <summary>
    ///  Gets the result as one word.
    /// </summary>
    public ushort Word => Results[0];

    /// <summary>
    ///  Gets the result as one long.
    /// </summary>
    public uint Long => Results[0] | ((uint)Results[1] << 16);

    /// <summary>
    ///  Calls a function through the Toolbox's dispatcher, in native mode with 16-bit registers.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="toolSet">The tool set's number.</param>
    /// <param name="function">The function's number.</param>
    /// <param name="resultWords">The words of the result.</param>
    /// <param name="arguments">The arguments, as the program pushes them.</param>
    /// <returns>What the call gave, or <see langword="null"/> when it does not come back.</returns>
    public static Apple2gsToolCall? Try(
        Apple2gsMachine machine,
        byte toolSet,
        byte function,
        int resultWords,
        params ReadOnlySpan<ushort> arguments)
    {
        List<byte> program = [0x18, 0xFB, 0xC2, 0x30, 0xA9, Stack & 0xFF, Stack >> 8, 0x1B, 0xA9, 0x00, 0x00];
        for (int i = 0; i < resultWords; i++) { program.AddRange([0xF4, 0x00, 0x00]); }
        foreach (ushort argument in arguments) { program.AddRange([0xF4, (byte)argument, (byte)(argument >> 8)]); }

        // The error, the flags and the results go to memory, and then the stack's place.
        program.AddRange([0xA2, toolSet, function, 0x22, 0x00, 0x00, 0xE1]);
        program.AddRange([0x08, 0xC2, 0x30, 0x8F, Outcome & 0xFF, Outcome >> 8, 0]);
        program.AddRange([0xE2, 0x20, 0x68, 0x8F, (Outcome + 2) & 0xFF, Outcome >> 8, 0, 0xC2, 0x20]);
        for (int i = 0; i < resultWords; i++)
        {
            program.AddRange([0x68, 0x8F, (byte)(Outcome + 6 + i * 2), Outcome >> 8, 0]);
        }

        program.AddRange([0x3B, 0x8F, (Outcome + 4) & 0xFF, Outcome >> 8, 0]);
        program.AddRange([0xA9, 0xFF, 0x01, 0x1B, 0xF4, 0x00, 0x00, 0xAB, 0xAB, 0xF4, 0x00, 0x00, 0x2B, 0x38, 0xFB]);
        if (!Apple2gsSlotFirmwareTests.TryRun(machine, [.. program], instructions: 20_000_000)) { return null; }

        byte[] bytes = Bytes(machine, Outcome, 6 + resultWords * 2);
        ushort[] results = new ushort[resultWords];
        for (int i = 0; i < resultWords; i++) { results[i] = Word(bytes, 6 + i * 2); }
        return new(Word(bytes, 0), (bytes[2] & 1) != 0, results, Stack - Word(bytes, 4));

        static ushort Word(byte[] bytes, int at) => BinaryPrimitives.ReadUInt16LittleEndian(bytes.AsSpan(at));
    }

    /// <summary>
    ///  Reads bytes of a machine's memory.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="address">The address of the first byte.</param>
    /// <param name="count">The count of bytes.</param>
    /// <returns>The bytes.</returns>
    public static byte[] Bytes(Apple2gsMachine machine, uint address, int count)
    {
        byte[] bytes = new byte[count];
        for (int i = 0; i < count; i++) { bytes[i] = machine.Bus.Peek(address + (uint)i); }
        return bytes;
    }
}
