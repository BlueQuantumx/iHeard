## Purpose

The Monitoring Status system visually distinguishes between "monitoring" (audio capture running, waiting for tracks) and "recording" (actively capturing a track) with distinct indicators, colors, and animations.

## Requirements

### Requirement: Monitoring state is visually distinct from recording state
The system SHALL expose two distinct states to the UI: "monitoring" (audio capture engine is running, listening for tracks) and "recording" (a fresh track was detected and is being actively captured). These states SHALL have distinct visual indicators throughout the app.

#### Scenario: Monitoring is active but no track is being recorded
- **WHEN** the user starts monitoring and the audio capture engine is running but no fresh track has been detected
- **THEN** the toolbar SHALL display a green animated pulse indicator with the text "Monitoring" and the Stop button SHALL be available

#### Scenario: A track is actively being recorded
- **WHEN** monitoring is active and a fresh track is detected (elapsed time < 1s threshold)
- **THEN** the toolbar SHALL display a red animated pulse indicator, an elapsed timer (MM:SS format), the current file name, and the Stop button

#### Scenario: Monitoring stops
- **WHEN** the user stops monitoring
- **THEN** all monitoring and recording indicators SHALL be removed, the timer SHALL reset, and the toolbar SHALL return to the "Start Monitoring" state

### Requirement: MonitorSession exposes isRecordingTrack state
`MonitorSession` SHALL publish a `@Published var isRecordingTrack: Bool` property that is `true` when the internal `trackState` is `.recording` and `false` when `.waiting`. This property SHALL update whenever the track state machine transitions.

#### Scenario: Track state transitions to recording
- **WHEN** the `transform` function transitions from `.waiting` to `.recording`
- **THEN** `isRecordingTrack` SHALL become `true`

#### Scenario: Track state transitions to waiting
- **WHEN** the `transform` function transitions from `.recording` to `.waiting` (track ended or changed)
- **THEN** `isRecordingTrack` SHALL become `false`

### Requirement: Home view shows monitoring status banner
When monitoring is active, the Home view SHALL display a status banner above the Now Playing card indicating the current monitoring state. The banner SHALL use distinct colors and icons for monitoring-idle vs. recording-active.

#### Scenario: Monitoring idle banner
- **WHEN** monitoring is active but no track is being recorded
- **THEN** a banner SHALL display with a green `antenna.radiowaves.left.and.right` icon, text "Listening for music...", and `.green` tint on a subtle material background

#### Scenario: Recording active banner
- **WHEN** monitoring is active and a track is being recorded
- **THEN** a banner SHALL display with a red `record.circle.fill` icon (pulsing), text "Recording: [track title]", elapsed time, and `.red` tint on a subtle material background

#### Scenario: No monitoring
- **WHEN** monitoring is not active
- **THEN** no status banner SHALL be displayed

### Requirement: Animated recording indicator
The recording state SHALL use a pulsing animation on the red recording dot (opacity oscillating between 1.0 and 0.3 with 0.7s duration, repeating). The monitoring state SHALL use a gentler pulse on the green indicator.

#### Scenario: Recording pulse animation
- **WHEN** a track is being recorded
- **THEN** the red `record.circle.fill` icon SHALL animate with opacity oscillating between 1.0 and 0.3 using `.easeInOut(duration: 0.7).repeatForever()`

#### Scenario: Monitoring pulse animation
- **WHEN** monitoring is active but idle
- **THEN** the green `antenna.radiowaves.left.and.right` icon SHALL animate with a subtle opacity pulse using `.easeInOut(duration: 1.2).repeatForever()`
