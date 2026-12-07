#!/usr/bin/env python3
"""Extract bus trips from the Microsoft Geolife Trajectories 1.3 dataset and
compute the statistics RehlaAmena needs for ETA / delay-alert logic.

Usage:
    python3 scripts/analyze_geolife.py [--data-dir PATH] [--out-dir PATH]

Dataset (not committed to this repo — ~1.5 GB, download separately):
    Microsoft Research Asia, "Geolife GPS Trajectories" (version 1.3)
    https://www.microsoft.com/en-us/download/details.aspx?id=52367
    Default --data-dir: ~/Downloads/Geolife Trajectories 1.3/Data

Pipeline:
    1. For every user folder that has a labels.txt, read the
       (start, end, transportation_mode) segments and keep mode == "bus".
    2. Load that user's raw GPS points (*.plt files under Trajectory/) once,
       sorted by time, then slice out the points falling inside each bus
       segment's [start, end] window.
    3. Compute per-trip distance (haversine sum along consecutive points),
       duration (first-to-last GPS point span), average speed, and total
       "stopped" time (segments slower than STOP_SPEED_KMH).
    4. Drop "highway" trips: avg speed > HIGHWAY_SPEED_KMH or
       distance > HIGHWAY_DISTANCE_KM (these aren't representative of an
       in-town school bus route). Also drop trips with too few GPS points
       to produce a trustworthy speed estimate.
    5. Write one bus_trip_<id>.csv per kept trip (time,lat,lng — same shape
       as the existing demo_bus_trip.csv), bus_trips_summary.csv (one row
       per *candidate* segment, kept or not, with the reason), and
       geolife_stats.json (the aggregate numbers the Swift app consumes).
    6. Render 3 PNG charts into docs/charts/.
"""
from __future__ import annotations

import argparse
import bisect
import csv
import json
import math
import statistics
from dataclasses import dataclass
from datetime import datetime, timezone
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

# --- filter thresholds -------------------------------------------------
HIGHWAY_SPEED_KMH = 50.0
HIGHWAY_DISTANCE_KM = 40.0
STOP_SPEED_KMH = 1.0          # below this, the bus is considered "stopped"
MIN_POINTS = 50                # need enough GPS fixes to trust the speed/stop-time estimate
MIN_DURATION_MIN = 20.0        # drop short blips that aren't a genuine multi-stop commute

EARTH_RADIUS_M = 6371000.0


def haversine_m(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
    p1, p2 = math.radians(lat1), math.radians(lat2)
    dphi = math.radians(lat2 - lat1)
    dlambda = math.radians(lon2 - lon1)
    a = math.sin(dphi / 2) ** 2 + math.cos(p1) * math.cos(p2) * math.sin(dlambda / 2) ** 2
    return 2 * EARTH_RADIUS_M * math.asin(math.sqrt(a))


@dataclass
class Point:
    t: datetime
    lat: float
    lng: float


def load_user_points(user_dir: Path) -> list[Point]:
    points: list[Point] = []
    traj_dir = user_dir / "Trajectory"
    if not traj_dir.is_dir():
        return points
    for plt_file in traj_dir.glob("*.plt"):
        with plt_file.open("r", encoding="utf-8", errors="ignore") as f:
            lines = f.readlines()[6:]  # Geolife .plt files have a fixed 6-line header
        for line in lines:
            parts = line.strip().split(",")
            if len(parts) < 7:
                continue
            try:
                lat = float(parts[0])
                lng = float(parts[1])
                date_s, time_s = parts[5], parts[6]
                t = datetime.strptime(f"{date_s} {time_s}", "%Y-%m-%d %H:%M:%S").replace(tzinfo=timezone.utc)
            except ValueError:
                continue
            points.append(Point(t, lat, lng))
    points.sort(key=lambda p: p.t)
    return points


def load_bus_segments(user_dir: Path) -> list[tuple[datetime, datetime]]:
    labels_file = user_dir / "labels.txt"
    segments: list[tuple[datetime, datetime]] = []
    if not labels_file.is_file():
        return segments
    with labels_file.open("r", encoding="utf-8", errors="ignore") as f:
        next(f, None)  # header row
        for line in f:
            cols = line.rstrip("\n").split("\t")
            if len(cols) != 3:
                continue
            start_s, end_s, mode = cols
            if mode.strip().lower() != "bus":
                continue
            try:
                start = datetime.strptime(start_s, "%Y/%m/%d %H:%M:%S").replace(tzinfo=timezone.utc)
                end = datetime.strptime(end_s, "%Y/%m/%d %H:%M:%S").replace(tzinfo=timezone.utc)
            except ValueError:
                continue
            segments.append((start, end))
    return segments


def slice_points(points: list[Point], start: datetime, end: datetime) -> list[Point]:
    times = [p.t for p in points]
    lo = bisect.bisect_left(times, start)
    hi = bisect.bisect_right(times, end)
    return points[lo:hi]


def trip_metrics(points: list[Point]) -> dict:
    distance_m = 0.0
    stop_seconds = 0.0
    for a, b in zip(points, points[1:]):
        seg_m = haversine_m(a.lat, a.lng, b.lat, b.lng)
        seg_s = (b.t - a.t).total_seconds()
        distance_m += seg_m
        if seg_s > 0:
            seg_speed_kmh = (seg_m / 1000.0) / (seg_s / 3600.0)
            if seg_speed_kmh < STOP_SPEED_KMH:
                stop_seconds += seg_s
    duration_s = (points[-1].t - points[0].t).total_seconds()
    duration_min = duration_s / 60.0
    distance_km = distance_m / 1000.0
    avg_speed_kmh = distance_km / (duration_s / 3600.0) if duration_s > 0 else 0.0
    return {
        "distance_km": distance_km,
        "duration_min": duration_min,
        "avg_speed_kmh": avg_speed_kmh,
        "stop_time_min": stop_seconds / 60.0,
    }


def main() -> None:
    repo_root = Path(__file__).resolve().parent.parent
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--data-dir",
        type=Path,
        default=Path.home() / "Downloads" / "Geolife Trajectories 1.3" / "Data",
        help="Path to the Geolife 'Data' folder (one subfolder per user)",
    )
    parser.add_argument(
        "--out-dir",
        type=Path,
        default=repo_root / "scripts" / "data" / "geolife_bus_trips",
        help="Where to write bus_trip_*.csv and bus_trips_summary.csv "
        "(kept out of RehlaAmena/Resources — the app only reads geolife_stats.json)",
    )
    parser.add_argument(
        "--stats-out",
        type=Path,
        default=repo_root / "RehlaAmena" / "Resources" / "geolife_stats.json",
    )
    parser.add_argument(
        "--charts-out",
        type=Path,
        default=repo_root / "docs" / "charts",
    )
    args = parser.parse_args()

    args.out_dir.mkdir(parents=True, exist_ok=True)
    args.charts_out.mkdir(parents=True, exist_ok=True)

    user_dirs = sorted(p for p in args.data_dir.iterdir() if p.is_dir())
    print(f"scanning {len(user_dirs)} user folders under {args.data_dir}")

    summary_rows: list[dict] = []
    kept_trips: list[dict] = []
    trip_seq = 0

    for user_dir in user_dirs:
        segments = load_bus_segments(user_dir)
        if not segments:
            continue
        points = load_user_points(user_dir)
        if not points:
            continue
        for start, end in segments:
            seg_points = slice_points(points, start, end)
            trip_seq += 1
            trip_id = f"{trip_seq:03d}"
            row = {
                "trip_id": trip_id,
                "user_id": user_dir.name,
                "label_start": start.isoformat(),
                "label_end": end.isoformat(),
                "point_count": len(seg_points),
            }
            if len(seg_points) < MIN_POINTS:
                row.update(included=False, exclusion_reason="insufficient_gps_points")
                summary_rows.append(row)
                continue
            m = trip_metrics(seg_points)
            row.update(m)
            if m["duration_min"] < MIN_DURATION_MIN:
                row.update(included=False, exclusion_reason="duration_too_short")
            elif m["avg_speed_kmh"] > HIGHWAY_SPEED_KMH or m["distance_km"] > HIGHWAY_DISTANCE_KM:
                row.update(included=False, exclusion_reason="highway_trip")
            else:
                row.update(included=True, exclusion_reason="")
                kept_trips.append({"trip_id": trip_id, "user_id": user_dir.name, "points": seg_points, **m})
            summary_rows.append(row)

    print(f"candidate bus segments: {len(summary_rows)}, pass quality+highway filters: {len(kept_trips)}")

    # One trip per contributing user (the longest qualifying one), so a single
    # user's repeatedly-logged daily commute can't dominate the sample and the
    # committed dataset stays small enough to ship in the repo. This is the
    # "34 bus trips" set: one representative, well-sampled (>=20min, >=50 GPS
    # fixes), non-highway bus ride per Geolife user who has one.
    best_per_user: dict[str, dict] = {}
    for trip in kept_trips:
        u = trip["user_id"]
        if u not in best_per_user or trip["duration_min"] > best_per_user[u]["duration_min"]:
            best_per_user[u] = trip
    selected_trip_ids = {t["trip_id"] for t in best_per_user.values()}
    for row in summary_rows:
        if row.get("included") and row["trip_id"] not in selected_trip_ids:
            row["included"] = False
            row["exclusion_reason"] = "superseded_by_longer_trip_same_user"
    kept_trips = sorted(best_per_user.values(), key=lambda t: t["user_id"])
    id_remap = {}
    for i, trip in enumerate(kept_trips, start=1):
        id_remap[trip["trip_id"]] = f"{i:02d}"
        trip["trip_id"] = f"{i:02d}"
    for row in summary_rows:
        if row["trip_id"] in id_remap:
            row["trip_id"] = id_remap[row["trip_id"]]
    print(f"selected one trip per user: {len(kept_trips)} trips (target: 34)")

    # --- write per-trip CSVs (time,lat,lng — same shape as demo_bus_trip.csv) ---
    for trip in kept_trips:
        out_file = args.out_dir / f"bus_trip_{trip['trip_id']}.csv"
        with out_file.open("w", newline="", encoding="utf-8") as f:
            writer = csv.writer(f)
            writer.writerow(["time", "lat", "lng"])
            for p in trip["points"]:
                writer.writerow([p.t.strftime("%Y-%m-%dT%H:%M:%SZ"), p.lat, p.lng])

    # --- write summary CSV (every candidate segment, kept or not) ---
    summary_file = args.out_dir / "bus_trips_summary.csv"
    fieldnames = [
        "trip_id", "user_id", "label_start", "label_end", "point_count",
        "distance_km", "duration_min", "avg_speed_kmh", "stop_time_min",
        "included", "exclusion_reason",
    ]
    with summary_file.open("w", newline="", encoding="utf-8") as f:
        writer = csv.DictWriter(f, fieldnames=fieldnames)
        writer.writeheader()
        for row in summary_rows:
            writer.writerow({k: row.get(k, "") for k in fieldnames})

    # --- aggregate stats over kept trips only ---
    speeds = [t["avg_speed_kmh"] for t in kept_trips]
    durations = [t["duration_min"] for t in kept_trips]
    stop_times = [t["stop_time_min"] for t in kept_trips]

    stats = {
        "generated_at": datetime.now(timezone.utc).isoformat(),
        "source": {
            "dataset": "Microsoft Research Asia Geolife GPS Trajectories (v1.3)",
            "url": "https://www.microsoft.com/en-us/download/details.aspx?id=52367",
            "data_dir": str(args.data_dir),
        },
        "filters": {
            "highway_speed_kmh_gt": HIGHWAY_SPEED_KMH,
            "highway_distance_km_gt": HIGHWAY_DISTANCE_KM,
            "stop_speed_kmh_lt": STOP_SPEED_KMH,
            "min_points": MIN_POINTS,
            "min_duration_min": MIN_DURATION_MIN,
        },
        "candidate_segment_count": len(summary_rows),
        "excluded_highway_count": sum(1 for r in summary_rows if r.get("exclusion_reason") == "highway_trip"),
        "excluded_insufficient_data_count": sum(
            1 for r in summary_rows if r.get("exclusion_reason") in ("insufficient_gps_points", "duration_too_short")
        ),
        "trip_count": len(kept_trips),
        "speed_kmh": {
            "mean": statistics.mean(speeds) if speeds else 0.0,
            "median": statistics.median(speeds) if speeds else 0.0,
            "stdev": statistics.pstdev(speeds) if len(speeds) > 1 else 0.0,
        },
        "duration_min": {
            "mean": statistics.mean(durations) if durations else 0.0,
            "median": statistics.median(durations) if durations else 0.0,
            "min": min(durations) if durations else 0.0,
            "max": max(durations) if durations else 0.0,
            "p90": (
                statistics.quantiles(durations, n=10, method="inclusive")[8]
                if len(durations) > 1 else (durations[0] if durations else 0.0)
            ),
        },
        "stop_time_min": {
            "mean": statistics.mean(stop_times) if stop_times else 0.0,
            "median": statistics.median(stop_times) if stop_times else 0.0,
        },
    }
    args.stats_out.parent.mkdir(parents=True, exist_ok=True)
    with args.stats_out.open("w", encoding="utf-8") as f:
        json.dump(stats, f, ensure_ascii=False, indent=2)
    print(f"wrote {args.stats_out}")
    print(json.dumps(stats, ensure_ascii=False, indent=2))

    # --- charts ---
    if speeds:
        fig, ax = plt.subplots(figsize=(7, 4.5))
        ax.hist(speeds, bins=15, color="#2a6f97", edgecolor="white")
        ax.axvline(stats["speed_kmh"]["mean"], color="#d62828", linestyle="--", label="mean")
        ax.axvline(stats["speed_kmh"]["median"], color="#f77f00", linestyle="--", label="median")
        ax.set_title("Bus trip average speed (Geolife, highway trips excluded)")
        ax.set_xlabel("avg speed (km/h)")
        ax.set_ylabel("trip count")
        ax.legend()
        fig.tight_layout()
        fig.savefig(args.charts_out / "geolife_speed_distribution.png", dpi=150)
        plt.close(fig)

    if durations:
        fig, ax = plt.subplots(figsize=(7, 4.5))
        ax.hist(durations, bins=15, color="#588157", edgecolor="white")
        ax.axvline(stats["duration_min"]["p90"], color="#d62828", linestyle="--", label="p90")
        ax.set_title("Bus trip duration distribution")
        ax.set_xlabel("duration (minutes)")
        ax.set_ylabel("trip count")
        ax.legend()
        fig.tight_layout()
        fig.savefig(args.charts_out / "geolife_duration_distribution.png", dpi=150)
        plt.close(fig)

    if stop_times:
        fig, ax = plt.subplots(figsize=(7, 4.5))
        ax.hist(stop_times, bins=15, color="#9d4edd", edgecolor="white")
        ax.axvline(stats["stop_time_min"]["mean"], color="#d62828", linestyle="--", label="mean")
        ax.set_title("Bus trip stopped-time distribution")
        ax.set_xlabel("stopped time (minutes)")
        ax.set_ylabel("trip count")
        ax.legend()
        fig.tight_layout()
        fig.savefig(args.charts_out / "geolife_stop_time_distribution.png", dpi=150)
        plt.close(fig)

    print(f"charts written to {args.charts_out}")


if __name__ == "__main__":
    main()
