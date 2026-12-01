import argparse
import csv
import json
from pathlib import Path

from fastapi import HTTPException

from .evaluation import evaluate_recording
from .main import _resolve_references
from .mfcc_extraction import InvalidAudioError


REPORT_FIELDS = [
    "recording_id",
    "reference_id",
    "condition",
    "expert_score",
    "distance",
    "similarity_score",
    "score_status",
    "reference_count",
    "reference_distances",
    "error",
]


def generate_comparison_report(input_csv: Path, output_csv: Path) -> int:
    with input_csv.open("r", encoding="utf-8-sig", newline="") as source:
        reader = csv.DictReader(source)
        required_fields = {"reference_id", "audio_path"}
        if reader.fieldnames is None or not required_fields.issubset(reader.fieldnames):
            raise ValueError("Input CSV must contain reference_id and audio_path columns.")
        rows = list(reader)

    output_rows = []
    for row in rows:
        audio_path = Path(row["audio_path"])
        if not audio_path.is_absolute():
            audio_path = input_csv.parent / audio_path
        report_row = {
            "recording_id": row.get("recording_id") or audio_path.name,
            "reference_id": row["reference_id"],
            "condition": row.get("condition", ""),
            "expert_score": row.get("expert_score", ""),
            "distance": "",
            "similarity_score": "",
            "score_status": "",
            "reference_count": "",
            "reference_distances": "",
            "error": "",
        }

        try:
            result = evaluate_recording(
                _resolve_references(row["reference_id"]),
                audio_path.read_bytes(),
                audio_path.suffix.lower(),
            )
        except (HTTPException, InvalidAudioError, OSError, ValueError) as error:
            report_row["error"] = error.detail if isinstance(error, HTTPException) else str(error)
        else:
            report_row["distance"] = result.distance
            report_row["similarity_score"] = (
                "" if result.similarity_score is None else result.similarity_score
            )
            report_row["score_status"] = result.score_status
            report_row["reference_count"] = len(result.reference_distances)
            report_row["reference_distances"] = json.dumps(result.reference_distances)
        output_rows.append(report_row)

    with output_csv.open("w", encoding="utf-8", newline="") as destination:
        writer = csv.DictWriter(destination, fieldnames=REPORT_FIELDS)
        writer.writeheader()
        writer.writerows(output_rows)
    return len(output_rows)


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Generate a per-recording MFCC/DTW comparison report."
    )
    parser.add_argument("input_csv", type=Path)
    parser.add_argument("output_csv", type=Path)
    arguments = parser.parse_args()
    row_count = generate_comparison_report(arguments.input_csv, arguments.output_csv)
    print(f"Wrote {row_count} recording results to {arguments.output_csv}")


if __name__ == "__main__":
    main()
