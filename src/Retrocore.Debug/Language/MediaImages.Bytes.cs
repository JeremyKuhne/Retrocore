// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Media;
using Retrocore.Media.Volumes;

namespace Retrocore.Debug.Language;

// The instructions of a file whose bytes are being edited.
internal sealed partial class MediaImages
{
    /// <summary>
    ///  Lists a file's bytes as instructions: <c>retrocore/media/disassemble</c>, with what <see cref="View"/> takes, the
    ///  file's <c>data</c> in base 64 as it is being edited, the <c>offset</c> and <c>count</c> of the bytes to list, and
    ///  the <c>starts</c>, offsets where an instruction starts whatever is before it.
    /// </summary>
    /// <param name="parameters">The request's params.</param>
    /// <returns>
    ///  The <c>lines</c> that show those bytes: each its <c>offset</c>, <c>size</c>, <c>text</c>, the <c>target</c> offset
    ///  that its operand names when that is in the file, and <c>kind</c>, <c>code</c> or <c>data</c>.
    /// </returns>
    /// <exception cref="ArgumentException">The image has no such volume, or the data is not base 64.</exception>
    /// <exception cref="FileNotFoundException">The volume has no such file.</exception>
    /// <exception cref="NotSupportedException">The file system says nothing of the processor.</exception>
    internal JsonObject Disassemble(JsonObject parameters)
    {
        (IEnumerable<CodeLine> all, Func<int, int?> offsetOf) = Instructions(parameters, out _);
        int first = parameters.Int("offset") ?? 0;
        int end = first + (parameters.Int("count") ?? int.MaxValue - first);
        JsonArray lines = [];
        foreach (CodeLine line in all)
        {
            if (line.Offset >= end) { break; }
            if (line.Offset + line.Size <= first) { continue; }
            int? target = null;
            if (line.Instruction is { } instruction)
            {
                // The page that a 6809's short address is in is not known.
                (int? address, _) = ListingOperands.OperandAddress(instruction, directPage: UnknownPage);
                target = address is { } going ? offsetOf(going) : null;
            }

            lines.Add((JsonNode)new JsonObject
            {
                ["offset"] = line.Offset,
                ["size"] = line.Size,
                ["text"] = line.Text,
                ["target"] = target,
                ["kind"] = line.Instruction is null ? "data" : "code"
            });
        }

        return new() { ["lines"] = lines };
    }

    /// <summary>
    ///  Finds an instruction in a file whose bytes are being edited: <c>retrocore/media/find</c>, with what
    ///  <see cref="Disassemble"/> takes, the <c>pattern</c>, as <see cref="InstructionPattern"/> has it, and the offset to
    ///  look <c>from</c>, on or <c>backward</c>, and then around from the other end.
    /// </summary>
    /// <param name="parameters">The request's params.</param>
    /// <returns>
    ///  The instruction's <c>offset</c>, <c>size</c> and <c>text</c>, of those that are listed, or nothing when there is
    ///  none.
    /// </returns>
    /// <exception cref="ArgumentException">
    ///  There is no pattern, the image has no such volume, or the data is not base 64.
    /// </exception>
    /// <exception cref="FileNotFoundException">The volume has no such file.</exception>
    /// <exception cref="NotSupportedException">The file system says nothing of the processor.</exception>
    internal JsonObject Find(JsonObject parameters)
    {
        InstructionPattern pattern = new(parameters.String("pattern") ?? "");
        bool backward = parameters.Bool("backward") ?? false;
        (IEnumerable<CodeLine> all, _) = Instructions(parameters, out int length);
        int from = parameters.Int("from") ?? 0;
        CodeLine? nearest = null;
        int distance = int.MaxValue;
        foreach (CodeLine line in all)
        {
            // How far it is from there, around the ends.
            int away = backward ? from - line.Offset : line.Offset - from;
            if (away < 0) { away += length; }
            if (line.Instruction is null || away >= distance || !pattern.IsMatch(line.Text)) { continue; }
            nearest = line;
            distance = away;
        }

        return nearest is not { } found ? [] : new()
        {
            ["offset"] = found.Offset,
            ["size"] = found.Size,
            ["text"] = found.Text
        };
    }

    private const int UnknownPage = -1;

    private (IEnumerable<CodeLine> Lines, Func<int, int?> OffsetOf) Instructions(JsonObject parameters, out int length)
    {
        IMediaVolume volume = Volume(Image(parameters), parameters);
        MediaFile file = Find(volume, parameters);
        byte[] contents;
        try
        {
            contents = Convert.FromBase64String(parameters.String("data") ?? "");
        }
        catch (FormatException error)
        {
            throw new ArgumentException("The file's data is not base 64.", error);
        }

        length = contents.Length;
        HashSet<int> starts = [.. parameters.Array("starts")?.Select(start => (int?)start ?? 0) ?? []];
        return CodeListing.Lines(volume.FileSystem, file, contents, starts);
    }
}
