## MODIFIED Requirements

### Requirement: Only a notarized program SHALL be packed

`scripts/release.sh notarize` SHALL send the signed program to Apple with the keychain profile in `NOTARY_PROFILE` and wait for the answer. An answer other than `Accepted` SHALL be an error. `scripts/release.sh pack` SHALL make `dist/CheAppleNotesMCP.sha256`, which has the hash and no name, and `dist/che-apple-notes-mcp.mcpb` with the manifest, the privacy text and the program. After the answer of Apple, and again before the packing, the script SHALL check that `codesign` finds the program notarized and that macOS accepts it. A program that is not notarized SHALL NOT be packed, and the two files of an older program SHALL NOT stay in `dist/`.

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
