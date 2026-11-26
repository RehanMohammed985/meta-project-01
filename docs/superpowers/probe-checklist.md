# Wingman Probe — hands-on checklist

About ten minutes. You need the iPhone, the glasses on your face and paired
in the Meta AI app, and a friend. Do the checks in this order. When you're
done, send me screenshots of the log (or type what you saw) and I'll write up
the results.

## One-time setup

1. **Meta AI app** → Settings → App Info → tap the version number five times → turn Developer Mode on.
2. **Xcode** → Settings → Accounts → add your Apple ID.
3. Open the project: `open WingmanProbe/WingmanProbe.xcodeproj`
4. In Xcode: click the WingmanProbe target → Signing & Capabilities → Team → your Personal Team. Plug in the iPhone, pick it as the run destination, press Run.
5. If the iPhone asks for **Developer Mode**: Settings → Privacy & Security → Developer Mode → on (it restarts), then press Run again.
6. First launch: iPhone Settings → General → VPN & Device Management → trust your developer profile.

**Q5 (free Apple ID):** if Xcode refuses to sign or install, copy the exact
error text. That is a result, not a failure on your part.

The log should start with `APP: launched`, `MEDIA: handlers registered` and
`SDK: configured`. If you see `SDK: configure failed`, stop and send me that
line.

## The checks

### Q1 — Does the glasses' mic hear another person?

1. Tap **Start listening**. Allow microphone and speech recognition.
2. Wait for these lines:
   - `MIC: listening at N Hz`
   - `MIC: route after 2s in=… out=… bluetooth=true`
   - `MEDIA: silent playback running`
3. Your friend says two full sentences from arm's length. Then you say one.

**Pass:** the *after 2s* line says `bluetooth=true` and your friend's words
show up mostly right on screen.
**Note down:** the Hz number, and how your friend's words compared with yours.
`MIC: engine restarted at N Hz` is fine. `MIC: engine restart failed` is a
problem with the app, not the glasses; send it to me.

### Voice — Does the cue come out of the glasses?

Tap **Speak test** (after Start listening, not before).

**Pass:** you hear it in the glasses, not the phone, and the log shows
`MIC: route at speak … out=…` naming the glasses.

### Q2a — Does a temple tap arrive as a media command?

With listening still on, tap the right temple once. Then double-tap.

**Pass:** a line that is exactly `TAP(media): play`, `pause`,
`togglePlayPause`, `nextTrack` or `previousTrack`.
`MEDIA: …` lines are status, not taps.
**Note down:** what the glasses did instead, if anything (a beep, Meta AI
waking up, music starting on another app).

### Q3 — Does the camera hand over a live frame?

1. Tap **Connect glasses**. Meta AI opens; approve, and come back.
   Wait for `SDK: handled callback URL` and `SDK: registration=` showing registered.
2. Tap **Start camera**. Meta AI may open again for camera permission; approve and come back.
3. Expected order: `CAM: session start requested` → `CAM: session state=started`
   → `CAM: stream start requested` → `CAM: stream state=streaming` → `CAM: first frame WxH`.

**Pass:** `CAM: first frame` appears, the picture shows on screen, and the
LED on the glasses is lit.
**If it fails, the line tells us why. Send me whichever you see:**
- `SDK: registration error …` (if it mentions `unauthorized` or `configuration`, that is a setup issue I can fix, not the glasses)
- `CAM: session error=…` or `CAM: session never reached started`
- `CAM: stream error=…`, or the stream state stuck before `streaming`. This one may mean the free Apple ID is the limit, not the glasses.

After `CAM: session reset, you can retry` you can press Start camera again.

### Q2b — Does a tap arrive through Meta's SDK?

With the camera running, look for `SDKIN: state=` showing active. Then tap
the temple once, and press the capture button once.

**Pass:** a line starting `TAP(sdk):` followed by an event.
`SDKIN: …` lines are status, not taps.

### Q4 — Does it survive the phone being locked?

1. Note the time. Lock the phone and put it in your pocket.
2. Your friend says a sentence. You tap the temple.
3. Wait three minutes. Friend speaks again, you tap again.
4. Unlock.

**Pass:** the transcript grew while locked, and there are `TAP(media):` or
`TAP(sdk):` lines with timestamps from inside the locked window.
**Note down:** any `MIC: interruption` or `MIC: engine` lines from that window.

## What to send me

For each of Q1, Voice, Q2a, Q3, Q2b, Q4 and Q5: pass or fail, plus the log
lines around it. Screenshots of the log are easiest.
