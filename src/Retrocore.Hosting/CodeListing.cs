// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information
using System.Buffers.Binary;
using System.Globalization;
using Retrocore.Assembler;
using Retrocore.Isa;
using Retrocore.Media;
using Retrocore.Media.Trs80;
using Touki.Text;

namespace Retrocore.Hosting;

/// <summary>
///  Shows a file as the instructions of its machine's processor, where the file's own form says that its bytes load.
/// </summary>
/// <remarks>
///  <para>
///   Each block of bytes is read from its start, one instruction after another. Data among them reads as instructions
///   too, and those after it can start a byte or two off; bytes that are no documented instruction are <c>.byte</c>.
///  </para>
/// </remarks>
internal static class CodeListing
{
    // The address that a CP/M program loads at.
    private const int TransientArea = 0x0100;

    // The one that a ProDOS system program loads at, whatever its auxiliary type.
    private const int SystemProgram = 0x2000;

    private const string Motorola = "68000";

    // ProDOS's own type and SOS's, an interpreter among them. One disk can start both, and hold both's files.
    private const int ProDosSystemFile = 0xFF;
    private const int SosSystemFile = 0x0C;

    // How many of an instruction's bytes are shown in their column, which the longest of the processors' fit in, and the
    // 68000's.
    private const int BytesShown = 5;
    private const int WideBytesShown = 10;

    /// <summary>
    ///  Shows a file's instructions.
    /// </summary>
    /// <param name="fileSystem">The file system's name, as its volume gives it.</param>
    /// <param name="file">The file.</param>
    /// <param name="contents">Its contents, as its volume reads them.</param>
    /// <returns>The preview, which names the processor.</returns>
    /// <exception cref="NotSupportedException">The file system says nothing of the processor.</exception>
    internal static FilePreview Of(string fileSystem, MediaFile file, byte[] contents)
    {
        (InstructionSet set, string name) = Processor(fileSystem, file);
        (List<(int Address, ReadOnlyMemory<byte> Bytes)> blocks, int? entry) = Blocks(fileSystem, file, contents);

        // The 68000 has a longer address, and its instructions are words.
        bool isWide = name == Motorola;
        int last = isWide ? 0xFF_FFFF : 0xFFFF;
        string digits = isWide ? "X6" : "X4";
        int shown = isWide ? WideBytesShown : BytesShown;
        using ValueStringBuilder text = new(stackalloc char[256]);
        Span<char> written = stackalloc char[Disassembler.InstructionTextBufferSize];
        foreach ((int address, ReadOnlyMemory<byte> block) in Joined(blocks))
        {
            if (text.Length != 0) { text.Append('\n'); }
            ReadOnlySpan<byte> bytes = block.Span;
            for (int at = 0; at < bytes.Length;)
            {
                int here = (address + at) & last;
                bool decodes = Disassembler.TryDecode(bytes[at..], (uint)here, set, out DisassembledInstruction instruction)
                    && !instruction.IsUndocumented;

                // The one that the program starts at is not in the middle of another.
                decodes = decodes && !(here < entry && here + instruction.Size > entry);
                int unit = isWide && at + 2 <= bytes.Length ? 2 : 1;
                int size = decodes ? instruction.Size : unit;
                if (here == entry) { text.Append("; Starts here\n"); }
                text.Append(here.ToString(digits, CultureInfo.InvariantCulture));
                text.Append(' ');
                for (int index = 0; index < shown; index++)
                {
                    text.Append(index < size ? $" {bytes[at + index]:X2}" : "   ");
                }

                text.Append("  ");
                if (decodes && instruction.TryFormat(written, out int length))
                {
                    text.Append(written[..length]);
                }
                else if (size == 2)
                {
                    text.Append($".word ${BinaryPrimitives.ReadUInt16BigEndian(bytes[at..]):X4}");
                }
                else
                {
                    text.Append($".byte ${bytes[at]:X2}");
                }

                text.Append('\n');
                at += size;
            }
        }

        return new(FilePreviewKind.Code, text.ToString(), name);
    }

    private static (InstructionSet Set, string Name) Processor(string fileSystem, MediaFile file)
    {
        // A disk of both systems does not say which its binary files are for, so they go by the one the volume is named for.
        (string set, string name) = fileSystem switch
        {
            "ProDOS" or "SOS" when file.TypeCode == ProDosSystemFile => ("Rockwell65C02", "65C02"),
            "ProDOS" when file.TypeCode != SosSystemFile => ("Rockwell65C02", "65C02"),
            "ProDOS" or "DOS 3.2" or "DOS 3.3" or "SOS" or "Acorn DFS" => ("Mos6502", "6502"),
            _ when FilePreview.IsRsDos(fileSystem) => ("M6809", "6809"),
            "TRS-80 Level I tape" => ("Z80", "Z80"),
            "FAT12" or "FAT16" => ("M68000", Motorola),
            "CP/M (Altair)" or "CP/M (8-inch)" => ("I8080", "8080"),
            _ when FilePreview.IsModel100(fileSystem) => ("I8085", "8085"),
            _ when FilePreview.IsCommodore(fileSystem) || FilePreview.IsAtari(fileSystem) => ("Mos6502", "6502"),
            _ when FilePreview.IsCpm(fileSystem) => ("Z80", "Z80"),
            _ when TextConversion.FamilyOf(fileSystem) is TextFamily.Ldos or TextFamily.Trsdos6 or TextFamily.Adam => ("Z80", "Z80"),
            _ when FilePreview.IsTi99(fileSystem) => ("TMS9900", "TMS 9900"),
            "" => throw new NotSupportedException("Only the files on a disk image are shown as instructions."),
            _ => throw new NotSupportedException($"Retrocore does not show {fileSystem} files as instructions.")
        };

        return (CpuCatalog.Get(set), name);
    }

    // The bytes that the file loads, each block with its address, and where the program starts when the file says so.
    private static (List<(int Address, ReadOnlyMemory<byte> Bytes)> Blocks, int? Entry) Blocks(
        string fileSystem,
        MediaFile file,
        byte[] contents)
    {
        if (FilePreview.IsRsDos(fileSystem) && MachineLanguage(contents) is { } program)
        {
            return program;
        }

        if (TextConversion.FamilyOf(fileSystem) is TextFamily.Ldos or TextFamily.Trsdos6)
        {
            try
            {
                (List<(int Address, byte[] Bytes)> loaded, int start) = LoadModule.Read(contents);
                if (loaded.Count != 0)
                {
                    return ([.. loaded.Select(block => (block.Address, (ReadOnlyMemory<byte>)block.Bytes))], start);
                }
            }
            catch (InvalidDataException)
            {
                // Not a program: its bytes from 0.
            }
        }

        if (TextConversion.FamilyOf(fileSystem) == TextFamily.Gemdos && StProgram.IsProgram(contents))
        {
            try
            {
                // Its code, before GEMDOS adds where it is to its addresses.
                int code = (int)new StProgram(contents).TextLength;
                return ([(0, contents.AsMemory(StProgram.HeaderLength, code))], 0);
            }
            catch (InvalidDataException)
            {
                // Cut short, or data that starts as a program does: its bytes from 0.
            }
        }

        if (FilePreview.IsAtari(fileSystem) && Segments(contents) is { } segments)
        {
            return segments;
        }

        // SmartBASIC's BSAVE puts a header with the address before the bytes.
        if (FilePreview.IsAdam(fileSystem) && file.Address is { } loads && contents.Length > FilePreview.AdamHeader)
        {
            return ([((int)loads, contents.AsMemory(FilePreview.AdamHeader))], (int)loads);
        }

        // The Editor/Assembler's programs have their address in a header too, and start at their first byte.
        if (FilePreview.IsTi99(fileSystem) && file.Address is { } header && contents.Length > FilePreview.Ti99Header)
        {
            return ([((int)header, contents.AsMemory(FilePreview.Ti99Header))], (int)header);
        }

        // A .CO file has where its bytes load, how many they are and where they start before them.
        if (FilePreview.IsModel100(fileSystem)
            && file.Name.EndsWith(".CO", StringComparison.OrdinalIgnoreCase)
            && contents.Length > 6
            && BinaryPrimitives.ReadUInt16LittleEndian(contents.AsSpan(2)) is var length
            && length <= contents.Length - 6)
        {
            return ([(BinaryPrimitives.ReadUInt16LittleEndian(contents), contents.AsMemory(6, length))], BinaryPrimitives.ReadUInt16LittleEndian(contents.AsSpan(4)));
        }

        if (FilePreview.IsCpm(fileSystem) && file.Type.Equals("COM", StringComparison.OrdinalIgnoreCase))
        {
            return ([(TransientArea, contents)], TransientArea);
        }

        if (fileSystem is "ProDOS" or "SOS" && file.TypeCode == ProDosSystemFile)
        {
            return ([(SystemProgram, contents)], SystemProgram);
        }

        if (fileSystem is "ProDOS" or "SOS" && file.TypeCode == SosSystemFile)
        {
            try
            {
                SosInterpreterFile interpreter = SosInterpreterFile.Read(contents);
                return ([(interpreter.LoadAddress, interpreter.Code)], interpreter.LoadAddress);
            }
            catch (InvalidDataException)
            {
                // Another system file, such as SOS.DRIVER.
            }
        }

        // A Commodore program's first two bytes are its address.
        int skipped = FilePreview.IsCommodore(fileSystem) && file.Type == "PRG" ? Math.Min(2, contents.Length) : 0;
        int first = (int)(FilePreview.FirstAddress(fileSystem, file) + skipped) & 0xFFFF;
        return ([(first, contents.AsMemory(skipped))], (int?)file.ExecutionAddress & 0xFFFF);
    }

    // A block that goes on from the one before it is joined to it, as a file's records can end inside an instruction.
    private static List<(int Address, ReadOnlyMemory<byte> Bytes)> Joined(List<(int Address, ReadOnlyMemory<byte> Bytes)> blocks)
    {
        List<(int Address, List<byte> Bytes)> joined = [];
        foreach ((int address, ReadOnlyMemory<byte> bytes) in blocks)
        {
            if (joined is [.., { } last] && last.Address + last.Bytes.Count == address)
            {
                last.Bytes.AddRange(bytes.Span);
            }
            else
            {
                joined.Add((address, [.. bytes.Span]));
            }
        }

        return [.. joined.Select(block => (block.Address, (ReadOnlyMemory<byte>)block.Bytes.ToArray()))];
    }

    // The blocks that LOADM loads, or null for a file that has not its form.
    private static (List<(int Address, ReadOnlyMemory<byte> Bytes)> Blocks, int? Entry)? MachineLanguage(byte[] contents)
    {
        const int Header = 5;
        List<(int Address, ReadOnlyMemory<byte> Bytes)> blocks = [];
        for (int at = 0; at + Header <= contents.Length;)
        {
            int length = BinaryPrimitives.ReadUInt16BigEndian(contents.AsSpan(at + 1));
            int address = BinaryPrimitives.ReadUInt16BigEndian(contents.AsSpan(at + 3));
            if (contents[at] == 0xFF) { return blocks.Count == 0 ? null : (blocks, address); }
            if (contents[at] != 0 || at + Header + length > contents.Length) { return null; }
            blocks.Add((address, contents.AsMemory(at + Header, length)));
            at += Header + length;
        }

        return null;
    }

    // The parts of an Atari's binary file, each after the addresses of its first byte and its last, with $FFFF before the
    // first and before any other. The one for $02E0 says where DOS starts the program.
    private static (List<(int Address, ReadOnlyMemory<byte> Bytes)> Blocks, int? Entry)? Segments(byte[] contents)
    {
        const int Mark = 0xFFFF;
        const int RunAddress = 0x02E0;
        if (contents.Length < 6 || Word(0) != Mark) { return null; }
        List<(int, ReadOnlyMemory<byte>)> blocks = [];
        int? entry = null;
        int offset = 0;
        while (offset + 4 <= contents.Length)
        {
            if (Word(offset) == Mark)
            {
                offset += 2;
                continue;
            }

            int first = Word(offset);
            int length = Word(offset + 2) - first + 1;
            offset += 4;
            if (length <= 0) { return null; }
            ReadOnlyMemory<byte> bytes = contents.AsMemory(offset, Math.Min(length, contents.Length - offset));
            if (first == RunAddress && bytes.Length >= 2)
            {
                entry = Word(offset);
            }
            else if (!bytes.IsEmpty)
            {
                blocks.Add((first, bytes));
            }

            offset += length;
        }

        return blocks.Count == 0 ? null : (blocks, entry);

        int Word(int at) => BinaryPrimitives.ReadUInt16LittleEndian(contents.AsSpan(at));
    }
}
