import os
from dataclasses import dataclass
from pathlib import Path
from statistics import median
from typing import Sequence

from .dtw_comparison import normalized_dtw_distance
from .mfcc_extraction import (
    InvalidAudioError,
    convert_to_mono_16khz,
    extract_mfcc,
    normalize_feature_sequences,
)
from .score_calculation import calculate_similarity_score


@dataclass(frozen=True)
class EvaluationResult:
    distance: float
    reference_distances: tuple[float, ...]
    similarity_score: float | None
    score_status: str
    feedback: str


def evaluate_recording(
    reference_paths: Path | Sequence[Path],
    user_audio: bytes,
    user_suffix: str,
    aggregation: str | None = None,
) -> EvaluationResult:
    if isinstance(reference_paths, Path):
        reference_paths = [reference_paths]
    if not reference_paths:
        raise InvalidAudioError("No reference recordings are configured.")

    try:
        reference_audio = [
            convert_to_mono_16khz(reference_path.read_bytes(), ".wav")
            for reference_path in reference_paths
        ]
        submitted_audio = convert_to_mono_16khz(user_audio, user_suffix)
    except OSError as error:
        raise InvalidAudioError("Could not read the reference or submitted audio.") from error

    reference_features = [extract_mfcc(waveform) for waveform in reference_audio]
    user_features = extract_mfcc(submitted_audio)
    normalized_features = normalize_feature_sequences(
        [*reference_features, user_features],
        fit_sequence_count=len(reference_features),
    )
    normalized_references = normalized_features[:-1]
    normalized_user = normalized_features[-1]
    try:
        distances = tuple(
            normalized_dtw_distance(reference, normalized_user)
            for reference in normalized_references
        )
    except ValueError as error:
        raise InvalidAudioError(str(error)) from error

    if aggregation is None:
        aggregation = os.environ.get("SWAR_REFERENCE_AGGREGATION", "median")
    if aggregation not in {"median", "mean", "min"}:
        raise ValueError("SWAR_REFERENCE_AGGREGATION must be median, mean, or min.")
    if aggregation == "median":
        distance = float(median(distances))
    elif aggregation == "mean":
        distance = sum(distances) / len(distances)
    else:
        distance = min(distances)

    score_estimate = calculate_similarity_score(distance)
    if score_estimate.status == "expert_calibrated":
        feedback = (
            "Score mapped from expert ratings; it is not validated pronunciation accuracy "
            "or a phoneme-level diagnosis."
        )
    elif score_estimate.status == "heuristic":
        feedback = (
            "Heuristic acoustic similarity only; this score is not calibrated against "
            "expert pronunciation ratings."
        )
    else:
        feedback = (
            "Acoustic distance is available; a score is withheld until expert-rated "
            "calibration data is configured."
        )

    return EvaluationResult(
        distance=round(distance, 6),
        reference_distances=tuple(round(value, 6) for value in distances),
        similarity_score=score_estimate.value,
        score_status=score_estimate.status,
        feedback=feedback,
    )
