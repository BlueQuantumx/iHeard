## ADDED Requirements

### Requirement: Recent Recordings section shows a Clear All button when non-empty
The Recent Recordings section header SHALL display a "Clear All" button when at least one recent recording is present. When the list is empty, the button SHALL NOT be displayed.

#### Scenario: Clear All button is hidden when the list is empty
- **WHEN** the Recent Recordings list is empty
- **THEN** the "Clear All" button SHALL NOT be visible in the section header

#### Scenario: Clear All button is visible when the list has items
- **WHEN** the Recent Recordings list contains one or more recordings
- **THEN** the "Clear All" button SHALL be visible in the section header alongside the count badge

### Requirement: Tapping Clear All requires confirmation before discarding
Tapping the "Clear All" button SHALL present a confirmation alert. The alert SHALL offer a destructive "Clear All" option and a "Cancel" option. Only the destructive option SHALL discard recordings; cancel SHALL leave the list unchanged.

#### Scenario: User cancels the confirmation
- **WHEN** the user taps the "Clear All" button and then taps "Cancel" in the confirmation alert
- **THEN** no recordings SHALL be discarded and the Recent Recordings list SHALL remain unchanged

#### Scenario: User confirms the clear
- **WHEN** the user taps the "Clear All" button and then taps the destructive "Clear All" option in the confirmation alert
- **THEN** the system SHALL discard every recording currently shown in the Recent Recordings list using the same per-item discard behavior as the row-level xmark action, and the list SHALL become empty
