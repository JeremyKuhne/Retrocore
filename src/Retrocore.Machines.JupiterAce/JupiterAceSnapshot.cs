// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Cpu.Z80;

namespace Retrocore.Machines.JupiterAce;

/// <summary>
///  A Jupiter Ace's <c>.ace</c> file: its memory and the Z80's registers at one moment.
/// </summary>
/// <remarks>
///  <para>
///   The file is the memory from <c>$2000</c>, to <c>$3FFF</c> or <c>$7FFF</c>. <c>$ED</c> starts a run, its count and
///   its byte after it, and a count of 0 ends the file. The board has the screen, the characters and the dictionary's
///   1K more than once, and the file only at <c>$2400</c>, <c>$2C00</c> and <c>$3C00</c>. In the free places are the
///   end of the RAM, at <c>$2080</c>, and the registers, from <c>$2100</c>, each in four bytes.
///  </para>
///  <para>
///   No description of the format was found. This is what the 195 files of the TOSEC collection show: nearly all have
///   the constants of the ROM's inner interpreter in <c>IX</c> and <c>IY</c>, the loop in which the ROM waits for a
///   line, at <c>$059B</c>, in <c>PC</c> and the address of its variable <c>STATIN</c>, which it then looks at, in
///   <c>HL</c>.
///  </para>
/// </remarks>
public sealed class JupiterAceSnapshot
{
    private const byte Run = 0xED;
    private const int Start = JupiterAceBus.SharedStart;
    private const int SmallSize = 0x2000;
    private const int LargeSize = 0x6000;

    private const int RamEndOffset = 0x80;
    private const int RegistersOffset = 0x100;
    private const int ScreenOffset = 0x400;
    private const int CharactersOffset = 0xC00;
    private const int RamOffset = 0x1C00;
    private const int PackOffset = JupiterAceBus.PackStart - Start;

    private readonly byte[] _memory;

    private JupiterAceSnapshot(byte[] memory) => _memory = memory;

    /// <summary>
    ///  Gets the RAM pack that the machine had, 0, 16, 32 or 48 KB.
    /// </summary>
    public int PackKilobytes
    {
        get
        {
            // The end is 0 for a RAM up to $FFFF, or where the file doesn't say.
            int end = Word(RamEndOffset) is var word && word == 0 ? 0x10000 : word;
            return Math.Clamp((end - JupiterAceBus.PackStart + 0x3FFF) / 0x4000, 0, 3) * 16;
        }
    }

    /// <summary>
    ///  Gets the Z80's registers.
    /// </summary>
    public Z80Registers Registers => new()
    {
        AF = Register(0),
        BC = Register(1),
        DE = Register(2),
        HL = Register(3),
        IX = Register(4),
        IY = Register(5),
        SP = Register(6),
        PC = Register(7),
        AlternateAF = Register(8),
        AlternateBC = Register(9),
        AlternateDE = Register(10),
        AlternateHL = Register(11),
        InterruptMode = (byte)Math.Min(Register(12) & 0xFF, 2),
        Iff1 = (Register(13) & 0xFF) != 0,
        Iff2 = (Register(14) & 0xFF) != 0,
        I = (byte)Register(15),
        R = (byte)Register(16)
    };

    /// <summary>
    ///  Reads a file.
    /// </summary>
    /// <param name="file">The file.</param>
    /// <returns>The snapshot.</returns>
    /// <exception cref="InvalidDataException">The file isn't one, or is damaged.</exception>
    public static JupiterAceSnapshot Read(ReadOnlySpan<byte> file)
    {
        List<byte> memory = [];
        while (true)
        {
            if (file.IsEmpty || (file[0] == Run && file.Length < 2)) { throw Damaged(); }
            if (file[0] != Run)
            {
                memory.Add(file[0]);
                file = file[1..];
            }
            else if (file[1] == 0)
            {
                break;
            }
            else
            {
                if (file.Length < 3) { throw Damaged(); }
                memory.AddRange(Enumerable.Repeat(file[2], file[1]));
                file = file[3..];
            }

            // Some files have a byte too many.
            if (memory.Count > LargeSize + 1) { throw Damaged(); }
        }

        return memory.Count is SmallSize or LargeSize or LargeSize + 1 ? new([.. memory]) : throw Damaged();

        static InvalidDataException Damaged() => new("The file isn't a Jupiter Ace's saved memory, or it is damaged.");
    }

    /// <summary>
    ///  Puts the memory in a machine. A pack's RAM that the file hasn't stays as it is.
    /// </summary>
    /// <param name="bus">The machine's memory.</param>
    internal void CopyTo(JupiterAceBus bus)
    {
        const int Size = JupiterAceVideo.RamSize;
        _memory.AsSpan(ScreenOffset, Size).CopyTo(bus.Video.ScreenMemory);
        _memory.AsSpan(CharactersOffset, Size).CopyTo(bus.Video.CharacterMemory);
        _memory.AsSpan(RamOffset, Size).CopyTo(bus.Ram);
        ReadOnlySpan<byte> pack = _memory.AsSpan(PackOffset);
        pack[..Math.Min(pack.Length, bus.RamPack.Length)].CopyTo(bus.RamPack);
    }

    private ushort Word(int offset) => BinaryPrimitives.ReadUInt16LittleEndian(_memory.AsSpan(offset));

    private ushort Register(int index) => Word(RegistersOffset + (index * 4));
}
