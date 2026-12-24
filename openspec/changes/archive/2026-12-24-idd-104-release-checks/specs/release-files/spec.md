## MODIFIED Requirements

### Requirement: A build SHALL give one program for both architectures

`scripts/release.sh build` SHALL build the commit that is checked out, in a clean copy, for arm64 and for x86_64, and SHALL join the two programs in `dist/CheAppleNotesMCP`. It SHALL refuse to build when the version in `Version.swift`, `Info.plist` and `mcpb/manifest.json` is not the same. The program SHALL have no debug symbols, no absolute path among its search paths for libraries except the ones below `/usr/lib/`, and no path of the Mac that built it; when the compiler or a tool that looks for these paths fails, or finds no program, the build SHALL end in an error and leave the files in `dist/` as they are. Both parts SHALL start and give the version. The build SHALL NOT use the flags with which the Makefile gets around a version of the MCP SDK that Swift 6 refuses, as the builds of 0.4.0 and 0.5.0 did not; with such a version it ends in an error. A new build SHALL remove the files that an older one left in `dist/`, because they belong to another program.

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
- **THEN** it ends in an error, which names the path in the last case, and the files in `dist/` are the same as before

### Requirement: The program SHALL be signed with what macOS needs to ask for Notes

`scripts/release.sh sign` SHALL sign `dist/CheAppleNotesMCP` with the identity in `DEVELOPER_ID`, the hardened runtime, a timestamp, the identifier `com.checheng.CheAppleNotesMCP` and the entitlements in `Sources/CheAppleNotesMCP/Entitlements.plist`. These SHALL have `com.apple.security.automation.apple-events` and nothing else. With the hardened runtime and without this entitlement, macOS refuses the access to Notes with error -1743 and does not ask the user. After it signed, the step SHALL check the signature of both architectures, the identifier, the runtime, the kind of identity and that the program itself has this entitlement and no other one, and SHALL end in an error when one of them differs.

#### Scenario: Program is signed

- **WHEN** the step `sign` runs after a build
- **THEN** `codesign` accepts both architectures, and the program has the hardened runtime and the entitlement

##### Example: entitlements file

- **GIVEN** the repository
- **WHEN** `Entitlements.plist` is read
- **THEN** it has `com.apple.security.automation.apple-events` with the value `true`, and no other key

##### Example: entitlements of the program

- **GIVEN** a signed program that has no entitlement, this one with the value `false`, or this one and `com.apple.security.get-task-allow`
- **WHEN** a step looks at its signature
- **THEN** the step ends in an error that names `com.apple.security.automation.apple-events`

##### Example: other signature

- **GIVEN** a signed program with another identifier, without the hardened runtime, or signed with an identity that is not a Developer ID
- **WHEN** the step `sign`, `notarize` or `pack` looks at its signature
- **THEN** the step ends in an error that says which of the three is wrong

### Requirement: All files of a release SHALL come from one commit

The program, the entitlements, the manifest and the privacy text SHALL be the ones of the commit that was built. Every step SHALL end in an error when `git status` lists a file, a new one too, whatever the settings of git are. `build` SHALL write the commit into `dist/.commit`, and `sign`, `notarize` and `pack` SHALL end in an error when another commit is checked out. Such an error SHALL leave the files in `dist/` as they are.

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

##### Example: setting that hides new files

- **GIVEN** a new file, and `status.showUntrackedFiles` is `no` in the settings of git
- **WHEN** the step `build` runs
- **THEN** it ends in an error that names the file
