// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Debug.Language;
using Retrocore.Documentation;
using Retrocore.Hosting;
using Retrocore.Hosting.Project;
using Retrocore.Isa;

namespace Retrocore.Debug.Project;

/// <summary>
///  <c>retrocore build [--target name|--all] [--project path] [--warnings-as-errors] [--allow-missing-media]</c>:
///  builds a project's targets as <see cref="ProjectBuild"/> does.
/// </summary>
/// <remarks>
///  <para>
///   The project is the <c>retrocore.json</c> that <c>--project</c> names (a file or its folder), or else the nearest
///   one in the current folder or above it. A root file builds its projects' targets, and <c>--target</c> takes a
///   target's name or <c>project/target</c>. Without <c>--target</c> or <c>--all</c>, the only target there is builds.
///   Each target's lines, its binary and what its environment wrote, or its errors, are printed as it builds; with
///   <c>--all</c> the rest still build after one fails. A target the file gets wrong (an unknown machine, an
///   environment its machine does not run, a field it cannot have) fails alone, before the others build with
///   <c>--all</c>, and when it is the one named; it never stops another's build. A target whose machine the SDK has no
///   memory map or machine header for yet gets a <c>note:</c> line saying so. A target whose image needs boot media
///   that is not found fails, naming what is missing, unless <c>--allow-missing-media</c> asks for the program alone.
///   The build includes the SDK beside the host; <c>--sdk-roms</c>, which the host reads for every command, is accepted
///   but changes only where machines load their ROMs.
///  </para>
///  <para>
///   A target that builds prints its warnings, as <c>path(line): warning rule: message</c>: the assembler's
///   (<c>.warning</c>, an NMOS <c>JMP ($xxFF)</c>), the static analyses' (<c>keeps</c>, <c>uses</c>, and as
///   <c>info</c>, <c>never-taken</c> and <c>unreachable</c>) and each use of a deprecated definition
///   (<c>deprecated</c>), less what the sources' <c>ignore=</c> exclusions turn off; and its BASIC sources' warnings
///   (<c>basic</c>), such as a line longer than the machine's input takes, which no exclusion turns off. After the
///   last target, when no target was left out, failed to build or failed its check, an exclusion of the assembler's
///   rules that no target reading its file used is information (<see cref="BuildLint"/>). Warnings do not fail the
///   build unless <c>--warnings-as-errors</c> is given.
///  </para>
/// </remarks>
internal static class BuildCommand
{
    private const string Usage =
        "Usage: retrocore build [--target name|--all] [--project path] [--warnings-as-errors] [--allow-missing-media]";

    /// <summary>
    ///  Runs the command.
    /// </summary>
    /// <param name="args">The arguments after <c>build</c>.</param>
    /// <param name="output">Where each built target's line goes.</param>
    /// <param name="error">Where errors go.</param>
    /// <returns>
    ///  0 when every target built; 1 when one failed, or had warnings with <c>--warnings-as-errors</c>, or the project
    ///  could not be read or the target chosen; 2 for wrong arguments.
    /// </returns>
    internal static int Run(string[] args, TextWriter output, TextWriter error)
    {
        string? targetName = null;
        string? projectPath = null;
        bool all = false;
        bool warningsAsErrors = false;
        bool allowMissingMedia = false;
        for (int index = 0; index < args.Length; index++)
        {
            switch (args[index])
            {
                case "--all":
                    all = true;
                    break;
                case "--warnings-as-errors":
                    warningsAsErrors = true;
                    break;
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

        if (all && targetName is not null)
        {
            error.WriteLine("Give --target or --all, not both.");
            error.WriteLine(Usage);
            return 2;
        }

        List<ProjectTarget> targets;
        List<InvalidTarget> invalid = [];
        bool everyTarget;
        try
        {
            string path = projectPath
                ?? Find(Directory.GetCurrentDirectory())
                ?? throw new ProjectException(
                    $"There is no {RetrocoreProject.FileName} in {Directory.GetCurrentDirectory()} or above it; give --project.");

            List<RetrocoreProject> projects = RetrocoreProject.LoadAll(path);
            targets = Select(projects, targetName, all);
            if (all) { invalid = [.. projects.SelectMany(project => project.InvalidTargets)]; }
            everyTarget = targets.Count == projects.Sum(project => project.Targets.Count)
                && projects.All(project => project.InvalidTargets.Count == 0);
        }
        catch (Exception exception)
            when (exception is ProjectException or ArgumentException or IOException or UnauthorizedAccessException or NotSupportedException)
        {
            // A path the system cannot take, such as an empty one, is an ArgumentException.
            error.WriteLine(exception.Message);
            return 1;
        }

        // Each project's steps run once, before its first target that can build, and what they print is shown once. When
        // they fail, the error is shown once and the project's other targets are not built.
        int failed = 0;
        Dictionary<RetrocoreProject, bool> steps = [];

        // The documentation of the files the targets share, read once for the warnings, and what each exclusion did.
        // A target left out may need an exclusion the others don't, so none is reported unused.
        BuildLint lint = new();
        if (!everyTarget) { lint.Failed(); }

        // A target the file gets wrong fails alone, first, and the rest still build.
        foreach (InvalidTarget target in invalid)
        {
            error.WriteLine(target.Problem);
            failed++;
        }

        foreach (ProjectTarget target in targets)
        {
            if (steps.TryGetValue(target.Project, out bool stepsRan) && !stepsRan)
            {
                error.WriteLine($"{target.Project.Name}/{target.Name}: not built, as the project's steps failed.");
                lint.Failed();
                failed++;
                continue;
            }

            try
            {
                if (!steps.ContainsKey(target.Project) && Supported(target))
                {
                    steps[target.Project] = false;
                    List<StepResult> results = ProjectSteps.Run(target.Project);
                    steps[target.Project] = true;
                    Report(target.Project, results, output);
                }

                // A target that will not build for what it uses gets its error alone.
                if (Supported(target))
                {
                    foreach (string gap in target.SdkGaps(SdkModules.SdkDirectory))
                    {
                        output.WriteLine($"{target.Project.Name}/{target.Name}: note: {gap}.");
                    }
                }

                TargetBuild build = ProjectBuild.Build(target);
                Report(target.Project, build.Steps, output);
                (int start, byte[] bytes) = ProjectBuild.Image(build);
                string name = $"{target.Project.Name}/{target.Name}";
                output.WriteLine(
                    $"{name}: {build.Binary} (${start:X4}-${start + bytes.Length - 1:X4}, {bytes.Length} {(bytes.Length == 1 ? "byte" : "bytes")}, entry ${build.Entry:X4})");

                TargetMedia media = build.Media;
                if (media.File is { } file) { output.WriteLine($"{name}: {file} ({media.FileKind})"); }
                if (media.Image is { } image) { output.WriteLine($"{name}: {image} ({media.ImageKind})"); }
                if (media.Note is { } note) { output.WriteLine($"{name}: {note}"); }
                if (media.Missing is { } missing)
                {
                    // The program built, but not the image the target boots: a failure unless only the program is wanted.
                    if (allowMissingMedia)
                    {
                        output.WriteLine($"{name}: no image, as {missing}.");
                    }
                    else
                    {
                        error.WriteLine($"{name}: failed, as {missing}. Give --allow-missing-media to build the program alone.");
                        failed++;
                    }
                }

                if (Warn(build, output, error, lint) != 0 && warningsAsErrors)
                {
                    error.WriteLine($"{name}: failed, as it has warnings and --warnings-as-errors was given.");
                    failed++;
                }
            }
            catch (Exception exception)
                when (exception is ProjectException or ArgumentException or IOException or UnauthorizedAccessException or NotSupportedException)
            {
                error.WriteLine(exception.Message);
                lint.Failed();
                failed++;
            }
        }

        lint.ReportUnused(output);
        return failed == 0 ? 0 : 1;
    }

    // Prints a built target's warnings, in file and line order, and returns how many; the information on unused
    // exclusions waits for the last target (BuildLint.ReportUnused). A fault in checking the assembler's or the BASIC
    // sources' warnings is reported, keeps the other's, and leaves the target built.
    private static int Warn(TargetBuild build, TextWriter output, TextWriter error, BuildLint lint)
    {
        List<DocumentationDiagnostic> found;
        try
        {
            // The module, not the model, is the one the editor gives the target's root, <project>.<target>.s.
            string module = SourceAnalysis.ModuleOf($"{build.Target.Project.Name}.{build.Target.Name}");
            DocumentationSet documentation = AssemblyLint.Documentation(build.Result, module, lint.Parsed);
            HashSet<string> macro10 = [with(StringComparer.OrdinalIgnoreCase)];
            foreach (TargetSourceFile source in build.Sources.Where(source => source.Dialect == AssemblyDialect.Macro10))
            {
                macro10.Add(Path.GetFullPath(source.Path));
            }

            InstructionSet cpu = CpuCatalog.InstructionSets[build.Target.Cpu.AssemblerName];
            found = AssemblyLint.Check(build.Result, documentation, cpu: cpu, macro10: macro10.Contains);
            lint.Checked(documentation, found);
        }
        catch (Exception exception)
        {
            error.WriteLine($"{build.Target.Project.Name}/{build.Target.Name}: its warnings could not be checked: {exception.Message}");
            lint.Failed();
            found = [];
        }

        // The BASIC sources' warnings are checked apart, so a fault in either check leaves the other's warnings.
        try
        {
            found.AddRange(BasicSources.Warnings(build.Target));
        }
        catch (Exception exception)
        {
            error.WriteLine($"{build.Target.Project.Name}/{build.Target.Name}: its BASIC warnings could not be checked: {exception.Message}");
        }

        List<DocumentationDiagnostic> warnings = [.. found
            .Where(diagnostic => diagnostic.Rule != DocumentationRules.Exclusion)
            .OrderBy(diagnostic => diagnostic.Path, StringComparer.OrdinalIgnoreCase)
            .ThenBy(diagnostic => diagnostic.Line)];

        foreach (DocumentationDiagnostic diagnostic in warnings) { output.WriteLine(BuildLint.Line(diagnostic)); }
        return warnings.Count(diagnostic => diagnostic.Severity == DocumentationSeverity.Warning);
    }

    // Each step that ran, with what it read and wrote and what it printed.
    private static void Report(RetrocoreProject project, IEnumerable<StepResult> results, TextWriter output)
    {
        string Relative(string path) => Path.GetRelativePath(project.Directory, path).Replace('\\', '/');
        foreach (StepResult step in results.Where(step => step.Ran))
        {
            string files = string.Join(", ", step.Step.Inputs.Select(Relative)) + " -> " + string.Join(", ", step.Step.Outputs.Select(Relative));
            output.WriteLine($"{project.Name}: ran {Relative(step.Step.Tool)} ({files})");
            if (step.Output.Length != 0) { output.Write(step.Output); }
        }
    }

    // Whether a target builds at all, so its project's steps are worth running for it.
    private static bool Supported(ProjectTarget target)
    {
        try
        {
            target.RequireSupported();
            return true;
        }
        catch (ProjectException)
        {
            return false;
        }
    }

    /// <summary>
    ///  Finds the nearest project file in a folder or above it.
    /// </summary>
    /// <param name="folder">The folder to start in.</param>
    /// <returns>The file's path, or null when there is none.</returns>
    internal static string? Find(string folder)
    {
        for (string? current = Path.GetFullPath(folder); current is not null; current = Path.GetDirectoryName(current))
        {
            string file = Path.Join(current, RetrocoreProject.FileName);
            if (File.Exists(file)) { return file; }
        }

        return null;
    }

    /// <summary>
    ///  Chooses the targets to build.
    /// </summary>
    /// <param name="projects">The projects loaded.</param>
    /// <param name="name">The target named, or null.</param>
    /// <param name="all">Whether every target builds.</param>
    /// <returns>The targets, in the projects' and their files' order.</returns>
    /// <exception cref="ProjectException">
    ///  No target, or more than one, is the one meant, or the one meant is invalid (the message is its problem).
    /// </exception>
    /// <remarks>
    ///  <para>
    ///   With <paramref name="all"/>, the targets are the valid ones; the projects'
    ///   <see cref="RetrocoreProject.InvalidTargets"/> are the rest. Otherwise an invalid target is chosen as a valid
    ///   one is, and fails with its problem.
    ///  </para>
    /// </remarks>
    internal static List<ProjectTarget> Select(IReadOnlyList<RetrocoreProject> projects, string? name, bool all)
    {
        List<ProjectTarget> every = [.. projects.SelectMany(project => project.Targets)];
        if (all) { return every; }

        // Every target the files give, valid or not, in the projects' and their files' order.
        List<(RetrocoreProject Project, string Name)> given = [];
        foreach (RetrocoreProject project in projects)
        {
            given.AddRange(project.TargetNames.Select(target => (project, target)));
        }

        string names = string.Join(", ", given.Select(target => Qualified(target.Project, target.Name)));
        List<(RetrocoreProject Project, string Name)> named = name is null
            ? given
            : [.. given.Where(target => target.Name == name || Qualified(target.Project, target.Name) == name)];

        return named.Count switch
        {
            // Target throws an invalid target's problem.
            1 => [named[0].Project.Target(named[0].Name)],
            _ when given.Count == 0 => throw new ProjectException(
                "There is no target to build: the project's are ROMs, which a machine that has them builds when it starts."),
            _ when name is null => throw new ProjectException($"Give --target name or --all; the targets are {names}."),
            0 => throw new ProjectException($"There is no target '{name}'; the targets are {names}."),
            _ => throw new ProjectException(
                $"The projects {string.Join(" and ", named.Select(target => target.Project.Name))} each have a target '{name}'; name it as project/target, or give that project's own retrocore.json.")
        };
    }

    private static string Qualified(RetrocoreProject project, string target) => $"{project.Name}/{target}";
}