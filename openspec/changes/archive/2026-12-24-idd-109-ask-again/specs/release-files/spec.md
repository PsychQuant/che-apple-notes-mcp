## MODIFIED Requirements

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
