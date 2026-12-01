import json

import pytest

from swar_backend.score_calculation import (
    calculate_similarity_score,
    load_calibration_points,
)


def test_score_is_withheld_without_calibration(monkeypatch) -> None:
    monkeypatch.delenv("SWAR_SCORE_CALIBRATION_FILE", raising=False)
    monkeypatch.delenv("SWAR_DTW_DISTANCE_SCALE", raising=False)

    estimate = calculate_similarity_score(1.0)

    assert estimate.value is None
    assert estimate.status == "uncalibrated"


def test_legacy_distance_scale_is_explicitly_heuristic() -> None:
    estimate = calculate_similarity_score(5.0, distance_scale=10.0)

    assert estimate.value == 50.0
    assert estimate.status == "heuristic"


def test_expert_calibration_interpolates_between_labelled_points(tmp_path) -> None:
    calibration_file = tmp_path / "calibration.json"
    calibration_file.write_text(
        json.dumps(
            {
                "version": 1,
                "points": [
                    {"distance": 0.0, "score": 90.0},
                    {"distance": 10.0, "score": 50.0},
                    {"distance": 20.0, "score": 20.0},
                ],
            }
        ),
        encoding="utf-8",
    )

    estimate = calculate_similarity_score(5.0, calibration_path=calibration_file)

    assert estimate.value == 70.0
    assert estimate.status == "expert_calibrated"
    assert load_calibration_points(calibration_file)[1] == (10.0, 50.0)


@pytest.mark.parametrize(
    "points",
    [
        [{"distance": 0, "score": 50}],
        [{"distance": 0, "score": 50}, {"distance": 1, "score": 60}],
        [{"distance": 0, "score": 101}, {"distance": 1, "score": 0}],
    ],
)
def test_invalid_calibration_is_rejected(tmp_path, points) -> None:
    calibration_file = tmp_path / "invalid.json"
    calibration_file.write_text(json.dumps({"points": points}), encoding="utf-8")

    with pytest.raises(ValueError):
        load_calibration_points(calibration_file)
