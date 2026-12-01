import json
import math
import os
from dataclasses import dataclass
from pathlib import Path


@dataclass(frozen=True)
class ScoreEstimate:
    value: float | None
    status: str


def load_calibration_points(path: str | Path) -> tuple[tuple[float, float], ...]:
    try:
        calibration = json.loads(Path(path).expanduser().read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as error:
        raise ValueError(f"Could not read score calibration file: {error}") from error

    points = calibration.get("points") if isinstance(calibration, dict) else None
    if not isinstance(points, list) or len(points) < 2:
        raise ValueError("Score calibration must contain at least two distance/score points.")

    parsed_points: list[tuple[float, float]] = []
    for point in points:
        if not isinstance(point, dict):
            raise ValueError("Each calibration point must be an object.")
        distance = point.get("distance")
        score = point.get("score")
        if (
            not isinstance(distance, (int, float))
            or isinstance(distance, bool)
            or not isinstance(score, (int, float))
            or isinstance(score, bool)
            or not math.isfinite(distance)
            or distance < 0
            or not math.isfinite(score)
            or score < 0
            or score > 100
        ):
            raise ValueError("Calibration distances must be non-negative and scores must be 0 to 100.")
        parsed_points.append((float(distance), float(score)))

    parsed_points.sort(key=lambda point: point[0])
    if any(
        current[0] == previous[0] or current[1] > previous[1]
        for previous, current in zip(parsed_points, parsed_points[1:])
    ):
        raise ValueError(
            "Calibration distances must be unique and expert scores must not increase "
            "as distance increases."
        )
    return tuple(parsed_points)


def _interpolate_score(distance: float, points: tuple[tuple[float, float], ...]) -> float:
    if distance <= points[0][0]:
        return points[0][1]
    if distance >= points[-1][0]:
        return points[-1][1]

    for (lower_distance, lower_score), (upper_distance, upper_score) in zip(
        points, points[1:]
    ):
        if lower_distance <= distance <= upper_distance:
            fraction = (distance - lower_distance) / (upper_distance - lower_distance)
            return lower_score + fraction * (upper_score - lower_score)
    raise ValueError("Distance could not be mapped by the score calibration.")


def calculate_similarity_score(
    distance: float,
    distance_scale: float | None = None,
    calibration_path: str | Path | None = None,
) -> ScoreEstimate:
    if not math.isfinite(distance) or distance < 0:
        raise ValueError("Distance must be a finite non-negative value.")

    if calibration_path is None:
        calibration_path = os.environ.get("SWAR_SCORE_CALIBRATION_FILE")
    if calibration_path is not None:
        points = load_calibration_points(calibration_path)
        return ScoreEstimate(_interpolate_score(distance, points), "expert_calibrated")

    if distance_scale is None:
        configured_scale = os.environ.get("SWAR_DTW_DISTANCE_SCALE")
        if configured_scale is None:
            return ScoreEstimate(None, "uncalibrated")
        try:
            distance_scale = float(configured_scale)
        except ValueError as error:
            raise ValueError("SWAR_DTW_DISTANCE_SCALE must be a positive number.") from error

    if not math.isfinite(distance_scale) or distance_scale <= 0:
        raise ValueError("DTW distance scale must be a positive finite number.")

    score = round(max(0.0, min(100.0, 100.0 * (1.0 - distance / distance_scale))), 2)
    return ScoreEstimate(score, "heuristic")
