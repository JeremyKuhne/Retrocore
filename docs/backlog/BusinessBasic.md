# Backlog: Business BASIC

Business BASIC 1.23, 1.1 and 1.3 debug as AppleSoft does: the source, the BASIC thread, variables, editing, the launch
and language support are built and reviewed, and [BusinessBasic.md](../BusinessBasic.md) describes them. The
invokable modules debug at their sources as `INVOKE` loads them. What is left:

- The source of the interpreters of 1.0 (its disk's `SOS.INTERP`, 25,088 bytes) and 1.2 (on Washington Apple Pi's disk
  pcl-06b, 25,600 bytes).
- Programs as SOS files on disk images, once the media library writes them ([the media manager](MediaManager.md)).
