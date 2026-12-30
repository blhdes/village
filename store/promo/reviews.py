#!/usr/bin/env python3
"""Reads the reviews of a promo video from their authors' public RSS feeds.

    store/promo/reviews.py issue-1.txt > issue-1.json

The list has one review per line, in the order of the video: the username and
the review's id (the number in its RSS guid). A third word, «saved», makes it a
bookmark from the start, the first of them the newest. One feed at a time, only
those.
Both files stay out of git: the reviews belong to their authors.
"""

import json
import re
import subprocess
import sys
import time
import xml.etree.ElementTree as ET
from datetime import timezone
from email.utils import parsedate_to_datetime

NAMES = {"l": "https://letterboxd.com", "dc": "http://purl.org/dc/elements/1.1/", "t": "https://themoviedb.org"}
POSTER = re.compile(r"^\s*<p>\s*<img[^>]*>\s*</p>", re.I)
SPOILER = re.compile(r"<p>\s*<(em|i)>\s*This review may contain spoilers\.?\s*</(em|i)>\s*</p>", re.I)


def feed(username):
    got = subprocess.run(["curl", "-sSf", "-m", "20", f"https://letterboxd.com/{username}/rss/"], capture_output=True)
    if got.returncode:
        sys.exit(f"reviews.py: couldn't read {username}'s feed: {got.stderr.decode().strip()}")
    return ET.fromstring(got.stdout)


def number(text, kind):
    return kind(text) if text else None


def read(username, review_id):
    guid = f"letterboxd-review-{review_id}"
    for item in feed(username).iter("item"):
        if item.findtext("guid") != guid:
            continue
        told = lambda name: item.findtext(name, None, NAMES)
        html = POSTER.sub("", told("description") or "")
        watched = told("l:watchedDate")
        return {
            "id": guid,
            "username": username,
            "authorName": told("dc:creator") or username,
            "link": told("link"),
            "publishedAt": parsedate_to_datetime(told("pubDate")).astimezone(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
            "watchedOn": f"{watched}T12:00:00Z" if watched else None,
            "filmTitle": told("l:filmTitle"),
            "filmYear": number(told("l:filmYear"), int),
            "tmdbID": number(told("t:movieId"), int),
            "rating": number(told("l:memberRating"), float),
            "liked": told("l:memberLike") == "Yes",
            "isRewatch": told("l:rewatch") == "Yes",
            "containsSpoilers": bool(SPOILER.search(html)),
            "reviewHTML": SPOILER.sub("", html).strip(),
        }
    sys.exit(f"reviews.py: {username}'s review {review_id} isn't in their feed any more: choose another")


if len(sys.argv) != 2:
    sys.exit(__doc__)
reviews = []
with open(sys.argv[1], encoding="utf-8") as chosen:
    for line in chosen:
        if not line.strip() or line.startswith("#"):
            continue
        username, review_id, *saved = line.split()
        reviews.append(read(username, review_id) | {"isSaved": "saved" in saved})
        time.sleep(1.5)
print(json.dumps(reviews, ensure_ascii=False, indent=2))
