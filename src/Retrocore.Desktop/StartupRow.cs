// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.Text.Json.Nodes;

namespace Retrocore.Desktop;

/// <summary>
///  A row of a startup script, in the editor of how a release starts: one thing to wait for or to type.
/// </summary>
/// <param name="Kind">What it does.</param>
/// <param name="Text">What it waits for or types, as the editor shows it.</param>
/// <param name="Step">
///  The number of the script's step it was read from, whose rows stay one step, or null for a row that was added.
/// </param>
/// <param name="Limit">The longest the step waits, in seconds, as the script had it, or null.</param>
internal sealed record StartupRow(StartupRowKind Kind, string Text, int? Step = null, double? Limit = null)
{
    // What stands for Enter among keys, as a text box has one line.
    private const char Enter = '↵';

    /// <summary>
    ///  Reads the rows of a script.
    /// </summary>
    /// <param name="startup">The start's <c>startup</c>, or null.</param>
    /// <returns>Its rows; for a list of lines, a wait for the prompt before each is left out.</returns>
    internal static List<StartupRow> Read(JsonObject? startup)
    {
        List<StartupRow> rows = [];
        if (startup?["type"] is JsonArray lines)
        {
            return [.. lines.Select(line => new StartupRow(StartupRowKind.Line, line?.ToString() ?? ""))];
        }

        int step = 0;
        foreach (JsonObject each in (startup?["steps"] as JsonArray ?? []).OfType<JsonObject>())
        {
            double? limit = each["limit"] is JsonValue value && value.TryGetValue(out double seconds) ? seconds : null;
            Add(StartupRowKind.Prompt, each["prompt"]?.ToString());
            Add(StartupRowKind.Screen, each["screen"]?.ToString());
            Add(StartupRowKind.Seconds, each["seconds"]?.ToString());
            if (each["type"]?.ToString() is { } text)
            {
                // A line is what ends with Enter and has no other.
                bool isLine = text.Length != 0 && text.IndexOf('\n') == text.Length - 1;
                Add(isLine ? StartupRowKind.Line : StartupRowKind.Keys, isLine ? text[..^1] : text.Replace('\n', Enter));
            }

            step++;

            void Add(StartupRowKind kind, string? text)
            {
                if (text is not null) { rows.Add(new(kind, text, step, limit)); }
            }
        }

        return rows;
    }

    /// <summary>
    ///  Writes rows as a script of steps. What is typed goes in the step with the wait before it,
    ///  unless it had a step of its own.
    /// </summary>
    /// <param name="rows">The rows.</param>
    /// <returns>The start's <c>startup</c>, or null for no rows.</returns>
    internal static JsonObject? Write(IReadOnlyList<StartupRow> rows)
    {
        if (rows.Count == 0) { return null; }
        JsonArray steps = [];
        JsonObject step = [];
        int? of = null;
        foreach (StartupRow row in rows)
        {
            string key = row.Kind switch
            {
                StartupRowKind.Prompt => "prompt",
                StartupRowKind.Screen => "screen",
                StartupRowKind.Seconds => "seconds",
                _ => "type"
            };

            // Waits are one step only where they were: one after another is not the same as all at once. What is typed
            // stays in a step of its own where it had one, and else goes with the wait before it.
            bool isSame = row.Step == of ? row.Step is not null || key == "type" : key == "type" && (row.Step is null || of is null);
            if (step.Count == 0 || step.ContainsKey("type") || step.ContainsKey(key) || !isSame)
            {
                step = [];
                steps.Add((JsonNode)step);
            }

            of = row.Step;
            step[key] = row.Kind switch
            {
                StartupRowKind.Seconds => Seconds(row.Text) is { } seconds
                    ? (JsonNode)seconds
                    : row.Text,
                StartupRowKind.Line => (row.Text.EndsWith(Enter) ? row.Text[..^1] : row.Text).Replace(Enter, '\n') + "\n",
                StartupRowKind.Keys => row.Text.Replace(Enter, '\n'),
                _ => row.Text
            };

            // A limit is of the step's waits.
            if (row.Limit is { } limit && (key != "type" || step.Count == 1)) { step["limit"] = limit; }
        }

        return new() { ["steps"] = steps };

        // What is no number stays as it is typed, and is said to be none. A comma would else separate thousands.
        static double? Seconds(string text) =>
            double.TryParse(text, NumberStyles.Float, CultureInfo.InvariantCulture, out double seconds) && double.IsFinite(seconds) ? seconds : null;
    }
}
