## MODIFIED Requirements

### Requirement: A build SHALL give one program for both architectures

`scripts/release.sh build` SHALL build the commit that is checked out, in a clean copy, for arm64 and for x86_64, and SHALL join the two programs in `dist/CheAppleNotesMCP`. It SHALL refuse to build when the version in `Version.swift`, `Info.plist` and `mcpb/manifest.json` is not the same. The program SHALL have no debug symbols, no absolute path among its search paths for libraries except the ones below `/usr/lib/`, and no path of the Mac that built it; when the compiler or a tool that looks for these paths fails, or finds no program, the build SHALL end in an error and leave the files in `dist/` as they are. When the search paths cannot be read, the error SHALL say so. Both parts SHALL start and give the version. The build SHALL NOT use the flags with which the Makefile gets around a version of the MCP SDK that Swift 6 refuses, as the builds of 0.4.0 and 0.5.0 did not; with such a version it ends in an error. A new build SHALL remove the files that an older one left in `dist/`, because they belong to another program.

The script SHALL NOT change the version, make a tag, or publish anything.

#### Scenario: Program is built

- **WHEN** the step `build` runs on a commit
- **THEN** `dist/CheAppleNotesMCP` runs on both architectures and tells the version of the commit

##### Example: versions that differ

- **GIVEN** the files of the repository, with the version `99.0.0` in one of `Version.swift`, `Info.plist` and `mcpb/manifest.json`
- **WHEN** the step `build` runs
- **THEN** it ends in an error that gives the three versions, and there is no `dist` folder

##### Example: changes that are not committed

- **GIVEN** `git status` lists a changed file, or a new one that is not in git
- **WHEN** the step `build` runs
- **THEN** it ends in an error that says that the release is made from the commit and names the file, and there is no `dist` folder

##### Example: new build

- **GIVEN** a program in `dist/` with its `.sha256` and `.mcpb`, and a built program with a search path in the toolchain
- **WHEN** the step `build` runs
- **THEN** the search path is removed, and `dist/` has the new program and neither of the two older files

##### Example: search paths that cannot be read or stay

- **GIVEN** `otool` ends in an error, or says that the file is not a program and ends with 0, or lists the path of the toolchain also after it was removed
- **WHEN** the step `build` runs
- **THEN** it ends in an error, which says that the search paths of the program could not be read or, in the last case, names the path, and the files in `dist/` are the same as before
