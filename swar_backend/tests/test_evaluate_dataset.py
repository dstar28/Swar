import csv

from swar_backend.main import _resolve_reference
from swar_backend.evaluate_dataset import generate_comparison_report


def test_dataset_report_includes_distance_and_score_status(tmp_path, monkeypatch) -> None:
    monkeypatch.delenv("SWAR_SCORE_CALIBRATION_FILE", raising=False)
    monkeypatch.delenv("SWAR_DTW_DISTANCE_SCALE", raising=False)
    monkeypatch.delenv("SWAR_REFERENCE_MANIFEST", raising=False)
    recording = _resolve_reference("alphabet:ख")
    input_csv = tmp_path / "recordings.csv"
    output_csv = tmp_path / "report.csv"
    with input_csv.open("w", encoding="utf-8", newline="") as file:
        writer = csv.DictWriter(
            file,
            fieldnames=["recording_id", "reference_id", "audio_path", "condition"],
        )
        writer.writeheader()
        writer.writerow(
            {
                "recording_id": "reference-copy",
                "reference_id": "alphabet:ख",
                "audio_path": str(recording),
                "condition": "reference self-check",
            }
        )

    assert generate_comparison_report(input_csv, output_csv) == 1
    with output_csv.open("r", encoding="utf-8", newline="") as file:
        result = next(csv.DictReader(file))

    assert result["recording_id"] == "reference-copy"
    assert result["distance"] == "0.0"
    assert result["similarity_score"] == ""
    assert result["score_status"] == "uncalibrated"
    assert result["error"] == ""
