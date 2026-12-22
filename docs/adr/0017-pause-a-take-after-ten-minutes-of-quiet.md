# Pause a take after ten minutes of quiet

Status: accepted

Recordings lost their 30-minute limit, so a take left running, or one whose microphone sends nothing useful, could go on for hours. Quiet is still never a microphone fault: people pause to think for minutes, a take can always start in a quiet room, and only sound that stops arriving, an input that disappears or an input the system reports as muted counts as a fault. What changes is that a very long quiet now ends in a pause: the recorder shows a note after 5 and 8 minutes without a sound, a countdown from 9 minutes, and pauses the take at 10 minutes, keeping everything recorded so it can be resumed or kept. A fault is shown at once, again after 1 minute, and pauses the take after 2 minutes.

## Considered options

- Stop and save after a fixed length, as before: rejected because it cuts off people who are still talking.
- Pause after a minute or two of quiet, as dictation apps do: rejected because it interrupts people who are reflecting.
- Only warn and never pause: rejected because nobody reads a warning on a recorder they walked away from.
- Pause only when the audio is exact digital silence: rejected because many microphones send faint noise when nothing is said, and some send exact zeros while they work.

## Consequences

Sound is judged generously, so rain, music or a noisy room keeps a take running. When the recorder is in doubt it keeps recording.
