// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Hosting.Project;

namespace Retrocore.Debug.Project;

/// <summary>
///  <c>retrocore test [--target name] [--project path] [--allow-missing-media]</c>: builds a project's targets and
///  plays its transcripts (<see cref="ProjectTranscript"/>) on each, under emulation, with no window.
/// </summary>
/// <remarks>
///  <para>
///   The project is found as <c>retrocore build</c> finds it (<see cref="BuildCommand"/>). Each transcript in a
///   project's <c>tests</c> folder plays on the targets its <c>targets:</c> line names, or on every target, and
///   <c>--target</c> plays only that target's. Each play is a launch of its own, as the editor's, at the program's
///   entry (at power-on for a BASIC entry, whose boot the play runs), run as fast as the host can. An expected line
///   runs the machine until a row of its screen shows the text, which may be text already there, so a transcript
///   expects what the new output brings. Where the machine has an input profile the debugger recognizes
///   (<c>docs/DebugAdapter.md</c>), a typed line goes in as the machine asks for it, and the machine runs until it asks
///   again; a program that reads the keyboard itself is not recognized, and its transcript says <c>input: keys</c>.
///   Elsewhere, or with <c>input: keys</c>, a typed line is typed as keys, which go in as the machine runs for the
///   expected line that must follow it and must be new output, not text already on the screen. A step that takes longer
///   than the transcript's <c>timeout:</c> of the machine's time fails the play, showing the screen.
///  </para>
///  <para>
///   A target whose image needs boot media that is not found fails, as it does for <c>retrocore build</c>, unless
///   <c>--allow-missing-media</c> skips it. A transcript that names a target the project lacks fails, and so do the
///   plays on a target the file gets wrong.
///  </para>
/// </remarks>
internal static class TestCommand
{
    private const string Usage = "Usage: retrocore test [--target name] [--project path] [--allow-missing-media]";

    // How long a launch, and a step, may take of the host's time: generous, as a launch boots a disk, and a step may be
    // many seconds of a machine that the host emulates at a few times its speed.
    private static readonly TimeSpan s_launchWait = TimeSpan.FromMinutes(5);
    private static readonly TimeSpan s_stepWait = TimeSpan.FromMinutes(10);
    private static readonly TimeSpan s_requestWait = TimeSpan.FromSeconds(30);

    /// <summary>
    ///  Runs the command.
    /// </summary>
    /// <param name="args">The arguments after <c>test</c>.</param>
    /// <param name="output">Where each play's line goes.</param>
    /// <param name="error">Where failures go.</param>
    /// <returns>
    ///  0 when every play passed (or was skipped for missing media with <c>--allow-missing-media</c>); 1 when one failed,
    ///  a target did not build, or the project or a transcript could not be read; 2 for wrong arguments.
    /// </returns>
    internal static int Run(string[] args, TextWriter output, TextWriter error)
    {
        string? targetName = null;
        string? projectPath = null;
        bool allowMissingMedia = false;
        for (int index = 0; index < args.Length; index++)
        {
            switch (args[index])
            {
                case "--allow-missing-media":
                    allowMissingMedia = true;
                    break;
                case "--target" when index + 1 < args.Length:
                    targetName = args[++index];
                    break;
                case "--project" when index + 1 < args.Length:
                    projectPath = args[++index];
                    break;
                case "--sdk-roms" when index + 1 < args.Length:
                    // Program reads it for every command.
                    index++;
                    break;
                default:
                    error.WriteLine($"{args[index]}: unknown or incomplete option.");
                    error.WriteLine(Usage);
                    return 2;
            }
        }

        int failed = 0;
        List<(ProjectTarget Target, List<ProjectTranscript> Transcripts)> plays = [];
        try
        {
            string path = projectPath
                ?? BuildCommand.Find(Directory.GetCurrentDirectory())
                ?? throw new ProjectException(
                    $"There is no {RetrocoreProject.FileName} in {Directory.GetCurrentDirectory()} or above it; give --project.");

            List<RetrocoreProject> projects = RetrocoreProject.LoadAll(path);
            List<ProjectTarget> chosen = targetName is null ? [] : BuildCommand.Select(projects, targetName, all: false);
            foreach (RetrocoreProject project in projects)
            {
                List<ProjectTranscript> transcripts = [];
                foreach (string file in ProjectTranscript.Find(project))
                {
                    try
                    {
                        ProjectTranscript transcript = ProjectTranscript.Read(file);
                        foreach (string name in transcript.Targets ?? [])
                        {
                            if (!project.TargetNames.Contains(name))
                            {
                                throw new ProjectException(
                                    $"{file}: there is no target '{name}'; the targets are {string.Join(", ", project.TargetNames)}.");
                            }
                        }

                        transcripts.Add(transcript);
                    }
                    catch (Exception exception) when (exception is ProjectException or IOException or UnauthorizedAccessException)
                    {
                        error.WriteLine(exception.Message);
                        failed++;
                    }
                }

                foreach (string name in project.TargetNames)
                {
                    List<ProjectTranscript> mine = [.. transcripts.Where(transcript => transcript.Targets?.Contains(name) != false)];
                    if (mine.Count == 0) { continue; }
                    bool named = chosen.Any(target => target.Project == project && target.Name == name);
                    if (targetName is not null && !named) { continue; }
                    if (project.InvalidTargets.FirstOrDefault(target => target.Name == name) is { } invalid)
                    {
                        error.WriteLine(invalid.Problem);
                        failed += mine.Count;
                        continue;
                    }

                    plays.Add((project.Target(name), mine));
                }
            }
        }
        catch (Exception exception)
            when (exception is ProjectException or ArgumentException or IOException or UnauthorizedAccessException or NotSupportedException)
        {
            error.WriteLine(exception.Message);
            return 1;
        }

        if (plays.Count == 0 && failed == 0)
        {
            string files = $"{ProjectTranscript.Folder}/*{ProjectTranscript.Extension}";
            output.WriteLine($"There is no transcript to play: a project's are its {files} files.");
            return 0;
        }

        int passed = 0;
        int skipped = 0;
        Dictionary<RetrocoreProject, bool> steps = [];
        foreach ((ProjectTarget target, List<ProjectTranscript> transcripts) in plays)
        {
            string name = $"{target.Project.Name}/{target.Name}";
            (TargetBuild? built, bool skip) = Build(target, steps, allowMissingMedia, output, error);
            if (built is null)
            {
                if (skip) { skipped += transcripts.Count; }
                else { failed += transcripts.Count; }
                continue;
            }

            foreach (ProjectTranscript transcript in transcripts)
            {
                string play = $"{name}: {transcript.Name}";
                try
                {
                    if (Play(target, transcript, play, error))
                    {
                        output.WriteLine($"{play}: passed ({transcript.Steps.Count} {(transcript.Steps.Count == 1 ? "step" : "steps")})");
                        passed++;
                    }
                    else
                    {
                        failed++;
                    }
                }
                catch (Exception exception)
                    when (exception is TimeoutException or IOException or InvalidOperationException or ArgumentException or UnauthorizedAccessException)
                {
                    error.WriteLine($"{play}: failed: {exception.Message}");
                    failed++;
                }
            }
        }

        output.WriteLine($"{passed} passed, {failed} failed, {skipped} skipped.");
        return failed == 0 ? 0 : 1;
    }

    // Runs a project's steps once, before its first target, and builds a target, as retrocore build does. Build is null
    // when it did not build or its media is missing; Skipped says the media was missing and --allow-missing-media given.
    private static (TargetBuild? Build, bool Skipped) Build(
        ProjectTarget target,
        Dictionary<RetrocoreProject, bool> steps,
        bool allowMissingMedia,
        TextWriter output,
        TextWriter error)
    {
        string name = $"{target.Project.Name}/{target.Name}";
        try
        {
            if (!steps.TryGetValue(target.Project, out bool stepsRan))
            {
                steps[target.Project] = false;
                ProjectSteps.Run(target.Project);
                steps[target.Project] = stepsRan = true;
            }

            if (!stepsRan)
            {
                error.WriteLine($"{name}: not played, as the project's steps failed.");
                return (null, false);
            }

            TargetBuild build = ProjectBuild.Build(target);
            if ((build.Media.Missing ?? MissingRoms(target)) is not { } missing) { return (build, false); }
            if (allowMissingMedia)
            {
                output.WriteLine($"{name}: skipped, as {missing}.");
                return (null, true);
            }

            error.WriteLine($"{name}: failed, as {missing}. Give --allow-missing-media to skip it.");
            return (null, false);
        }
        catch (Exception exception)
            when (exception is ProjectException or ArgumentException or IOException or UnauthorizedAccessException or NotSupportedException)
        {
            error.WriteLine(exception.Message);
            return (null, false);
        }
    }

    // Why a target's machine can't run, the dump of a ROM not found and the SDK having no build of
    // it, or the options asking for the dump, or null. A machine file may name their folder, so its launch says what is
    // missing.
    private static string? MissingRoms(ProjectTarget target)
    {
        if (!target.Machine.NeedsDumps || target.MachineFile is not null) { return null; }
        string machine = target.Machine.Machine;

        // The model is the machine's, which the project's options can't give.
        JsonObject options = (JsonObject)target.Options.DeepClone();
        if (target.Machine.Model is { } model) { options["model"] = model; }
        string? reason;
        try
        {
            reason = Reason(machine, options);
        }
        catch (MissingSourceException exception)
        {
            // A card's or a drive's ROM, which the SDK can't build.
            reason = exception.Message.TrimEnd('.');
        }

        return reason is null ? null : $"its machine can't run: {reason}";
    }

    private static string? Reason(string machine, JsonObject options) => machine switch
    {
        DebugMachines.Apple2 => Apple2DebugTarget.MissingRoms(options),
        DebugMachines.Apple2gs => Apple2gsDebugTarget.MissingRoms(options),
        DebugMachines.Dragon => CocoDebugTarget.MissingDragonRoms(options),
        DebugMachines.AtariSt => StDebugTarget.MissingRoms(options),
        DebugMachines.Msx => MsxDebugTarget.MissingRoms(options),
        DebugMachines.Spectrum => SpectrumDebugTarget.MissingRoms(options),
        DebugMachines.Zx81 => Zx81DebugTarget.MissingRoms(options),
        DebugMachines.JupiterAce => JupiterAceDebugTarget.MissingRoms(options),
        DebugMachines.Cpc => CpcDebugTarget.MissingRoms(options),
        DebugMachines.IbmPc when AtDebugTarget.IsAskedFor(options) => AtDebugTarget.MissingRoms(options),
        DebugMachines.IbmPc => PcDebugTarget.MissingRoms(options),
        DebugMachines.Pcjr => PcjrDebugTarget.MissingRoms(options),
        DebugMachines.Tandy1000 => Tandy1000DebugTarget.MissingRoms(options),
        _ => MacDebugTarget.MissingRoms(machine, options)
    };

    // Plays one transcript on a target, in a session of its own; false, having said why, when a step fails.
    private static bool Play(ProjectTarget target, ProjectTranscript transcript, string play, TextWriter error)
    {
        using LocalDebugClient client = new(error);
        JsonObject initialize = new() { ["adapterID"] = "retrocore" };
        if (client.Request("initialize", initialize, s_requestWait, out string? failure) is null)
        {
            error.WriteLine($"{play}: failed, as the debug session did not start: {failure}");
            return false;
        }

        JsonObject launch = new()
        {
            ["project"] = target.Project.File,
            ["target"] = target.Name,
            ["stopOnEntry"] = true,
            ["speed"] = "max",
            ["textOnly"] = true,
            ["mediaSpeedDefaults"] = new JsonObject { ["tape"] = "skip", ["disk"] = "skip" }
        };

        if (client.Request("launch", launch, s_launchWait, out failure) is null)
        {
            error.WriteLine($"{play}: failed, as the launch failed: {failure}");
            return false;
        }

        if (client.Request("configurationDone", [], s_requestWait, out failure) is null)
        {
            error.WriteLine($"{play}: failed, as the machine did not start: {failure}");
            return false;
        }

        client.Event("stopped", _ => true, s_launchWait);

        // Lines go in as the machine asks for them where the debugger recognizes its input, else as keys.
        if (client.Request("retro/input/status", [], s_requestWait, out failure) is not { } status)
        {
            error.WriteLine($"{play}: failed, as the machine's input could not be read: {failure}");
            return false;
        }

        bool guest = !transcript.Keys && (status.String("status") is "waiting" or "unknown");

        IReadOnlyList<TranscriptStep> steps = transcript.Steps;
        for (int index = 0; index < steps.Count; index++)
        {
            TranscriptStep step = steps[index];
            JsonObject stopOn;
            JsonObject? input = null;
            if (step.Input is { } typed)
            {
                string text = typed + "\n";
                if (!guest)
                {
                    // Typed as keys, the line goes in as the machine runs for the expected line after it, which says it
                    // has been read; a run's match does not take back keys typed this way. So that expected line must be
                    // new output: one already on the screen would match before a key went in.
                    if (index + 1 == steps.Count || steps[index + 1].Expect is not { } next)
                    {
                        const string Needs = "a line typed as keys needs an expected line after it, to say when it has been read";
                        Fail(error, play, transcript, step, Needs, rows: null);
                        return false;
                    }

                    if (client.Request("retro/text", [], s_requestWait, out failure) is not { } screen || Rows(screen) is not { } shown)
                    {
                        Fail(error, play, transcript, step, $"the screen could not be read to check the line after it: {failure ?? "the machine shows no text"}", rows: null);
                        return false;
                    }

                    if (shown.Any(row => row.Contains(next, Comparison(transcript))))
                    {
                        string already = $"\"{next}\", expected after it, is on the screen already, so it cannot say when the line has been read";
                        Fail(error, play, transcript, step, already, shown);
                        return false;
                    }

                    JsonObject keys = new() { ["text"] = text };
                    if (client.Request("retro/type", keys, s_requestWait, out failure) is not { } typing)
                    {
                        Fail(error, play, transcript, step, failure ?? "it could not be typed", rows: null);
                        return false;
                    }

                    // A machine that paces typing (the Apple II and III) takes keys later, so only those it cannot type at all
                    // are known here.
                    if (typing.Int("skipped") is > 0 and int skipped)
                    {
                        Fail(error, play, transcript, step, $"the machine has no key for {skipped} of its characters", rows: null);
                        return false;
                    }

                    continue;
                }

                // Typed as the machine asks, the line has been read once it asks again.
                stopOn = new JsonObject { ["kind"] = "inputDemand" };
                input = new JsonObject { ["text"] = text, ["backend"] = "guestDemand" };
            }
            else
            {
                stopOn = Contains(step.Expect ?? "");
                if (transcript.AnyCase) { stopOn["ignoreCase"] = true; }
            }

            JsonObject request = new()
            {
                ["policy"] = "scripted",
                ["stopOn"] = stopOn,
                ["maxSeconds"] = transcript.Seconds,
                ["snapshot"] = new JsonObject { ["surface"] = "visibleText" }
            };

            if (input is not null) { request["input"] = input; }
            JsonObject? reserved = client.Request("retro/runUntil", request, s_requestWait, out failure);
            if (reserved is null)
            {
                Fail(error, play, transcript, step, failure ?? "the run could not start", rows: null);
                return false;
            }

            long run = reserved.Long("runId") ?? -1;
            JsonObject result = client.Event("retro/run/result", body => body.Long("runId") == run, s_stepWait);
            string outcome = result.String("outcome") ?? "";
            if (outcome != (stopOn.String("kind") == "inputDemand" ? "inputDemand" : "matched"))
            {
                Fail(error, play, transcript, step, Why(outcome, step, transcript.Seconds), Rows(result));
                return false;
            }
        }

        return true;
    }

    private static StringComparison Comparison(ProjectTranscript transcript) =>
        transcript.AnyCase ? StringComparison.OrdinalIgnoreCase : StringComparison.Ordinal;

    private static JsonObject Contains(string text) => new() { ["kind"] = "screenContains", ["contains"] = text };

    private static string Why(string outcome, TranscriptStep step, int seconds)
    {
        string time = seconds == 1 ? "1 second" : $"{seconds} seconds";
        return outcome switch
        {
            "cycleBudgetExceeded" when step.Expect is null =>
                $"the machine did not read it and ask again in {time} of its time (a program that reads the keyboard itself needs the transcript's input: keys)",
            "cycleBudgetExceeded" => $"it did not show in {time} of the machine's time",
            "inputNotAccepted" => "the machine did not take the line typed",
            _ => $"the run ended: {outcome}"
        };
    }

    // A text snapshot's rows, from a run's result or from retro/text itself.
    private static List<string>? Rows(JsonObject result) =>
        (result["snapshot"] as JsonObject ?? result)["rows"] is JsonArray rows
            ? [.. rows.Select(row => row is JsonValue value && value.TryGetValue(out string? text) ? text.TrimEnd() : "")]
            : null;

    private static void Fail(TextWriter error, string play, ProjectTranscript transcript, TranscriptStep step, string why, List<string>? rows)
    {
        string what = step.Expect is { } text
            ? $"expected \"{text}\" on the screen{(step.Input is { } typed ? $" after typing \"{typed}\"" : "")}"
            : $"typed \"{step.Input}\"";

        error.WriteLine($"{play}: failed at {transcript.Path}({step.Line}): {what}, but {why}.");
        if (rows is null) { return; }
        error.WriteLine("  The screen:");
        int last = rows.FindLastIndex(row => row.Length != 0);
        foreach (string row in rows.Take(last + 1)) { error.WriteLine($"  | {row}"); }
    }
}
