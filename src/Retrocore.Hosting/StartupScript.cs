// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  What to type into a machine as it starts, so that software loads and runs by itself: the <c>startup</c> of a debug
///  launch or a machine file.
/// </summary>
/// <param name="Steps">The steps, in order.</param>
/// <remarks>
///  <para>
///   It is a fixed list of steps, not a language: it can wait and type, and reaches nothing outside the machine. A script from
///   someone else is therefore no more than a person at the machine's keyboard.
///  </para>
/// </remarks>
internal record StartupScript(IReadOnlyList<StartupStep> Steps)
{
    /// <summary>
    ///  The option of a debug launch or a machine file that has the script.
    /// </summary>
    internal const string Option = "startup";

    // How long a step waits when it does not say, in the machine's own time: a tape takes minutes to load.
    private const double DefaultLimit = 600;

    /// <summary>
    ///  Gets the start of a line that stays at the foot of the screen, below the prompt, or null when there is none.
    /// </summary>
    internal string? Footer { get; init; }

    /// <summary>
    ///  Gets whether the script ends once a command it typed leaves the screen, as the program it loaded has then taken it.
    /// </summary>
    internal bool EndsWhenTaken { get; init; }

    /// <summary>
    ///  Reads a machine's script.
    /// </summary>
    /// <param name="configuration">The machine's configuration: a debug launch, or a machine file's.</param>
    /// <returns>The script, or null when it has none.</returns>
    /// <exception cref="ArgumentException">The script cannot be understood.</exception>
    internal static StartupScript? Read(JsonObject configuration)
    {
        if (configuration[Option] is not { } value) { return null; }
        if (value is not JsonObject startup)
        {
            throw new ArgumentException($"{Option} must be an object, with type or steps.");
        }

        Refuse(startup, "", "type", "steps");
        string machine = configuration["machine"] is JsonValue named && named.TryGetValue(out string? id) ? id : DebugMachines.Apple2;
        (string? prompt, string? footer) = Prompt(machine);
        return (startup["type"], startup["steps"]) switch
        {
            (JsonArray { Count: > 0 } lines, null) => new(
                [.. lines.Select((line, index) => new StartupStep(
                    prompt ?? throw new ArgumentException($"{Option}.type is not for this machine, which has no one prompt. Use steps."),
                    Text(line, $"type[{index}]") + "\n"))])
            {
                Footer = footer
            },
            (null, JsonArray { Count: > 0 } steps) => new([.. steps.Select(Step)]) { Footer = footer },
            _ => throw new ArgumentException($"{Option} must have either type, a list of lines, or steps, a list of steps."),
        };
    }

    private static StartupStep Step(JsonNode? value, int index)
    {
        string name = $".steps[{index}]";
        if (value is not JsonObject step) { throw new ArgumentException($"{Option}{name} must be an object."); }
        Refuse(step, name, "prompt", "screen", "seconds", "type", "limit");
        double? seconds = Seconds(step["seconds"], $"{name}.seconds");
        double? limit = Seconds(step["limit"], $"{name}.limit");
        if (limit <= seconds) { throw new ArgumentException($"{Option}{name}.limit must be more than its seconds."); }
        StartupStep read = new(
            step["prompt"] is { } prompt ? Text(prompt, $"steps[{index}].prompt") : null,
            step["type"] is { } type ? Text(type, $"steps[{index}].type") : null)
        {
            Screen = step["screen"] is { } screen ? Text(screen, $"steps[{index}].screen") : null,
            Seconds = seconds ?? 0,
            Limit = limit ?? ((seconds ?? 0) + DefaultLimit),
        };

        return read is { Prompt: null, Screen: null, Seconds: 0, Text: null }
            ? throw new ArgumentException($"{Option}{name} has nothing to wait for or type.")
            : read;
    }

    // What a newer version's script does is not left out, as what follows would then be typed at the wrong time.
    private static void Refuse(JsonObject given, string name, params string[] known)
    {
        if (given.Select(entry => entry.Key).FirstOrDefault(key => !known.Contains(key)) is { } unknown)
        {
            throw new ArgumentException($"{Option}{name} has {unknown}, which is none of {string.Join(", ", known)}.");
        }
    }

    private static string Text(JsonNode? value, string name) =>
        value is JsonValue json && json.TryGetValue(out string? text) && text.Length != 0
            ? text
            : throw new ArgumentException($"{Option}.{name} must be text.");

    private static double? Seconds(JsonNode? value, string name) => value is null
        ? null
        : value is JsonValue json && json.TryGetValue(out double seconds) && double.IsFinite(seconds) && seconds > 0
            ? seconds
            : throw new ArgumentException($"{Option}{name} must be a number of seconds.");

    // The prompt at which each machine takes a command, and the line that stays below it: BASIC's, and that of the system
    // its disks start, as the machine's guide under docs shows them.
    private static (string? Prompt, string? Footer) Prompt(string machine) => machine switch
    {
        DebugMachines.Apple2 or DebugMachines.Apple2e or DebugMachines.Apple2gs => ("]|>|*|A>", null),
        DebugMachines.Apple3 => (")|A>", null),
        DebugMachines.C64 or DebugMachines.C128 or DebugMachines.Vic20 or DebugMachines.Pet => ("READY.", null),
        DebugMachines.Coco or DebugMachines.Dragon => ("OK", null),
        DebugMachines.Trs80Model1 or DebugMachines.Trs80Model3 or DebugMachines.Trs80Model4 => (">|TRSDOS Ready|LDOS Ready|LS-DOS Ready", null),
        DebugMachines.Trs80Model100 => ("Ok", null),
        DebugMachines.Msx => ("Ok", "color "),
        DebugMachines.Cpc => ("Ready", null),
        DebugMachines.IbmPc or DebugMachines.Pcjr or DebugMachines.Tandy1000 => ("Ok|A>|A:\\>|C>|C:\\>", "1LIST"),
        DebugMachines.Bbc => (">", null),
        DebugMachines.Atari => ("READY", null),
        DebugMachines.Altair => ("OK|A>", null),
        DebugMachines.Kaypro2 or DebugMachines.Imsai => ("A>|B>", null),
        _ => (null, null),
    };
}
