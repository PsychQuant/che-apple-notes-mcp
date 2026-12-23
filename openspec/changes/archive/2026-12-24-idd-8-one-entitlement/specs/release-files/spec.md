## MODIFIED Requirements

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

### Requirement: Only a notarized program SHALL be packed

`scripts/release.sh notarize` SHALL send the signed program to Apple with the keychain profile in `NOTARY_PROFILE` and wait for the answer. An answer other than `Accepted` SHALL be an error. `scripts/release.sh pack` SHALL make `dist/CheAppleNotesMCP.sha256`, which has the hash and no name, and `dist/che-apple-notes-mcp.mcpb` with the manifest, the privacy text and the program. The tool that checks the manifest is downloaded, so the script SHALL name its exact version. After the answer of Apple, and again before the packing, the script SHALL check that `codesign` finds the program notarized and that macOS accepts it. A program that is not notarized SHALL NOT be packed, and the two files of an older program SHALL NOT stay in `dist/`.

`scripts/release.sh all`, which `make release-signed` calls, SHALL run `build`, `sign`, `notarize` and `pack` in this order, and SHALL stop at the first error.

#### Scenario: Program is not notarized

- **WHEN** the step `pack` runs with a program that is signed and not notarized
- **THEN** it ends in an error, and `dist/` has neither a `.sha256` nor a `.mcpb`

##### Example: answer of Apple

- **GIVEN** a signed program
- **WHEN** the step `notarize` runs, and Apple answers `Accepted`; or it answers `Invalid`; or it answers `Accepted` and `codesign` or `spctl` does not find the program notarized
- **THEN** the step works in the first case only

##### Example: nothing is packed

- **GIVEN** a signed program that `codesign` or `spctl` does not find notarized, and the `.sha256` and the `.mcpb` of an older program
- **WHEN** the step `pack` runs
- **THEN** it ends in an error, and only the program is in `dist/`

##### Example: program that is notarized

- **GIVEN** the same files, and a program that both find notarized
- **WHEN** the step `pack` runs
- **THEN** the `.sha256` has the hash of the program and nothing else, and the `.mcpb` is a new package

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
