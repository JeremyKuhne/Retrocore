// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Hosting.Project;
using System.Text.Json;
using System.Text.Json.Nodes;
using DefineList = System.Collections.Generic.IReadOnlyList<System.Collections.Generic.KeyValuePair<string, long>>;

namespace Retrocore.Debug.Project;

/// <summary>
///  A template <c>retrocore new</c> and <c>retrocore init</c> start a project from: a CPU family's program, its
///  platform folders, and the machine families it builds for, each with the environments its targets can use.
/// </summary>
/// <remarks>
///  <para>
///   A template is a folder of the SDK's <c>templates/</c>, such as <c>Sdk/1/templates/6502/</c>, with a
///   <c>template.json</c>; <c>templates/common/</c> holds the repository's files every template shares.
///   <c>sdk/1/templates/README.md</c> is the contract.
///  </para>
/// </remarks>
internal sealed class ProjectTemplate
{
    /// <summary>
    ///  The name of a template's description file.
    /// </summary>
    internal const string FileName = "template.json";

    /// <summary>
    ///  The name of the folder of files every template shares.
    /// </summary>
    internal const string CommonFolder = "common";

    private static readonly JsonDocumentOptions s_json = new()
    {
        CommentHandling = JsonCommentHandling.Skip,
        AllowTrailingCommas = true
    };

    private static readonly Dictionary<string, DefineList> s_noDefines = [];

    private ProjectTemplate(string name, string directory) => (Name, Directory) = (name, directory);

    /// <summary>
    ///  Gets the SDK's templates folder beside the host.
    /// </summary>
    internal static string DefaultRoot => Path.Join(SdkModules.SdkDirectory, RetrocoreProject.SdkVersions[^1], "templates");

    /// <summary>
    ///  Gets the template's name, its folder's: the CPU family it is for, such as <c>6502</c>.
    /// </summary>
    internal string Name { get; }

    /// <summary>
    ///  Gets the template's folder.
    /// </summary>
    internal string Directory { get; }

    /// <summary>
    ///  Gets what the template makes, in a line.
    /// </summary>
    internal string Description { get; private set; } = "";

    /// <summary>
    ///  Gets the project's <c>cpu</c>.
    /// </summary>
    internal string Cpu { get; private set; } = "";

    /// <summary>
    ///  Gets the project's <c>sources</c>.
    /// </summary>
    internal IReadOnlyList<string> Sources { get; private set; } = [];

    /// <summary>
    ///  Gets the project's <c>entry</c>, or null for none.
    /// </summary>
    internal string? Entry { get; private set; }

    /// <summary>
    ///  Gets the project's <c>defines</c>, in the template's order.
    /// </summary>
    internal DefineList Defines { get; private set; } = [];

    /// <summary>
    ///  Gets the lines of the README's notes on how the project is laid out, each a bullet's text or its next line's,
    ///  for what the template's sources add, such as a build switch.
    /// </summary>
    internal IReadOnlyList<string> Notes { get; private set; } = [];

    /// <summary>
    ///  Gets the README's example of a target to add: an entry of <c>retrocore.json</c>'s <c>targets</c>, or empty for
    ///  none.
    /// </summary>
    internal string Example { get; private set; } = "";

    /// <summary>
    ///  Gets the machine families the template builds for, in its order.
    /// </summary>
    internal IReadOnlyList<TemplateFamily> Families { get; private set; } = [];

    /// <summary>
    ///  Gets the defines a machine's targets add, by its catalog id.
    /// </summary>
    internal IReadOnlyDictionary<string, DefineList> MachineDefines { get; private set; } = s_noDefines;

    /// <summary>
    ///  Gets every template in a templates folder, by name.
    /// </summary>
    /// <param name="root">The templates folder.</param>
    /// <returns>The templates, in ordinal order of their names.</returns>
    /// <exception cref="ProjectException">A template's file is malformed.</exception>
    internal static List<ProjectTemplate> LoadAll(string root) =>
        !System.IO.Directory.Exists(root)
            ? []
            : [
                .. System.IO.Directory.EnumerateDirectories(root)
                    .Where(folder => File.Exists(Path.Join(folder, FileName)))
                    .Order(StringComparer.Ordinal)
                    .Select(folder => Load(Path.GetFileName(folder), folder))
            ];

    /// <summary>
    ///  Finds the target a name means: a family's own name or the catalog id of one of its machines, either followed by
    ///  <c>:</c> and an environment of the family's, such as <c>apple2:prodos</c>; with no environment, the first of the
    ///  family's that builds for the machine.
    /// </summary>
    /// <param name="name">The name, such as <c>apple2</c>, <c>apple2-iie</c> or <c>apple2-iie:prodos</c>.</param>
    /// <returns>
    ///  The family, the environment and the machine the name means; null when the template has no such machine.
    /// </returns>
    /// <exception cref="ProjectException">
    ///  The family has no such environment, or it does not build for the machine.
    /// </exception>
    internal (TemplateFamily Family, TemplateEnvironment Environment, CatalogMachine Machine)? FindMachine(string name)
    {
        int colon = name.IndexOf(':', StringComparison.Ordinal);
        string machineName = colon < 0 ? name : name[..colon];
        string? environmentName = colon < 0 ? null : name[(colon + 1)..];
        TemplateFamily? family = Families.FirstOrDefault(family => family.Name == machineName);
        CatalogMachine? machine = family is not null ? null : CatalogMachine.Find(machineName);
        family ??= machine is null ? null : Families.FirstOrDefault(owner => owner.Name == machine.Family);
        if (family is null) { return null; }

        TemplateEnvironment? environment;
        if (environmentName is null)
        {
            // A family named alone is its first environment, on the machine its name means there.
            environment = machine is null ? family.Environments[0] : family.EnvironmentFor(machine.Id);
            machine ??= environment is null ? null : CatalogMachine.Find(environment.Machine);
        }
        else
        {
            environment = family.Environments.FirstOrDefault(environment => environment.Name == environmentName)
                ?? throw new ProjectException(
                    $"The {Name} template's {family.Name} has no environment '{environmentName}'; it has {string.Join(", ", family.Environments.Select(environment => environment.Name))}.");

            machine ??= CatalogMachine.Find(environment.Machine);
        }

        if (environmentName is not null && machine is not null && environment is not null && !environment.Machines.Contains(machine.Id))
        {
            throw new ProjectException(
                $"The {Name} template's {family.Name} environment {environment.Name} does not build for {machine.Id}; it builds for {string.Join(", ", environment.Machines)}.");
        }

        if (machine is null || environment is null || !environment.Machines.Contains(machine.Id))
        {
            throw new ProjectException(
                $"The {Name} template builds '{name}' in none of its {family.Name} environments; {string.Join("; ", family.Environments.Select(environment => $"{environment.Name} builds for {string.Join(", ", environment.Machines)}"))}.");
        }

        return (family, environment, machine);
    }

    private static ProjectTemplate Load(string name, string directory)
    {
        string file = Path.Join(directory, FileName);
        JsonObject json = JsonNode.Parse(File.ReadAllText(file), documentOptions: s_json) as JsonObject
            ?? throw new ProjectException($"{file}: a template is a JSON object.");

        ProjectTemplate template = new(name, directory)
        {
            Description = Text(file, json, "description"),
            Cpu = Text(file, json, "cpu"),
            Sources = json["sources"] is JsonArray sources
                ? [.. sources.Select(source => source?.GetValueKind() == JsonValueKind.String
                    ? source.GetValue<string>()
                    : throw new ProjectException($"{file}: 'sources' lists text."))]
                : throw new ProjectException($"{file}: a template gives 'sources'."),
            Entry = json["entry"] is null ? null : Text(file, json, "entry"),
            Notes = json["notes"] is null
                ? []
                : json["notes"] is JsonArray notes
                    ? [.. notes.Select(note => note?.GetValueKind() == JsonValueKind.String
                        ? note.GetValue<string>()
                        : throw new ProjectException($"{file}: 'notes' lists text."))]
                    : throw new ProjectException($"{file}: 'notes' lists text."),
            Example = json["example"] is null ? "" : Text(file, json, "example"),
            Defines = ReadDefines(file, json["defines"])
        };

        if (json["families"] is not JsonObject families || families.Count == 0)
        {
            throw new ProjectException($"{file}: a template gives 'families', at least one.");
        }

        List<TemplateFamily> list = [];
        foreach ((string family, JsonNode? value) in families)
        {
            if (value is not JsonObject entry)
            {
                throw new ProjectException($"{file}: family '{family}' is an object.");
            }

            string machine = Text(file, entry, "machine");
            if (CatalogMachine.Find(machine) is not { } own || own.Family != family)
            {
                throw new ProjectException($"{file}: family '{family}' names '{machine}', which is not one of its machines.");
            }

            if (entry["environments"] is not JsonArray environments || environments.Count == 0)
            {
                throw new ProjectException($"{file}: family '{family}' gives 'environments', at least one.");
            }

            List<TemplateEnvironment> parsed = [];
            foreach (JsonNode? node in environments)
            {
                parsed.Add(ReadEnvironment(file, family, machine, node as JsonObject
                    ?? throw new ProjectException($"{file}: each of family '{family}''s environments is an object.")));
            }

            // Each environment is reached by its name and gives targets by its suffix, so neither repeats in a family.
            if (parsed.Select(environment => environment.Name).Distinct().Count() != parsed.Count
                || parsed.Select(environment => environment.Suffix).Distinct().Count() != parsed.Count)
            {
                throw new ProjectException($"{file}: family '{family}' gives an environment or a suffix twice.");
            }

            list.Add(new TemplateFamily(family, machine, parsed));
        }

        template.Families = list;

        Dictionary<string, DefineList> machineDefines = [];
        if (json["machineDefines"] is JsonObject byMachine)
        {
            foreach ((string machine, JsonNode? defines) in byMachine)
            {
                machineDefines[machine] = ReadDefines(file, defines);
            }
        }

        template.MachineDefines = machineDefines;
        return template;
    }

    // An environment of a family's: what it is, its targets' suffix, the machine the family's name means in it (the
    // family's own unless it gives another), and the family's machines it builds for, which must include that one.
    private static TemplateEnvironment ReadEnvironment(string file, string family, string familyMachine, JsonObject entry)
    {
        string name = Text(file, entry, "environment");
        string machine = entry["machine"] is null ? familyMachine : Text(file, entry, "machine");
        TargetEnvironment environment = TargetEnvironment.Find(name)
            ?? throw new ProjectException($"{file}: family '{family}' gives '{name}', which is not an environment that builds; those are {TargetEnvironment.BuiltPhrase}.");

        List<string> machines =
        [
            .. CatalogMachine.All
                .Where(candidate => candidate.Family == family && ProjectTarget.Runs(candidate, name) && environment.BuildsFor(candidate))
                .Select(candidate => candidate.Id)
        ];

        if (!machines.Contains(machine))
        {
            throw new ProjectException($"{file}: family '{family}''s '{name}' does not build for '{machine}'.");
        }

        JsonObject? options = entry["options"] switch
        {
            null => null,
            JsonObject given => given,
            _ => throw new ProjectException($"{file}: family '{family}''s '{name}' gives 'options' that are no object.")
        };

        return new TemplateEnvironment(name, Text(file, entry, "suffix"), machine, machines)
        {
            Options = options
        };
    }

    private static string Text(string file, JsonObject json, string field) =>
        json[field] is { } node && node.GetValueKind() == JsonValueKind.String && node.GetValue<string>().Length != 0
            ? node.GetValue<string>()
            : throw new ProjectException($"{file}: '{field}' must be text.");

    private static List<KeyValuePair<string, long>> ReadDefines(string file, JsonNode? node)
    {
        if (node is null) { return []; }
        if (node is not JsonObject defines)
        {
            throw new ProjectException($"{file}: defines are an object of numbers.");
        }

        return
        [
            .. defines.Select(define => define.Value?.GetValueKind() == JsonValueKind.Number && define.Value.AsValue().TryGetValue(out long value)
                ? KeyValuePair.Create(define.Key, value)
                : throw new ProjectException($"{file}: define '{define.Key}' must be a whole number."))
        ];
    }
}
