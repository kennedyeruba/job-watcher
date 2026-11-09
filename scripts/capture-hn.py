#!/usr/bin/env python3
"""Saves the latest Hacker News "Ask HN: Who is hiring?" thread as one test fixture.

Run by scripts/capture-fixtures.sh (on the Mac; the coding agent's network can't reach HN):
    scripts/capture-hn.py <output file>

The fixture is {"user": <whoishiring's user record>, "items": {"<id>": <item>, ...}} and holds
every item one read of the Hacker News Source sends for: the account's newest stories, up to and
including the latest "Who is hiring?" one, and each of that story's top-level comments.
"""
import json
import sys
import urllib.request
from concurrent.futures import ThreadPoolExecutor

API = "https://hacker-news.firebaseio.com/v0"


def get(path):
    request = urllib.request.Request(f"{API}/{path}", headers={"User-Agent": "job-watcher-capture/0.1"})
    with urllib.request.urlopen(request, timeout=60) as response:
        return json.load(response)


def main(output):
    user = get("user/whoishiring.json")
    items = {}
    story = None
    for item_id in user["submitted"][:10]:
        item = get(f"item/{item_id}.json")
        items[str(item_id)] = item
        if (item or {}).get("title", "").startswith("Ask HN: Who is hiring?"):
            story = item
            break
    if story is None:
        sys.exit("No 'Ask HN: Who is hiring?' story among whoishiring's 10 newest submissions")
    kids = story.get("kids", [])
    with ThreadPoolExecutor(max_workers=8) as pool:
        for item_id, item in zip(kids, pool.map(lambda k: get(f"item/{k}.json"), kids)):
            items[str(item_id)] = item
    with open(output, "w") as file:
        json.dump({"user": user, "items": items}, file)
    print(f"{story['title']} ({story['id']}): {len(kids)} top-level comments")


if __name__ == "__main__":
    main(sys.argv[1])
