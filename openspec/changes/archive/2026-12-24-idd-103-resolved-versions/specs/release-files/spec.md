## ADDED Requirements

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
