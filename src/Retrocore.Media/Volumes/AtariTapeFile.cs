// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Atari;

namespace Retrocore.Media.Volumes;

/// <summary>
///  A file of an Atari's tape: the records that the operating system's <c>C:</c> handler makes of it.
/// </summary>
/// <param name="Baud">Its first record's rate.</param>
/// <param name="Leader">The gap before its first record, in milliseconds.</param>
/// <param name="Gap">The gap before its second record, or null when it has only one.</param>
/// <param name="Contents">Its bytes.</param>
/// <param name="Problem">What is wrong with it, or null.</param>
internal sealed record AtariTapeFile(int Baud, int Leader, int? Gap, byte[] Contents, string? Problem)
{
    private const int RecordLength = 132;
    private const int DataAt = 3;
    private const int DataLength = 128;

    private const byte Full = 0xFC;
    private const byte Partial = 0xFA;
    private const byte End = 0xFE;

    /// <summary>
    ///  Tells whether a block is a record that the operating system made.
    /// </summary>
    /// <param name="block">The block's bytes.</param>
    /// <returns>Whether it is, though its checksum may be wrong.</returns>
    internal static bool IsRecord(ReadOnlySpan<byte> block) => block is [0x55, 0x55, Full or Partial or End, ..] && block.Length == RecordLength;

    /// <summary>
    ///  Tells whether a record says that its file has ended.
    /// </summary>
    /// <param name="record">The record.</param>
    /// <returns>Whether it does.</returns>
    internal static bool IsEnd(ReadOnlySpan<byte> record) => record[2] == End;

    /// <summary>
    ///  Tells whether a record's bytes add up to its checksum.
    /// </summary>
    /// <param name="record">The record.</param>
    /// <returns>Whether they do.</returns>
    internal static bool IsWhole(ReadOnlySpan<byte> record) => AtariTapeBuilder.Checksum(record[..^1]) == record[^1];

    /// <summary>
    ///  Reads a file from its records.
    /// </summary>
    /// <param name="records">The records, in order, at least one.</param>
    /// <returns>The file.</returns>
    internal static AtariTapeFile Read(IReadOnlyList<AtariTapeBlock> records)
    {
        List<byte> contents = [];
        string? problem = null;
        int number = 0;
        foreach (AtariTapeBlock record in records)
        {
            number++;
            if (!IsWhole(record.Data)) { problem ??= $"Record {number} of it did not read whole."; }
            if (IsEnd(record.Data)) { continue; }

            // One that is not full has the count of its bytes where its last would be.
            int count = record.Data[2] == Full ? DataLength : Math.Min(record.Data[DataAt + DataLength - 1], (byte)(DataLength - 1));
            contents.AddRange(record.Data.AsSpan(DataAt, count));
        }

        byte[] bytes = [.. contents];

        // The machine starts a boot tape without looking for its end.
        if (!IsEnd(records[^1].Data) && !IsBoot(bytes))
        {
            problem ??= "The record that ends it did not read, so more of it can be missing.";
        }

        return new(records[0].Baud, records[0].Gap, records.Count > 1 ? records[1].Gap : null, bytes, problem);
    }

    /// <summary>
    ///  Tells whether contents are an Atari BASIC program as CSAVE and SAVE write it.
    /// </summary>
    /// <param name="contents">The contents.</param>
    /// <returns>Whether they are.</returns>
    /// <remarks>
    ///  <para>
    ///   It starts with seven pointers, low byte first, of which the first is zero and the rest are its tables in order,
    ///   from an address of $100.
    ///  </para>
    /// </remarks>
    internal static bool IsBasic(ReadOnlySpan<byte> contents)
    {
        const int Pointers = 7;
        if (contents.Length < Pointers * 2 || contents[0] != 0 || contents[1] != 0) { return false; }
        int last = 0x100;
        for (int index = 1; index < Pointers; index++)
        {
            int pointer = contents[index * 2] | (contents[(index * 2) + 1] << 8);
            if (index == 1 ? pointer != last : pointer < last) { return false; }
            last = pointer;
        }

        return true;
    }

    /// <summary>
    ///  Tells whether contents are what the machine starts from a tape when it is turned on with START held.
    /// </summary>
    /// <param name="contents">The contents.</param>
    /// <returns>Whether they are.</returns>
    /// <remarks>
    ///  <para>
    ///   The second byte is the count of its records, and the next two are where they load.
    ///  </para>
    /// </remarks>
    internal static bool IsBoot(ReadOnlySpan<byte> contents) =>
        contents is [_, > 0 and var records, _, >= 0x04, _, _, _, ..]
            && (contents.Length + DataLength - 1) / DataLength == records;
}
