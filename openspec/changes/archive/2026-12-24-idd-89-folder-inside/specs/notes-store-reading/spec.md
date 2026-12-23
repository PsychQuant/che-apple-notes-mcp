## ADDED Requirements

### Requirement: delete_folder SHALL delete only a folder with nothing inside

`delete_folder` SHALL ask Notes how many notes and how many folders are inside the folder, and SHALL hand the folder to Notes for the delete only when both numbers are 0. What Notes does with the folders inside a deleted folder, and with their notes, is not known, so one folder inside is enough to refuse, also when it has no notes. The answer SHALL then be an error that says what is inside and that nothing was deleted. When Notes does not tell one of the numbers, the answer SHALL be an error too, and nothing SHALL be deleted. The two questions and the delete SHALL be one script. This is the same with and without the store.

#### Scenario: Folder has something inside

- **WHEN** `delete_folder` is called for a folder
- **THEN** it is deleted only when Notes says that it has no notes and no folders

##### Example: notes, folders or neither

- **GIVEN** the script of the tool, which runs on a stand-in for the folder and not in Notes
- **WHEN** the folder has nothing inside, one note, one folder, or two folders
- **THEN** only the first one is deleted; the second is the error `Folder is not empty: it has notes. Nothing was deleted.`, and the others are the error `Folder is not empty: it has a folder inside it. Nothing was deleted.`

##### Example: Notes does not tell

- **GIVEN** the same script
- **WHEN** the notes or the folders of the folder cannot be read, or are a missing value
- **THEN** each call is an error, and the folder is not deleted
