# release-files Specification

## Purpose

How the files of a release are made, from the commit to the notarized program and the package, and when the script refuses to make them.

## Requirements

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

---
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

---
### Requirement: Only a notarized program SHALL be packed

`scripts/release.sh notarize` SHALL send the signed program to Apple with the keychain profile in `NOTARY_PROFILE` and wait for the answer. An answer other than `Accepted` SHALL be an error that says where to look for the reason, also when the command itself ends in an error. `scripts/release.sh pack` SHALL make `dist/CheAppleNotesMCP.sha256`, which has the hash and no name, and `dist/che-apple-notes-mcp.mcpb` with the manifest, the privacy text and the program. The tool that checks the manifest is downloaded, so the script SHALL name its exact version, and a time, with its offset, after which no newer version of the packages below it is taken. It SHALL install the tool in a folder of its own for each run, so that a copy that the Mac has already is not used. Before the packing, `pack` SHALL check once that `codesign` finds the program notarized and that macOS accepts it. A program that is not notarized SHALL NOT be packed, and the two files of an older program SHALL NOT stay in `dist/`.

The Mac can know the answer of Apple some minutes later than Apple gave it. After the answer `Accepted`, `notarize` SHALL make the same check, and SHALL make it again every 30 seconds until the program passes. When it does not pass within 15 minutes, the step SHALL end in an error that says that Apple accepted the file, what the last check said, and that `scripts/release.sh pack` can be run later, which checks again and does not send the file again. After any other answer the step SHALL NOT wait.

`scripts/release.sh all`, which `make release-signed` calls, SHALL run `build`, `sign`, `notarize` and `pack` in this order, and SHALL stop at the first error.

#### Scenario: Program is not notarized

- **WHEN** the step `pack` runs with a program that is signed and not notarized
- **THEN** it ends in an error, and `dist/` has neither a `.sha256` nor a `.mcpb`

##### Example: answer of Apple

- **GIVEN** a signed program
- **WHEN** the step `notarize` runs, and Apple answers `Accepted`; or it answers `Invalid` and the command ends in an error
- **THEN** the step works in the first case only, and without waiting in both; the error of the second one says that Apple did not accept the file

##### Example: Mac that knows it later

- **GIVEN** a signed program that Apple accepts, and `codesign` or `spctl` does not find it notarized for the first 220 seconds
- **WHEN** the step `notarize` runs
- **THEN** it waits 240 seconds and works

##### Example: Mac that does not know it in time

- **GIVEN** a signed program that Apple accepts, and `codesign` or `spctl` never finds it notarized
- **WHEN** the step `notarize` runs
- **THEN** it ends after 900 seconds in an error that says that Apple accepted the file, what the last check said, and to run `scripts/release.sh pack` later

##### Example: nothing is packed

- **GIVEN** a signed program that `codesign` or `spctl` does not find notarized, and the `.sha256` and the `.mcpb` of an older program
- **WHEN** the step `pack` runs
- **THEN** it ends in an error without waiting, and `dist/` has the program and neither of the two older files

##### Example: program that is notarized

- **GIVEN** the same files, and a program that both find notarized
- **WHEN** the step `pack` runs
- **THEN** the `.sha256` has the hash of the program and nothing else, and the `.mcpb` is a new package with the manifest, the privacy text and the program

---
### Requirement: A step SHALL stop when something is missing

The files of the repository SHALL NOT have the identity or the name of the keychain profile. The script SHALL read them from `DEVELOPER_ID` and `NOTARY_PROFILE`, and a variable that is empty counts as not set. A step whose variable is not set SHALL end in an error that names the variable, and `all` SHALL look at both before it builds. `make release-signed` SHALL NOT start a build before that either. An error about a variable SHALL NOT repeat its value. The script SHALL NOT ask for a password.

#### Scenario: Something is missing

- **WHEN** a step does not have what it needs
- **THEN** it says what is missing and makes nothing

##### Example: variable that is not set

- **GIVEN** `DEVELOPER_ID` or `NOTARY_PROFILE` is not set, or is empty
- **WHEN** the steps `sign` and `all` run without the first one, and `notarize` without the second one
- **THEN** each ends in an error that says that this variable is not set, and there is no `dist` folder

##### Example: make release-signed without a build

- **GIVEN** `DEVELOPER_ID` is not set
- **WHEN** `make release-signed` runs
- **THEN** it ends in the error for `DEVELOPER_ID`, and `swift` was not called

##### Example: identity that the keychain does not have

- **GIVEN** `DEVELOPER_ID` is `no such identity`
- **WHEN** the step `sign` runs
- **THEN** the error is `the identity in DEVELOPER_ID is not in the keychain`

##### Example: step before the build

- **GIVEN** there is no `dist/CheAppleNotesMCP`
- **WHEN** the step `notarize` or `pack` runs
- **THEN** the error says to run the step `build` first

---
### Requirement: Reading the Makefile SHALL NOT start a build

Some versions of the MCP SDK need other flags for the compiler, and a build finds out whether they do. Only a target that uses these flags SHALL start this build, and once at most for each call of `make`. A target that does not use them, such as `clean` and `release-signed`, SHALL NOT start it.

#### Scenario: Makefile is read

- **WHEN** `make` is called with a target
- **THEN** a build for the flags runs only when the target uses them

##### Example: builds that a target starts

- **GIVEN** a stand-in for `swift` that counts its calls
- **WHEN** `make -n` is called with each target
- **THEN** `release-signed` and `clean` call it 0 times, and `build`, `release`, `install`, `test`, `test-unit` and `test-e2e` call it once

---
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

---
### Requirement: A release SHALL be built with the package versions of the repository

`Package.resolved` SHALL be in the repository. `scripts/release.sh build` SHALL take the versions in it and no others. When the file is missing, or does not fit `Package.swift`, the step SHALL end in an error that says so and points to the README, and SHALL NOT take other versions or write the file. The README SHALL say how to take newer versions. The other targets of the Makefile use the file as SwiftPM does without an option: they take its versions as long as these fit `Package.swift`.

#### Scenario: Package versions are read

- **WHEN** the step `build` runs
- **THEN** the program has the packages of `Package.resolved`, or the step ends in an error

##### Example: file in the repository

- **GIVEN** the repository
- **WHEN** `.gitignore` is read
- **THEN** it does not name `Package.resolved`, and the file is there

##### Example: versions that do not fit

- **GIVEN** SwiftPM says that the resolved file is out of date or that it is required
- **WHEN** the step `build` runs
- **THEN** it ends in an error that says that `Package.resolved` is missing or does not fit `Package.swift`, and the files in `dist/` are the same as before; for any other error of the compiler it says that the build ended in an error
