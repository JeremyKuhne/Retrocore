// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;
using Retrocore.Hosting.Project;

namespace Retrocore.Debug.Project;

/// <summary>
///  An environment a target's program runs in: how it is loaded and started, and the file and image it is built as.
/// </summary>
/// <remarks>
///  <para>
///   The build assembles every environment's program the same way, at its memory map's load address, and writes the
///   binary; the environment then writes its own file and its image beside it (<see cref="Write"/>). Each says which
///   of a target's <c>files</c>, <c>image</c> and <c>bootImage</c> it takes, and a build that gives one it does not
///   take fails naming it.
///  </para>
/// </remarks>
internal abstract class TargetEnvironment
{
    private static readonly TargetEnvironment[] s_built = [new BareEnvironment(), new WozmonEnvironment(), new Dos33Environment(), new DfsEnvironment(), new BasicEnvironment(), new SosEnvironment(), new ProdosEnvironment(), new Level2Environment(), new TrsdosEnvironment(), new ColorbasicEnvironment(), new DiskbasicEnvironment(), new CpmEnvironment(), new MsdosEnvironment(), new SolosEnvironment()];

    /// <summary>
    ///  Gets the environment's name, one of <see cref="ProjectTarget.Environments"/>.
    /// </summary>
    internal abstract string Name { get; }

    /// <summary>
    ///  Gets whether the environment puts a target's <c>files</c> beside its program, on a disk.
    /// </summary>
    internal virtual bool TakesFiles => false;

    /// <summary>
    ///  Gets whether the environment puts a target's BASIC sources beside its program, as programs in the machine's
    ///  BASIC, and can start one of them as the project's <c>entry</c>.
    /// </summary>
    internal virtual bool TakesBasic => false;

    /// <summary>
    ///  Gets the name a BASIC source's program has where the environment puts it, such as on its disk.
    /// </summary>
    /// <param name="path">The source's path.</param>
    /// <returns>The name; the file's own name where the environment takes no BASIC.</returns>
    internal virtual string BasicProgramName(string path) => Path.GetFileName(path);

    /// <summary>
    ///  Gets the BASIC a target's BASIC sources are read as, where the environment takes them.
    /// </summary>
    /// <param name="target">The target.</param>
    /// <returns>The dialect, or <see langword="null"/> where the environment takes no BASIC.</returns>
    internal virtual BasicDialect? BasicDialectOf(ProjectTarget target) => null;

    /// <summary>
    ///  Gets why the environment takes no <c>files</c>, as a phrase that ends a build's error.
    /// </summary>
    internal virtual string NoFiles => $"the '{Name}' environment has no disk to put 'files' on";

    /// <summary>
    ///  Gets whether the environment builds an image, which a target's <c>"image": false</c> leaves out.
    /// </summary>
    internal virtual bool BuildsImage => false;

    /// <summary>
    ///  Gets the images the environment can boot, which a target's <c>image.boot</c> chooses from, the first by
    ///  default; empty when it builds one image or none.
    /// </summary>
    internal virtual IReadOnlyList<string> Boots => [];

    /// <summary>
    ///  Gets whether the environment can start its image from a template disk, a target's <c>image.template</c>.
    /// </summary>
    internal virtual bool TakesTemplate => false;

    /// <summary>
    ///  Gets whether a launch boots the environment's image and lets it start the program, rather than loading the
    ///  binary into RAM.
    /// </summary>
    internal virtual bool BootsImage => false;

    /// <summary>
    ///  Gets the most of the machine's own seconds booting the image takes, to the program's entry, beyond which a
    ///  launch reports that it did not start.
    /// </summary>
    internal virtual int BootSeconds => 0;

    /// <summary>
    ///  Gives a project launch's arguments what booting the environment's image needs, such as the drive it goes in.
    /// </summary>
    /// <param name="target">The target.</param>
    /// <param name="launch">The launch's arguments, with the target's options in them.</param>
    /// <exception cref="ProjectException">The target's options give what the environment's image decides.</exception>
    internal virtual void Launch(ProjectTarget target, System.Text.Json.Nodes.JsonObject launch)
    {
    }

    /// <summary>
    ///  Gets whether the environment boots from media that is not an SDK source, which a target's <c>bootImage</c> can
    ///  name.
    /// </summary>
    internal virtual bool TakesBootImage => false;

    /// <summary>
    ///  Gets whether the environment's image is built on the user's own boot media, which no CI runner has, so a build
    ///  without it fails unless asked for the program alone (<c>--allow-missing-media</c>).
    /// </summary>
    internal virtual bool NeedsUsersMedia => false;

    /// <summary>
    ///  Gets whether the environment builds for a machine it runs on: where its boot media is not the SDK's, only the
    ///  machines the SDK lists that media for.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <returns>True unless the environment refuses the machine.</returns>
    internal virtual bool BuildsFor(CatalogMachine machine) => true;

    /// <summary>
    ///  Gets the extensions of the files the environment can write beside a binary, which a build of any environment
    ///  first deletes, so a file an earlier build wrote never outlives the build that changed the target.
    /// </summary>
    internal virtual IReadOnlyList<string> Extensions => [];

    /// <summary>
    ///  Gets the environments that build, by name.
    /// </summary>
    internal static IEnumerable<string> Built => s_built.Select(environment => environment.Name);

    /// <summary>
    ///  Gets the environments that build, by name, as a phrase: <c>'bare', 'wozmon', 'dos33', 'dfs', 'basic', 'sos', 'prodos', 'level2', 'trsdos', 'colorbasic', 'diskbasic', 'cpm' and 'msdos'</c>.
    /// </summary>
    internal static string BuiltPhrase
    {
        get
        {
            List<string> names = [.. Built.Select(name => $"'{name}'")];
            return names.Count == 1 ? names[0] : $"{string.Join(", ", names[..^1])} and {names[^1]}";
        }
    }

    /// <summary>
    ///  Deletes the files any environment could have written beside a build's binary.
    /// </summary>
    /// <param name="build">The build.</param>
    /// <exception cref="IOException">A file cannot be deleted.</exception>
    /// <exception cref="UnauthorizedAccessException">A file cannot be deleted.</exception>
    internal static void DeleteWritten(TargetBuild build)
    {
        foreach (string extension in s_built.SelectMany(environment => environment.Extensions).Distinct(StringComparer.Ordinal))
        {
            File.Delete(Beside(build, extension));
        }
    }

    /// <summary>
    ///  Finds an environment that builds.
    /// </summary>
    /// <param name="name">The environment's name.</param>
    /// <returns>The environment, or null when it does not build yet.</returns>
    internal static TargetEnvironment? Find(string name) => s_built.FirstOrDefault(environment => environment.Name == name);

    /// <summary>
    ///  Gets what a target gives that its environment does not take, as phrases that end a build's error.
    /// </summary>
    /// <param name="target">The target.</param>
    /// <returns>The problems; none when the environment takes all of it.</returns>
    internal IEnumerable<string> Problems(ProjectTarget target)
    {
        foreach (string problem in OwnProblems(target)) { yield return problem; }
        if (target.Files.Count != 0 && !TakesFiles)
        {
            yield return NoFiles;
        }

        if (target.ImageGiven && !BuildsImage)
        {
            yield return $"the '{Name}' environment builds no image, so it takes no 'image'";
        }
        else
        {
            if (target.ImageTemplate is not null && !TakesTemplate)
            {
                yield return $"the '{Name}' environment's image does not start from a template";
            }

            if (target.ImageBoot is { } boot && !Boots.Contains(boot))
            {
                yield return Boots.Count == 0
                    ? $"the '{Name}' environment boots one image, so its image takes no 'boot'"
                    : $"the '{Name}' environment boots {string.Join(" or ", Boots.Select(name => $"'{name}'"))}, not '{boot}'";
            }
        }

        if (target.BootImage is not null && !TakesBootImage)
        {
            yield return $"the '{Name}' environment boots from the SDK's sources, so it takes no 'bootImage'";
        }
    }

    /// <summary>
    ///  Gets what else of a target the environment cannot build or boot, as phrases that end a build's error.
    /// </summary>
    /// <param name="target">The target.</param>
    /// <returns>The problems; none by default.</returns>
    protected virtual IEnumerable<string> OwnProblems(ProjectTarget target) => [];

    /// <summary>
    ///  Writes the environment's file and its image for a built target, beside its binary.
    /// </summary>
    /// <param name="build">The build, whose binary is written.</param>
    /// <returns>What it wrote.</returns>
    /// <exception cref="IOException">A file cannot be read or written.</exception>
    /// <exception cref="UnauthorizedAccessException">A file cannot be read or written.</exception>
    internal abstract TargetMedia Write(TargetBuild build);

    /// <summary>
    ///  Gets the path of a file the environment writes beside a build's binary, by its extension.
    /// </summary>
    /// <param name="build">The build.</param>
    /// <param name="extension">The extension, with its dot.</param>
    /// <returns>The path.</returns>
    protected static string Beside(TargetBuild build, string extension) => Path.ChangeExtension(build.Binary, extension);
}
