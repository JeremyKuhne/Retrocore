// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;

namespace Retrocore.Media.Trs80;

/// <summary>
///  A TRS-80 DOS load module, a <c>/CMD</c> file: the program's bytes in records that the DOS's loader puts in memory,
///  then the address it starts the program at.
/// </summary>
/// <remarks>
///  <para>
///   Each record is a type byte, a length byte and that many bytes. Type 1 loads bytes: its length counts the two
///   bytes of the address it loads them at, low byte first, then the bytes, so 3 to 255 here (the loaders read 0 to 2
///   as 256 to 258, which the writer does not use). Type 2 ends the module: its length is 2, the start address. Type 5
///   names the module, which the loaders skip. The SDK's tests run a module under LDOS 5.1.3 on the Model III, and
///   TRSDOS 6 and LS-DOS 6.3 on the Model 4 and 4P.
///  </para>
/// </remarks>
public static class LoadModule
{
    /// <summary>
    ///  The type of a record of bytes to load.
    /// </summary>
    public const byte LoadRecord = 0x01;

    /// <summary>
    ///  The type of the record that ends the module with its start address.
    /// </summary>
    public const byte TransferRecord = 0x02;

    /// <summary>
    ///  The type of the record that names the module.
    /// </summary>
    public const byte NameRecord = 0x05;

    /// <summary>
    ///  The most bytes a load record of the writer's carries: its length byte counts its address too, and stays below
    ///  256.
    /// </summary>
    public const int RecordBytes = 253;

    /// <summary>
    ///  Writes a load module that loads the bytes at an address and starts at its entry.
    /// </summary>
    /// <param name="address">The address the first byte loads at.</param>
    /// <param name="bytes">The bytes, at least one, which must end at or below <c>$FFFF</c>.</param>
    /// <param name="entry">The address the DOS starts the program at.</param>
    /// <param name="name">The module's name, 1 to 255 ASCII characters, or null for none.</param>
    /// <returns>The file's bytes.</returns>
    /// <exception cref="ArgumentException">
    ///  The bytes are empty or run past <c>$FFFF</c>, or the name is not one.
    /// </exception>
    /// <exception cref="ArgumentOutOfRangeException">The address or the entry is not a 16-bit address.</exception>
    public static byte[] Write(int address, ReadOnlySpan<byte> bytes, int entry, string? name = null)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(address);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(address, 0xFFFF);
        ArgumentOutOfRangeException.ThrowIfNegative(entry);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(entry, 0xFFFF);
        if (bytes.IsEmpty || address + bytes.Length > 0x10000)
        {
            throw new ArgumentException("A load module loads 1 to 65,536 bytes, ending at or below $FFFF.", nameof(bytes));
        }

        List<byte> module = [];
        if (name is not null)
        {
            if (name.Length is 0 or > 255 || !Ascii.IsValid(name))
            {
                throw new ArgumentException("A load module's name is 1 to 255 ASCII characters.", nameof(name));
            }

            module.Add(NameRecord);
            module.Add((byte)name.Length);
            module.AddRange(Encoding.ASCII.GetBytes(name));
        }

        module.AddRange(Write([(address, bytes.ToArray())], entry));
        return [.. module];
    }

    /// <summary>
    ///  Writes a load module of several blocks.
    /// </summary>
    /// <param name="blocks">The bytes that load, and where.</param>
    /// <param name="entry">Where the program starts.</param>
    /// <returns>The file's bytes.</returns>
    internal static byte[] Write(IReadOnlyList<(int Address, byte[] Bytes)> blocks, int entry)
    {
        List<byte> module = [];
        foreach ((int address, byte[] bytes) in blocks)
        {
            for (int offset = 0; offset < bytes.Length; offset += RecordBytes)
            {
                ReadOnlySpan<byte> chunk = bytes.AsSpan(offset, Math.Min(RecordBytes, bytes.Length - offset));
                int at = (address + offset) & 0xFFFF;
                module.Add(LoadRecord);
                module.Add((byte)(chunk.Length + 2));
                module.Add((byte)at);
                module.Add((byte)(at >> 8));
                module.AddRange(chunk);
            }
        }

        module.AddRange([TransferRecord, 2, (byte)entry, (byte)(entry >> 8)]);
        return [.. module];
    }

    /// <summary>
    ///  Tells whether a load module has more than what loads and its start address, such as a name or a comment.
    /// </summary>
    /// <param name="module">The file's bytes.</param>
    /// <returns>Whether it does.</returns>
    public static bool HasOthers(ReadOnlySpan<byte> module)
    {
        while (module.Length >= 2)
        {
            int length = module[1];
            if (module[0] == TransferRecord)
            {
                return module[Math.Min(2 + length, module.Length)..].ContainsAnyExcept((byte)0);
            }

            if (module[0] != LoadRecord) { return true; }
            if (length <= 2) { length += 256; }
            module = module[Math.Min(2 + length, module.Length)..];
        }

        return false;
    }

    /// <summary>
    ///  Reads a load module as its loader does: the bytes of its load records, each at its address, and the start
    ///  address of its transfer record. Other records are skipped.
    /// </summary>
    /// <param name="module">The file's bytes; anything after the transfer record is ignored.</param>
    /// <returns>The blocks it loads, in order, and its start address.</returns>
    /// <exception cref="InvalidDataException">
    ///  A record runs past the file's end, or the file has no transfer record.
    /// </exception>
    public static (List<(int Address, byte[] Bytes)> Blocks, int Entry) Read(ReadOnlySpan<byte> module)
    {
        (List<(int Address, int Offset, int Length)> records, int entry) = Records(module);
        List<(int Address, byte[] Bytes)> blocks = [];
        foreach ((int address, int offset, int length) in records)
        {
            blocks.Add((address, module.Slice(offset, length).ToArray()));
        }

        return (blocks, entry);
    }

    /// <summary>
    ///  Finds the bytes that a load module loads, as <see cref="Read"/> does.
    /// </summary>
    /// <param name="module">The file's bytes; anything after the transfer record is ignored.</param>
    /// <returns>Each block's address, and where it is in the file, in order, and the module's start address.</returns>
    /// <exception cref="InvalidDataException">
    ///  A record runs past the file's end, or the file has no transfer record.
    /// </exception>
    public static (List<(int Address, int Offset, int Length)> Blocks, int Entry) Records(ReadOnlySpan<byte> module)
    {
        List<(int Address, int Offset, int Length)> blocks = [];
        int offset = 0;
        while (offset + 2 <= module.Length)
        {
            byte type = module[offset];
            int length = module[offset + 1];
            if (type == LoadRecord && length <= 2) { length += 256; }
            if (offset + 2 + length > module.Length)
            {
                throw new InvalidDataException($"The load module's record at {offset} runs past its end.");
            }

            ReadOnlySpan<byte> body = module.Slice(offset + 2, length);
            switch (type)
            {
                case LoadRecord:
                    blocks.Add((body[0] | (body[1] << 8), offset + 4, length - 2));
                    break;
                case TransferRecord when length >= 2:
                    return (blocks, body[0] | (body[1] << 8));
            }

            offset += 2 + length;
        }

        throw new InvalidDataException("The load module has no transfer record.");
    }
}
