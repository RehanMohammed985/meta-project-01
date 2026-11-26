# Wingman — design spec

Date: 2026-11-25
Status: awaiting review

## Summary

Wingman is an iPhone app that turns a pair of Ray-Ban Meta glasses into a
conversation helper for everyday social situations. The glasses listen and
see; the phone, in a pocket, does the thinking; a short cue is spoken back
through the glasses' speakers. Everything it hears becomes a small,
searchable memory of the people the wearer has met.

## Hardware and constraints

- Ray-Ban Meta glasses (camera, mics, open-ear speakers, no display), on loan
  from the NC State library. No hardware changes; all data must be erasable
  before return.
- iPhone paired to the glasses through the Meta AI app.
- Mac with Xcode for building. The USB cable only charges the case and is not
  part of the data path.
- Custom code cannot run on the glasses. The phone must stay within Bluetooth
  range.

## Features (v1)

1. **Tap for a line.** A single tap on the right temple produces a spoken cue
   of eight words or fewer within about two seconds: either something to say
   next or a plain reading of what the other person meant.
2. **People memory.** When someone introduces themselves, the app saves their
   name, notes drawn from the conversation, and a face fingerprint.
3. **Refresher.** On a tap, if the person in view matches a saved person, the
   cue starts with a one-line refresher (name plus the most useful note).
4. **Recap.** When a conversation ends, the app stores a short summary: who,
   topics, anything the wearer promised to do.
5. **Forget.** Delete one person, or wipe everything.

Out of scope for v1: translation, telling the wearer's voice apart from other
voices, always-on unprompted cues, any lookup of faces or names online, any
display or phone UI beyond a start screen, a people list and recaps.

## Architecture

Eight units, each behind a small protocol so they can be tested alone.

| Unit | Job | Depends on |
|---|---|---|
| `AudioLink` | Routes the glasses' mics in and speakers out; keeps the audio session alive in the background | AVAudioSession (Bluetooth headset route) |
| `Transcriber` | Streams mic audio into a rolling text transcript, on device | Apple Speech framework |
| `Trigger` | Turns a temple tap into a "cue requested" event | Media remote commands (play/pause), to be confirmed in the spike |
| `Eyes` | Returns one camera frame on request | Meta Wearables Device Access Toolkit (iOS) |
| `FaceMatcher` | Turns a face in a frame into a fingerprint and matches it against saved people only | Apple Vision for detection, an on-device Core ML embedding model |
| `Brain` | Sends recent transcript plus matched person notes to Claude, returns one cue; also writes recaps and extracts people notes | Claude API |
| `Voice` | Speaks a cue through the glasses | AVSpeechSynthesizer |
| `Memory` | Stores people, fingerprints, transcripts, recaps | SQLite on the phone |

### Cue flow

1. `Transcriber` keeps roughly the last 90 seconds of text in memory.
2. Tap → `Trigger` fires.
3. In parallel: `Eyes` grabs a frame and `FaceMatcher` looks for a saved
   person; `Brain` is prepared with the transcript.
4. `Brain` calls Claude with the transcript and, if matched, that person's
   notes. The frame itself is never sent.
5. `Voice` speaks the result.

### Saving a person

`Brain` watches the transcript for an introduction ("I'm Priya"). When it
finds one, the app grabs a frame, computes the fingerprint, and saves it with
the name. Only people who have introduced themselves are ever saved.

## Privacy rules (hard requirements)

- Raw audio is never stored or uploaded. Only text leaves the phone, and only
  to the Claude API.
- Photos and face fingerprints never leave the phone.
- Matching runs only against people the wearer saved. No match means silence.
- The glasses' capture LED is never covered or suppressed.
- The wearer tells people the helper is on.
- One switch erases all data.

## Error handling

- Glasses disconnect: the app plays nothing and shows "glasses not connected"
  on the start screen; it reconnects on its own when they return.
- No network or Claude error: a short spoken "no signal" tone, no retry storm.
- Camera unavailable: cues still work, without the refresher.
- Low transcription confidence (noise): the cue is skipped and a soft tone
  plays instead of a guess.

## Known limits

- The app cannot reliably tell the wearer's voice from the other person's;
  Claude infers it from context.
- Loud rooms degrade transcription.
- Open-ear speakers may be faintly audible to someone close in a quiet room.
- Face matching quality depends on lighting and angle; a wrong name is worse
  than no name, so the match threshold is strict.

## Verified so far

- Meta's Wearables Device Access Toolkit reportedly reached a stable 1.0 with
  rollout from 2026-09-30, covering camera, microphone and audio; the iOS repo
  page still says "developer preview". Whether it works with this loaned pair
  is unconfirmed.
- Meta documents a single tap on the right temple as play/pause. Whether a
  custom iOS app receives that tap is unconfirmed.
- Xcode is installed on the Mac, but the command-line tools point at the
  wrong developer directory (needs `sudo xcode-select -s`, run by the owner).

## Build order

1. **Spike (throwaway app)** answering three questions:
   a. Does the glasses' mic pick up another person clearly at arm's length?
   b. Does a temple tap reach the app?
   c. Does the toolkit hand the app a camera frame from this pair?
2. Tap-for-a-line, audio only: `AudioLink`, `Transcriber`, `Trigger`,
   `Brain`, `Voice`.
3. People memory by name, then `Eyes` and `FaceMatcher` on top.
4. Recaps and the forget switch.

Fallbacks: if 1b fails, the trigger becomes a spoken keyword. If 1c fails,
saving a person uses "Hey Meta, take a photo" plus photo-library import, and
live face refreshers are dropped.

## Testing

- Each unit is tested against its protocol with fakes (recorded audio,
  canned transcripts, still images).
- `Brain` is tested with scripted transcripts for cue length and tone.
- `FaceMatcher` is tested with a small set of consenting friends' photos for
  false-match rate.
- End to end: a two-person scripted conversation with the real glasses.

## Needed from the owner

- Apple ID signed into Xcode, iPhone in Developer Mode.
- An Anthropic API key.
- A Meta developer account registered for the wearables toolkit.
