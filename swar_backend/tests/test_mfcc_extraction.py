import numpy as np
import pytest

from swar_backend.mfcc_extraction import (
    InvalidAudioError,
    extract_mfcc,
    normalize_feature_sequences,
)


def test_extraction_returns_static_delta_and_delta_delta_coefficients() -> None:
    sample_rate = 16_000
    time = np.arange(sample_rate // 2, dtype=np.float32) / sample_rate
    waveform = 0.5 * np.sin(2 * np.pi * 220 * time)

    features = extract_mfcc(waveform)

    assert features.shape[0] == 39
    assert features.shape[1] > 2
    assert np.isfinite(features).all()


def test_reference_fitted_normalization_preserves_recording_differences() -> None:
    reference = np.array([[1.0, 2.0, 3.0], [2.0, 4.0, 8.0]], dtype=np.float32)
    user = reference + 5.0

    normalized_reference, normalized_user = normalize_feature_sequences(
        [reference, user],
        fit_sequence_count=1,
    )

    assert not np.allclose(normalized_reference, normalized_user)


def test_normalization_is_stable_when_user_recording_changes() -> None:
    reference = np.array([[1.0, 2.0, 3.0], [2.0, 4.0, 8.0]], dtype=np.float32)
    first_user = reference + 5.0
    second_user = reference + 20.0

    first_reference_features = normalize_feature_sequences(
        [reference, first_user],
        fit_sequence_count=1,
    )[0]
    second_reference_features = normalize_feature_sequences(
        [reference, second_user],
        fit_sequence_count=1,
    )[0]

    assert np.array_equal(first_reference_features, second_reference_features)


def test_feature_extraction_rejects_non_finite_audio() -> None:
    with pytest.raises(InvalidAudioError, match="finite"):
        extract_mfcc(np.array([0.0, np.nan, 0.0], dtype=np.float32))
