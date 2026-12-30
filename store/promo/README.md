# VILLE: promo videos

Records the real app going through real reviews, for short vertical videos (TikTok, Reels, Shorts). Scripts and plan: the vault, `Projects/Promo-Apps/`.

1. `issue-1.txt`: one review per line, username and review id, in the order of the video.
2. `store/promo/reviews.py store/promo/issue-1.txt > store/promo/issue-1.json` reads them from each author's RSS, as published.
3. `store/promo/record-device-test.sh issue-1` builds and shows the plan. `--go` installs «ville. pruebas» on the iPhone, an app apart from VILLE, and records three takes: `posters-1`, `posters-0` (no posters) and `store`, a picture of VILLE's page in the iPhone's App Store, where it taps nothing. `TAKES="posters-1 store"` picks some. `TEXT=L` records with the usual text size (`XL` if nothing is said).

`LOOK=light` records in light mode and `BACKDROPS=0` without backdrops.

A fourth take, `bookmarks`, is the video about saving reviews: `TAKES=bookmarks SAVES=1101 REOPEN=<film>`, and `BROWSE=1` to scroll the list and the page too. A review marked `saved` in the `.txt` is already in Bookmarks.

The takes, `out/<video>/posters-1/` and `posters-0/`, hold the recording and `moments`, with the second of each swipe.

**The reviews never go into git or into the app:** they belong to their authors, and the repo is public. The app gets them when the test launches it (`StoreDemoPromo.swift`, Debug only).
