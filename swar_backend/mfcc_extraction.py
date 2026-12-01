import subprocess
import tempfile
from pathlib import Path

import imageio_ffmpeg
import librosa
import numpy as np
import soundfile as sf


SAMPLE_RATE = 16_000
MAX_DURATION_SECONDS = 15.0
MIN_AUDIO_SECONDS = 0.1
N_MFCC = 13
MFCC_FRAME_LENGTH = 512
MFCC_HOP_LENGTH = 160
MFCC_MEL_BANDS = 40
MFCC_DELTA_WIDTH = 9


class InvalidAudioError(ValueError):
    pass


def convert_to_mono_16khz(audio_bytes: bytes, suffix: str) -> np.ndarray:
    if not audio_bytes:
        raise InvalidAudioError("Recording is empty.")

    with tempfile.TemporaryDirectory(prefix="swar-audio-") as directory:
        source_path = Path(directory) / f"source{suffix}"
        output_path = Path(directory) / "normalized.wav"
        source_path.write_bytes(audio_bytes)

        try:
            process = subprocess.run(
                [
                    imageio_ffmpeg.get_ffmpeg_exe(),
                    "-nostdin",
                    "-hide_banner",
                    "-loglevel",
                    "error",
                    "-y",
                    "-i",
                    str(source_path),
                    "-map",
                    "0:a:0",
                    "-vn",
                    "-t",
                    str(MAX_DURATION_SECONDS + 0.01),
                    "-ac",
                    "1",
                    "-ar",
                    str(SAMPLE_RATE),
                    "-c:a",
                    "pcm_s16le",
                    "-f",
                    "wav",
                    str(output_path),
                ],
                capture_output=True,
                check=False,
                timeout=30,
            )
        except subprocess.TimeoutExpired as error:
            raise InvalidAudioError("Audio conversion timed out.") from error
        except (OSError, RuntimeError) as error:
            raise InvalidAudioError("Audio conversion is unavailable.") from error

        if process.returncode != 0 or not output_path.is_file():
            raise InvalidAudioError("Recording is empty, corrupted, or uses an incompatible audio format.")

        try:
            waveform, sample_rate = sf.read(output_path, dtype="float32")
        except (OSError, RuntimeError, sf.LibsndfileError) as error:
            raise InvalidAudioError("Could not decode the recording.") from error

    if waveform.ndim != 1 or sample_rate != SAMPLE_RATE or waveform.size == 0:
        raise InvalidAudioError("Audio could not be converted to mono 16 kHz WAV.")
    if not np.isfinite(waveform).all() or float(np.max(np.abs(waveform))) <= 1e-6:
        raise InvalidAudioError("Recording contains no usable audio.")

    duration = waveform.size / SAMPLE_RATE
    if duration > MAX_DURATION_SECONDS:
        raise InvalidAudioError("Recording must be 15 seconds or shorter.")

    trimmed, _ = librosa.effects.trim(
        waveform,
        top_db=35,
        frame_length=MFCC_FRAME_LENGTH,
        hop_length=MFCC_HOP_LENGTH,
    )
    if trimmed.size / SAMPLE_RATE < MIN_AUDIO_SECONDS:
        raise InvalidAudioError("Recording is silent or too short to evaluate.")
    return trimmed.astype(np.float32, copy=False)


def extract_mfcc(waveform: np.ndarray) -> np.ndarray:
    if waveform.ndim != 1 or waveform.size == 0 or not np.isfinite(waveform).all():
        raise InvalidAudioError("Audio must be a finite, non-empty mono waveform.")

    emphasized = librosa.effects.preemphasis(waveform, coef=0.97)
    coefficients = librosa.feature.mfcc(
        y=emphasized,
        sr=SAMPLE_RATE,
        n_mfcc=N_MFCC,
        n_fft=MFCC_FRAME_LENGTH,
        hop_length=MFCC_HOP_LENGTH,
        n_mels=MFCC_MEL_BANDS,
    )

    frame_count = coefficients.shape[1]
    delta_width = min(MFCC_DELTA_WIDTH, frame_count if frame_count % 2 else frame_count - 1)
    if delta_width < 3:
        raise InvalidAudioError("Recording does not contain enough usable audio frames.")
    delta = librosa.feature.delta(coefficients, width=delta_width, order=1)
    delta_delta = librosa.feature.delta(coefficients, width=delta_width, order=2)
    features = np.concatenate((coefficients, delta, delta_delta), axis=0)
    if not np.isfinite(features).all():
        raise InvalidAudioError("MFCC feature extraction produced invalid values.")
    return features.astype(np.float32, copy=False)


def normalize_feature_sequences(
    sequences: list[np.ndarray],
    fit_sequence_count: int | None = None,
) -> list[np.ndarray]:
    """Fit one coefficient scaler on references and apply it to each sequence."""
    if not sequences or any(sequence.ndim != 2 for sequence in sequences):
        raise ValueError("Feature sequences must be non-empty two-dimensional arrays.")

    feature_dimensions = {sequence.shape[0] for sequence in sequences}
    if len(feature_dimensions) != 1 or any(sequence.shape[1] == 0 for sequence in sequences):
        raise ValueError("Feature sequence dimensions do not match or contain no frames.")

    if fit_sequence_count is None:
        fit_sequence_count = len(sequences)
    if fit_sequence_count < 1 or fit_sequence_count > len(sequences):
        raise ValueError("Feature normalization must use at least one available sequence.")

    pooled_features = np.concatenate(sequences[:fit_sequence_count], axis=1)
    mean = pooled_features.mean(axis=1, keepdims=True)
    standard_deviation = pooled_features.std(axis=1, keepdims=True)
    standard_deviation = np.maximum(standard_deviation, 1.0)
    normalized = [
        ((sequence - mean) / standard_deviation).astype(np.float32, copy=False)
        for sequence in sequences
    ]
    if any(not np.isfinite(sequence).all() for sequence in normalized):
        raise ValueError("Feature normalization produced invalid values.")
    return normalized
