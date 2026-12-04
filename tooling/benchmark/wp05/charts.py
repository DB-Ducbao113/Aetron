"""Generate WP-05 paper-versus-replay plots from the executed summary."""

import argparse
import csv
import json
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
from matplotlib import pyplot as plt

SALVI_METRICS = (
    ("bias", "Mean difference", -0.80),
    ("median", "Median difference", -0.63),
    ("sd", "SD of difference", 18.56),
    ("mae", "Mean absolute difference", 13.39),
    ("absolute_sd", "SD of absolute difference", 12.65),
    ("absolute_min", "Minimum absolute difference", 0),
    ("absolute_max", "Maximum absolute difference", 47.27),
)
CAR_METRICS = (
    ("mae", "Mean absolute error"),
    ("absolute_sd", "SD of absolute error"),
    ("absolute_max", "Maximum absolute error"),
    ("loa_lower", "Lower limit of agreement"),
    ("loa_upper", "Upper limit of agreement"),
)
# Caramaschi et al. Table 2. Oxford Tests [m] and All Tests [%] columns.
CAR_PUBLISHED = {
    "uk_m": {
        "Baseline": (36.50, 58.64, 396.86, -106.95, 150.20),
        "QSS": (51.06, 81.65, 413.27, -116.16, 211.65),
    },
    "all_pct": {
        "Baseline": (9.12, 12.28, 78.57, -23.96, 33.21),
        "QSS": (11.77, 15.48, 79.93, -22.68, 42.68),
    },
}
# Appendix A, Table A1. The unfiltered QSS still has its built-in selection.
CAR_UNFILTERED = {
    "uk_m": {
        "Baseline": (152.48, 764.22, 6293.09, -1621.68, 1402.87),
        "QSS": (49.11, 81.24, 407.72, -128.71, 208.75),
    },
    "all_pct": {
        "Baseline": (26.65, 143.83, 1719.57, -301.21, 268.63),
        "QSS": (11.32, 14.98, 77.35, -26.79, 41.20),
    },
}


def comparison(title, unit, condition, paper_n, outcomes, specs):
    return [{
        "experiment": title,
        "condition": condition,
        "method": method,
        "metric": label,
        "unit": unit,
        "paper_n": paper_n,
        "paper_value": published,
        "replay_n": outcomes[method]["n"],
        "later_data_value": outcomes[method][key],
        "exact_reproduction_value": "N/A",
        "exact_reproduction_difference": "N/A",
    } for method, key, label, published in specs]


def plot(data, title, filename):
    plt.rcParams.update({"svg.hashsalt": "aetron-wp05", "svg.fonttype": "none"})
    fig, ax = plt.subplots(figsize=(10.6, 1.9 + 0.52 * len(data)), layout="constrained")
    fig.patch.set_facecolor("white")
    methods = {row["method"] for row in data}
    ticks = list(range(len(data)))
    for field, color, offset, label in (
        ("paper_value", "#828893", -0.17, f"Original paper (n={data[0]['paper_n']})"),
        ("later_data_value", "#2463b1", 0.17,
         f"Aetron replay on Dryad v6 (n={data[0]['replay_n']})"),
    ):
        values = [row[field] for row in data]
        bars = ax.barh([y + offset for y in ticks], values, 0.30, color=color, label=label)
        ax.bar_label(bars, labels=[f"{v:.3f}" if data[0]["unit"] == "r" else f"{v:.2f}"
                                    for v in values], padding=4, fontsize=9)
    ax.set_yticks(ticks, [
        f"{row['method']} · {row['metric']}" if len(methods) > 1 else row["metric"]
        for row in data
    ])
    ax.invert_yaxis()
    ax.axvline(0, lw=0.6, color="#91959c", zorder=0)
    ax.set_axisbelow(True)
    ax.grid(axis="x", alpha=0.35, color="#c7cbd3")
    ax.spines[["top", "right", "left"]].set_visible(False)
    ax.tick_params(axis="y", length=0)
    ax.margins(x=0.19)
    ax.set_xlabel(data[0]["unit"])
    fig.suptitle(title, x=0.015, ha="left", fontsize=14, fontweight="bold")
    ax.set_title("Different trial sets · descriptive comparison", loc="left", fontsize=10, pad=10)
    ax.legend(loc="upper center", bbox_to_anchor=(0.5, -0.14), ncols=2, frameon=False)
    fig.savefig(filename.with_suffix(".png"), dpi=170, facecolor="white")
    svg = filename.with_suffix(".svg")
    fig.savefig(svg, facecolor="white", metadata={"Date": None})
    # Matplotlib appends spaces before newlines in SVG path data.
    svg.write_text("\n".join(line.rstrip() for line in svg.read_text().splitlines()) + "\n")
    plt.close(fig)


def generate(evidence):
    metrics = json.loads((evidence / "summary.json").read_text())["metrics"]
    result = []
    salvi_title = "Salvi et al. (2020), Table 4"
    for suffix, unit, specs in (
        ("m", "m", SALVI_METRICS),
        ("correlation", "r", (("correlation", "Pearson correlation", 0.99),)),
    ):
        rows = comparison(
            salvi_title, unit, "Outdoor tests", 30, {"QSS": metrics["salvi_steps"]["all_m"]},
            [("QSS", key, label, published) for key, label, published in specs],
        )
        plot(rows, f"{salvi_title} · Outdoor tests", evidence / f"salvi_table4_{suffix}")
        result.extend(rows)

    for table, published, baseline, qss in (
        ("2", CAR_PUBLISHED, "caramaschi_sensors", "caramaschi_qss"),
        ("A1", CAR_UNFILTERED, "caramaschi_unfiltered", "salvi_steps"),
    ):
        car_title = f"Caramaschi et al. (2024), Table {table}"
        for cohort, unit, condition, paper_n in (
            ("uk_m", "m", "Oxford Tests", 107),
            ("all_pct", "%", "All Tests", 169),
        ):
            specs = [(method, key, label, value)
                     for method, values in published[cohort].items()
                     for (key, label), value in zip(CAR_METRICS, values, strict=True)]
            rows = comparison(car_title, unit, condition, paper_n, {
                "Baseline": metrics[baseline][cohort], "QSS": metrics[qss][cohort],
            }, specs)
            plot(rows, f"{car_title} · {condition}", evidence / f"caramaschi_table{table.lower()}_{cohort}")
            result.extend(rows)

    with (evidence / "paper_comparisons.csv").open("w", newline="") as stream:
        writer = csv.DictWriter(stream, fieldnames=result[0], lineterminator="\n")
        writer.writeheader()
        writer.writerows(result)
    print(f"Wrote {len(result)} comparison rows and six PNG/SVG pairs to {evidence}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("evidence", type=Path)
    generate(parser.parse_args().evidence)
