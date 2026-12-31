// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Globalization;
using System.Text;
using Retrocore.Media;
using Touki.Text;

namespace Retrocore.Machines.Sol;

/// <summary>
///  Parsers for Sol-20 text tape formats (<c>.ENT</c> SOLOS <c>ENTR</c> scripts and <c>.SVT</c> Solace Virtual Tape
///  format 1) and phase-continuous CUTS <see cref="LevelTape"/> synthesis matching <see cref="SolCassette"/> and
///  <c>SolosTape.asm</c> (<em>SOLOS/CUTER User's Manual</em>, 1977; <em>Sol Systems Manual</em>, 730000, 4th printing,
///  Feb 1978, §8.5.5 &amp; §IX).
/// </summary>
public static class SolTextTape
{
    /// <summary>
    ///  Sample rate of synthesized CUTS tapes: exactly two samples per 4,800 Hz modulator sub-slot.
    /// </summary>
    public const int CutsSampleRate = 9_600;

    private const int HeaderLength = 16;
    private const int LeaderNullBytes = 50;
    private const int MaxRunLength = 256;
    private const byte CpmEof = 0x1A;

    // SolosTape.asm ReadBlock delays b=3 (~2.89 s at 2.045 MHz) before calling ReadHeader.
    // Emit 3.4 s mark carrier before the first block, 3.2 s between blocks, and 0.5 s trailing mark.
    private const int PreFirstBlockSamples = 32_640;
    private const int InterBlockSamples = 30_720;
    private const int TrailingSamples = 4_800;

    /// <summary>
    ///  Parses a SOLOS <c>.ENT</c> text tape into one or more executable <see cref="SolTapeBlock"/> entries.
    /// </summary>
    /// <param name="bytes">The raw ASCII/Latin-1 bytes of the <c>.ENT</c> file.</param>
    /// <param name="defaultName">Optional base filename used to derive the 5-character SOLOS header name.</param>
    /// <returns>The parsed tape blocks.</returns>
    /// <exception cref="InvalidDataException">The text is invalid; the message names the 1-based line.</exception>
    public static IReadOnlyList<SolTapeBlock> ParseEnt(ReadOnlySpan<byte> bytes, string? defaultName = null)
    {
        bytes = TrimCpmEof(bytes);
        List<string> lines = SplitLines(bytes);

        bool started = false;
        bool terminated = false;
        ushort openingAddress = 0;
        int currentAddress = 0;
        int minAddress = int.MaxValue;
        int maxAddress = -1;
        bool hasData = false;
        byte[] memory = new byte[0x10000];
        int lastNonBlankLine = 1;

        for (int index = 0; index < lines.Count; index++)
        {
            int lineNumber = index + 1;
            string rawLine = lines[index];
            string trimmed = rawLine.Trim();
            if (trimmed.Length == 0)
            {
                continue;
            }

            lastNonBlankLine = lineNumber;

            if (terminated)
            {
                throw new InvalidDataException($"Line {lineNumber}: Unexpected content after '/'.");
            }

            if (!started)
            {
                (openingAddress, terminated) = ParseEntOpeningLine(trimmed, lineNumber);
                currentAddress = openingAddress;
                started = true;
                continue;
            }

            if (trimmed[0] == ':')
            {
                trimmed = trimmed[1..].TrimStart();
                if (trimmed.Length == 0)
                {
                    continue;
                }
            }

            int pos = 0;
            while (pos < trimmed.Length)
            {
                while (pos < trimmed.Length && char.IsWhiteSpace(trimmed[pos]))
                {
                    pos++;
                }

                if (pos >= trimmed.Length)
                {
                    break;
                }

                int tokenStart = pos;
                while (pos < trimmed.Length && !char.IsWhiteSpace(trimmed[pos]))
                {
                    pos++;
                }

                string token = trimmed[tokenStart..pos];
                if (token[0] == '/')
                {
                    EnsureNoTrailingAfterSlash(token, 0, trimmed, pos, lineNumber);
                    terminated = true;
                    break;
                }

                int colonIndex = token.IndexOf(':');
                if (colonIndex >= 0)
                {
                    string addressText = token[..colonIndex];
                    currentAddress = ParseHexU16(addressText, lineNumber, "address");

                    string rest = token[(colonIndex + 1)..];
                    if (rest.Length == 0)
                    {
                        continue;
                    }

                    if (rest[0] == '/')
                    {
                        EnsureNoTrailingAfterSlash(rest, 0, trimmed, pos, lineNumber);
                        terminated = true;
                        break;
                    }

                    bool restEndsSlash = CheckTrailingSlash(rest, trimmed, pos, lineNumber, out string restByte);
                    WriteEntByte(restByte, lineNumber, ref currentAddress, memory, ref minAddress, ref maxAddress);
                    hasData = true;
                    if (restEndsSlash)
                    {
                        terminated = true;
                        break;
                    }

                    continue;
                }

                bool endsSlash = CheckTrailingSlash(token, trimmed, pos, lineNumber, out string byteToken);
                WriteEntByte(byteToken, lineNumber, ref currentAddress, memory, ref minAddress, ref maxAddress);
                hasData = true;
                if (endsSlash)
                {
                    terminated = true;
                    break;
                }
            }
        }

        if (!started)
        {
            throw new InvalidDataException("Line 1: Empty .ENT tape; expected EN, ENT, ENTR, or ENTER command.");
        }

        if (!hasData)
        {
            throw new InvalidDataException($"Line {lastNonBlankLine}: .ENT tape contains no data bytes.");
        }

        string name = SanitizeEntName(defaultName);
        int span = maxAddress - minAddress + 1;
        if (span > ushort.MaxValue)
        {
            throw new InvalidDataException(
                $"Line {lastNonBlankLine}: .ENT address span {span} bytes (${minAddress:X4}..${maxAddress:X4}) exceeds the 65,535-byte SOLOS tape block limit.");
        }

        byte[] payload = memory.AsSpan(minAddress, span).ToArray();
        return [new SolTapeBlock(name, 0x00, (ushort)minAddress, openingAddress, payload, baudRate: 1200)];
    }

    /// <summary>
    ///  Parses an <c>.SVT</c> (Solace Virtual Tape Format 1) text tape into <see cref="SolTapeBlock"/> entries.
    /// </summary>
    /// <remarks>
    ///  Supports <c>L</c> labels, <c>S</c> silence and <c>C</c> carrier timing records (both in tenths of a second),
    ///  <c>B 1200</c>/<c>B 300</c> baud selection (including between <c>H</c> and <c>D</c>), <c>H</c> headers
    ///  (including <c>\XX</c> hex-escaped bytes), and clean hexadecimal <c>D</c> data records with SOLOS run
    ///  checksums. <c>MM</c> carrier markers and per-byte error flags in <c>D</c> records are rejected as unsupported.
    /// </remarks>
    /// <param name="bytes">The raw ASCII/Latin-1 bytes of the <c>.SVT</c> file.</param>
    /// <returns>The parsed tape blocks.</returns>
    /// <exception cref="InvalidDataException">The text is invalid; the message names the 1-based line.</exception>
    public static IReadOnlyList<SolTapeBlock> ParseSvt(ReadOnlySpan<byte> bytes)
    {
        bytes = TrimCpmEof(bytes);
        List<string> lines = SplitLines(bytes);
        if (lines.Count == 0 || !lines[0].StartsWith("SVT1:", StringComparison.Ordinal))
        {
            throw new InvalidDataException("Line 1: Expected 'SVT1:' header.");
        }

        List<SolTapeBlock> blocks = [];
        int baudRate = 1200;
        int? pendingSilenceTenths = null;
        int? pendingCarrierTenths = null;

        bool hasActiveBlock = false;
        string currentName = string.Empty;
        byte currentType = 0;
        ushort currentSize = 0;
        ushort currentLoad = 0;
        ushort currentStart = 0;
        int currentBaudRate = 1200;
        int currentDataBaudRate = 1200;
        bool pendingBaudChangeAfterData = false;
        int? currentLeadingSilenceTenths = null;
        int? currentLeadingCarrierTenths = null;
        List<byte> currentRawData = [];
        List<int> currentRawDataLines = [];

        for (int index = 1; index < lines.Count; index++)
        {
            int lineNumber = index + 1;
            string trimmed = lines[index].Trim();
            if (trimmed.Length == 0)
            {
                continue;
            }

            (string tag, string rest) = SplitFirstToken(trimmed);
            switch (tag)
            {
                case "L":
                    break;

                case "S":
                {
                    int silence = ParseNonNegativeInt(rest, lineNumber, "silence duration 'S'");
                    pendingSilenceTenths = AddSaturating(pendingSilenceTenths ?? 0, silence);
                    break;
                }

                case "C":
                {
                    int carrier = ParseNonNegativeInt(rest, lineNumber, "carrier duration 'C'");
                    pendingCarrierTenths = AddSaturating(pendingCarrierTenths ?? 0, carrier);
                    break;
                }

                case "B":
                    if (rest is "1200")
                    {
                        baudRate = 1200;
                    }
                    else if (rest is "300")
                    {
                        baudRate = 300;
                    }
                    else
                    {
                        throw new InvalidDataException(
                            $"Line {lineNumber}: Invalid SVT baud rate '{rest}'; expected 1200 or 300.");
                    }

                    if (hasActiveBlock)
                    {
                        if (currentRawData.Count == 0)
                        {
                            currentDataBaudRate = baudRate;
                        }
                        else
                        {
                            pendingBaudChangeAfterData = true;
                        }
                    }

                    break;

                case "H":
                    if (hasActiveBlock)
                    {
                        FinalizeSvtBlock(
                            blocks,
                            currentName,
                            currentType,
                            currentSize,
                            currentLoad,
                            currentStart,
                            currentRawData,
                            currentRawDataLines,
                            currentBaudRate,
                            currentDataBaudRate,
                            currentLeadingSilenceTenths,
                            currentLeadingCarrierTenths,
                            trailingSilenceTenths: null,
                            trailingCarrierTenths: null,
                            lineNumber);
                    }

                    string[] fields = rest.Split(separator: (char[]?)null, StringSplitOptions.RemoveEmptyEntries);
                    if (fields.Length != 5)
                    {
                        throw new InvalidDataException(
                            $"Line {lineNumber}: Header 'H' requires 5 fields, found {fields.Length}.");
                    }

                    currentName = DecodeSvtName(fields[0], lineNumber);
                    currentType = ParseHexByte(fields[1], lineNumber, "header type");
                    currentSize = ParseHexU16(fields[2], lineNumber, "header size");
                    currentLoad = ParseHexU16(fields[3], lineNumber, "header load address");
                    currentStart = ParseHexU16(fields[4], lineNumber, "header start address");
                    currentBaudRate = baudRate;
                    currentDataBaudRate = baudRate;
                    pendingBaudChangeAfterData = false;
                    currentLeadingSilenceTenths = pendingSilenceTenths;
                    currentLeadingCarrierTenths = pendingCarrierTenths;
                    pendingSilenceTenths = null;
                    pendingCarrierTenths = null;
                    currentRawData.Clear();
                    currentRawDataLines.Clear();
                    hasActiveBlock = true;
                    break;

                case "D":
                    if (!hasActiveBlock)
                    {
                        throw new InvalidDataException($"Line {lineNumber}: Data 'D' encountered before header 'H'.");
                    }

                    if (pendingBaudChangeAfterData)
                    {
                        throw new InvalidDataException(
                            $"Line {lineNumber}: Baud rate change 'B' mid-data in block '{currentName}' is not supported.");
                    }

                    ParseSvtDataLine(
                        rest,
                        lineNumber,
                        currentRawData,
                        currentRawDataLines,
                        currentName,
                        currentSize);

                    break;

                default:
                    throw new InvalidDataException($"Line {lineNumber}: Unknown SVT record tag '{tag}'.");
            }
        }

        if (!hasActiveBlock)
        {
            throw new InvalidDataException($"Line {lines.Count}: .SVT tape contains no header blocks.");
        }

        FinalizeSvtBlock(
            blocks,
            currentName,
            currentType,
            currentSize,
            currentLoad,
            currentStart,
            currentRawData,
            currentRawDataLines,
            currentBaudRate,
            currentDataBaudRate,
            currentLeadingSilenceTenths,
            currentLeadingCarrierTenths,
            pendingSilenceTenths,
            pendingCarrierTenths,
            lines.Count);

        return blocks;
    }

    /// <summary>
    ///  Synthesizes a phase-continuous CUTS <see cref="LevelTape"/> at <see cref="CutsSampleRate"/> Hz from the
    ///  given SOLOS blocks, honoring per-block silence/carrier timing and header/data baud rates.
    /// </summary>
    /// <param name="blocks">The blocks to encode in order.</param>
    /// <returns>The synthesized tape, with <see cref="LevelTape.IsDirty"/> set to <see langword="false"/>.</returns>
    /// <exception cref="ArgumentException"><paramref name="blocks"/> is empty.</exception>
    public static LevelTape ToLevelTape(IReadOnlyList<SolTapeBlock> blocks)
    {
        ArgumentNullException.ThrowIfNull(blocks);
        if (blocks.Count == 0)
        {
            throw new ArgumentException("At least one SOLOS tape block is required.", nameof(blocks));
        }

        SolCutsWriter writer = new();
        byte[] header = new byte[HeaderLength];

        for (int index = 0; index < blocks.Count; index++)
        {
            SolTapeBlock block = blocks[index];
            bool headerSlow = block.BaudRate == 300;
            bool dataSlow = block.DataBaudRate == 300;

            if (block.LeadingSilenceTenths is > 0)
            {
                writer.WriteSilence(TenthsToSamples(block.LeadingSilenceTenths.Value));
            }

            int carrierSamples;
            if (block.LeadingCarrierTenths is { } carrierTenths)
            {
                int requested = TenthsToSamples(carrierTenths);
                carrierSamples = index == 0 ? Math.Max(PreFirstBlockSamples, requested) : requested;
            }
            else
            {
                carrierSamples = index == 0 ? PreFirstBlockSamples : InterBlockSamples;
            }

            writer.WriteMarkCarrier(carrierSamples, headerSlow);

            for (int leader = 0; leader < LeaderNullBytes; leader++)
            {
                writer.WriteByte(0x00, headerSlow);
            }

            writer.WriteByte(0x01, headerSlow);

            Array.Clear(header);
            for (int nameIndex = 0; nameIndex < block.Name.Length; nameIndex++)
            {
                header[nameIndex] = (byte)block.Name[nameIndex];
            }

            // Byte 5 is TapeHeader::TERMINATOR (0x00).
            header[6] = block.Type;
            BinaryPrimitives.WriteUInt16LittleEndian(header.AsSpan(7), (ushort)block.Data.Length);
            BinaryPrimitives.WriteUInt16LittleEndian(header.AsSpan(9), block.LoadAddress);
            BinaryPrimitives.WriteUInt16LittleEndian(header.AsSpan(11), block.StartAddress);
            // Bytes 13..15 are spare (0x00).

            WriteCheckedRun(writer, header, headerSlow);

            ReadOnlySpan<byte> data = block.Data.Span;
            int offset = 0;
            while (offset < data.Length)
            {
                int runLength = Math.Min(MaxRunLength, data.Length - offset);
                WriteCheckedRun(writer, data.Slice(offset, runLength), dataSlow);
                offset += runLength;
            }
        }

        SolTapeBlock last = blocks[^1];
        int trailingCarrier = last.TrailingCarrierTenths is { } trailingTenths
            ? TenthsToSamples(trailingTenths)
            : TrailingSamples;

        writer.WriteMarkCarrier(trailingCarrier, last.DataBaudRate == 300);
        if (last.TrailingSilenceTenths is > 0)
        {
            writer.WriteSilence(TenthsToSamples(last.TrailingSilenceTenths.Value));
        }

        return writer.ToLevelTape();
    }

    /// <summary>
    ///  Parses an <c>.ENT</c> text tape and synthesizes its CUTS <see cref="LevelTape"/>.
    /// </summary>
    /// <param name="bytes">The raw ASCII/Latin-1 bytes of the <c>.ENT</c> file.</param>
    /// <param name="defaultName">Optional base filename used to derive the 5-character SOLOS header name.</param>
    /// <returns>The synthesized tape, with <see cref="LevelTape.IsDirty"/> set to <see langword="false"/>.</returns>
    public static LevelTape FromEnt(ReadOnlySpan<byte> bytes, string? defaultName = null) =>
        ToLevelTape(ParseEnt(bytes, defaultName));

    /// <summary>
    ///  Parses an <c>.SVT</c> text tape and synthesizes its CUTS <see cref="LevelTape"/>.
    /// </summary>
    /// <param name="bytes">The raw ASCII/Latin-1 bytes of the <c>.SVT</c> file.</param>
    /// <returns>The synthesized tape, with <see cref="LevelTape.IsDirty"/> set to <see langword="false"/>.</returns>
    public static LevelTape FromSvt(ReadOnlySpan<byte> bytes) =>
        ToLevelTape(ParseSvt(bytes));

    private static ReadOnlySpan<byte> TrimCpmEof(ReadOnlySpan<byte> bytes)
    {
        while (!bytes.IsEmpty && bytes[^1] == CpmEof)
        {
            bytes = bytes[..^1];
        }

        return bytes;
    }

    private static List<string> SplitLines(ReadOnlySpan<byte> bytes)
    {
        string text = Encoding.Latin1.GetString(bytes);
        List<string> lines = [];
        int start = 0;
        for (int index = 0; index < text.Length; index++)
        {
            char ch = text[index];
            if (ch is '\r' or '\n')
            {
                lines.Add(text[start..index]);
                if (ch == '\r' && index + 1 < text.Length && text[index + 1] == '\n')
                {
                    index++;
                }

                start = index + 1;
            }
        }

        if (start <= text.Length)
        {
            lines.Add(text[start..]);
        }

        return lines;
    }

    private static (string First, string Remainder) SplitFirstToken(string trimmed)
    {
        int index = 0;
        while (index < trimmed.Length && !char.IsWhiteSpace(trimmed[index]))
        {
            index++;
        }

        string first = trimmed[..index];
        string rest = index < trimmed.Length ? trimmed[index..].Trim() : string.Empty;
        return (first, rest);
    }

    private static (ushort Address, bool Terminated) ParseEntOpeningLine(string trimmed, int lineNumber)
    {
        (string command, string rest) = SplitFirstToken(trimmed);
        bool isEnterCommand = command.Equals("EN", StringComparison.OrdinalIgnoreCase)
            || command.Equals("ENT", StringComparison.OrdinalIgnoreCase)
            || command.Equals("ENTR", StringComparison.OrdinalIgnoreCase)
            || command.Equals("ENTER", StringComparison.OrdinalIgnoreCase);

        if (!isEnterCommand)
        {
            throw new InvalidDataException(
                $"Line {lineNumber}: Expected EN, ENT, ENTR, or ENTER command, found '{command}'.");
        }

        if (rest.Length == 0)
        {
            throw new InvalidDataException($"Line {lineNumber}: Missing start address after '{command}'.");
        }

        (string addressToken, string afterAddress) = SplitFirstToken(rest);
        bool terminated = false;
        int slashIndex = addressToken.IndexOf('/');
        if (slashIndex >= 0)
        {
            EnsureNoTrailingAfterSlash(addressToken, slashIndex, afterAddress, 0, lineNumber);
            addressToken = addressToken[..slashIndex];
            terminated = true;
        }
        else if (afterAddress.Length > 0)
        {
            if (afterAddress[0] == '/')
            {
                EnsureNoTrailingAfterSlash(afterAddress, 0, string.Empty, 0, lineNumber);
                terminated = true;
            }
            else
            {
                throw new InvalidDataException(
                    $"Line {lineNumber}: Unexpected token '{afterAddress}' on opening '{command}' line.");
            }
        }

        ushort address = ParseHexU16(addressToken, lineNumber, "start address");
        return (address, terminated);
    }

    private static bool CheckTrailingSlash(
        string token,
        string fullLine,
        int afterTokenPos,
        int lineNumber,
        out string cleanToken)
    {
        int slashIndex = token.IndexOf('/');
        if (slashIndex < 0)
        {
            cleanToken = token;
            return false;
        }

        EnsureNoTrailingAfterSlash(token, slashIndex, fullLine, afterTokenPos, lineNumber);
        cleanToken = token[..slashIndex];
        return true;
    }

    private static void EnsureNoTrailingAfterSlash(
        string token,
        int slashIndex,
        string fullLine,
        int afterTokenPos,
        int lineNumber)
    {
        if (slashIndex + 1 < token.Length)
        {
            throw new InvalidDataException($"Line {lineNumber}: Unexpected content after '/'.");
        }

        for (int index = afterTokenPos; index < fullLine.Length; index++)
        {
            if (!char.IsWhiteSpace(fullLine[index]))
            {
                throw new InvalidDataException($"Line {lineNumber}: Unexpected content after '/'.");
            }
        }
    }

    private static void WriteEntByte(
        string byteToken,
        int lineNumber,
        ref int currentAddress,
        byte[] memory,
        ref int minAddress,
        ref int maxAddress)
    {
        if (byteToken.Length != 2 || !IsHexDigit(byteToken[0]) || !IsHexDigit(byteToken[1]))
        {
            throw new InvalidDataException($"Line {lineNumber}: Invalid hex byte '{byteToken}'.");
        }

        if (currentAddress > 0xFFFF)
        {
            throw new InvalidDataException($"Line {lineNumber}: Write address exceeds $FFFF.");
        }

        byte value = (byte)((HexValue(byteToken[0]) << 4) | HexValue(byteToken[1]));
        memory[currentAddress] = value;
        if (currentAddress < minAddress)
        {
            minAddress = currentAddress;
        }

        if (currentAddress > maxAddress)
        {
            maxAddress = currentAddress;
        }

        currentAddress++;
    }

    private static string SanitizeEntName(string? defaultName)
    {
        if (string.IsNullOrWhiteSpace(defaultName))
        {
            return "ENTR";
        }

        Span<char> buffer = stackalloc char[SolTapeBlock.MaxNameLength];
        using ValueStringBuilder builder = new(buffer);
        foreach (char ch in defaultName)
        {
            char upper = char.ToUpperInvariant(ch);
            if (upper is >= 'A' and <= 'Z' or >= '0' and <= '9')
            {
                builder.Append(upper);
                if (builder.Length == SolTapeBlock.MaxNameLength)
                {
                    break;
                }
            }
        }

        return builder.Length > 0 ? builder.ToString() : "ENTR";
    }

    private static int ParseNonNegativeInt(string text, int lineNumber, string what)
    {
        if (!int.TryParse(text, NumberStyles.None, CultureInfo.InvariantCulture, out int value) || value < 0)
        {
            throw new InvalidDataException(
                $"Line {lineNumber}: Invalid {what} value '{text}'; expected a non-negative integer.");
        }

        return value;
    }

    private static int AddSaturating(int a, int b) => (int)Math.Min(int.MaxValue, (long)a + b);

    private static int TenthsToSamples(int tenths) => (int)Math.Min(int.MaxValue, (long)tenths * CutsSampleRate / 10);

    private static string DecodeSvtName(string raw, int lineNumber)
    {
        if (raw == "\"\"")
        {
            return string.Empty;
        }

        Span<byte> decoded = stackalloc byte[SolTapeBlock.MaxNameLength];
        int length = 0;
        for (int index = 0; index < raw.Length; index++)
        {
            if (length >= SolTapeBlock.MaxNameLength)
            {
                throw new InvalidDataException(
                    $"Line {lineNumber}: Header name '{raw}' exceeds 5 bytes after decoding escapes.");
            }

            char ch = raw[index];
            byte value;
            if (ch == '\\')
            {
                if (index + 2 >= raw.Length || !IsHexDigit(raw[index + 1]) || !IsHexDigit(raw[index + 2]))
                {
                    throw new InvalidDataException(
                        $"Line {lineNumber}: Header name '{raw}' contains an invalid hex escape.");
                }

                value = (byte)((HexValue(raw[index + 1]) << 4) | HexValue(raw[index + 2]));
                index += 2;
            }
            else
            {
                if (ch is < (char)0x21 or > (char)0x7E or '/')
                {
                    throw new InvalidDataException(
                        $"Line {lineNumber}: Header name '{raw}' contains invalid character '{ch}'.");
                }

                value = (byte)ch;
            }

            decoded[length++] = value;
        }

        while (length > 0 && decoded[length - 1] == 0x00)
        {
            length--;
        }

        if (length == 0)
        {
            return string.Empty;
        }

        Span<char> chars = stackalloc char[length];
        for (int index = 0; index < length; index++)
        {
            byte b = decoded[index];
            if (b is < 0x20 or > 0x7E or (byte)'/')
            {
                throw new InvalidDataException(
                    $"Line {lineNumber}: Header name '{raw}' contains unsupported byte 0x{b:X2}.");
            }

            chars[index] = (char)b;
        }

        return new string(chars);
    }

    private static void ParseSvtDataLine(
        string rest,
        int lineNumber,
        List<byte> target,
        List<int> targetLines,
        string blockName,
        ushort declaredSize)
    {
        if (rest.Length == 0)
        {
            throw new InvalidDataException($"Line {lineNumber}: Empty 'D' data record.");
        }

        int maxFramedBytes = declaredSize == 0 ? 1 : declaredSize + ((declaredSize + MaxRunLength - 1) / MaxRunLength);
        int highNibble = -1;
        for (int index = 0; index < rest.Length; index++)
        {
            char ch = rest[index];
            if (char.IsWhiteSpace(ch))
            {
                continue;
            }

            if (highNibble < 0
                && (ch is 'M' or 'm')
                && index + 1 < rest.Length
                && (rest[index + 1] is 'M' or 'm'))
            {
                throw new InvalidDataException(
                    $"Line {lineNumber}: SVT 'MM' carrier markers in 'D' records are not supported.");
            }

            if (!IsHexDigit(ch))
            {
                throw new InvalidDataException(
                    $"Line {lineNumber}: Invalid hex character '{ch}' in 'D' record (per-byte error flags are not supported).");
            }

            int nibble = HexValue(ch);
            if (highNibble < 0)
            {
                highNibble = nibble;
            }
            else
            {
                if (target.Count >= maxFramedBytes)
                {
                    throw new InvalidDataException(
                        $"Line {lineNumber}: Block '{blockName}' data exceeds declared size {declaredSize}.");
                }

                target.Add((byte)((highNibble << 4) | nibble));
                targetLines.Add(lineNumber);
                highNibble = -1;
            }
        }

        if (highNibble >= 0)
        {
            throw new InvalidDataException($"Line {lineNumber}: Odd number of hex digits in 'D' record.");
        }
    }

    private static void FinalizeSvtBlock(
        List<SolTapeBlock> blocks,
        string name,
        byte type,
        ushort size,
        ushort loadAddress,
        ushort startAddress,
        List<byte> rawData,
        List<int> rawDataLines,
        int baudRate,
        int dataBaudRate,
        int? leadingSilenceTenths,
        int? leadingCarrierTenths,
        int? trailingSilenceTenths,
        int? trailingCarrierTenths,
        int boundaryLine)
    {
        byte[] payload;
        if (size == 0)
        {
            if (rawData.Count == 0 || (rawData.Count == 1 && rawData[0] == 0))
            {
                payload = [];
            }
            else
            {
                int errorLine = rawDataLines.Count > 0 ? rawDataLines[0] : boundaryLine;
                throw new InvalidDataException(
                    $"Line {errorLine}: Block '{name}' has {rawData.Count} data bytes, expected 0.");
            }
        }
        else
        {
            int runs = (size + MaxRunLength - 1) / MaxRunLength;
            int framedLength = size + runs;
            if (rawData.Count == framedLength || rawData.Count == framedLength - 1)
            {
                payload = UnframeSvtData(rawData, rawDataLines, size, name);
            }
            else if (rawData.Count == size)
            {
                payload = [.. rawData];
            }
            else
            {
                throw new InvalidDataException(
                    $"Line {boundaryLine}: Block '{name}' has {rawData.Count} bytes; expected {size} or {framedLength}.");
            }
        }

        blocks.Add(new SolTapeBlock(
            name,
            type,
            loadAddress,
            startAddress,
            payload,
            baudRate,
            dataBaudRate,
            leadingSilenceTenths,
            leadingCarrierTenths,
            trailingSilenceTenths,
            trailingCarrierTenths));
    }

    private static byte[] UnframeSvtData(List<byte> rawData, List<int> rawDataLines, ushort size, string name)
    {
        byte[] payload = new byte[size];
        int src = 0;
        int dst = 0;
        int remaining = size;

        while (remaining > 0)
        {
            int runLength = Math.Min(MaxRunLength, remaining);
            byte checksum = 0;
            for (int index = 0; index < runLength; index++)
            {
                byte value = rawData[src++];
                payload[dst++] = value;
                checksum = AddToChecksum(value, checksum);
            }

            if (src < rawData.Count)
            {
                byte recorded = rawData[src];
                int checksumLine = rawDataLines[src];
                src++;
                if (recorded != checksum)
                {
                    throw new InvalidDataException(
                        $"Line {checksumLine}: Block '{name}' CRC mismatch: ${recorded:X2} != ${checksum:X2}.");
                }
            }

            remaining -= runLength;
        }

        return payload;
    }

    private static byte ParseHexByte(string text, int lineNumber, string what)
    {
        if (text.Length is 0 or > 2)
        {
            throw new InvalidDataException($"Line {lineNumber}: Invalid {what} '{text}'; expected 1 to 2 hex digits.");
        }

        int value = 0;
        foreach (char ch in text)
        {
            if (!IsHexDigit(ch))
            {
                throw new InvalidDataException($"Line {lineNumber}: Invalid {what} '{text}'.");
            }

            value = (value << 4) | HexValue(ch);
        }

        return (byte)value;
    }

    private static ushort ParseHexU16(string text, int lineNumber, string what)
    {
        if (text.Length is 0 or > 4)
        {
            throw new InvalidDataException($"Line {lineNumber}: Invalid {what} '{text}'; expected 1 to 4 hex digits.");
        }

        int value = 0;
        foreach (char ch in text)
        {
            if (!IsHexDigit(ch))
            {
                throw new InvalidDataException($"Line {lineNumber}: Invalid {what} '{text}'.");
            }

            value = (value << 4) | HexValue(ch);
        }

        return (ushort)value;
    }

    private static bool IsHexDigit(char ch) => ch is (>= '0' and <= '9') or (>= 'A' and <= 'F') or (>= 'a' and <= 'f');

    private static int HexValue(char ch) => ch switch
    {
        >= '0' and <= '9' => ch - '0',
        >= 'A' and <= 'F' => ch - 'A' + 10,
        _ => ch - 'a' + 10
    };

    private static void WriteCheckedRun(SolCutsWriter writer, ReadOnlySpan<byte> run, bool slow)
    {
        byte checksum = 0;
        for (int index = 0; index < run.Length; index++)
        {
            byte value = run[index];
            writer.WriteByte(value, slow);
            checksum = AddToChecksum(value, checksum);
        }

        writer.WriteByte(checksum, slow);
    }

    // Matches SolosTape.asm AddToChecksum: sub c; mov c,a; xra c; cma; sub c; mov c,a.
    private static byte AddToChecksum(byte value, byte checksum)
    {
        byte diff = unchecked((byte)(value - checksum));
        return unchecked((byte)(0xFF - diff));
    }
}
