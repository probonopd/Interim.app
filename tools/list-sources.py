#!/usr/bin/env python3
# Copyright (c) 2026 Simon Peter
#
# SPDX-License-Identifier: BSD-2-Clause
#
# Writes Sources.txt: for every PROM and disk that some site has as it is,
# where to get just that file.  Only addresses are written, never contents.
# Usage, after a full fetch-resources.sh in FOLDER:
#   python3 -I tools/list-sources.py FOLDER/resources Interim > Sources.txt

import hashlib
import os
import re
import sys

resources, upstream = sys.argv[1], sys.argv[2]
script = open(os.path.join(upstream, "tools", "fetch-resources.sh")).read()


def pinned(name):
    return re.search(r'readonly %s="([^"]+)"' % name, script).group(1)


def digest(path):
    with open(path, "rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()


found = {}
with open(os.path.join(upstream, "tools", "github-disks")) as f:
    for url, _, sha in (line.split() for line in f if line.strip()):
        found[sha] = url
for repo, key in (("Contralto2", "CONTRALTO2"), ("alto_files", "ALTO_FILES")):
    root = os.path.join(resources, ".cache", repo)
    base = pinned(key + "_URL").removesuffix(".git").replace(
        "https://github.com/", "https://raw.githubusercontent.com/")
    for folder, folders, names in os.walk(root):
        folders.sort()
        if ".git" in folders:
            folders.remove(".git")
        for name in sorted(names):
            path = os.path.join(folder, name)
            url = "%s/%s/%s" % (base, pinned(key + "_COMMIT"),
                                os.path.relpath(path, root).replace(" ", "%20"))
            found.setdefault(digest(path), url)

with open(os.path.join(upstream, "resources", "MANIFEST.sha256")) as f:
    for sha, path in (line.split(None, 1) for line in f):
        path = path.strip()
        wanted = path.startswith(("restricted/contralto2/", "restricted/disks/"))
        if wanted and sha in found:
            print("%s\t%s" % (path.removeprefix("restricted/"), found[sha]))
