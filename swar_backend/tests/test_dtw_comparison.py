import numpy as np
import pytest

from swar_backend.dtw_comparison import normalized_dtw_distance


def test_identical_feature_sequences_have_zero_normalized_distance() -> None:
    features = np.array([[0.0, 1.0, 2.0], [1.0, 0.0, 1.0]], dtype=np.float32)
    assert normalized_dtw_distance(features, features) == 0.0


def test_constrained_dtw_handles_a_different_speaking_duration() -> None:
    reference = np.array(
        [[0.0, 1.0, 0.0, 2.0], [1.0, 0.0, 1.0, 0.0]],
        dtype=np.float32,
    )
    slower = np.repeat(reference, 2, axis=1)
    assert normalized_dtw_distance(reference, slower) == 0.0


def test_global_alignment_does_not_skip_an_unrelated_prefix() -> None:
    reference = np.array([[0.0, 0.0, 1.0, 1.0, 2.0, 2.0]], dtype=np.float32)
    user = np.array([[9.0, 9.0, 0.0, 0.0, 1.0, 1.0, 2.0, 2.0]], dtype=np.float32)
    assert normalized_dtw_distance(reference, user) > 0


def test_invalid_or_unreachable_alignment_is_rejected() -> None:
    reference = np.array([[0.0, 1.0, 2.0]], dtype=np.float32)
    user = np.array([[0.0, 1.0, 2.0, 3.0]], dtype=np.float32)
    with pytest.raises(ValueError, match="band fraction"):
        normalized_dtw_distance(reference, user, band_fraction=1.0)
    with pytest.raises(ValueError, match="No complete DTW alignment"):
        normalized_dtw_distance(reference, user, band_fraction=0.0)
