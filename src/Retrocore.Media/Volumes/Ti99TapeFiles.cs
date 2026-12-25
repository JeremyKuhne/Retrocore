// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Media.Volumes;

/// <summary>
///  The files on a TI-99/4A's tape, in a WAV file, as the console records them for <c>CS1</c> and <c>CS2</c>.
/// </summary>
/// <remarks>
///  <para>
///   The tape has no names. A program that <c>SAVE</c> recorded has the contents of a disk's <c>PROGRAM</c> file. Each
///   record of a file that a program opened is a recording of its own.
///  </para>
/// </remarks>
internal sealed class Ti99TapeFiles : SoundTapeFiles
{
    /// <summary>
    ///  The file system's name.
    /// </summary>
    internal const string Tape = "TI-99/4A tape";

    private const string Program = "PROGRAM";
    private const string Data = "data";

    private static readonly NameRule s_names = NameRule.Whole(10, char.IsAsciiLetterOrDigit, fromLetter: true);

    private Ti99TapeFiles(byte[] wave, List<TapeRecording> recordings)
        : base(Tape, wave, recordings)
    {
    }

    /// <summary>
    ///  Opens a recording.
    /// </summary>
    /// <param name="wave">The WAV file.</param>
    /// <returns>The volume, or null when it has no file of a TI-99/4A's and does not say that it is for one.</returns>
    /// <exception cref="InvalidDataException">The WAV file is of a kind that is not read.</exception>
    internal static Ti99TapeFiles? Open(byte[] wave)
    {
        List<TapeRecording> recordings = Recorded(wave);
        return recordings.Count == 0 && !TapeMark.Is(wave, Tape) ? null : new(wave, recordings);
    }

    private static List<TapeRecording> Recorded(byte[] wave) => Find(
        wave,
        Ti99TapeSound.Read,
        sound =>
        {
            int? length = ProgramLength(sound.Contents);
            byte[] contents = sound.Contents[..(length ?? sound.Contents.Length)];
            MediaFile file = length is null
                ? new("DATA", "DATA", Data, contents.Length, Problem: sound.Problem)
                : new(Program, Program, Program, contents.Length, Address: Ti99Volumes.AddressOf(contents), Problem: sound.Problem);

            return (file, contents, file.Name);
        });

    /// <inheritdoc/>
    protected override List<TapeRecording> Find(byte[] wave) => Recorded(wave);

    // How long a program's contents are without what fills its last record, or null for other contents. BASIC's starts with
    // the end and the start of its line number table and the last address it has, and a machine-language one with a mark
    // for more files, its length, which can count these six bytes or not, and its address.
    private static int? ProgramLength(ReadOnlySpan<byte> contents)
    {
        const int Header = 8;
        const int MachineHeader = 6;
        if (contents.Length < Header) { return null; }
        int first = BinaryPrimitives.ReadUInt16BigEndian(contents);
        int second = BinaryPrimitives.ReadUInt16BigEndian(contents[2..]);
        int third = BinaryPrimitives.ReadUInt16BigEndian(contents[4..]);
        int top = BinaryPrimitives.ReadUInt16BigEndian(contents[6..]);
        int spare = contents.Length - Ti99TapeSound.RecordLength;

        // The check word is the exclusive or of the two that follow, negative when the program is protected.
        int check = second ^ third;
        int start = Math.Min(second, third);
        int length = Header + top - start + 1;
        bool isBasic = (first == check || first == (-check & 0xFFFF)) && start != 0 && Math.Max(second, third) <= top;
        if (isBasic && length > spare && length <= contents.Length)
        {
            return length;
        }

        length = second + MachineHeader;
        bool isAfterHeader = IsMachine(contents, length);
        if (isAfterHeader && contents[second..length].ContainsAnyExcept((byte)0)) { return length; }
        if (IsMachine(contents, second)) { return second; }
        return isAfterHeader ? length : null;

        bool IsMachine(ReadOnlySpan<byte> contents, int length) =>
            length > spare && length <= contents.Length && Ti99Volumes.AddressOf(contents[..length]) is not null;
    }

    /// <inheritdoc/>
    public override string FitName(string name, int number = 1)
    {
        ArgumentNullException.ThrowIfNull(name);
        return s_names.Fit(Stem(name), number);
    }

    /// <inheritdoc/>
    protected override byte[] Record(string name, ReadOnlySpan<byte> contents, MediaFileOptions options, TapeRecording? there)
    {
        if (options.Address is not null || options.ExecutionAddress is not null)
        {
            throw new ArgumentException("A TI-99/4A program has its address in its contents.", nameof(options));
        }

        if (options.Type is not (null or Program or Data))
        {
            throw new ArgumentException("A TI-99/4A tape here takes programs and data, not a disk's file of records.", nameof(options));
        }

        const int Most = Ti99TapeSound.MostRecords * Ti99TapeSound.RecordLength;
        if (contents.Length is 0 or > Most)
        {
            throw new ArgumentException($"A TI-99/4A tape's file has from 1 byte to {Most:N0}.", nameof(contents));
        }

        byte[] bytes = new byte[(contents.Length + Ti99TapeSound.RecordLength - 1) / Ti99TapeSound.RecordLength * Ti99TapeSound.RecordLength];
        contents.CopyTo(bytes);
        int? length = ProgramLength(bytes);
        if (options.Type == Program && length is null)
        {
            throw new ArgumentException("The contents are no program that a TI-99/4A saved.", nameof(contents));
        }

        // What is past a program's own length would not read back.
        if (length < contents.Length && contents[length.Value..].ContainsAnyExcept((byte)0))
        {
            throw new ArgumentException("The contents have more after the program than its header says.", nameof(contents));
        }

        return Sound(Ti99TapeSound.Write(bytes), bytes.AsSpan(0, length ?? bytes.Length));
    }
}
