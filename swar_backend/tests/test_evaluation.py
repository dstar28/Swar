import numpy as np

from swar_backend import evaluation


def test_evaluation_compares_every_reference_and_uses_median(monkeypatch, tmp_path) -> None:
    monkeypatch.delenv("SWAR_SCORE_CALIBRATION_FILE", raising=False)
    monkeypatch.delenv("SWAR_DTW_DISTANCE_SCALE", raising=False)
    references = [tmp_path / f"reference_{index}.wav" for index in range(3)]
    for index, path in enumerate(references, start=1):
        path.write_bytes(bytes([index]))

    monkeypatch.setattr(
        evaluation,
        "convert_to_mono_16khz",
        lambda audio, suffix: np.array([float(audio[0])], dtype=np.float32),
    )
    monkeypatch.setattr(
        evaluation,
        "extract_mfcc",
        lambda waveform: np.array([[waveform[0]]], dtype=np.float32),
    )
    monkeypatch.setattr(
        evaluation,
        "normalize_feature_sequences",
        lambda sequences, fit_sequence_count=None: sequences,
    )
    distances = iter([1.0, 2.0, 90.0])
    compared_references = []

    def compare(reference, user):
        compared_references.append(reference[0, 0])
        return next(distances)

    monkeypatch.setattr(evaluation, "normalized_dtw_distance", compare)

    result = evaluation.evaluate_recording(
        references,
        b"\x04",
        ".wav",
        aggregation="median",
    )

    assert len(compared_references) == len(references)
    assert result.reference_distances == (1.0, 2.0, 90.0)
    assert result.distance == 2.0
    assert result.score_status == "uncalibrated"
    assert result.similarity_score is None
