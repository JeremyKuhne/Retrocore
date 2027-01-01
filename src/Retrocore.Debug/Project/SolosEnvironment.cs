// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting.Project;
using Retrocore.Machines.Sol;
using System.Text.Json.Nodes;

namespace Retrocore.Debug.Project;

/// <summary>
///  The <c>solos</c> environment: a Processor Technology Sol-20 or Sol-10 program on a 1200-baud CUTS <c>.wav</c>
///  tape, which SOLOS's <c>XEQ</c> command loads and starts.
/// </summary>
/// <remarks>
///  <para>
///   The tape, <c>&lt;name&gt;.wav</c>, is synthesized with <see cref="SolTextTape.ToLevelTape"/>: one executable
///   <see cref="SolTapeBlock"/> (type <c>0x00</c>) holding the program's contiguous bytes from its load address, its
///   entry address, and the project's name in uppercase ASCII letters and digits cut to five characters (default
///   <c>PROG</c>). A launch mounts it in Recorder 1 (<c>cassette1</c>), waits for SOLOS's <c>&gt;</c> prompt, types
///   <c>XEQ</c>, and stops at the entry address. <c>"image": false</c> leaves the tape out, and the binary holds the
///   bytes from the load address.
///  </para>
/// </remarks>
internal sealed class SolosEnvironment : TargetEnvironment
{
    /// <inheritdoc/>
    internal override string Name => "solos";

    /// <inheritdoc/>
    internal override string NoFiles =>
        "the 'solos' environment puts only its program on its tape, so it takes no 'files'";

    /// <inheritdoc/>
    internal override bool BuildsImage => true;

    /// <inheritdoc/>
    internal override bool BootsImage => true;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The tape plays at 1200 baud, about 109 bytes a second of the machine's time (with 11-bit framing and mark
    ///   lead-in), so a full 48 KB Sol-20 program plays in under eight minutes; a launch that has not started the
    ///   program in twenty minutes of the machine's time has failed, such as at a tape error.
    ///  </para>
    /// </remarks>
    internal override int BootSeconds => 1200;

    /// <inheritdoc/>
    internal override IReadOnlyList<string> Extensions { get; } = [".wav"];

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The launch mounts the built tape in Recorder 1 itself and runs SOLOS to load it with <c>XEQ</c>, so a target
    ///   cannot give <c>cassette</c>, <c>cassette1</c>, <c>rom</c>, or a <c>personality</c> other than <c>solos</c>.
    ///  </para>
    /// </remarks>
    internal override void Launch(ProjectTarget target, JsonObject launch)
    {
        if (launch.ContainsKey("rom"))
        {
            throw new ProjectException(
                $"{target.Project.File}: target {target.Name}: a solos target runs SOLOS to load its tape with XEQ, "
                    + "so its options and its launch cannot give 'rom'.");
        }

        if (launch["personality"] is { } personalityNode)
        {
            string? personality = personalityNode is JsonValue value && value.TryGetValue(out string? text)
                ? text
                : null;

            if (personality is null
                || (personality.Length != 0 && !personality.Equals("solos", StringComparison.OrdinalIgnoreCase)))
            {
                throw new ProjectException(
                    $"{target.Project.File}: target {target.Name}: a solos target requires the SOLOS personality "
                        + "module to load its tape with XEQ, so its options and its launch cannot give a 'personality' "
                        + "other than 'solos'.");
            }
        }

        foreach (string option in (string[])["cassette", "cassette1"])
        {
            if (launch.ContainsKey(option))
            {
                throw new ProjectException(
                    $"{target.Project.File}: target {target.Name}: a solos target loads its own tape with XEQ, "
                        + $"so its options and its launch cannot give '{option}'.");
            }
        }
    }

    /// <inheritdoc/>
    internal override TargetMedia Write(TargetBuild build)
    {
        if (!build.Target.BuildsImage)
        {
            return new(
                File: null,
                FileKind: null,
                Image: null,
                ImageKind: null,
                "the binary is the program's bytes from its load address");
        }

        (int start, byte[] bytes) = ProjectBuild.Image(build);
        if (start is < 0 or > ushort.MaxValue || start + bytes.Length > 0x10000)
        {
            throw new ProjectException(
                $"{build.Target.Project.File}: target {build.Target.Name}: "
                    + $"{bytes.Length} bytes at ${start:X4} do not fit in the Sol's 16-bit address space.");
        }

        if (bytes.Length > ushort.MaxValue)
        {
            throw new ProjectException(
                $"{build.Target.Project.File}: target {build.Target.Name}: "
                    + $"a SOLOS tape block holds at most {ushort.MaxValue} bytes ({bytes.Length} emitted).");
        }

        string name = ProgramName(build.Target);
        SolTapeBlock block = new(name, type: 0x00, (ushort)start, (ushort)build.Entry, bytes, baudRate: 1200);
        string tape = Beside(build, ".wav");
        File.WriteAllBytes(tape, SolTextTape.ToLevelTape([block]).ToWave());
        return new(File: null, FileKind: null, tape, "SOLOS CUTS tape (WAV)", $"XEQ {name} at SOLOS's > prompt");
    }

    /// <summary>
    ///  Gets the name of a target's program on its SOLOS tape: its project's name in uppercase ASCII letters and
    ///  digits, cut to five characters.
    /// </summary>
    /// <param name="target">The target.</param>
    /// <returns>The name, or <c>PROG</c> when none of the project's name is left.</returns>
    internal static string ProgramName(ProjectTarget target)
    {
        string name = new([.. target.Project.Name.ToUpperInvariant().Where(char.IsAsciiLetterOrDigit)]);
        return name.Length == 0 ? "PROG" : name[..Math.Min(name.Length, SolTapeBlock.MaxNameLength)];
    }
}
