## ADDED Requirements

### Requirement: All files of a release SHALL come from one commit

The program, the entitlements, the manifest and the privacy text SHALL be the ones of the commit that was built. Every step SHALL end in an error when `git status` lists a file, a new one too. `build` SHALL write the commit into `dist/.commit`, and `sign`, `notarize` and `pack` SHALL end in an error when another commit is checked out. Such an error SHALL leave the files in `dist/` as they are.

#### Scenario: Files change after the build

- **WHEN** a file of the repository, or the commit that is checked out, changes between two steps
- **THEN** the next step ends in an error and the change does not get into the release

##### Example: changes after the build

- **GIVEN** a program in `dist/`, and `git status` lists `mcpb/PRIVACY.md`
- **WHEN** the step `sign`, `notarize` or `pack` runs
- **THEN** it ends in an error that names the file, and the files in `dist/` are the same as before

##### Example: another commit

- **GIVEN** a program in `dist/` that was built from one commit, and another one is checked out
- **WHEN** the step `sign`, `notarize` or `pack` runs
- **THEN** it ends in an error that names both commits, and the files in `dist/` are the same as before

##### Example: the same commit

- **GIVEN** a program in `dist/`, the commit that it was built from is checked out, and `git status` lists nothing
- **WHEN** the step `sign`, `notarize` or `pack` runs
- **THEN** the step works

## MODIFIED Requirements

### Requirement: A build SHALL give one program for both architectures

`scripts/release.sh build` SHALL build the commit that is checked out, in a clean copy, for arm64 and for x86_64, and SHALL join the two programs in `dist/CheAppleNotesMCP`. It SHALL refuse to build when the version in `Version.swift`, `Info.plist` and `mcpb/manifest.json` is not the same. The program SHALL have no debug symbols, no path of the toolchain among its search paths for libraries, and no path of the Mac that built it; when a tool that looks for them fails, the build SHALL end in an error. Both parts SHALL start and give the version. The build SHALL NOT use the flags with which the Makefile gets around a version of the MCP SDK that Swift 6 refuses, as the builds of 0.4.0 and 0.5.0 did not; with such a version it ends in an error. A new build SHALL remove the files that an older one left in `dist/`, because they belong to another program.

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

### Requirement: Only a notarized program SHALL be packed

`scripts/release.sh notarize` SHALL send the signed program to Apple with the keychain profile in `NOTARY_PROFILE` and wait for the answer. An answer other than `Accepted` SHALL be an error that says where to look for the reason, also when the command itself ends in an error. `scripts/release.sh pack` SHALL make `dist/CheAppleNotesMCP.sha256`, which has the hash and no name, and `dist/che-apple-notes-mcp.mcpb` with the manifest, the privacy text and the program. The tool that checks the manifest is downloaded, so the script SHALL name its exact version, and a time, with its offset, after which no newer version of the packages below it is taken. It SHALL install the tool in a folder of its own for each run, so that a copy that the Mac has already is not used. After the answer of Apple, and again before the packing, the script SHALL check that `codesign` finds the program notarized and that macOS accepts it. A program that is not notarized SHALL NOT be packed, and the two files of an older program SHALL NOT stay in `dist/`.

`scripts/release.sh all`, which `make release-signed` calls, SHALL run `build`, `sign`, `notarize` and `pack` in this order, and SHALL stop at the first error.

#### Scenario: Program is not notarized

- **WHEN** the step `pack` runs with a program that is signed and not notarized
- **THEN** it ends in an error, and `dist/` has neither a `.sha256` nor a `.mcpb`

##### Example: answer of Apple

- **GIVEN** a signed program
- **WHEN** the step `notarize` runs, and Apple answers `Accepted`; or it answers `Invalid` and the command ends in an error; or it answers `Accepted` and `codesign` or `spctl` does not find the program notarized
- **THEN** the step works in the first case only, and the error of the second one says that Apple did not accept the file

##### Example: nothing is packed

- **GIVEN** a signed program that `codesign` or `spctl` does not find notarized, and the `.sha256` and the `.mcpb` of an older program
- **WHEN** the step `pack` runs
- **THEN** it ends in an error, and `dist/` has the program and neither of the two older files

##### Example: program that is notarized

- **GIVEN** the same files, and a program that both find notarized
- **WHEN** the step `pack` runs
- **THEN** the `.sha256` has the hash of the program and nothing else, and the `.mcpb` is a new package with the manifest, the privacy text and the program
