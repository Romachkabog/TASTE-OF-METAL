"""Run the recovery stand from a clean checkout. Python 3.9+, Godot 4.8 stable."""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]


def compare_launches(out):
    def results(label):
        rows = (out / (label + ".log")).read_text(encoding="utf-8").splitlines()
        return {(r[1], r[2]): (float(r[3]), float(r[8]))
                for r in map(str.split, rows)
                if len(r) == 9 and r[0] == "Burst" and r[4] == "sole_launch"}

    stock = results("bursts-stock")
    support = results("bursts-support")
    if len(stock) != 15 or stock.keys() != support.keys():
        return False
    # Shorter slides must not come from cancelling the intended travel.
    for key, (travel, slip) in stock.items():
        new_travel, new_slip = support[key]
        if abs(new_travel - travel) > .05 or new_slip >= slip:
            print("Launch regression", key, stock[key], support[key])
            return False
    return True


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default=os.environ.get("GODOT", "godot"))
    parser.add_argument("--output", type=Path)
    parser.add_argument("--capture", action="store_true", help="Render the comparison using a display")
    parser.add_argument("--full", action="store_true", help="Include the longer MotionCheck")
    args = parser.parse_args()
    godot = shutil.which(args.godot)
    if not godot:
        parser.error("Pass --godot with the path to the Godot 4.8 executable")
    godot = str(Path(godot).resolve())
    version = subprocess.check_output([godot, "--version"], text=True).strip()
    if not version.startswith("4.8.stable"):
        parser.error("Expected Godot 4.8 stable, got " + version)
    print(version, flush=True)
    if args.output:
        out = args.output.resolve()
        out.mkdir(parents=True, exist_ok=True)
        if any(out.iterdir()):
            parser.error("Output must be empty to avoid reusing stale recordings")
    else:
        out = Path(tempfile.mkdtemp(prefix="taste-support-"))
    print("Results:", out, flush=True)
    failed = []

    def run(label, *command):
        print("\n==", label, "==", flush=True)
        log = out / (label + ".log")
        with log.open("wb") as stream:
            try:
                result = subprocess.run([godot, *command], cwd=ROOT, stdout=stream,
                                        stderr=subprocess.STDOUT, timeout=300)
                code = result.returncode
            except subprocess.TimeoutExpired:
                code = 124
        lines = log.read_text(encoding="utf-8", errors="replace").splitlines()
        errors = [line for line in lines if "ERROR:" in line]
        if label != "import" or errors or code:
            print("\n".join(lines[-70:]), flush=True)
        if code or errors:
            print("FAILED", label, code, errors[:5], flush=True)
            failed.append(label)
            return False
        return True

    if not run("import", "--headless", "--import"):
        return 1
    headless = ("--headless", "--fixed-fps", "120", "--script")
    paths = [str(out / name) for name in ("old.bin", "new.bin")]
    run("baseline", *headless, "tests/SupportCheck.gd", "--", paths[0], "--baseline")
    run("support", *headless, "tests/SupportCheck.gd", "--", paths[1])
    run("mirror", *headless, "tests/SupportCheck.gd", "--", "--mirror")
    if run("recordings", *headless, "tests/SupportViews.gd", "--", *paths) and args.capture:
        run("capture", "--audio-driver", "Dummy", "--resolution", "1280x690",
            "--fixed-fps", "30", "--script", "tests/SupportViews.gd", "--", *paths, str(out))
    for name in ["PoseCheck", "ArenaCheck", "WalkCheck", "TurnCheck", "RunCheck", "RhythmCheck", "CloseCheck", "JabCheck", "ImpactCheck", "PunchCheck", "RopeExitCheck"]:
        run(name, *headless, "tests/" + name + ".gd")
    run("jab-support", *headless, "tests/JabCheck.gd", "--", "--support")
    run("jab-posture", *headless, "tests/JabCheck.gd", "--", "--posture")
    run("rope-support", *headless, "tests/RopeExitCheck.gd", "--", "--support")
    if args.full:
        run("mobility-stock", *headless, "tests/MobilityCheck.gd")
        run("mobility-support", *headless, "tests/MobilityCheck.gd", "--", "--support")
        for mode, flags in [("stock", []), ("support", ["--support"])]:
            run("bursts-" + mode, *headless, "tests/MotionCheck.gd", "--", "--bursts", *flags)
        if not compare_launches(out):
            failed.append("launch-comparison")
        run("CornerWalkCheck", *headless, "tests/CornerWalkCheck.gd")
        run("MotionCheck", *headless, "tests/MotionCheck.gd")
        run("motion-support", *headless, "tests/MotionCheck.gd", "--", "--support")
        run("diagonal-support", *headless, "tests/MotionCheck.gd", "--", "--support", "--diagonal")
        run("stops", *headless, "tests/MotionCheck.gd", "--", "--stops")
        run("stops-support", *headless, "tests/MotionCheck.gd", "--", "--support", "--stops")
    print("Failed:", failed)
    return int(bool(failed))


if __name__ == "__main__":
    sys.exit(main())
