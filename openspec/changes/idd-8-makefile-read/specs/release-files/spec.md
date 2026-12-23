## ADDED Requirements

### Requirement: Reading the Makefile SHALL NOT start a build

Some versions of the MCP SDK need other flags for the compiler, and a build finds out whether they do. Only a target that uses these flags SHALL start this build, and once at most for each call of `make`. A target that does not use them, such as `clean` and `release-signed`, SHALL NOT start it.

#### Scenario: Makefile is read

- **WHEN** `make` is called with a target
- **THEN** a build for the flags runs only when the target uses them

##### Example: builds that a target starts

- **GIVEN** a stand-in for `swift` that counts its calls
- **WHEN** `make -n` is called with each target
- **THEN** `release-signed` and `clean` call it 0 times, and `build`, `release`, `install`, `test`, `test-unit` and `test-e2e` call it once

## MODIFIED Requirements

### Requirement: A build SHALL give one program for both architectures

`scripts/release.sh build` SHALL build the commit that is checked out, in a clean copy, for arm64 and for x86_64, and SHALL join the two programs in `dist/CheAppleNotesMCP`. It SHALL refuse to build when a file of the repository has changes that are not committed, and when the version in `Version.swift`, `Info.plist` and `mcpb/manifest.json` is not the same. The program SHALL have no debug symbols, no path of the toolchain among its search paths for libraries, and no path of the Mac that built it. Both parts SHALL start and give the version. A new build SHALL remove the files that an older one left in `dist/`, because they belong to another program.

The script SHALL NOT change the version, make a tag, or publish anything.

#### Scenario: Program is built

- **WHEN** the step `build` runs on a commit
- **THEN** `dist/CheAppleNotesMCP` runs on both architectures and tells the version of the commit

##### Example: versions that differ

- **GIVEN** the files of the repository, with the version `99.0.0` in one of `Version.swift`, `Info.plist` and `mcpb/manifest.json`
- **WHEN** the step `build` runs
- **THEN** it ends in an error that gives the three versions, and there is no `dist` folder

##### Example: changes that are not committed

- **GIVEN** `git status` lists a changed file of the repository
- **WHEN** the step `build` runs
- **THEN** it ends in an error that says that the release is built from the commit, and there is no `dist` folder

### Requirement: Only a notarized program SHALL be packed

`scripts/release.sh notarize` SHALL send the signed program to Apple with the keychain profile in `NOTARY_PROFILE` and wait for the answer. An answer other than `Accepted` SHALL be an error that says where to look for the reason, also when the command itself ends in an error. `scripts/release.sh pack` SHALL make `dist/CheAppleNotesMCP.sha256`, which has the hash and no name, and `dist/che-apple-notes-mcp.mcpb` with the manifest, the privacy text and the program. The tool that checks the manifest is downloaded, so the script SHALL name its exact version, and a day after which no newer version of the packages below it is taken. After the answer of Apple, and again before the packing, the script SHALL check that `codesign` finds the program notarized and that macOS accepts it. A program that is not notarized SHALL NOT be packed, and the two files of an older program SHALL NOT stay in `dist/`.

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
- **THEN** it ends in an error, and only the program is in `dist/`

##### Example: program that is notarized

- **GIVEN** the same files, and a program that both find notarized
- **WHEN** the step `pack` runs
- **THEN** the `.sha256` has the hash of the program and nothing else, and the `.mcpb` is a new package
