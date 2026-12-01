import csv
import json

from swar_backend.calibrate_scores import create_calibration_file


def test_calibration_tool_fits_nonincreasing_expert_ratings(tmp_path) -> None:
    input_csv = tmp_path / "reviewed.csv"
    output_json = tmp_path / "calibration.json"
    with input_csv.open("w", encoding="utf-8", newline="") as file:
        writer = csv.DictWriter(file, fieldnames=["distance", "expert_score"])
        writer.writeheader()
        writer.writerows(
            [
                {"distance": "0.1", "expert_score": "70"},
                {"distance": "0.2", "expert_score": "80"},
                {"distance": "0.3", "expert_score": "40"},
            ]
        )

    assert create_calibration_file(input_csv, output_json) == 3
    calibration = json.loads(output_json.read_text(encoding="utf-8"))
    scores = [point["score"] for point in calibration["points"]]

    assert scores == [75.0, 75.0, 40.0]
    assert calibration["score_semantics"] == "expert_rating"
