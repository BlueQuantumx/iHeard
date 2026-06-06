## Purpose

Bulk Clear All flow for the Recent Recordings section on the Home view, including the destructive confirmation dialog and the per-item discard operation applied across every listed recording.

## Requirements

### Requirement: Clear All button appears in Recent Recordings header
The Recent Recordings section header SHALL include a "Clear All" button. The button SHALL be hidden when the list is empty and visible whenever the list contains at least one item.

#### Scenario: Button hidden on empty list
- **WHEN** the Recent Recordings list contains zero items
- **THEN** the "Clear All" button SHALL NOT be rendered

#### Scenario: Button visible on non-empty list
- **WHEN** the Recent Recordings list contains one or more items
- **THEN** the "Clear All" button SHALL be rendered in the section header

### Requirement: Clear All requires user confirmation
Tapping the "Clear All" button SHALL open a confirmation dialog with a destructive primary action labeled "Clear All" and a "Cancel" action. Selecting "Cancel" MUST NOT modify the list. Selecting the destructive action MUST trigger the bulk discard flow.

#### Scenario: User cancels
- **WHEN** the user taps "Clear All" and then chooses "Cancel" in the confirmation dialog
- **THEN** the Recent Recordings list SHALL remain unchanged and no files SHALL be deleted

#### Scenario: User confirms
- **WHEN** the user taps "Clear All" and then chooses the destructive "Clear All" option
- **THEN** the system SHALL invoke the bulk discard flow and the Recent Recordings list SHALL become empty

### Requirement: Bulk discard removes all listed recordings and their files
The bulk discard flow SHALL iterate every recording currently displayed in the Recent Recordings list and apply the same discard behavior as the per-row xmark action: delete the underlying audio file from disk and remove the corresponding SwiftData record. Unconfirmed recordings SHALL have their files deleted; confirmed recordings SHALL be removed from the displayed list without touching files outside the application's capture directory. After the flow completes, the Recent Recordings list MUST be empty.

#### Scenario: All recordings are removed on confirmation
- **WHEN** the user confirms Clear All while the Recent Recordings list shows three items
- **THEN** all three items SHALL be removed from the list, all three underlying files SHALL be deleted from disk, and any associated SwiftData records SHALL be deleted

#### Scenario: List is already empty
- **WHEN** the user invokes Clear All while the Recent Recordings list is empty
- **THEN** the flow SHALL be a no-op and no files SHALL be deleted
