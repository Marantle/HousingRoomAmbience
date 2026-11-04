"""Builds Data/MusicList.lua and Data/AmbienceList.lua from the wowdev
community listfile (community-listfile.csv, id;path per line).

    python make_lists.py path/to/community-listfile.csv path/to/music-lengths.csv

The second file holds the music lengths, id;seconds per line. A music file with
no length stays out, since the listfile still names files the game doesn't have.
Run it again after a patch so new zones show up in the pickers.
"""

import re
import sys

# One-shot sounds under sound/ambience (a single bird call, a stinger) that
# play once and stop. They make poor room loops, so they stay out.
ONE_SHOT = re.compile(r"flavor|oneshot|_os_|stinger")


def music(rest):
    return rest.startswith("music/")


# Zone and building ambience, plus looping world sounds like a fireplace or a
# fountain.
def ambience(rest):
    if rest.startswith("ambience/"):
        return not ONE_SHOT.search(rest)
    return rest.startswith("doodad/") and "loop" in rest


LISTS = [
    # (which files, output file, Lua name, what the list is, its line format,
    # whether its lines carry a length)
    (music, "Data/MusicList.lua", "HRA.MUSIC_LIST", "music", "id;seconds;path lines", True),
    (ambience, "Data/AmbienceList.lua", "HRA.AMBIENCE_LIST", "ambience", "id;path lines", False),
]

HEADER = """local _, HRA = ...

-- Every {what} file the picker offers as {fields}.
-- Paths are under sound/ with the extension dropped. Made by make_lists.py,
-- don't edit by hand. It's one string so nothing walks it until somebody types
-- in the search box. An id is looked up as newline, id and semicolon. Lua drops
-- the first newline of a long string, so one goes back in front.
{name} = "\\n"
    .. [[
"""


def read_lengths(lengths_file):
    with open(lengths_file, encoding="utf-8") as f:
        return dict(line.strip().split(";") for line in f if line.strip())


def main(listfile, lengths_file):
    lengths = read_lengths(lengths_file)
    rows = [[] for _ in LISTS]
    with open(listfile, encoding="utf-8") as f:
        for line in f:
            fid, _, path = line.rstrip("\n").partition(";")
            path = path.lower()
            if not path.startswith("sound/") or path[-4:] not in (".ogg", ".mp3"):
                continue
            rest = path[len("sound/") : -4]
            # a ]] in a path would end the long string early
            if "]]" in rest:
                continue
            for i, (wanted, *_) in enumerate(LISTS):
                if wanted(rest):
                    rows[i].append((int(fid), rest))
    for entries, (_, out, name, what, fields, timed) in zip(rows, LISTS):
        if timed:
            entries = [e for e in entries if str(e[0]) in lengths]
        entries.sort()
        with open(out, "w", encoding="utf-8", newline="\n") as f:
            f.write(HEADER.format(what=what, name=name, fields=fields))
            for fid, rest in entries:
                seconds = f"{lengths[str(fid)]};" if timed else ""
                f.write(f"{fid};{seconds}{rest}\n")
            f.write("]]\n")
        print(f"{out}: {len(entries)} files")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit("usage: python make_lists.py community-listfile.csv music-lengths.csv")
    main(sys.argv[1], sys.argv[2])
