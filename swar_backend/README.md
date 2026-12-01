# Swar pronunciation evaluation backend

The backend compares user audio with one or more existing Swar reference clips.
It converts all audio to mono 16 kHz, trims leading/trailing silence with the
same settings, extracts 13 MFCCs plus first- and second-order deltas, and
fits one per-coefficient normalization transform from the reference clips and
applies that same transform to the references and user recording. It then uses
global DTW alignment with a configurable band around normalized time and
divides accumulated cost by path length.

These features provide acoustic comparison only. MFCC + DTW does not by itself
diagnose Sanskrit phonetic correctness, including aspiration (क/ख), dental vs.
retroflex place (त/ट), vowel length (अ/आ), or sibilant place (स/श/ष). There is
no labelled Sanskrit assessment dataset in this repository; no such accuracy
claims are made.

## Install and run (Windows PowerShell)

From the repository root:

```powershell
py -m venv swar_backend\.venv
.\swar_backend\.venv\Scripts\Activate.ps1
python -m pip install -r swar_backend\requirements.txt
python -m uvicorn swar_backend.main:app --host 0.0.0.0 --port 8000
```

`imageio-ffmpeg` decodes uploaded recordings and existing reference assets. The
default reference root is the repository's `assets` directory. A separate
backend deployment must include its reference audio or set `SWAR_ASSETS_DIR`
to the directory containing `sounds`.

The multipart API remains `POST /evaluate` with `reference_id` and `audio`.
Alphabet IDs are `alphabet:<letter>`; word IDs are
`word:<Flutter asset path>`, for example
`word:sounds/words/vyanjan/02_kha_01_khaga.wav`. Responses retain `distance`,
`similarity_score`, `feedback`, and `interpretation`; they also report
`score_status`, `reference_count`, and the distance to each reference.
`similarity_score` is `null` until a calibration is configured or an explicit
legacy heuristic scale is supplied. `accuracy_validated` remains `false`;
expert calibration maps distances to expert ratings but does not prove
pronunciation accuracy.

## Multiple references

There is currently one installed standalone clip per mapped alphabet and one
clip per word. Add further reviewed WAVs beneath `assets/sounds/vowels`,
`assets/sounds/consonants`, or `assets/sounds/words`, then configure a JSON
manifest. Entries replace that target's default list, so include the current
clip as well as added recordings:

```json
{
  "alphabet:ख": [
    "sounds/consonants/kha.wav",
    "sounds/consonants/kha_speaker_b.wav"
  ]
}
```

Set the manifest before starting the API:

```powershell
$env:SWAR_REFERENCE_MANIFEST = "swar_backend\references.json"
python -m uvicorn swar_backend.main:app --host 0.0.0.0 --port 8000
```

Every listed clip is evaluated. The default aggregation is the median distance
(`SWAR_REFERENCE_AGGREGATION=median`); `mean` and `min` are also available.
Median is less sensitive to one atypical reference than min, but is not a
speaker-independence guarantee. Per-reference distances are returned so
outliers remain inspectable. Keep references grouped by the same Sanskrit
target and collect multiple speakers/devices rather than duplicating a single
recording.

## Flutter connection

Run the backend first, then launch Flutter with a reachable server URL:

```powershell
flutter run -d chrome --web-port 5000 --dart-define=SWAR_API_BASE_URL=http://localhost:8000
```

For an Android emulator, use `http://10.0.2.2:8000`; for a physical device, use
the development computer's LAN address. Local web origins on `localhost`,
`127.0.0.1`, and `[::1]` are allowed on any port by default. Set
`SWAR_CORS_ORIGINS` to an exact comma-separated origin list in production.

## Score calibration

An uncalibrated deployment returns a raw acoustic distance and
`similarity_score: null`; the Flutter UI labels this accordingly. This avoids
turning an arbitrary distance scale into an apparent accuracy percentage.

For future expert calibration:

1. Prepare a CSV with `recording_id,reference_id,audio_path,condition,expert_score`.
   `expert_score` is a Sanskrit expert's rating on a consistently defined
   0–100 rubric; it is not a percentage of phonetic correctness. Audio paths
   may be absolute or relative to the CSV.
2. Generate a comparison report (the output contains distance and score status
   for each recording):

   ```powershell
   python -m swar_backend.evaluate_dataset recordings.csv report.csv
   ```

3. Have experts assess the recordings, fill `expert_score` in the report, and
   fit a monotonic mapping:

   ```powershell
   python -m swar_backend.calibrate_scores report.csv swar_backend\calibration.json
   ```

4. Configure the API to load that file:

   ```powershell
   $env:SWAR_SCORE_CALIBRATION_FILE = "swar_backend\calibration.json"
   python -m uvicorn swar_backend.main:app --host 0.0.0.0 --port 8000
   ```

The calibrator uses isotonic regression over the reviewed distance/rating
pairs. At least two distinct distances are required mathematically; that is
not evidence of statistical validity. Use separate held-out recordings,
speakers, and devices to evaluate any fitted mapping. Even then, the API keeps
`accuracy_validated` false and describes the output as an expert-rated acoustic
estimate; this system does not add phoneme-level diagnosis. Calibration is
specific to the feature pipeline, reference manifest, DTW band, and aggregation
method; rerun validation after changing any of them.

The previous `SWAR_DTW_DISTANCE_SCALE` setting remains available only as an
explicit legacy heuristic. It is labelled `heuristic`, has no default, and is
not a validated score. `SWAR_DTW_BAND_FRACTION` controls the normalized-time
DTW band (default `0.25`).

## Data availability and validation

The repository includes standalone references for mapped vowels and consonants,
but no recordings labelled by correctness, speaker, speed, noise, or device.
क and ग do not have standalone references. No comparison report over these
conditions can be honestly generated until those recordings and their
reference IDs are supplied. The report tool is designed to evaluate such a
dataset without treating condition names as correctness labels.

Run the backend tests with:

```powershell
python -m pytest swar_backend\tests
```

Tests cover feature dimensions and normalization, constrained DTW, reference
aggregation/resolution, calibration, API validation, and report generation.
They do not substitute for Sanskrit-expert listening validation.
