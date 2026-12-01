import os

import librosa
import numpy as np
from scipy.spatial.distance import cdist


DEFAULT_BAND_FRACTION = 0.25


def _band_fraction(value: float | None) -> float:
    if value is None:
        try:
            value = float(os.environ.get("SWAR_DTW_BAND_FRACTION", DEFAULT_BAND_FRACTION))
        except ValueError as error:
            raise ValueError("SWAR_DTW_BAND_FRACTION must be between 0 and 1.") from error
    if not np.isfinite(value) or value < 0 or value >= 1:
        raise ValueError("DTW band fraction must be finite and in the range [0, 1).")
    return value


def normalized_dtw_distance(
    reference_features: np.ndarray,
    user_features: np.ndarray,
    band_fraction: float | None = None,
) -> float:
    if reference_features.ndim != 2 or user_features.ndim != 2:
        raise ValueError("Audio features must be two-dimensional.")
    if reference_features.shape[0] != user_features.shape[0]:
        raise ValueError("Audio feature dimensions do not match.")
    if (
        reference_features.shape[1] == 0
        or user_features.shape[1] == 0
        or not np.isfinite(reference_features).all()
        or not np.isfinite(user_features).all()
    ):
        raise ValueError("Audio features must contain finite values and at least one frame.")

    allowed_deviation = _band_fraction(band_fraction)
    reference_times = np.linspace(0.0, 1.0, reference_features.shape[1])
    user_times = np.linspace(0.0, 1.0, user_features.shape[1])
    allowed_cells = (
        np.abs(reference_times[:, np.newaxis] - user_times[np.newaxis, :])
        <= allowed_deviation
    )
    local_cost = cdist(reference_features.T, user_features.T, metric="euclidean")
    local_cost[~allowed_cells] = np.inf

    try:
        accumulated_cost, alignment_path = librosa.sequence.dtw(
            C=local_cost,
            backtrack=True,
        )
    except librosa.util.exceptions.ParameterError as error:
        raise ValueError(
            "No complete DTW alignment fits the configured time band; "
            "the recordings may have substantially different durations."
        ) from error
    if not np.isfinite(accumulated_cost[-1, -1]) or len(alignment_path) == 0:
        raise ValueError(
            "No complete DTW alignment fits the configured time band; "
            "the recordings may have substantially different durations."
        )
    distance = float(accumulated_cost[-1, -1]) / len(alignment_path)
    if not np.isfinite(distance):
        raise ValueError("DTW produced an invalid distance.")
    return distance
