import argparse
import csv
import json
import math
from pathlib import Path


def _fit_nonincreasing_points(
    observations: list[tuple[float, float]],
) -> list[dict[str, float]]:
    grouped: dict[float, list[float]] = {}
    for distance, expert_score in observations:
        grouped.setdefault(distance, []).append(expert_score)
    ordered = [
        (distance, sum(scores) / len(scores))
        for distance, scores in sorted(grouped.items())
    ]
    if len(ordered) < 2:
        raise ValueError("At least two distinct DTW distances are required for calibration.")

    blocks: list[list[float]] = []
    for index, (_, score) in enumerate(ordered):
        blocks.append([float(index), float(index), score, 1.0])
        while len(blocks) > 1:
            previous = blocks[-2]
            current = blocks[-1]
            previous_mean = previous[2] / previous[3]
            current_mean = current[2] / current[3]
            if previous_mean >= current_mean:
                break
            blocks[-2:] = [[previous[0], current[1], previous[2] + current[2], previous[3] + current[3]]]

    fitted_scores = [0.0] * len(ordered)
    for start, end, score_sum, count in blocks:
        fitted_score = score_sum / count
        for index in range(int(start), int(end) + 1):
            fitted_scores[index] = fitted_score
    return [
        {"distance": distance, "score": round(fitted_scores[index], 4)}
        for index, (distance, _) in enumerate(ordered)
    ]


def create_calibration_file(input_csv: Path, output_json: Path) -> int:
    with input_csv.open("r", encoding="utf-8-sig", newline="") as source:
        reader = csv.DictReader(source)
        if reader.fieldnames is None or not {"distance", "expert_score"}.issubset(reader.fieldnames):
            raise ValueError("Input CSV must contain distance and expert_score columns.")

        observations = []
        for row in reader:
            if not row.get("distance") or not row.get("expert_score"):
                continue
            distance = float(row["distance"])
            score = float(row["expert_score"])
            if not math.isfinite(distance) or distance < 0:
                raise ValueError("DTW distances must be finite and non-negative.")
            if not math.isfinite(score) or score < 0 or score > 100:
                raise ValueError("Expert ratings must be finite values from 0 to 100.")
            observations.append((distance, score))

    points = _fit_nonincreasing_points(observations)
    calibration = {
        "version": 1,
        "method": "isotonic_regression",
        "score_semantics": "expert_rating",
        "label_count": len(observations),
        "points": points,
    }
    output_json.write_text(
        json.dumps(calibration, indent=2) + "\n",
        encoding="utf-8",
    )
    return len(observations)


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Fit a monotonic DTW-to-expert-rating calibration from reviewed CSV rows."
    )
    parser.add_argument("input_csv", type=Path)
    parser.add_argument("output_json", type=Path)
    arguments = parser.parse_args()
    label_count = create_calibration_file(arguments.input_csv, arguments.output_json)
    print(f"Wrote calibration from {label_count} expert-rated recordings to {arguments.output_json}")


if __name__ == "__main__":
    main()
