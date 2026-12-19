#!/usr/bin/env python3
"""Checks the game art list against the files of the newest Forever build.

  python3 -I tools/check_art.py            the newest "wowf" build on wago.tools
  python3 -I tools/check_art.py 1.60.1.71542

The addon draws the game's proc overlay pieces by file ID (Rageborn/ArtList.lua). The client
cannot say whether it has a file: it answers yes to an ID it lacks and draws a plain block of
colour. So the list carries the answer itself, in ART_ABSENT, and this script keeps it true:
it asks wago.tools for every ID in the build and fails when a listed piece is missing without
being marked absent, or is marked absent although the build has it. It also fails on a file
that is not a texture. Run it after a Forever patch and before adding a piece. Needs curl.
"""
import json, os, re, subprocess, sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
BUILDS = "https://wago.tools/api/builds"
CASC = "https://wago.tools/api/casc/%d?download&version=%s"      # an empty answer: the build lacks the file


def curl(url):
    r = subprocess.run(["curl", "-sS", "-L", "-m", "90", "-w", "\n%{http_code}", url], capture_output=True)
    body, _, code = r.stdout.rpartition(b"\n")
    if r.returncode != 0 or code != b"200":
        sys.exit("could not read %s (%s %s)" % (url, code.decode() or "no answer", r.stderr.decode().strip()))
    return body


def lists():
    src = open(os.path.join(ROOT, "Rageborn", "ArtList.lua")).read()
    art = [(int(i), n) for i, n in re.findall(r'\{ (\d+), "([^"]+)", "\w+" \}', src)]
    block = re.search(r"ns\.ART_ABSENT = \{(.*?)\n\}", src, re.S)
    absent = {int(i) for i in re.findall(r"\[(\d+)\] = true", block.group(1))} if block else set()
    return art, absent


def main():
    build = sys.argv[1] if len(sys.argv) > 1 else json.loads(curl(BUILDS))["wowf"][0]["version"]
    art, absent = lists()
    bad = 0
    for file, name in art:
        data = curl(CASC % (file, build))
        there = len(data) > 0
        if there and data[:4] != b"BLP2":
            print("NOT A TEXTURE  %d %s" % (file, name)); bad += 1
        elif not there and file not in absent:
            print("MISSING        %d %s: add it to ART_ABSENT" % (file, name)); bad += 1
        elif there and file in absent:
            print("NOW THERE      %d %s: take it out of ART_ABSENT" % (file, name)); bad += 1
        elif not there:
            print("absent, marked %d %s" % (file, name))
    for file in sorted(absent - {f for f, _ in art}):
        print("NOT LISTED     %d is in ART_ABSENT but not in ART" % file); bad += 1
    print("Forever %s: %d pieces, %d marked absent, %d to fix" % (build, len(art), len(absent), bad))
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
